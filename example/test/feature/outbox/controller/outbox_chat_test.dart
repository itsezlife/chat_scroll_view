import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

void main() {
  const chat = ChatId('c1');
  const history = 5;

  late FakeOutboxTransfers transfers;
  late ChatServer$Fake server;
  late AppOutbox outbox;
  late GeneratedChatDataSource source;

  setUp(() {
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    outbox = TestOutbox.over(transfers, server: server);
    source = GeneratedChatDataSource(messageCount: history);
  });

  tearDown(() => outbox.dispose());

  test('a chat opened again keeps its binding, and its marks follow the '
      'kind of chat that open knows', () async {
    final bound = outbox.chat(chat);
    final first = bound.bind(source);
    await first.restore();
    bound.sendText('hello');
    await pumpEventQueue();
    expect(first.deliveryOf(history), DeliveryMark.sent);

    final second = bound.bind(source, delivery: DeliveryChat.self);

    expect(second, same(first));
    expect(second.deliveryOf(history), DeliveryMark.read);
  });

  test('a chat holds one message source for the run', () {
    final bound = outbox.chat(chat)..bind(source);
    final other = GeneratedChatDataSource(messageCount: history);
    addTearDown(other.dispose);

    expect(bound.holds(source), isTrue);
    expect(bound.holds(other), isFalse);
    expect(() => bound.bind(other), throwsStateError);
  });

  test('a chat not opened this run is read from its notification', () async {
    outbox.chat(chat).markRead(3);
    await pumpEventQueue();
    expect(outbox.actions.readMarkOf(chat), 3);
  });

  test('messages sent before the chat is opened have their rows, in turn, once '
      'it is, and go once', () async {
    final heard = <OutboxNotice>[];
    final bound = outbox.chat(chat)..addNoticeListener(heard.add);
    final sent = [bound.sendText('first'), bound.sendText('second')];
    await pumpEventQueue();
    expect(sent, everyElement(isNotNull));
    expect(
      [for (final notice in heard) (notice as OutboxNotice$SendPhase).phase],
      [OutboxSendPhase.started, OutboxSendPhase.started],
    );
    final before = source.newestKnownId!;

    bound.bind(source);
    await bound.binding.restore();
    expect(
      [
        for (var id = before + 1; id <= source.newestKnownId!; id++)
          source.getMessage(id)!.text,
      ],
      ['first', 'second'],
    );
    await pumpEventQueue();
    expect(
      [
        for (final notice in heard)
          if ((notice as OutboxNotice$SendPhase).phase == OutboxSendPhase.sent)
            notice.message.clientMessageId,
      ],
      [for (final message in sent) message!.clientMessageId],
    );
  });

  group('a text for a closed chat', () {
    for (final (what, capabilities, goes) in [
      ('goes with every right', const ChatCapabilities(), true),
      (
        'stays where no text may be sent',
        const ChatCapabilities(
          sending: SendingCapabilities(
            text: Capability.denied(DenialReason.restricted()),
          ),
        ),
        false,
      ),
      (
        'stays in slow mode before its time',
        ChatCapabilities(
          slowMode: SlowMode.active(
            interval: const Duration(seconds: 30),
            nextSendAt: DateTime.now().add(const Duration(seconds: 20)),
          ),
        ),
        false,
      ),
    ]) {
      test(what, () {
        final bound = outbox.chat(chat);
        final sent = bound.sendTextClosed('hello', capabilities: capabilities);
        expect(sent, goes ? isNotNull : isNull);
        // What the chat weighs for itself is as it was.
        expect(bound.sendText('again'), isNotNull);
      });
    }
  });

  group('notices', () {
    late List<OutboxNotice> heard;

    setUp(() => heard = []);

    test('tell each start and end of a send once', () async {
      final bound = outbox.chat(chat)..bind(source);
      await bound.binding.restore();
      bound
        ..addNoticeListener(heard.add)
        ..addNoticeListener(heard.add)
        ..sendText('hello');
      await pumpEventQueue();

      expect(
        [for (final notice in heard) (notice as OutboxNotice$SendPhase).phase],
        [OutboxSendPhase.started, OutboxSendPhase.sent],
      );
      heard.clear();
      bound
        ..removeNoticeListener(heard.add)
        ..sendText('again');
      await pumpEventQueue();
      expect(heard, isEmpty);
    });

    test('come from a chat whose history is not there yet: what an earlier '
        'run left sending may end before it', () async {
      final sending = outbox.chat(chat)..bind(source);
      await sending.binding.restore();
      final message = sending.sendText('hello')!;
      await pumpEventQueue();

      final other = outbox.chat(const ChatId('c2'))
        ..addNoticeListener(heard.add);
      expect(other.bindingOrNull, isNull);
      other
        ..onStatusChanged(
          outbox.outbox.byClientMessageId(
            message.chatId,
            message.clientMessageId,
          )!,
        )
        ..feedback.onDenied(
          CapabilityAction.sendText,
          const DenialReason.restricted(),
          consumer: CapabilityConsumer.outbox,
        );

      expect(heard, [
        isA<OutboxNotice$SendPhase>().having(
          (n) => n.phase,
          'phase',
          OutboxSendPhase.sent,
        ),
        isA<OutboxNotice$Denied>(),
      ]);
    });
  });
}
