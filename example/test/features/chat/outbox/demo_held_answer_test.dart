import 'dart:ui' show AppLifecycleState;

import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outbox.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/testing.dart' show ManualPlaybackLifecycleSource;
import 'package:mpx_transfer/testing.dart';

/// The fake server's held answer (`DemoServerScript.holdAnswer`) over the
/// real transfer engine: the send's publish call stays out for the hold,
/// and the OS envelope stays with it, as a device check of the background
/// envelope needs.
///
/// | While the answer is held | Envelope | The message |
/// | --- | --- | --- |
/// | the network stays | held until the answer | stored once the hold ends |
/// | the network is cut | held while the send waits for the network | stored once, sent again when the network is back |
void main() {
  const chat = 'c1';
  const hold = Duration(milliseconds: 300);

  late UploadsHarness harness;
  late FakeTransferEnvelope envelope;
  late DemoChatServer server;
  late DemoOutbox demo;
  late ValueNotifier<bool> cut;

  setUp(() async {
    envelope = FakeTransferEnvelope();
    addTearDown(envelope.close);
    harness = await UploadsHarness.open(
      lifecycle: ManualPlaybackLifecycleSource(
        initial: AppLifecycleState.resumed,
      ),
      transports: [FakeUploadTransport()],
      envelope: envelope,
      envelopeConfig: FakeTransferEnvelope.config,
      wait: (_) async {},
    );
    addTearDown(() => harness.transfers.dispose());
    cut = ValueNotifier(false);
    addTearDown(cut.dispose);
    server = DemoChatServer(answerHold: hold, peerDelay: Duration.zero);
    demo = DemoOutbox(
      transfers: OutboxTransfers.of(harness.transfers),
      server: server,
      networkCut: cut,
    );
    addTearDown(demo.dispose);
  });

  Future<DemoOutboxChat> openChat() async {
    final bound = demo.chat(chat);
    await bound.attach(GeneratedChatDataSource(messageCount: 20));
    return bound;
  }

  test(
    'the publish call stays out for the hold, and the envelope with it',
    () async {
      final bound = await openChat();
      server.script(chat, DemoServerScript.holdAnswer);

      final message = bound.sendText('one')!;
      await pumpEventQueue();
      expect(envelope.isStarted, isTrue);
      expect(server.history(chat), isEmpty, reason: 'held');

      await Future<void>.delayed(hold * 2);
      await pumpEventQueue();

      expect(
        server.history(chat).single.clientMessageId,
        '${message.clientMessageId}',
      );
      expect(
        demo.outbox
            .byClientMessageId(const ChatId(chat), message.clientMessageId)
            ?.status,
        const OutgoingStatus.sent(),
      );
      expect(envelope.isStarted, isFalse);
    },
  );

  test('a network cut during the hold loses the answer: the envelope stays '
      'until the network is back, and the message is stored once', () async {
    final bound = await openChat();
    server.script(chat, DemoServerScript.holdAnswer);

    final message = bound.sendText('one')!;
    await pumpEventQueue();
    cut.value = true;
    harness.transfers.connectivityChanged(online: false);
    await Future<void>.delayed(hold * 2);
    await pumpEventQueue();

    expect(server.history(chat), hasLength(1), reason: 'stored, unheard');
    expect(
      demo.outbox
          .byClientMessageId(const ChatId(chat), message.clientMessageId)
          ?.status,
      isNot(const OutgoingStatus.sent()),
    );
    expect(envelope.isStarted, isTrue);

    cut.value = false;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();

    expect(server.history(chat), hasLength(1));
    expect(
      demo.outbox
          .byClientMessageId(const ChatId(chat), message.clientMessageId)
          ?.status,
      const OutgoingStatus.sent(),
    );
    expect(envelope.isStarted, isFalse);
  });
}
