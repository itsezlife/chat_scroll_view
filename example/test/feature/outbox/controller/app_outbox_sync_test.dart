/// The demo chats on account sync: an open chat follows the engine's
/// committed changes (peers' messages, echoes, reads elsewhere, the second
/// check), the chat list keeps the server's counters, and "send while
/// away" is caught up from the log when the app comes back.
///
/// **Seam:** `AccountSync` over the demo server's update log and the
/// fake account cache, with a `AppOutbox` chat bound to a generated
/// source; the app's visibility through the test binding's lifecycle.
library;

import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/away_posts.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/chat_unread_reactions_host.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const _chat = ChatId('c1');
const _other = ChatId('c2');
const _history = 20;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ChatServer$Fake server;
  late FakeOutboxTransfers transfers;
  late AppOutbox demo;
  late SyncSource$Fake log;
  late AccountSync sync;
  late GeneratedChatDataSource source;

  setUp(() async {
    server = ChatServer$Fake(
      seed: TestAccount.of(shipped: _history, const [
        SeedChat(id: _chat, title: _chat, kind: ChatDeliveryKind.privateChat),
        SeedChat(id: _other, title: _other, kind: ChatDeliveryKind.privateChat),
      ]),
      peerDelay: Duration.zero,
    );
    demo = TestOutbox.over(transfers = FakeOutboxTransfers(), server: server);
    log = await SyncSource$Fake.load(
      server: server,
      latency: Duration.zero,
      describe: BundledPacks.describe,
    );
    sync = AccountSync(
      source: log,
      store: FakeSyncStore(),
      outbox: demo.outbox,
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

  Future<OutboxChat> openChat() async {
    final bound = demo.chat(_chat);
    await bound.bind(source).restore();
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
    expect(source.getMessage(_history)!.sender, ChatServer$Fake.peerName);
    expect(summaryOf(_chat).unreadCount, 1);
    expect(summaryOf(_chat).topMessage?.preview, MessagePreview.text('hello'));
  });

  test('the echo of the user\'s own send adds no twin', () async {
    final bound = await openChat();

    final message = bound.sendText('mine')!;
    await _settle();

    expect(source.newestKnownId, _history, reason: 'no twin');
    expect(
      demo.outbox.byClientMessageId(_chat, message.clientMessageId)?.status,
      const OutgoingStatus.sent(),
    );
    expect(summaryOf(_chat).topMessage?.outgoing, isTrue);
  });

  test('a peer\'s read comes through the log as the second check', () async {
    final bound = await openChat();
    bound.sendText('mine');
    await _settle();
    expect(bound.binding.deliveryOf(_history), DeliveryMark.sent);

    server.markRead(_chat, _history);
    await _settle();

    expect(bound.binding.deliveryOf(_history), DeliveryMark.read);
  });

  test('a read mark of this device lowers the server\'s count and is not a '
      'read elsewhere; a higher one from the log is', () async {
    final bound = await openChat();
    var elsewhere = 0;
    bound.binding.addReadElsewhereListener((_) => elsewhere++);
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

    final away = AwayPosts(log, delay: Duration.zero, pace: Duration.zero)
      ..arm(3);
    addTearDown(away.dispose);
    expect(away.armed, isTrue);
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
    final flight = ReactionFlight(
      set: const AppReactionSet(animatedOf: AnimatedEmojiPack.stickerFor),
    );
    final host = ChatUnreadReactionsHost(
      chatId: _chat,
      actions: demo.actions,
      follow: (told) => sync.followReactionsOf(_chat, told),
      clipOf: () => null,
      moving: () => false,
      scrollTo: (_) async {},
      scrollBy: (_) async {},
    );
    final controller = UnreadReactionsController(
      chat: _chat,
      kind: ChatKind.direct,
      server: counted,
      reading: reading,
      source: UnreadReactionsSource$Fake(server),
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
