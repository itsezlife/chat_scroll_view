import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_outbox/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../support/note_payload_codec.dart';
import '../support/sends.dart';

void main() {
  late FakeOutboxTransfers transfers;
  late ChatOutbox<Note> outbox;
  late List<(String, OutgoingStatus)> heard;

  setUp(() {
    transfers = FakeOutboxTransfers();
    heard = [];
    outbox = ChatOutbox<Note>(
      transfers: transfers,
      codec: const NotePayloadCodec(),
      itemOf: sendItemOf,
      idStrategyOf: (chatId) =>
          SequentialServerIds(chatId: chatId, tail: FakeOutgoingTail()),
      onSent: (_) {},
      rowOf: (message, payload) =>
          FakeTailMessage(message.position, message.clientMessageId),
      clientMessageIds: clientMessageIdsFrom(),
      onStatusChanged: (message) =>
          heard.add((message.clientMessageId, message.status)),
    );
    addTearDown(outbox.dispose);
  });

  OutgoingMessage sendText(String text) => outbox.sendText(
    const ChatId('c1'),
    RichText.plain(text),
    payload: Note(text: text),
  )!;

  PublishJobId jobOf(ClientMessageId clientMessageId) => transfers.jobs
      .singleWhere((job) => job.tag == 'chat:c1:$clientMessageId')
      .id;

  Future<void> fail(ClientMessageId clientMessageId) async {
    transfers.setState(
      jobOf(clientMessageId),
      const PublishJobState.failed(
        stage: PublishStage.publish,
        reason: PublishFailureReason('network'),
        retryable: true,
      ),
    );
    await pumpEventQueue();
  }

  test('hears each change of a message status as its job moves, once per '
      'change', () async {
    sendText('one');
    await pumpEventQueue();
    expect(heard, isEmpty, reason: 'the send itself is not a change');

    transfers.setState(
      jobOf(const ClientMessageId('cm1')),
      const PublishJobState.publishing(),
    );
    await pumpEventQueue();
    transfers.setState(
      jobOf(const ClientMessageId('cm1')),
      const PublishJobState.publishing(),
    );
    await pumpEventQueue();
    transfers.setState(
      jobOf(const ClientMessageId('cm1')),
      const PublishJobState.completed(null),
    );
    await pumpEventQueue();

    expect(heard, [
      ('cm1', const OutgoingStatus.sent()),
    ], reason: 'a text starts publishing, so publishing again is no change');
  });

  test('hears a failure, and the stage a retry repeats', () async {
    sendText('one');
    await pumpEventQueue();

    await fail(const ClientMessageId('cm1'));
    outbox.retry(const ChatId('c1'), const ClientMessageId('cm1'));

    expect(heard, [
      ('cm1', const OutgoingStatus.failed(OutgoingFailure.network())),
      ('cm1', const OutgoingStatus.publishing()),
    ]);
  });

  test('hears nothing of a cancel, which onCancelled reports', () async {
    sendText('one');
    await pumpEventQueue();

    outbox.cancel(const ChatId('c1'), const ClientMessageId('cm1'));
    await pumpEventQueue();

    expect(heard, isEmpty);
  });

  group('watchOutgoing', () {
    late List<List<(ChatId, String, int, OutgoingStatus)>> seen;

    void watch(ChatOutbox<Note> outbox) {
      seen = [];
      final watching = outbox.watchOutgoing().listen(
        (messages) => seen.add([
          for (final message in messages)
            (
              message.chatId,
              message.clientMessageId,
              message.position,
              message.status,
            ),
        ]),
      );
      addTearDown(watching.cancel);
    }

    const chat = ChatId('c1');
    const publishing = OutgoingStatus.publishing();

    test('has a message from its send on, sent once the server has it, and '
        'none once cancelled', () async {
      watch(outbox);
      await pumpEventQueue();
      expect(seen.last, isEmpty);

      final one = sendText('one');
      final two = sendText('two');
      await pumpEventQueue();
      expect(seen.last, [
        (chat, 'cm1', one.position, publishing),
        (chat, 'cm2', two.position, publishing),
      ]);

      transfers.setState(
        jobOf(const ClientMessageId('cm1')),
        const PublishJobState.completed(null),
      );
      outbox.cancel(chat, const ClientMessageId('cm2'));
      await pumpEventQueue();
      expect(seen.last, [
        (chat, 'cm1', one.position, const OutgoingStatus.sent()),
      ]);
    });

    test("has an earlier run's messages before their chats are restored, a "
        "chat's id with a colon among them", () async {
      const other = ChatId('server:7');
      sendText('one');
      outbox.sendText(
        other,
        const RichText.plain('two'),
        payload: const Note(text: 'two'),
      );
      await outbox.dispose();

      final again = ChatOutbox<Note>(
        transfers: transfers,
        codec: const NotePayloadCodec(),
        itemOf: sendItemOf,
        idStrategyOf: (chatId) =>
            SequentialServerIds(chatId: chatId, tail: FakeOutgoingTail()),
        onSent: (_) {},
        rowOf: (message, payload) =>
            FakeTailMessage(message.position, message.clientMessageId),
      );
      addTearDown(again.dispose);
      watch(again);
      await pumpEventQueue();
      expect(seen.last, [
        (chat, 'cm1', 0, publishing),
        (other, 'cm2', 0, publishing),
      ]);

      final restored = await again.pendingFor(chat);
      transfers.setState(
        jobOf(const ClientMessageId('cm1')),
        const PublishJobState.failed(
          stage: PublishStage.publish,
          reason: PublishFailureReason('network'),
          retryable: true,
        ),
      );
      await pumpEventQueue();
      expect(seen.last.first, (
        chat,
        'cm1',
        restored.single.position,
        const OutgoingStatus.failed(OutgoingFailure.network()),
      ));
    });
  });
}
