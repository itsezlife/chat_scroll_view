/// The demo chats on account sync: an open chat follows the engine's
/// committed changes (peers' messages, echoes, reads elsewhere, the second
/// check), the chat list keeps the server's counters, and "send while
/// away" is caught up from the log when the app comes back.
///
/// **Seam:** `AccountSync` over the demo server's update log and the
/// fake account cache, with a `DemoOutbox` chat bound to a generated
/// source; the app's visibility through the test binding's lifecycle.
library;

import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_reaction_set.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/chat_unread_reactions_host.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/message_delivery.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

const _chat = 'c1';
const _other = 'c2';
const _history = 20;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DemoChatServer server;
  late FakeOutboxTransfers transfers;
  late DemoOutbox demo;
  late DemoUpdateLog log;
  late AccountSync sync;
  late GeneratedChatDataSource source;

  setUp(() async {
    server = DemoChatServer(peerDelay: Duration.zero);
    demo = DemoOutbox(
      transfers: transfers = FakeOutboxTransfers(),
      server: server,
      sender: 'Hixie',
      editLatency: Duration.zero,
    );
    log = await DemoUpdateLog.load(
      server: server,
      chats: [
        for (final id in [_chat, _other])
          DemoSyncChat(
            id: id,
            title: id,
            shippedCount: _history,
            date: DateTime.utc(2026),
          ),
      ],
      user: 'Hixie',
      latency: Duration.zero,
    );
    sync = AccountSync(
      source: log,
      log: log,
      store: FakeSyncStore(),
      outbox: demo.outbox,
      awayDelay: Duration.zero,
      awayPace: Duration.zero,
    );
    demo.followSync(sync.engine, sync.receipts);
    sync.start();
    source = GeneratedChatDataSource(messageCount: _history);
    await _settle();
  });

  tearDown(() async {
    sync.dispose();
    log.dispose();
    await demo.dispose();
  });

  Future<DemoOutboxChat> openChat() async {
    final bound = demo.chat(_chat);
    await bound.attach(source);
    await _settle();
    return bound;
  }

  ChatSummary summaryOf(String chat) =>
      sync.chatList.value.firstWhere((summary) => summary.chat.value == chat);

  test('a peer\'s message reaches the open chat through the engine, and the '
      'list counts it unread', () async {
    await openChat();

    log.postPeer(_chat, body: 'hello');
    await _settle();

    expect(source.newestKnownId, _history);
    expect(source.getMessage(_history)!.sender, DemoChatServer.peerName);
    expect(summaryOf(_chat).unreadCount, 1);
    expect(summaryOf(_chat).topMessage?.preview, MessagePreview.text('hello'));
  });

  test('the echo of the user\'s own send adds no twin', () async {
    final bound = await openChat();

    final message = bound.sendText('mine')!;
    await _settle();

    expect(source.newestKnownId, _history, reason: 'no twin');
    expect(
      demo.outbox
          .byClientMessageId(const ChatId(_chat), message.clientMessageId)
          ?.status,
      const OutgoingStatus.sent(),
    );
    expect(summaryOf(_chat).topMessage?.outgoing, isTrue);
  });

  test('a peer\'s read comes through the log as the second check', () async {
    final bound = await openChat();
    bound.sendText('mine');
    await _settle();
    expect(bound.deliveryOf(_history), DemoDelivery.sent);

    server.markRead(_chat, _history);
    await _settle();

    expect(bound.deliveryOf(_history), DemoDelivery.read);
  });

  test('a read mark of this device lowers the server\'s count and is not a '
      'read elsewhere; a higher one from the log is', () async {
    final bound = await openChat();
    var elsewhere = 0;
    bound.readElsewhere.addListener(() => elsewhere++);
    final peer = log.postPeer(_chat, body: 'one');
    await _settle();

    // The action log sends the mark as a job (the fake transfers hold it);
    // the server applies it as the demo's action sender does.
    bound.markRead(peer.id);
    server.markReadByUser(_chat, peer.id);
    await _settle();
    expect(summaryOf(_chat).unreadCount, 0);
    expect(elsewhere, 0);

    log.postPeer(_chat, body: 'two');
    server.markReadByUser(_chat, peer.id + 1);
    await _settle();
    expect(elsewhere, 1);
  });

  test('send while away: the feed is lost at the hide, the peer posts, and '
      'back in the app the chat and the list catch up from the log', () async {
    await openChat();
    final binding = TestWidgetsFlutterBinding.instance;

    sync.sendWhileAway(3);
    expect(sync.awayArmed, isTrue);
    binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await _settle();
    await Future<void>.delayed(Duration.zero);
    await _settle();

    expect(server.history(_chat), hasLength(2), reason: 'posted, round robin');
    expect(server.history(_other), hasLength(1));
    expect(source.newestKnownId, _history - 1, reason: 'the feed was lost');

    binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle();

    expect(source.newestKnownId, _history + 1);
    expect(summaryOf(_chat).unreadCount, 2);
    expect(summaryOf(_other).unreadCount, 1);
  });

  test('unread reactions over a catch-up: what the feed missed is counted, and '
      'a read of this device is taken off once', () async {
    const heart = [Reaction.emoji('❤️')];
    void react(int message, [List<Reaction> reactions = heart]) =>
        log.peerReacts(
          _chat,
          message,
          peer: const UserId(900001),
          reactions: reactions,
          toUser: true,
        );
    // The action log's calls that wait go out, and are answered.
    Future<void> send() async {
      for (final job in transfers.jobs.toList()) {
        transfers.setState(job.id, const PublishJobState.publishing());
      }
      await _settle();
    }

    final bound = await openChat();
    [5, 6, 7].forEach(react);
    await _settle();

    final counted = sync.unreadReactionsOf(_chat);
    final reading = ValueNotifier(true);
    final flight = ReactionFlight(set: const DemoReactionSet());
    final host = ChatUnreadReactionsHost(
      chatId: const ChatId(_chat),
      actions: () => demo.actions,
      follow: (told) => sync.followReactionsOf(_chat, told),
      clipOf: () => null,
      moving: () => false,
      scrollTo: (_) async {},
      scrollBy: (_) async {},
    );
    final controller = UnreadReactionsController(
      chat: const CachedChatId(_chat),
      kind: ChatKind.direct,
      server: counted,
      reading: reading,
      source: demo.unreadReactions,
      host: host,
      flight: flight,
    );
    bound.unreadReactions = controller;
    int count() => controller.state.data.count;
    expect(count(), 3);

    // Read here; the call is held.
    host.read({6});
    controller.restored();
    expect(count(), 2);

    // Away: a new one, one taken back, one read on another device, and the
    // server took this device's read.
    log.feedLost();
    react(8);
    react(9);
    react(5, const []);
    server.seeReactions(_chat, {7});
    await send();
    expect(count(), 2, reason: 'the feed was lost');

    log.feedBack();
    await _settle();
    expect(counted.value, 2);
    expect(count(), 2, reason: 'messages 8 and 9');

    // Another message's reaction goes while a read is out.
    host.read({8});
    controller.restored();
    expect(count(), 1);
    react(9, const []);
    await _settle();
    expect(count(), 0);
    await send();
    expect(counted.value, 0);
    react(9);
    await _settle();
    expect(count(), 1);

    controller.dispose();
    flight.dispose();
    reading.dispose();
    counted.dispose();
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}
