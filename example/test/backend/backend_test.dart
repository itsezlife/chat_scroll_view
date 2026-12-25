/// The app on each server it can be built for: the same start, the same
/// chat list screen, and nothing but the bundle between them.
///
/// **Seam:** `AccountBackend` as the app's own initialization makes it from
/// the configuration, over the in-process server and over the in-memory
/// `FakeBackendServer`; seen on the chat list screen and through the bundle.
library;

import 'package:chat_outbox/chat_outbox.dart'
    show OutboxNumbering$Local, OutboxNumbering$Server;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_backend_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_chats_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_session_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show FakeKeyValueStore;
import 'package:flutter/widgets.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_backend_server.dart';
import '../support/fake_soft_keyboard.dart';
import '../support/test_dependencies.dart';

const _supabase = AppConfig(backend: AppBackend.supabase, backendChatId: 2);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Dependencies> start(
    AppConfig config, {
    FakeBackendServer? server,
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
      final keyboard = FakeSoftKeyboard();
      addTearDown(keyboard.dispose);
      final server = FakeBackendServer()..send(2);
      final dependencies = (await tester.runAsync(
        () => start(config, server: server),
      ))!;
      await tester.pumpWidget(
        dependencies.inject(
          ChatDemoApp(start: StartDestination.chatList, softKeyboard: keyboard),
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

  test('the session names the account the device\'s cache is of', () async {
    final fake = await start(const AppConfig());
    expect(fake.backend.session.account, 'demo');
    expect(fake.backend.session.user, AccountSession$Fake.me);
    expect(await fake.backend.session.signIn(), AccountSession$Fake.me);

    final supabase = await start(_supabase, server: FakeBackendServer());
    final session = supabase.backend.session;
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
    final server = FakeBackendServer();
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
      final server = FakeBackendServer();
      final dependencies = await start(_supabase, server: server);
      final backend = dependencies.backend;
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

  test('the notification settings connect to the account\'s server', () async {
    final dependencies = await start(const AppConfig());
    final log = (dependencies.backend as AccountBackend$Fake).log;
    final off = KindNotifySettings(mute: ChatMute.forever);
    await dependencies.backend.notifySettings.set(ChatKind.group, off);
    expect(log.notifySettings.group, off);
  });

  test('who wrote a message is told by the server', () async {
    CachedMessage row(String sender, {UserId? senderId}) =>
        const ChatMessageCacheCodec().encode(
          UserChatMessage(
            id: 1,
            sender: sender,
            senderId: senderId,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
            content: 'Hi',
          ),
        );
    final fake = await start(const AppConfig(), presence: true);
    final presence = fake.backend.presence;
    const ada = CachedChatId('ada');
    final me = fake.backend.session.user!;
    expect(presence.userOf(ada, row(me.name)), me.id);
    expect(presence.userOf(ada, row('A peer')), isNot(anyOf(isNull, me.id)));

    final supabase = await start(_supabase, server: FakeBackendServer());
    UserId? userOf(CachedMessage message) => supabase.backend.presence.userOf(
      const CachedChatId('backend.1'),
      message,
    );
    expect(userOf(row('Ada', senderId: const UserId(2))), const UserId(2));
    // A name says nothing of who it is.
    expect(userOf(row('user2')), isNull);
  });

  test('a sent row sits at the device\'s own id in process, at the server\'s '
      'over Supabase', () async {
    final fake = await start(const AppConfig());
    final server = (fake.backend as AccountBackend$Fake).server
      ..open(const ChatId('ada'), nextId: 5);
    final posted = server.postPeer(const ChatId('ada'), body: 'Hello');
    final numbering = fake.backend.messages.numbering as OutboxNumbering$Local;
    final [stored] = await numbering.history.messagesOf(const ChatId('ada'));
    expect(stored.serverId, posted.id);
    expect(
      await numbering.history.messagesAt(const ChatId('ada'), {posted.id + 1}),
      isEmpty,
    );
    await numbering.ids!.write(const ChatId('ada'), {5: 9});
    expect(await numbering.ids!.read(const ChatId('ada')), {5: 9});

    final supabase = await start(_supabase, server: FakeBackendServer());
    expect(supabase.backend.messages.numbering, isA<OutboxNumbering$Server>());
  });

  group('the messages of a chat:', () {
    test(
      'in process, those the server stored after the shipped ones',
      () async {
        final backend =
            (await start(const AppConfig())).backend as AccountBackend$Fake;
        backend.server.open(const ChatId('ada'), nextId: 5);
        for (final body in ['One', 'Two', 'Three']) {
          backend.server.postPeer(const ChatId('ada'), body: body);
        }
        const ada = CachedChatId('ada');
        expect(await backend.history.newestId(ada), 7);
        final rows = await backend.history.span(ada, fromId: 6, toId: 9);
        expect([for (final row in rows) row.id], [6, 7]);
        expect(backend.history.changes, isNull);
      },
    );

    test('over Supabase, as its functions answer them', () async {
      final server = FakeBackendServer()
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
      final backend = (await start(_supabase, server: server)).backend;
      const chat = CachedChatId('backend.2');
      expect(await backend.history.newestId(chat), 9);
      final [row] = await backend.history.span(chat, fromId: 8, toId: 9);
      expect(row.id, 8);
      expect(
        await backend.history.changes!.changesSince(chat, null),
        isA<MessageChanges>(),
      );
    });
  });

  group('the source of an open chat:', () {
    Future<ChatDataSource> Function()? loaderOf(
      AccountBackend backend, [
      ChatId? chat,
    ]) => backend.chats.loaderOf(chat ?? backend.chats.start);

    test('in process, the messages the build names', () async {
      for (final messages in BundledMessages.values) {
        final backend = (await start(
          AppConfig(bundledMessages: messages),
        )).backend;
        expect(backend.chats.start, 'chat');
        // The comments are the lone chat's own source, the screen's.
        expect(
          loaderOf(backend),
          messages == BundledMessages.comments ? isNull : isNotNull,
          reason: '$messages',
        );
        expect(
          loaderOf(backend, const ChatId('ada')),
          isNotNull,
          reason: '$messages',
        );
        // Messages generated at each open are no conversation to come back
        // to.
        expect(
          backend.chats.outliveLaunch,
          messages != BundledMessages.showcase &&
              messages != BundledMessages.sizes,
          reason: '$messages',
        );
      }
    });

    test('in process, the showcase goes round the lab\'s clips too', () async {
      Future<int?> newest(List<String> clips) async {
        final chats = AccountChats$Fake(
          messages: BundledMessages.showcase,
          user: 'You',
          showcaseClips: clips,
        );
        final source = await chats.loaderOf(chats.start)!();
        addTearDown(source.dispose);
        return source.newestKnownId;
      }

      // Four rounds of the bodies.
      expect(await newest(const ['A clip']), (await newest(const []))! + 4);
    });

    test('over Supabase, the chat the build names where none is', () async {
      final server = FakeBackendServer()
        ..answers['load_chat'] = {
          'chat': {
            'last_message': {'id': 9},
          },
        };
      final backend = (await start(_supabase, server: server)).backend;
      expect(backend.chats.start, 'backend.2');
      final source = await loaderOf(backend)!();
      addTearDown(source.dispose);
      expect(source.newestKnownId, 9);
      final (_, body) = server.calls.lastWhere((c) => c.$1 == 'load_chat');
      expect(body['chat_id'], 2);
    });
  });
}
