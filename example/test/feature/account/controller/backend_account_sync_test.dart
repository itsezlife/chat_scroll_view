/// The backend's chats on account sync: the launch reads the user's chat
/// list, a peer's post reaches its chat's summary with the server's unread
/// count, a post the live feed lost is caught up after the feed's return,
/// the app's return to the foreground asks what changed, and an open
/// backend chat hears a read on another device. Plus the account cache's
/// owner: a cache filled from another log is dropped.
///
/// **Seam:** `AccountSync` over `SyncSource$Supabase` (over the in-memory
/// `BackendServer$Fake`) and the fake account cache, with the demo outbox;
/// the app's visibility through the test binding's lifecycle.
library;

import 'package:chat_outbox/chat_outbox.dart' show ChatAction;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_commands_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_messages_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_reactions_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/sync_source_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/backend_server_fake.dart';
import '../../../support/test_account.dart';

const _demo = ChatId('backend.1');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late BackendServer$Fake server;
  late SyncSource$Supabase source;
  late FakeSyncStore store;
  late AppOutbox demo;
  late AccountSync sync;

  setUp(() async {
    server = BackendServer$Fake();
    source = SyncSource$Supabase(
      client: server.client,
      session: BackendSession(
        client: server.client,
        store: FakeKeyValueStore(),
      ),
      describe: BundledPacks.describe,
    );
    store = FakeSyncStore();
    demo = AppOutbox(
      transfers: FakeOutboxTransfers(),
      session: TestAccount.session,
      messages: AccountMessages$Supabase(
        server.client,
        session: TestAccount.session,
        commands: AccountCommands$Supabase(server.client),
      ),
      reactions: AccountReactions$Supabase(
        server.client,
        session: BackendSession(
          client: server.client,
          store: FakeKeyValueStore(),
        ),
      ),
      describe: BundledPacks.describe,
    );
    // A phone's policy that pauses at once in the background.
    sync = AccountSync(
      source: source,
      store: store,
      outbox: demo.outbox,
      policy: const SyncPolicy(pauseAfter: Duration.zero),
    )..start();
    await _settle();
  });

  tearDown(() async {
    sync.dispose();
    source.dispose();
    await demo.dispose();
  });

  ChatSummary? summaryOf(CachedChatId chat) =>
      sync.chatList.value.where((summary) => summary.chat == chat).firstOrNull;

  test('a chat list command in the action log reaches the server and comes '
      'back on the row', () async {
    demo.actions.put(_demo, const ChatAction.pinChat(pinned: true));
    await _settle();
    expect(summaryOf(_demo)?.pinnedRank, 0);
  });

  test('the launch signs in, joins, and lists the user\'s chats', () {
    expect(server.me, 1);
    expect(
      {for (final summary in sync.chatList.value) summary.chat},
      {
        const CachedChatId('backend.1'),
        const CachedChatId('backend.2'),
        const CachedChatId('backend.3'),
      },
    );
    expect(sync.engine.state?.pts, 0);
  });

  test(
    'a peer\'s post reaches the chat list with the server\'s count',
    () async {
      server
        ..send(1, content: 'one')
        ..send(1, content: 'two');
      await _settle();

      final demoChat = summaryOf(_demo)!;
      expect(demoChat.topMessage?.preview.text.plain, 'two');
      expect(demoChat.topMessage?.outgoing, isFalse);
      expect(demoChat.unreadCount, 2);
      expect(sync.chatList.value.first.chat, _demo);
      expect(sync.engine.state?.pts, 2);
    },
  );

  test('a post the live feed lost arrives after the feed comes back', () async {
    server.dropFeed();
    server.send(2, content: 'while away');
    await _settle();
    expect(summaryOf(const CachedChatId('backend.2'))?.topMessage, isNull);

    server.restoreFeed();
    await _settle();

    expect(
      summaryOf(
        const CachedChatId('backend.2'),
      )?.topMessage?.preview.text.plain,
      'while away',
    );
  });

  test('coming back to the foreground asks what changed', () async {
    final binding = TestWidgetsFlutterBinding.instance;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await _settle();
    expect(sync.engine.value, isA<SyncPhase$Paused>());
    server.dropFeed();
    server.send(3, content: 'missed');
    final asked = server.calls.length;

    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle();

    expect(
      server.calls.skip(asked).map((call) => call.$1),
      contains('get_difference'),
    );
    expect(
      summaryOf(
        const CachedChatId('backend.3'),
      )?.topMessage?.preview.text.plain,
      'missed',
    );
  });

  group('the account cache\'s owner', () {
    test('a cache filled from another log is dropped first', () async {
      final keys = FakeKeyValueStore();
      final cache = FakeSyncStore();
      await AccountCacheOwner.claim(keys, cache, AccountCacheOwner.demo);
      await cache.apply(
        SyncApplication(state: SyncState(pts: 4, date: DateTime.utc(2026))),
      );

      final dropped = await AccountCacheOwner.claim(
        keys,
        cache,
        const AccountCacheOwner('backend:x', user: 1),
      );

      expect(dropped, isTrue);
      expect(await cache.readState(), isNull);
    });

    test('the same log keeps it, the user learnt after the first launch '
        'included; another user drops it', () async {
      final keys = FakeKeyValueStore();
      final cache = FakeSyncStore();
      await AccountCacheOwner.claim(
        keys,
        cache,
        const AccountCacheOwner('backend:x'),
      );
      await cache.apply(
        SyncApplication(state: SyncState(pts: 4, date: DateTime.utc(2026))),
      );

      expect(
        await AccountCacheOwner.claim(
          keys,
          cache,
          const AccountCacheOwner('backend:x', user: 1),
        ),
        isFalse,
      );
      expect(
        await AccountCacheOwner.claim(
          keys,
          cache,
          const AccountCacheOwner('backend:x'),
        ),
        isFalse,
      );
      expect(await cache.readState(), isNotNull);
      expect(
        await AccountCacheOwner.claim(
          keys,
          cache,
          const AccountCacheOwner('backend:x', user: 1000),
        ),
        isTrue,
      );
    });
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}
