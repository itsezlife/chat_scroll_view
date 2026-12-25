/// The app on each server it can be built for: the same start, the same
/// chat list screen, and nothing but the bundle between them.
///
/// **Seam:** `AccountBackend` as the app's own initialization makes it from
/// the configuration, over the in-process server and over the in-memory
/// `BackendServer$Fake`; seen on the chat list screen and through the bundle.
library;

import 'package:chat_outbox/chat_outbox.dart'
    show OutboxNumbering$Local, OutboxNumbering$Server;
import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_histories.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_session_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_composition.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show FakeKeyValueStore;
import 'package:flutter/widgets.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show NetworkClass;
import 'package:mpx/testing.dart' show FakeDeviceSignals;

import '../support/backend_server_fake.dart';
import '../support/soft_keyboard_port_fake.dart';
import '../support/synced_chat_list.dart';
import '../support/test_account.dart';
import '../support/test_dependencies.dart';

const _supabase = AppConfig(backend: AppBackend.supabase, backendChatId: 2);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Dependencies> start(
    AppConfig config, {
    BackendServer$Fake? server,
    bool presence = false,
  }) async {
    final dependencies = await createTestDependencies(
      config: config,
      accountSync: true,
      presence: presence,
      supabase: server?.project,
    );
    addTearDown(dependencies.dispose);
    return dependencies;
  }

  for (final (config, title) in [
    (const AppConfig(), 'Ada'),
    (_supabase, 'Second'),
  ]) {
    testWidgets('over ${config.backend.name} the app starts on the chat list '
        'with the account\'s chats', (tester) async {
      final keyboard = SoftKeyboardPort$Fake();
      addTearDown(keyboard.dispose);
      final server = BackendServer$Fake()..send(2);
      final dependencies = (await tester.runAsync(
        () => start(config, server: server),
      ))!;
      await tester.pumpWidget(
        dependencies.inject(
          App(start: StartDestination.chatList, softKeyboard: keyboard),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ChatListScreen), findsOneWidget);
      expect(find.textContaining(title), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final (config, group, members) in [
    (const AppConfig(), 'design-review', findsWidgets),
    (_supabase, 'backend.2', findsNothing),
  ]) {
    testWidgets('over ${config.backend.name} a group\'s header counts its '
        'members only where the server does', (tester) async {
      final keyboard = SoftKeyboardPort$Fake();
      addTearDown(keyboard.dispose);
      final server = BackendServer$Fake()
        ..send(2)
        ..answers['load_chat'] = {
          'chat': {
            'last_message': {'id': 1},
          },
        }
        ..answers['load_messages'] = {
          'messages': <Object?>[],
          'has_older': false,
          'has_newer': false,
          'oldest_id': 1,
          'newest_id': 1,
        };
      Future<void> settle() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 600)),
        );
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      final dependencies = (await tester.runAsync(
        () => start(config, server: server),
      ))!;
      await tester.pumpWidget(
        dependencies.inject(
          App(start: StartDestination.chatList, softKeyboard: keyboard),
        ),
      );
      await settle();
      await tester.tap(SyncedChatList.row(CachedChatId(group)));
      await settle();
      await settle();

      expect(find.byType(ChatHeader), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ChatHeader),
          matching: find.textContaining('member'),
        ),
        members,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }

  test('the session names the account the device\'s cache is of', () async {
    final fake = await start(const AppConfig());
    expect(fake.account.backend.session.account, 'demo');
    expect(fake.account.backend.session.user, TestAccount.me);
    expect(await fake.account.backend.session.signIn(), TestAccount.me);

    final supabase = await start(_supabase, server: BackendServer$Fake());
    final session = supabase.account.backend.session;
    expect(session.account, 'backend:http://fake.backend');
    const joined = SelfUser(UserId(1), 'user1');
    expect(await session.signIn(), joined);
    expect(session.user, joined);
    expect(await session.storedUser(), joined);
  });

  test('a user an earlier run stored is known before the server answers, '
      'and the join\'s answer is over it', () async {
    final store = FakeKeyValueStore();
    await store.write(
      'backend_session',
      'user_id',
      const StoredValue('7', version: 1),
    );
    final server = BackendServer$Fake();
    final session = AccountSession$Supabase(
      BackendSession(client: server.client, store: store),
      url: 'http://fake.backend',
    );
    expect(session.user, isNull);
    const stored = SelfUser(UserId(7), 'user7');
    expect(await session.storedUser(), stored);
    expect(session.user, stored);
    // The Auth session is gone: the device joins again, as another user.
    expect(await session.signIn(), const SelfUser(UserId(1), 'user1'));
    expect(session.user, const SelfUser(UserId(1), 'user1'));
  });

  test(
    'a call the server leaves unanswered takes the backend\'s link down',
    () async {
      final server = BackendServer$Fake();
      final dependencies = await start(_supabase, server: server);
      final backend = dependencies.account.backend;
      await backend.session.signIn();
      expect(backend.link.value, isTrue);
      server.reachable = false;
      await backend.commands.draft(
        const ChatId('backend.1'),
        const RichText.plain('Hi'),
      );
      expect(backend.link.value, isFalse);
    },
  );

  test('over Supabase the status waits for the backend alone: no in-process '
      'link is on it', () async {
    final signals = FakeDeviceSignals();
    addTearDown(signals.dispose);
    final dependencies = await createTestDependencies(
      config: _supabase,
      supabase: BackendServer$Fake().project,
      deviceSignals: signals,
    );
    addTearDown(dependencies.dispose);
    final status = dependencies.account.connection.monitor;
    signals.network.value = NetworkClass.none;
    expect(status.value, ConnectionStatus.waitingForNetwork);

    signals.network.value = NetworkClass.unmetered;
    expect(status.value, ConnectionStatus.connecting);
    // The backend's probe answers without a timer; an acted handshake would
    // take one.
    await pumpEventQueue();
    expect(status.value, ConnectionStatus.online);
  });

  test('the notification settings connect to the account\'s server', () async {
    final dependencies = await start(const AppConfig());
    final log = (dependencies.account.backend as AccountBackend$Fake).log;
    final off = KindNotifySettings(mute: ChatMute.forever);
    await dependencies.account.backend.notifySettings.set(ChatKind.group, off);
    expect(log.notifySettings.group, off);
  });

  test('who wrote a message is told by the server', () async {
    CachedMessage row(String sender, {UserId? senderId}) =>
        const ChatMessageCacheCodec().encode(
          ChatMessage$User(
            id: 1,
            sender: sender,
            senderId: senderId,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
            content: 'Hi',
          ),
        );
    final fake = await start(const AppConfig(), presence: true);
    final presence = fake.account.backend.presence;
    const ada = CachedChatId('ada');
    final me = fake.account.backend.session.user!;
    expect(presence.userOf(ada, row('Any name', senderId: me.id)), me.id);
    expect(presence.userOf(ada, row(me.name)), isNull);

    final supabase = await start(_supabase, server: BackendServer$Fake());
    UserId? userOf(CachedMessage message) => supabase.account.backend.presence
        .userOf(const CachedChatId('backend.1'), message);
    expect(userOf(row('Ada', senderId: const UserId(2))), const UserId(2));
    // A name says nothing of who it is.
    expect(userOf(row('user2')), isNull);
  });

  test('a sent row sits at the device\'s own id in process, at the server\'s '
      'over Supabase', () async {
    final fake = await start(const AppConfig());
    final server = (fake.account.backend as AccountBackend$Fake).server
      ..open(const ChatId('ada'), nextId: 5);
    final posted = server.postPeer(const ChatId('ada'), body: 'Hello');
    final numbering =
        fake.account.backend.messages.numbering as OutboxNumbering$Local;
    final [stored] = await numbering.history.messagesOf(const ChatId('ada'));
    expect(stored.serverId, posted.id);
    expect(
      await numbering.history.messagesAt(const ChatId('ada'), {posted.id + 1}),
      isEmpty,
    );
    await numbering.ids!.write(const ChatId('ada'), {5: 9});
    expect(await numbering.ids!.read(const ChatId('ada')), {5: 9});

    final supabase = await start(_supabase, server: BackendServer$Fake());
    expect(
      supabase.account.backend.messages.numbering,
      isA<OutboxNumbering$Server>(),
    );
  });

  group('the messages of a chat:', () {
    test(
      'in process, the shipped ones; those sent are the device\'s to number',
      () async {
        final backend =
            (await start(const AppConfig())).account.backend
                as AccountBackend$Fake;
        const ada = CachedChatId('ada');
        final last = (await backend.history.ends(ada)).newestId!;
        backend.server
          ..open(const ChatId('ada'), nextId: last + 1)
          ..postPeer(const ChatId('ada'), body: 'One');
        expect((await backend.history.ends(ada)).newestId, last);
        final range = await backend.history.span(
          ada,
          fromId: last - 1,
          toId: last + 5,
        );
        expect([for (final row in range.messages) row.id], [last - 1, last]);
      },
    );

    test('over Supabase, as its functions answer them', () async {
      final server = BackendServer$Fake()
        ..answers['load_chat'] = {
          'chat': {
            'last_message': {'id': 9},
          },
        }
        ..answers['load_messages'] = {
          'messages': [
            {
              'id': 8,
              'chat_id': 2,
              'sender_id': 2,
              'created_at': 1,
              'updated_at': 1,
              'kind': 0,
              'flags': 0,
              'content': 'Hi',
              'extra': <String, Object?>{},
            },
          ],
          'has_older': true,
          'has_newer': false,
          'oldest_id': 1,
          'newest_id': 8,
        }
        ..answers['changes_since'] = {
          'changes': <Object?>[
            {'id': 3, 'deleted': true},
          ],
          'cursor': 'next',
          'too_far': false,
        };
      final backend = (await start(_supabase, server: server)).account.backend;
      const chat = CachedChatId('backend.2');
      expect((await backend.history.ends(chat)).newestId, 9);
      final range = await backend.history.span(chat, fromId: 8, toId: 9);
      final [row] = range.messages;
      expect(row.id, 8);
      expect(
        await backend.history.changes!.changesSince(chat, null),
        isA<MessageChanges>(),
      );
    });
  });

  group('the history of an open chat:', () {
    Future<ChatHistory> open(Dependencies dependencies, [ChatId? chat]) async {
      final history = await ChatComposition.history(
        chat ?? dependencies.account.backend.chats.start,
        backend: dependencies.account.backend,
        cache: dependencies.messageCache,
      );
      addTearDown(history.dispose);
      return history;
    }

    test('in process, the messages the build names', () async {
      for (final (messages, lone, ada) in [
        (BundledMessages.comments, 10022, 10023),
        (BundledMessages.commentsWithShowcase, null, null),
        (BundledMessages.showcase, null, null),
        (BundledMessages.sizes, 6000, 6000),
      ]) {
        final dependencies = await start(AppConfig(bundledMessages: messages));
        final chats = dependencies.account.backend.chats;
        expect(chats.start, 'chat');
        final shown = await open(dependencies);
        final other = await open(dependencies, const ChatId('ada'));
        expect(shown.oldestKnownId, 0);
        if (lone != null) {
          expect(shown.newestKnownId! + 1, lone, reason: '$messages');
          expect(other.newestKnownId! + 1, ada, reason: '$messages');
        }
        // Messages generated at each open are no conversation to come back
        // to.
        expect(
          chats.outliveLaunch,
          messages != BundledMessages.showcase &&
              messages != BundledMessages.sizes,
          reason: '$messages',
        );
      }
    });

    test('in process, the showcase goes round the lab\'s clips too', () async {
      Future<int> count(List<String> clips) async => (await BundledHistories(
        messages: BundledMessages.showcase,
        self: TestAccount.me,
        showcaseClips: clips,
      ).of(AccountSeed.lone, at: DateTime.utc(2026))).count;

      // Four rounds of the bodies.
      expect(await count(const ['A clip']), await count(const []) + 4);
    });

    test('over Supabase, the chat the build names where none is', () async {
      final server = BackendServer$Fake()
        ..answers['load_chat'] = {
          'chat': {
            'last_message': {'id': 9},
          },
        };
      final dependencies = await start(_supabase, server: server);
      expect(dependencies.account.backend.chats.start, 'backend.2');
      final history = await open(dependencies);
      expect(history.newestKnownId, 9);
      final (_, body) = server.calls.lastWhere((c) => c.$1 == 'load_chat');
      expect(body['chat_id'], 2);
    });
  });
}
