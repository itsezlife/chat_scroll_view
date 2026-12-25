/// What an outgoing bubble's time pill reads from the demo's outbox
/// binding: the outbox's status while the message is on its way or failed,
/// the server's read status once it is sent; the announcements of a send;
/// Retry and Delete by row, each guarded against a burst.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/message_delivery_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

void main() {
  const chat = ChatId('c1');
  const history = 20;

  late FakeOutboxTransfers transfers;
  late ChatServer$Fake server;
  late AppOutbox demo;
  late GeneratedChatDataSource source;
  late List<OutboxSendPhase> announced;
  late MessageDelivery delivery;

  setUp(() {
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    demo = TestOutbox.over(
      transfers,
      server: server,
      latency: AccountMessages$Fake.defaultLatency,
    );
    source = GeneratedChatDataSource(messageCount: history);
    announced = [];
  });

  tearDown(() async {
    await demo.dispose();
  });

  Future<OutboxChat> openChat({AskForLostSource? askForSource}) async {
    final bound = demo.chat(chat);
    final binding = bound.bind(source)
      ..addSendPhaseListener((_, phase) => announced.add(phase));
    delivery = MessageDelivery$Outbox(bound, askForSource: askForSource);
    await binding.restore();
    return bound;
  }

  PlannedSend photo(String id) =>
      PlannedSend.single(AttachItems.photo(id), form: SendForm.media);

  const prepared = PreparedMedia(
    kind: PreparedKind.photo,
    path: '/p1.jpg',
    isOriginal: false,
    byteSize: 100,
  );

  OutgoingMessage sendPhoto(OutboxChat bound) => bound
      .sendPlanned(
        [photo('p1')],
        bodies: ['photo'],
        prepared: {const AttachItemId('p1'): prepared},
      )
      .single!;

  PublishJobId jobOf(OutgoingMessage message) => transfers.jobs
      .singleWhere((job) => job.tag == 'chat:$chat:${message.clientMessageId}')
      .id;

  Future<void> failUpload(
    OutgoingMessage message, {
    String reason = 'network',
  }) async {
    transfers.setState(
      jobOf(message),
      PublishJobState.failed(
        stage: PublishStage.upload,
        reason: PublishFailureReason(reason),
        retryable: true,
      ),
      items: {
        for (final item in message.items)
          '${item.id}': PublishItemState.failed(
            stage: PublishStage.upload,
            reason: PublishFailureReason(reason),
            retryable: true,
          ),
      },
    );
    await pumpEventQueue();
  }

  group('the time pill', () {
    test('reads sending while the message is on its way', () async {
      final bound = await openChat();

      final message = sendPhoto(bound);
      await pumpEventQueue();

      expect(delivery.glyphOf(message.position), DeliveryGlyph.sending);
    });

    test('reads one check once sent, and the second check only when the '
        'server says the message was read', () async {
      final bound = await openChat();
      var changes = 0;
      delivery.changes.addListener(() => changes++);

      bound.sendText('hello');
      await pumpEventQueue();

      expect(
        demo.outbox
            .byClientMessageId(
              chat,
              ClientMessageId(transfers.requests.single.idempotencyKey!),
            )
            ?.status,
        const OutgoingStatus.sent(),
      );
      expect(delivery.glyphOf(history), DeliveryGlyph.sent);

      changes = 0;
      server.markRead(chat, history);

      expect(delivery.glyphOf(history), DeliveryGlyph.read);
      expect(changes, 1);
    });

    test('reads the history the chat held before the run as read', () async {
      await openChat();

      expect(server.readUpTo(chat).value, history - 1);
    });

    test('reads not sent for a failed message, and redraws on the failure '
        'though the row stays where it is', () async {
      final bound = await openChat();
      final message = sendPhoto(bound);
      await pumpEventQueue();
      var changes = 0;
      delivery.changes.addListener(() => changes++);

      await failUpload(message);

      expect(delivery.glyphOf(message.position), DeliveryGlyph.notSent);
      expect(changes, greaterThan(0));
    });
  });

  group('announcements', () {
    test('a send announces its start and its end only', () async {
      final bound = await openChat();

      final message = sendPhoto(bound);
      await pumpEventQueue();
      transfers.setState(jobOf(message), const PublishJobState.uploading());
      await pumpEventQueue();
      transfers.setState(jobOf(message), const PublishJobState.publishing());
      await pumpEventQueue();

      expect(announced, [OutboxSendPhase.started, OutboxSendPhase.sent]);
    });

    test('a failed send ends as not sent', () async {
      final bound = await openChat();

      final message = sendPhoto(bound);
      await pumpEventQueue();
      await failUpload(message);

      expect(announced, [OutboxSendPhase.started, OutboxSendPhase.failed]);
    });
  });

  group('Retry and Delete by row', () {
    test('a burst of retries repeats the message once', () async {
      final bound = await openChat();
      final message = sendPhoto(bound);
      await pumpEventQueue();
      await failUpload(message);
      final at = demo.outbox.byClientMessageId(chat, message.clientMessageId)!;

      final outcomes = await Future.wait([
        for (var i = 0; i < 10; i++) bound.binding.retryAt(at.position),
      ]);

      expect(transfers.retried, [jobOf(message)]);
      expect(
        outcomes.where((o) => o == OutgoingRetryOutcome.retried),
        hasLength(1),
      );
      // The retried message is a new row at the end.
      final now = demo.outbox.byClientMessageId(chat, message.clientMessageId)!;
      expect(now.position, greaterThan(at.position));
      expect(delivery.glyphOf(now.position), DeliveryGlyph.sending);
    });

    test(
      'a burst of retries of a lost source asks for the file once',
      () async {
        var asked = 0;
        final answer = Completer<SourceBytes?>();
        final bound = await openChat(
          askForSource: (_, _) {
            asked++;
            return answer.future;
          },
        );
        final message = sendPhoto(bound);
        await pumpEventQueue();
        await failUpload(message, reason: 'sourceLost');
        final at = demo.outbox.byClientMessageId(
          chat,
          message.clientMessageId,
        )!;

        final retries = [
          for (var i = 0; i < 10; i++) delivery.retry(at.position),
        ];
        await pumpEventQueue();
        answer.complete(SourceBytes.file('/again.jpg', size: 100));
        await Future.wait(retries);

        expect(asked, 1);
        expect(transfers.retriedItems, hasLength(1));
      },
    );

    test('a burst of deletes takes the message away once', () async {
      final bound = await openChat();
      final message = sendPhoto(bound);
      await pumpEventQueue();
      await failUpload(message);
      final at = demo.outbox.byClientMessageId(chat, message.clientMessageId)!;
      final job = jobOf(message);

      for (var i = 0; i < 10; i++) {
        bound.binding.deleteOutgoingAt(at.position);
      }
      await pumpEventQueue();

      expect(transfers.cancelled, [job]);
      expect(
        demo.outbox.byClientMessageId(chat, message.clientMessageId),
        isNull,
      );
      expect(source.getMessage(at.position), isNull);
    });

    test(
      'a row that is not an outgoing message has no Retry or Delete',
      () async {
        final bound = await openChat();

        expect(await bound.binding.retryAt(history - 1), isNull);
        expect(bound.binding.deleteOutgoingAt(history - 1), isNull);
        expect(delivery.isFailed(history - 1), isFalse);
      },
    );
  });
}
