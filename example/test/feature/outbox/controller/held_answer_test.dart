import 'dart:ui' show AppLifecycleState;

import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/testing.dart' show ManualPlaybackLifecycleSource;
import 'package:mpx_transfer/testing.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

/// The fake server's held answer (`ChatServerScript.holdAnswer`) over the
/// real transfer engine: the send's publish call stays out for the hold,
/// and the OS envelope stays with it, as a device check of the background
/// envelope needs.
///
/// | While the answer is held | Envelope | The message |
/// | --- | --- | --- |
/// | the network stays | held until the answer | stored once the hold ends |
/// | the network is cut | held while the send waits for the network | stored once, sent again when the network is back |
/// | the user cancels the send | held until the answer | its row leaves at once; the copy the server stores is deleted, and never shows |
void main() {
  const chat = ChatId('c1');
  const hold = Duration(milliseconds: 300);

  late UploadsHarness harness;
  late FakeTransferEnvelope envelope;
  late ChatServer$Fake server;
  late AppOutbox demo;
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
    server = ChatServer$Fake(
      seed: TestAccount.seed,
      answerHold: hold,
      peerDelay: Duration.zero,
    );
    demo = TestOutbox.over(
      OutboxTransfers.of(harness.transfers),
      server: server,
      networkCut: cut,
      latency: AccountMessages$Fake.defaultLatency,
    );
    addTearDown(demo.dispose);
  });

  late GeneratedChatDataSource source;

  Future<OutboxChat> openChat() async {
    final bound = demo.chat(chat);
    source = GeneratedChatDataSource(messageCount: 20);
    await bound.bind(source).restore();
    return bound;
  }

  // The chat's rows reading [text], wherever they sit.
  List<int> rowsReading(String text) => [
    for (
      var id = source.oldestKnownId ?? 0;
      id <= (source.newestKnownId ?? -1) + 4;
      id++
    )
      if (source.getMessage(id) case ChatMessage$User(
        :final content,
      ) when content == text)
        id,
  ];

  test(
    'the publish call stays out for the hold, and the envelope with it',
    () async {
      final bound = await openChat();
      server.script(chat, ChatServerScript.holdAnswer);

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
        demo.outbox.byClientMessageId(chat, message.clientMessageId)?.status,
        const OutgoingStatus.sent(),
      );
      expect(envelope.isStarted, isFalse);
    },
  );

  test('a network cut during the hold loses the answer: the envelope stays '
      'until the network is back, and the message is stored once', () async {
    final bound = await openChat();
    server.script(chat, ChatServerScript.holdAnswer);

    final message = bound.sendText('one')!;
    await pumpEventQueue();
    cut.value = true;
    harness.transfers.connectivityChanged(online: false);
    await Future<void>.delayed(hold * 2);
    await pumpEventQueue();

    expect(server.history(chat), hasLength(1), reason: 'stored, unheard');
    expect(
      demo.outbox.byClientMessageId(chat, message.clientMessageId)?.status,
      isNot(const OutgoingStatus.sent()),
    );
    expect(envelope.isStarted, isTrue);

    cut.value = false;
    harness.transfers.connectivityChanged(online: true);
    await pumpEventQueue();

    expect(server.history(chat), hasLength(1));
    expect(
      demo.outbox.byClientMessageId(chat, message.clientMessageId)?.status,
      const OutgoingStatus.sent(),
    );
    expect(envelope.isStarted, isFalse);
  });

  test('a cancel of the send while its answer is held takes the row at '
      'once; the late accept leaves no row and no duplicate, and the '
      "server's copy is deleted", () async {
    final bound = await openChat();
    server.script(chat, ChatServerScript.holdAnswer);

    final message = bound.sendText('held')!;
    await pumpEventQueue();
    expect(rowsReading('held'), [message.position]);

    // The menu's Cancel sending.
    expect(
      bound.binding.deleteOutgoingAt(message.position),
      OutgoingCancelOutcome.cancelled,
    );
    await pumpEventQueue();
    expect(rowsReading('held'), isEmpty);
    expect(
      demo.outbox.byClientMessageId(chat, message.clientMessageId),
      isNull,
    );

    // The server stores it all the same and answers.
    await Future<void>.delayed(hold * 2);
    await pumpEventQueue();
    expect(
      server
          .history(chat)
          .where(
            (stored) => stored.clientMessageId == '${message.clientMessageId}',
          ),
      hasLength(1),
      reason: 'stored all the same',
    );
    expect(rowsReading('held'), isEmpty);

    // The copy's delete reaches the server.
    await Future<void>.delayed(AccountMessages$Fake.defaultLatency * 2);
    await pumpEventQueue();
    expect(rowsReading('held'), isEmpty);
    expect(
      server
          .history(chat)
          .where(
            (stored) => stored.clientMessageId == '${message.clientMessageId}',
          ),
      isEmpty,
    );
    expect(envelope.isStarted, isFalse);
  });
}
