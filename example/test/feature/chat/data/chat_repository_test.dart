/// Opening a chat, as one operation with one answer: which read mark it opens
/// at, where, and what comes back with it.
///
/// **Seam:** `ChatRepository.open`, over the app's outbox and stores and a
/// server answered in memory.
library;

import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_project.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_composition.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_opening.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_open_position.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/backend_transport_fake.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_history.dart';

/// The newest message of the server's chat; every one is another user's.
const int _newest = 100;

const ChatId _chat = ChatId.ofBackend(1);

Map<String, Object?> _message(int id) => {
  'id': id,
  'chat_id': 1,
  'sender_id': 2,
  'created_at': 1583108356 + id,
  'updated_at': 1583108356 + id,
  'kind': 0,
  'flags': 0,
  'reply_to_id': null,
  'content': 'message $id',
  'rich_content': null,
  'extra': {'legacy_sender': 'alice'},
};

// The account's log answers in real time.
Future<void> _until(bool Function() met) async {
  for (var i = 0; i < 200 && !met(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(met(), isTrue, reason: 'never came');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group("over a server that keeps the chat's read mark", () {
    late Dependencies dependencies;

    /// What the server says was read; null for a chat never read.
    late int? serverMark;

    /// The histories opened, in order.
    late List<ChatHistory> histories;

    Future<Map<String, dynamic>> invoke(
      String name,
      Map<String, Object?> body,
    ) async => switch (name) {
      'load_chat' => {
        'chat': {
          'id': 1,
          'last_message': {'id': _newest},
        },
      },
      'get_read_state' => {'last_read_message_id': ?serverMark},
      // The server never confirms a read: the device's own mark stays pending.
      'update_read_state' => await Completer<Map<String, dynamic>>().future,
      'load_messages' => {
        'messages': [
          for (var id = 1; id <= _newest; id++)
            if (id >= (body['from_id']! as int) &&
                id <= (body['to_id']! as int))
              _message(id),
        ],
        'has_older': false,
        'has_newer': false,
        'oldest_id': 1,
        'newest_id': _newest,
        'requested_from': body['from_id'],
        'requested_to': body['to_id'],
      },
      _ => fail('unexpected $name'),
    };

    BackendTransport$Fake transport() => BackendTransport$Fake(
      invoke: invoke,
      rpc: (name, _) => switch (name) {
        'join_demo' => {
          'user_id': 1,
          'state': {'pts': 0, 'date': 0},
        },
        _ => const <String, Object?>{},
      },
    );

    setUp(() async {
      serverMark = null;
      histories = [];
      dependencies = await createTestDependencies(
        config: const AppConfig(backend: AppBackend.supabase, backendChatId: 1),
        supabase: SupabaseProject(
          url: 'http://fake.backend',
          transport: transport(),
        ),
      );
      addTearDown(dependencies.dispose);
    });

    ChatRepository repository({
      int? Function(ChatId chatId)? accountReadMark,
      bool outlivesLaunch = true,
      Future<void>? slow,
    }) => ChatRepository$Account(
      opening: ChatOpening(
        outbox: dependencies.account.outbox,
        session: dependencies.account.backend.session,
        centerBands: dependencies.chatStores.centerBands,
        drafts: dependencies.chatStores.drafts,
        facts: dependencies.account.chatFacts,
        rights: dependencies.account.chatRights,
        accountReadMark: accountReadMark,
      ),
      history: (_) async {
        final history = await TestHistory.connect(transport().client);
        histories.add(history);
        await slow;
        return history;
      },
      outlivesLaunch: outlivesLaunch,
    );

    group('the read mark', () {
      test("is the server's", () async {
        serverMark = 40;

        final opened = await repository().open(_chat);

        expect(opened.readMark, 40);
        expect(opened.sendsReadMarks, isTrue);
        expect(opened.followsAccount, isFalse);
      });

      test("is the account's chat list's where the server is behind it, and "
          "the server's where the list is", () async {
        serverMark = 40;

        final ahead = await repository(accountReadMark: (_) => 60).open(_chat);
        expect(ahead.readMark, 60);
        expect(ahead.followsAccount, isTrue);

        final behind = await repository(accountReadMark: (_) => 20).open(_chat);
        expect(behind.readMark, 40);
      });

      test("is this device's own while the server has not confirmed it, and "
          'not once something read further', () async {
        serverMark = 40;
        dependencies.account.outbox.chat(_chat).markRead(70);

        final own = await repository(accountReadMark: (_) => 60).open(_chat);
        expect(own.readMark, 70);

        serverMark = 90;
        final elsewhere = await repository().open(_chat);
        expect(elsewhere.readMark, 90);
      });

      test('is none where nobody knows it: the chat opens at the bottom '
          'without a boundary', () async {
        final opened = await repository(
          accountReadMark: (_) => null,
        ).open(_chat);

        expect(opened.readMark, isNull);
        expect(opened.sendsReadMarks, isTrue);
        expect(
          opened.position,
          isA<ChatOpenPosition$Message>()
              .having((p) => p.anchor, 'anchor', _newest)
              .having((p) => p.unreadBoundary, 'unreadBoundary', isNull),
        );
      });
    });

    group('the open position', () {
      test('is the unread boundary, right after the read mark', () async {
        serverMark = 40;

        final opened = await repository().open(_chat);

        expect(
          opened.position,
          isA<ChatOpenPosition$Message>()
              .having((p) => p.anchor, 'anchor', 41)
              .having((p) => p.unreadBoundary, 'unreadBoundary', 41)
              .having((p) => p.pixelOffset, 'pixelOffset', 39),
        );
      });

      test('is the reading position kept of the chat, its boundary '
          'pending', () async {
        serverMark = 40;
        const band = ChatCenterBand(messageId: 30, offsetFromMessageTop: 12);
        await dependencies.chatStores.centerBands.write(_chat, band);

        final opened = await repository().open(_chat);

        expect(opened.centerBand, band);
        expect(
          opened.position,
          isA<ChatOpenPosition$CenterBand>()
              .having((p) => p.centerBand, 'centerBand', band)
              .having((p) => p.pendingBoundaryFrom, 'pendingBoundaryFrom', 41),
        );
      });

      test('is the bottom of a chat read to its end', () async {
        serverMark = _newest;

        final opened = await repository().open(_chat);

        expect(
          opened.position,
          isA<ChatOpenPosition$Message>()
              .having((p) => p.anchor, 'anchor', _newest)
              .having((p) => p.alignment, 'alignment', 0)
              .having((p) => p.unreadBoundary, 'unreadBoundary', isNull),
        );
      });
    });

    test('the draft comes with the chat; one whose id says nothing the next '
        'time has neither draft nor reading position', () async {
      const draft = ComposerDraft(markdown: 'half a line');
      const band = ChatCenterBand(messageId: 30, offsetFromMessageTop: 12);
      await dependencies.chatStores.drafts.write(_chat, draft);
      await dependencies.chatStores.centerBands.write(_chat, band);

      final kept = await repository().open(_chat);
      expect(kept.outlivesLaunch, isTrue);
      expect(kept.draft, draft);

      final anew = await repository(outlivesLaunch: false).open(_chat);
      expect(anew.outlivesLaunch, isFalse);
      expect(anew.draft, isNull);
      expect(anew.centerBand, isNull);
      expect(
        anew.position,
        isA<ChatOpenPosition$Message>().having(
          (p) => p.anchor,
          'anchor',
          _newest,
        ),
      );
    });

    test('a chat opened again has the source it had', () async {
      final first = await repository().open(_chat);
      final second = await repository().open(_chat);

      expect(histories, hasLength(1));
      expect(second.source, same(first.source));
      expect(second.outbox.holds(second.source), isTrue);
    });

    test('a chat left and opened again while it loads has one source: the '
        'other is freed', () async {
      final slow = Completer<void>();
      final chats = repository(slow: slow.future);

      final both = (chats.open(_chat), chats.open(_chat)).wait;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      slow.complete();
      final (first, second) = await both;

      expect(second.source, same(first.source));
      expect(histories, hasLength(2));
      expect(histories.where((history) => history.isDisposed), [
        isNot(same(first.source)),
      ]);
    });

    test('a chat that loaded after the app closed frees its source', () async {
      final slow = Completer<void>();
      final opening = expectLater(
        repository(slow: slow.future).open(_chat),
        throwsStateError,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await dependencies.account.outbox.dispose();
      slow.complete();

      await opening;
      expect(histories.single.isDisposed, isTrue);
    });
  });

  group('over the in-process server', () {
    late Dependencies dependencies;

    setUp(() async {
      dependencies = await createTestDependencies();
      addTearDown(dependencies.dispose);
    });

    test('a chat opens at the bottom, and at the place it was left '
        'after', () async {
      final chat = dependencies.config.startChat;
      final chats = ChatComposition.repository(
        backend: dependencies.account.backend,
        cache: dependencies.messageCache,
        outbox: dependencies.account.outbox,
        centerBands: dependencies.chatStores.centerBands,
        drafts: dependencies.chatStores.drafts,
        facts: dependencies.account.chatFacts,
        rights: dependencies.account.chatRights,
        sync: null,
        outliveLaunch: true,
      );

      final first = await chats.open(chat);
      expect(first.readMark, isNull);
      expect(first.sendsReadMarks, isFalse);
      expect(first.outlivesLaunch, isTrue);
      expect(
        first.position,
        isA<ChatOpenPosition$Message>().having(
          (p) => p.anchor,
          'anchor',
          first.source.newestKnownId,
        ),
      );
      expect(await first.window.openWindow(10, 12), hasLength(3));

      const band = ChatCenterBand(messageId: 500, offsetFromMessageTop: 4);
      await dependencies.chatStores.centerBands.write(chat, band);
      final again = await chats.open(chat);
      expect(
        again.position,
        isA<ChatOpenPosition$CenterBand>().having(
          (p) => p.centerBand,
          'centerBand',
          band,
        ),
      );
    });

    test('a chat on account sync opens at the read mark the list has, and '
        'tells of a read on another device while it is heard', () async {
      final synced = await createTestDependencies(accountSync: true);
      addTearDown(synced.dispose);
      const chat = ChatId('ada');
      final sync = synced.accountSync;
      await _until(() => sync.readMarkOf(chat) != null);
      final opened = await ChatComposition.repository(
        backend: synced.account.backend,
        cache: synced.messageCache,
        outbox: synced.account.outbox,
        centerBands: synced.chatStores.centerBands,
        drafts: synced.chatStores.drafts,
        facts: synced.account.chatFacts,
        rights: synced.account.chatRights,
        sync: sync,
        outliveLaunch: true,
      ).open(chat);

      expect(opened.followsAccount, isTrue);
      expect(opened.sendsReadMarks, isTrue);
      expect(
        opened.readMark,
        opened.outbox.binding.rowOfReadMark(sync.readMarkOf(chat)!),
      );

      var heard = 0;
      void elsewhere() => heard++;
      opened.readElsewhere.addListener(elsewhere);
      final server = LabBackend(synced.account).server!;
      final first = synced.serverLog.postPeer(chat, body: 'one');
      server.markReadByUser(chat, first.id);
      await _until(() => heard > 0);
      expect(heard, 1);

      opened.readElsewhere.removeListener(elsewhere);
      final second = synced.serverLog.postPeer(chat, body: 'two');
      server.markReadByUser(chat, second.id);
      await _until(() => sync.readMarkOf(chat) == second.id);
      expect(heard, 1);
    });

    test('a chat never waits for what the server says of it, and hears what '
        'the server changes by the account sync', () async {
      final synced = await createTestDependencies(accountSync: true);
      addTearDown(synced.dispose);
      const chat = ChatId('ada');
      final server = LabBackend(synced.account).server!;
      server.requests.refusals[ChatServerRequest.chatFacts] = 'no';

      final opened = await synced.account.chats.open(chat);
      expect(opened.facts.value.facts, const ChatFacts());
      // As the chat's screen does for as long as it is open.
      opened.facts.addListener(() {});

      await _until(() => opened.facts.value is ChatFactsState$Failed);
      server.requests.refusals.clear();
      const facts = ChatFacts(memberCount: 3);
      server.changeChatFacts(chat, facts);
      await _until(() => opened.facts.value is ChatFactsState$Loaded);
      expect(opened.facts.value.facts, facts);
    });

    test("a harness's chat opens over its own messages, and is no server's "
        'to read', () async {
      final source = GeneratedChatDataSource(messageCount: 200);
      final opened = await ChatRepository$Lab(
        dependencies.chat,
        source: () async => source,
        outlivesLaunch: false,
      ).open(const ChatId('ada'));

      expect(opened.source, same(source));
      expect(opened.outbox.holds(source), isTrue);
      expect(opened.sendsReadMarks, isFalse);
      expect(opened.readMark, isNull);
      expect(
        opened.position,
        isA<ChatOpenPosition$Message>().having((p) => p.anchor, 'anchor', 199),
      );
    });
  });
}
