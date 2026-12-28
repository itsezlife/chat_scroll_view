import 'package:chat_outbox/chat_outbox.dart' show OutboxNumbering;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_chats.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_feed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_history_remote.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/feed/sync_source_feed.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_facts.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_account.dart';
import 'test_outbox.dart';

/// The in-process server as one that keeps no update log, with an account of
/// group chats, `chat.0` first in the list.
final class FeedServerRig {
  FeedServerRig._(this.server, this.log, this.reachable) {
    // The messages sent into a chat are its history: this server numbers them.
    history = ChatHistoryRemote$Fake(
      server,
      ChatServerRows(OutgoingMedia()),
      withSent: true,
    );
    feed = AccountFeed$Fake(log, history);
  }

  /// A server whose account has [chats] chats, each empty.
  static Future<FeedServerRig> start({int chats = 3}) async {
    final server = ChatServer$Fake(
      seed: TestAccount.of(
        [
          for (var n = 0; n < chats; n++)
            SeedChat(
              id: id(n),
              title: 'Chat $n',
              kind: ChatDeliveryKind.group,
              actors: [TestAccount.alice.id],
            ),
        ],
        people: const [TestAccount.alice],
      ),
      peerDelay: Duration.zero,
    );
    final reachable = ValueNotifier(true);
    server.requests.isCut = () => !reachable.value;
    // A round trip, as a real server's: an answer never beats the device's own
    // reads.
    server.requests.latency = const Duration(milliseconds: 40);
    final log = await SyncSource$Fake.load(
      server: server,
      reachable: reachable,
      describe: BundledPacks.describe,
    );
    addTearDown(() {
      log.dispose();
      server.dispose();
      reachable.dispose();
    });
    return FeedServerRig._(server, log, reachable);
  }

  /// The id of chat [n].
  static ChatId id(int n) => ChatId('chat.$n');

  /// The server.
  final ChatServer$Fake server;

  /// What the server knows of the account beside its messages; its numbers
  /// never leave the server here.
  final SyncSource$Fake log;

  /// Whether anything reaches the server.
  final ValueNotifier<bool> reachable;

  /// The face without a log.
  late final AccountFeed$Fake feed;

  /// The chats' messages.
  late final ChatHistoryRemote history;

  /// A peer posts [body] into chat [n].
  void post(int n, String body) => log.postPeer(id(n), body: body);

  /// A device's adapter over the [feed], whose list is [store]'s.
  SyncSource$Feed sourceFor(SyncStore store) => SyncSource$Feed(
    feed,
    listed: () async => [for (final chat in await store.readChats()) chat.chat],
  );
}

/// One run of the app on a device: account sync over the server's feed, the
/// rights it tells, and the chats opened in it. [store] is what the device
/// keeps between runs.
final class FeedAppRig {
  FeedAppRig._(this.server, this.store, this.sync, this.rights);

  /// The app started over what [store] keeps.
  static Future<FeedAppRig> launch(
    WidgetTester tester,
    FeedServerRig server, {
    required FakeSyncStore store,
  }) async {
    final outbox = TestOutbox.over(
      FakeOutboxTransfers(),
      server: server.server,
    );
    final sync = AccountSync(
      source: server.sourceFor(store),
      store: store,
      outbox: outbox.outbox,
      policy: SyncPolicy.mobile,
    );
    final facts = AccountChatFacts(
      chats: AccountChats$Fake(server.server),
      storage: FakeKeyValueStore(),
      reachable: server.reachable,
    );
    final app = FeedAppRig._(
      server,
      store,
      sync,
      AccountChatRights(
        facts: facts,
        chats: ValueListenableBridge(sync.chatList),
      ),
    );
    var closed = false;
    app._$close = () async {
      if (closed) return;
      closed = true;
      for (final history in app._$open) {
        history.dispose();
      }
      app.rights.dispose();
      facts.dispose();
      sync.dispose();
      await outbox.dispose();
    };
    addTearDown(app._$close);
    sync.start();
    await settle(tester);
    return app;
  }

  /// The server.
  final FeedServerRig server;

  /// What the device keeps.
  final FakeSyncStore store;

  /// Account sync.
  final AccountSync sync;

  /// What the user may do in each chat.
  final AccountChatRights rights;

  /// Moves the list of the chat [open] put on the screen last.
  late ChatScrollController scroll;

  final List<ChatHistory> _$open = [];
  late final Future<void> Function() _$close;

  /// Chat [n] as the list has it; null when it does not.
  ChatSummary? row(int n) => [
    for (final chat in sync.chatList.value)
      if (chat.chat == FeedServerRig.id(n)) chat,
  ].firstOrNull;

  /// What chat [n]'s row shows of its newest message.
  String? topOf(int n) => row(n)?.topMessage?.preview.text.plain;

  /// What the user may do in chat [n].
  ChatRights rightsIn(int n) => rights.now(FeedServerRig.id(n));

  /// Chat [n]'s history over [remote] (the server's), as the app opens it.
  Future<ChatHistory> history(int n, {ChatHistoryRemote? remote}) async {
    final history = await ChatHistory.open(
      remote ?? server.history,
      chat: FeedServerRig.id(n),
      numbering: const OutboxNumbering.server(),
      cache: store.messages,
      sync: sync.engine,
      catchUp: sync.chatBoxes,
    );
    _$open.add(history);
    return history;
  }

  /// Opens chat [n] on the screen, at its start.
  Future<ChatHistory> open(
    WidgetTester tester,
    int n, {
    ChatHistoryRemote? remote,
  }) async {
    final opening = history(n, remote: remote);
    await settle(tester);
    final opened = await opening;
    final controller = scroll = ChatScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Center(
            child: SizedBox(
              width: 400,
              height: 600,
              child: ChatScrollView(
                reverse: true,
                dataSource: opened,
                controller: controller,
                messageBuilder: (context, id, message, status, runLayout) =>
                    SizedBox(
                      height: 60,
                      child: Text(switch (message) {
                        ChatMessage$User(:final content) => content,
                        _ => 'loading $id',
                      }),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    return opened;
  }

  /// Reads the list to its end, as scrolling down it does.
  Future<void> readWholeList(WidgetTester tester) async {
    while (sync.chatList.hasMore) {
      final page = sync.chatList.loadMore();
      await settle(tester);
      await page;
    }
  }

  /// The end of this run.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(_$close);
  }

  /// Everything asked of the in-process server answered, and shown.
  static Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }
}
