import 'package:attach_model/attach_model.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_outbox/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../support/note_payload_codec.dart';
import '../support/sends.dart';

/// Under the host's own ids a failed message stays where it is for good:
/// later sends are confirmed below it, a retry brings it back at the end,
/// a delete removes it, and a restart puts it back where it was.
void main() {
  late FakeOutboxTransfers transfers;
  late FakeOutgoingTail tail;
  late FakeKeyValueStore store;
  late RecordingOutgoingSender<Note> sender;
  late List<OutgoingSent<Note>> sent;
  late ChatOutbox<Note> outbox;

  ChatOutbox<Note> outboxOver(
    FakeOutgoingTail rows, {
    bool register = true,
    int firstId = 1,
  }) {
    final made = ChatOutbox<Note>(
      transfers: transfers,
      codec: const NotePayloadCodec(),
      itemOf: sendItemOf,
      idStrategyOf: (chatId) => LocalIds(chatId: chatId, tail: rows),
      rowOf: (message, payload) =>
          FakeTailMessage(message.position, message.clientMessageId),
      // The host's duty: the confirmed message replaces the row in place.
      onSent: (message) {
        sent.add(message);
        if (message.rowAt case final at?) rows.update(FakeTailMessage(at));
      },
      localKeyOf: (mediaKey) => ContentKey.document('local:$mediaKey'),
      positions: OutgoingPositionStore(store),
      clientMessageIds: clientMessageIdsFrom(firstId),
    );
    if (register) made.registerSender(sender);
    addTearDown(made.dispose);
    return made;
  }

  setUp(() {
    transfers = FakeOutboxTransfers();
    tail = FakeOutgoingTail();
    store = FakeKeyValueStore();
    sender = RecordingOutgoingSender<Note>()
      ..answerWith(const OutgoingSendAnswer.sent());
    sent = [];
    outbox = outboxOver(tail);
  });

  const chat = ChatId('c1');

  OutgoingMessage sendText(String text) =>
      outbox.sendText(chat, RichText.plain(text), payload: Note(text: text))!;

  OutgoingMessage sendPhoto(String id) => outbox.send(
    chat,
    PlannedSend.single(photo(id), form: SendForm.media),
    payload: const Note(text: 'photo'),
  )!;

  PublishJobId jobOf(ClientMessageId clientMessageId) => transfers.jobs
      .singleWhere((job) => job.tag == 'chat:c1:$clientMessageId')
      .id;

  Future<void> failUpload(ClientMessageId clientMessageId) async {
    transfers.setState(
      jobOf(clientMessageId),
      const PublishJobState.failed(
        stage: PublishStage.upload,
        reason: PublishFailureReason('network'),
        retryable: true,
      ),
    );
    await pumpEventQueue();
  }

  OutgoingStatus? statusOf(String id) =>
      outbox.byClientMessageId(chat, ClientMessageId(id))?.status;

  /// A failed photo at 101, then [count] texts sent below it.
  Future<void> failedThenSent(int count) async {
    sendPhoto('a');
    await pumpEventQueue();
    await failUpload(const ClientMessageId('cm1'));
    for (var i = 0; i < count; i++) {
      sendText('text $i');
      await pumpEventQueue();
    }
  }

  test('a failed message stays where it is across several later sends, '
      'each confirmed below it in its own row; nothing moves', () async {
    await failedThenSent(3);

    expect(tail.identityAt(101), 'cm1');
    expect(tail.held, {101});
    expect(
      [for (final s in sent) (s.clientMessageId, s.rowAt)],
      [('cm2', 102), ('cm3', 103), ('cm4', 104)],
    );
    expect(
      [for (var id = 102; id <= 104; id++) tail.identityAt(id)],
      ['confirmed', 'confirmed', 'confirmed'],
    );
    expect(tail.rebases, isEmpty);
    expect(
      outbox.byClientMessageId(chat, const ClientMessageId('cm1'))?.position,
      101,
    );
    expect(statusOf('cm1')?.name, 'failed');
  });

  test('an echo of a later send is matched by its id: no twin row', () async {
    await failedThenSent(1);

    expect(
      outbox.byClientMessageId(chat, const ClientMessageId('cm2')),
      isA<OutgoingMessage>(),
    );
    expect(tail.newest, 102, reason: 'no row past the confirmed one');
  });

  test('a retry removes the failed row, its id left a hole, and adds it at '
      'the end', () async {
    await failedThenSent(1);

    expect(
      outbox.retry(chat, const ClientMessageId('cm1')),
      OutgoingRetryOutcome.retried,
    );

    expect(tail.removed, [101]);
    expect(tail.at(101), isNull);
    expect(tail.identityAt(102), 'confirmed');
    expect(tail.identityAt(103), 'cm1');
    expect(tail.held, isEmpty);
    expect(
      outbox.byClientMessageId(chat, const ClientMessageId('cm1'))?.position,
      103,
    );
  });

  test('a delete removes the failed row; nothing shifts', () async {
    await failedThenSent(1);

    expect(
      outbox.delete(chat, const ClientMessageId('cm1')),
      OutgoingCancelOutcome.cancelled,
    );

    expect(tail.removed, [101]);
    expect(tail.identityAt(102), 'confirmed');
    expect(
      outbox.byClientMessageId(chat, const ClientMessageId('cm1')),
      isNull,
    );
  });

  group('the position store', () {
    test('keeps the held positions as they change', () async {
      await failedThenSent(1);
      await pumpEventQueue();

      expect(await OutgoingPositionStore(store).read(chat), {'cm1': 101});

      outbox.delete(chat, const ClientMessageId('cm1'));
      await pumpEventQueue();

      expect(await OutgoingPositionStore(store).read(chat), isEmpty);
    });

    test('after a restart the failed message comes back where it was, held, '
        'and a new send goes below the history', () async {
      await failedThenSent(2);
      await pumpEventQueue();
      await outbox.dispose();

      // The next run: the host restores its history (the confirmed rows at
      // their local ids, the failed one's id free), then the outbox.
      final rows = FakeOutgoingTail(tip: 103);
      outbox = outboxOver(rows, firstId: 100);
      final pending = await outbox.pendingFor(chat);

      expect(
        [
          for (final message in pending)
            (message.clientMessageId, message.position),
        ],
        [('cm1', 101)],
      );
      expect(rows.identityAt(101), 'cm1');
      expect(rows.held, {101});
      expect(rows.insertedWithoutFollow, [101]);
      final next = outbox.sendText(
        chat,
        const RichText.plain('after'),
        payload: const Note(text: 'after'),
      )!;
      expect(next.position, 104);
    });

    test('without a store a restored failed message goes at the end', () async {
      await failedThenSent(1);
      await pumpEventQueue();
      await outbox.dispose();
      store = FakeKeyValueStore();

      final rows = FakeOutgoingTail(tip: 102);
      outbox = outboxOver(rows);
      final pending = await outbox.pendingFor(chat);

      expect(pending.single.position, 103);
      expect(rows.held, isEmpty);
    });

    test('a store that cannot be read restores every row at the end, and '
        'reports it', () async {
      await failedThenSent(1);
      await pumpEventQueue();
      await outbox.dispose();
      store.failure = Exception('locked');
      final diagnostics = RecordingDiagnostics.install();

      final rows = FakeOutgoingTail(tip: 102);
      outbox = outboxOver(rows);
      final pending = await outbox.pendingFor(chat);

      expect(pending.single.position, 103);
      expect(diagnostics.whereOp(OutboxOp.positionsReadFailed), hasLength(1));
    });
  });

  group('OutgoingPositionsCodec', () {
    const codec = OutgoingPositionsCodec();

    test('round-trips, in ascending position', () {
      final text = codec.encode({
        const ClientMessageId('b'): 7,
        const ClientMessageId('a'): 3,
      });

      expect(
        text,
        '{"held":[{"clientMessageId":"a","position":3},'
        '{"clientMessageId":"b","position":7}]}',
      );
      expect(codec.decode(text), {'a': 3, 'b': 7});
    });

    for (final (name, text) in [
      ('not JSON', '{'),
      ('no held list', '{}'),
      ('an entry that is not an object', '{"held":[1]}'),
      (
        'a mistyped position',
        '{"held":[{"clientMessageId":"a","position":"3"}]}',
      ),
      ('an empty id', '{"held":[{"clientMessageId":"","position":3}]}'),
      (
        'an id given twice',
        '{"held":[{"clientMessageId":"a","position":3},'
            '{"clientMessageId":"a","position":4}]}',
      ),
    ]) {
      test('refuses $name', () {
        expect(() => codec.decode(text), throwsFormatException);
      });
    }
  });
}
