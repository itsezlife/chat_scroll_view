/// The server's receipts of the user's messages: each echo matched by its
/// client message id, and the others' read point per chat.
///
/// **Seam:** `OutgoingReceipts` over an outbox whose rows the test puts
/// directly (`OutboxProjection`), and over a `SyncEngine` on the fakes of
/// `content_model`.
library;

import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_outbox/src/outbox/outbox_projection.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/note_payload_codec.dart';
import '../support/outgoing_messages.dart';

void main() {
  const c1 = ChatId('c1');
  late OutboxProjection projection;
  late ChatOutbox<Note> outbox;
  late OutgoingReceipts receipts;

  setUp(() {
    projection = OutboxProjection();
    outbox = outboxOver(projection);
    receipts = OutgoingReceipts(outbox);
    addTearDown(receipts.dispose);
  });

  group('matchEcho', () {
    // What the outbox held of the echo's client message id, and the match.
    final table = <({String held, OutgoingStatus? status, String match})>[
      (held: 'nothing', status: null, match: 'none'),
      (
        held: 'a sent message',
        status: const OutgoingStatus.sent(),
        match: 'own',
      ),
      (
        held: 'a message preparing',
        status: const OutgoingStatus.preparing(),
        match: 'own',
      ),
      (
        held: 'a message uploading',
        status: const OutgoingStatus.uploading(),
        match: 'own',
      ),
      (
        held: 'a message publishing',
        status: const OutgoingStatus.publishing(),
        match: 'own',
      ),
      (held: _failed, status: _failure, match: 'settled'),
    ];
    for (final row in table) {
      test('${row.held}: ${row.match}', () {
        if (row.status case final status?) {
          projection.put(
            outgoingNote(const ClientMessageId('m1'), status: status),
          );
        }

        final match = receipts.matchEcho(
          c1,
          const ClientMessageId('m1'),
          serverId: 120,
        );

        expect(switch (match) {
          EchoMatch$None() => 'none',
          EchoMatch$Own() => 'own',
          EchoMatch$Settled() => 'settled',
        }, row.match);
      });
    }

    test('a settled message is sent at the echo\'s id, and a second echo '
        'finds it its own', () {
      projection.put(
        outgoingNote(const ClientMessageId('m1'), status: _failure),
      );

      final first = receipts.matchEcho(
        c1,
        const ClientMessageId('m1'),
        serverId: 120,
      );
      final second = receipts.matchEcho(
        c1,
        const ClientMessageId('m1'),
        serverId: 120,
      );

      expect(first, isA<EchoMatch$Settled>());
      expect((first as EchoMatch$Settled).message.position, 120);
      expect(first.message.status, const OutgoingStatus.sent());
      expect(second, isA<EchoMatch$Own>());
    });
  });

  group('read points', () {
    test('move only up, and tell who listens', () {
      final point = receipts.readPointOf(c1);
      final heard = <int?>[];
      point.addListener(() => heard.add(point.value));

      receipts
        ..moveReadPoint(c1, 5)
        ..moveReadPoint(c1, 3)
        ..moveReadPoint(c1, 5)
        ..moveReadPoint(c1, 9);

      expect(heard, [5, 9]);
      expect(receipts.isRead(c1, 9), isTrue);
      expect(receipts.isRead(c1, 10), isFalse);
      expect(receipts.isRead(const ChatId('c2'), 1), isFalse);
    });
  });

  group('following the engine', () {
    const chat = CachedChatId('c1');

    CachedMessage row(int id) => CachedMessage(
      id: id,
      sender: 'me',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      body: '$id',
    );

    Future<(FakeSyncSource, SyncEngine)> engineOver() async {
      final source = FakeSyncSource()
        ..putChat(ChatSummary(chat: chat, title: 't', readOutboxMaxId: 4));
      final engine = SyncEngine(source: source, store: FakeSyncStore());
      addTearDown(engine.dispose);
      final stop = receipts.follow(engine);
      addTearDown(stop);
      engine.launched();
      await pumpEventQueue();
      return (source, engine);
    }

    test(
      'a stored summary and a read outbox update move the read point',
      () async {
        final (source, _) = await engineOver();
        expect(receipts.readPointOf(c1).value, 4);

        source.append([const SyncUpdate.readOutbox(chat, maxId: 7)]);
        await pumpEventQueue();

        expect(receipts.readPointOf(c1).value, 7);
      },
    );

    test('an echo settles a failed message the server stored', () async {
      projection.put(
        outgoingNote(const ClientMessageId('m1'), status: _failure),
      );
      final (source, _) = await engineOver();

      source.append([
        SyncUpdate.newMessage(
          chat,
          row(120),
          preview: MessagePreview.text('hi'),
          outgoing: true,
          clientMessageId: 'm1',
        ),
      ]);
      await pumpEventQueue();

      expect(
        outbox.byClientMessageId(c1, const ClientMessageId('m1'))?.status,
        const OutgoingStatus.sent(),
      );
    });
  });
}

const _failed = 'a failed message';
const OutgoingStatus _failure = OutgoingStatus.failed(
  OutgoingFailure.rejected('lost'),
);
