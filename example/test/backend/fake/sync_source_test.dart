/// The demo server's update log: the account sync contract, one update per
/// server change, the server's counters, and the live feed lost and back.
///
/// **Seam:** `SyncSource$Fake` over an in-memory `ChatServer$Fake`, observed
/// through `SyncSource` and its live feed.
library;

import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_send.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_rights_codec.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;

import '../../support/test_account.dart';

final _user = TestAccount.me.name;
const _shipped = 10;

ChatMessage$User _shippedNewest(String sender, String body) => ChatMessage$User(
  id: _shipped - 1,
  sender: sender,
  createdAt: DateTime.utc(2025),
  updatedAt: DateTime.utc(2025),
  content: body,
);

/// The account of two direct chats, Grace's starting in the archive and
/// marked unread where [seeded].
///
/// Each chat starts with [shipped] messages.
AccountSeed _account({bool seeded = false, int shipped = _shipped}) =>
    TestAccount.of(
      [
        const SeedChat(
          id: ChatId('ada'),
          title: 'Ada',
          kind: ChatDeliveryKind.privateChat,
          actors: [UserId(SeedPerson.firstId)],
        ),
        SeedChat(
          id: const ChatId('grace'),
          title: 'Grace',
          kind: ChatDeliveryKind.privateChat,
          archived: seeded,
          unread: seeded,
        ),
      ],
      shipped: shipped,
      newest: {
        const ChatId('ada'): _shippedNewest('Ada', 'Sent a sticker'),
        const ChatId('grace'): _shippedNewest('Grace', 'See you **tomorrow**'),
      },
    );

Future<(ChatServer$Fake, SyncSource$Fake)> _logOver({
  ValueListenable<bool>? reachable,
  KeyValueStore? store,
}) async {
  final server = ChatServer$Fake(seed: _account(), peerDelay: Duration.zero);
  final log = await SyncSource$Fake.load(
    server: server,
    reachable: reachable,
    store: store,
    describe: BundledPacks.describe,
  );
  addTearDown(() {
    log.dispose();
    server.dispose();
  });
  return (server, log);
}

void main() {
  SyncSourceContract.run(() async {
    final (_, log) = await _logOver();
    return SyncSourceHarness(
      source: log,
      change: () async => log.postPeer(const ChatId('ada'), body: 'hello'),
      unknownChat: const CachedChatId('nobody'),
    );
  });

  group('each server change is one update', () {
    // The change, and the kind of update the log appends for it.
    final table =
        <
          ({
            String change,
            void Function(ChatServer$Fake, SyncSource$Fake) act,
            Type update,
          })
        >[
          (
            change: 'a peer posts',
            act: (_, log) => log.postPeer(const ChatId('ada'), body: 'hi'),
            update: SyncUpdate$NewMessage,
          ),
          (
            change: 'a stored message is edited',
            act: (server, _) =>
                server.editMessage(const ChatId('ada'), _shipped, body: 'x'),
            update: SyncUpdate$EditMessage,
          ),
          (
            change: 'a message is deleted',
            act: (server, _) =>
                server.deleteMessages(const ChatId('ada'), [_shipped]),
            update: SyncUpdate$DeleteMessages,
          ),
          (
            change: 'a peer reads',
            act: (server, _) => server.markRead(const ChatId('ada'), 4),
            update: SyncUpdate$ReadOutbox,
          ),
          (
            change: 'the user reads',
            act: (server, _) =>
                server.markReadByUser(const ChatId('ada'), _shipped),
            update: SyncUpdate$ReadInbox,
          ),
        ];
    for (final row in table) {
      test('${row.change}: ${row.update}', () async {
        final (server, log) = await _logOver();
        log.postPeer(const ChatId('ada'), body: 'first');
        final before = await log.state();

        row.act(server, log);
        final answer = await log.difference(before);

        expect(answer, isA<Difference$Complete>());
        final updates = (answer as Difference$Complete).updates;
        expect(updates, hasLength(1));
        expect(updates.single.runtimeType, row.update);
      });
    }

    test(
      'a chat the account does not list is in the log, not the list',
      () async {
        final (server, log) = await _logOver();
        server.open(const ChatId('lone'), nextId: 3);
        final before = await log.state();

        server.postPeer(const ChatId('lone'));

        expect(await log.difference(before), isA<Difference$Complete>());
        expect(await log.chatsById([const CachedChatId('lone')]), isEmpty);
      },
    );

    test('an edit of the shipped history is not in the log', () async {
      final (server, log) = await _logOver();
      server.open(const ChatId('ada'), nextId: _shipped);
      final before = await log.state();

      server.editMessage(const ChatId('ada'), 3, body: 'x');

      expect(await log.difference(before), isA<Difference$Empty>());
    });
  });

  group('the server\'s counters', () {
    test('an incoming message above the read mark is unread, the user\'s '
        'own is not, and a read leaves what is past it', () async {
      final (server, log) = await _logOver();
      final peer = log.postPeer(const ChatId('ada'), body: 'one');
      log.postPeer(const ChatId('ada'), body: 'two');
      final before = await log.state();

      server.markReadByUser(const ChatId('ada'), peer.id);
      final answer = await log.difference(before) as Difference$Complete;
      final summary = (await log.chatsById([const CachedChatId('ada')])).single;

      expect(
        answer.updates.single,
        SyncUpdate.readInbox(
          const CachedChatId('ada'),
          maxId: peer.id,
          stillUnread: 1,
        ),
      );
      expect(summary.unreadCount, 1);
      expect(summary.topMessage?.preview, MessagePreview.text('two'));
    });

    test('a last message whose voice went once it was opened is summed up '
        'as gone', () async {
      const ada = ChatId('ada');
      final (server, log) = await _logOver();
      server.open(ada, nextId: _shipped);
      await server.send(
        ChatServerSend(
          chatId: ada,
          clientMessageId: 'once',
          sender: _user,
          body: 'listen',
          media: {
            'item:a': const OutgoingMediaItemCodec().encode(
              const OutgoingMediaItem(
                mediaKey: MediaKey.remote('once'),
                kind: MediaItemKind.voice,
                lifetime: MediaLifetime.once,
              ),
            ),
          },
        ),
      );
      Future<MessagePreview> last() async => (await log.chatsById([
        const CachedChatId('ada'),
      ])).single.topMessage!.preview;
      final before = await last();
      expect((before.viewOnce, before.spent), (true, false));

      server.peerOpens(ada, server.history(ada).last.id);
      expect(await last(), before.toSpent());
    });

    test("a direct chat's summary names its peer", () async {
      final (_, log) = await _logOver();

      final chats = await log.chatsById([
        const CachedChatId('ada'),
        const CachedChatId('grace'),
      ]);

      expect(
        {for (final chat in chats) chat.chat: chat.peer},
        {
          const CachedChatId('ada'): const UserId(SeedPerson.firstId),
          const CachedChatId('grace'): null,
        },
      );
    });

    test('a chat with no stored message shows its shipped newest', () async {
      final (_, log) = await _logOver();

      final summary = (await log.chatsById([
        const CachedChatId('grace'),
      ])).single;

      expect(summary.topMessage?.id, _shipped - 1);
      expect(summary.topMessage?.sender, 'Grace');
      expect(summary.topMessage?.preview.text.plain, 'See you tomorrow');
      expect(
        summary.topMessage?.preview.text.entities.single.kind,
        EntityKind.bold,
      );
      expect(summary.unreadCount, 0);
    });

    test('the user\'s own message carries its client message id', () async {
      final (server, log) = await _logOver();
      server.open(const ChatId('ada'), nextId: _shipped);
      final before = await log.state();

      await server.send(
        ChatServerSend(
          chatId: const ChatId('ada'),
          clientMessageId: 'c1',
          sender: _user,
          body: 'mine',
        ),
      );
      final answer = await log.difference(before) as Difference$Complete;

      expect(
        answer.updates.single,
        isA<SyncUpdate$NewMessage>()
            .having((update) => update.outgoing, 'outgoing', isTrue)
            .having((update) => update.clientMessageId, 'cmid', 'c1'),
      );
    });
  });

  group('the live feed', () {
    test('a lost feed delivers nothing; back, it resubscribes', () async {
      final (_, log) = await _logOver();
      final batches = <UpdateBatch>[];
      var resubscribed = 0;
      log.listen(onBatch: batches.add, onResubscribed: () => resubscribed++);

      log
        ..feedLost()
        ..postPeer(const ChatId('ada'), body: 'while away')
        ..feedBack();

      expect(batches, isEmpty);
      expect(resubscribed, 1);
    });

    test('an unreachable server fails requests and drops the feed until it '
        'is back', () async {
      final reachable = ValueNotifier(true);
      addTearDown(reachable.dispose);
      final (server, log) = await _logOver(reachable: reachable);
      server.requests.isCut = () => !reachable.value;
      var resubscribed = 0;
      final batches = <UpdateBatch>[];
      log.listen(onBatch: batches.add, onResubscribed: () => resubscribed++);

      reachable.value = false;
      log.postPeer(const ChatId('ada'), body: 'cut');

      await expectLater(log.state(), throwsA(isA<SyncUnreachable>()));
      expect(batches, isEmpty);
      reachable.value = true;
      expect(resubscribed, 1);
    });
  });

  group('kept across runs', () {
    test('the cursor and the read marks are kept; a cursor from before this '
        'run is answered too long', () async {
      final store = FakeKeyValueStore();
      final (server, first) = await _logOver(store: store);
      final peer = first.postPeer(const ChatId('ada'), body: 'one');
      server.markReadByUser(const ChatId('ada'), peer.id);
      final old = await first.state();
      first.postPeer(const ChatId('ada'), body: 'two');
      await pumpEventQueue();

      final second = await SyncSource$Fake.load(
        server: server,
        store: store,
        describe: BundledPacks.describe,
      );
      addTearDown(second.dispose);

      expect(second.pts, first.pts);
      expect(
        await second.difference(await second.state()),
        isA<Difference$Empty>(),
      );
      expect(await second.difference(old), isA<Difference$TooLong>());
      final summary = (await second.chatsById([
        const CachedChatId('ada'),
      ])).single;
      expect(summary.readInboxMaxId, peer.id);
      expect(summary.unreadCount, 1);
    });
  });

  group("the user's rights in a chat", () {
    const ada = ChatId('ada');
    const silent = ChatRights(writes: false);

    // The updates [log] has after the cursor [pts].
    Future<List<SyncUpdate>> since(SyncSource$Fake log, int pts) async =>
        switch (await log.difference(
          SyncState(pts: pts, date: DateTime.utc(2025)),
        )) {
          Difference$Complete(:final updates) => updates,
          Difference$Empty() => const [],
          final other => fail('$other'),
        };

    test('are in its summary, and a change tells the summary again', () async {
      final (server, log) = await _logOver();
      final [before] = await log.chatsById([ada]);
      expect(ChatRightsCodec.ofText(before.rights!), server.rightsIn(ada));

      final pts = log.pts;
      server.changeChatFacts(ada, const ChatFacts(rights: silent));
      final [update] = await since(log, pts);
      expect(
        (update as SyncUpdate$ChatSummary).summary.rights,
        ChatRightsCodec.textOf(silent),
      );
    });

    test('that are others than the log told last are told at the next run, '
        'once', () async {
      final store = FakeKeyValueStore();
      final (server, log) = await _logOver(store: store);
      server.changeChatFacts(ada, const ChatFacts(rights: silent));
      final pts = log.pts;

      // The rights of a run are its own: the next server is the seed's again.
      final (_, second) = await _logOver(store: store);
      final [update] = await since(second, pts);
      expect(update, isA<SyncUpdate$ChatSummary>());
      final (_, third) = await _logOver(store: store);
      expect(third.pts, second.pts);
    });

    test('a build that ships a longer history: the messages posted before '
        'come after it still read, the device reads the chats again once, and '
        'what is posted next is unread', () async {
      final store = FakeKeyValueStore();
      Future<(ChatServer$Fake, SyncSource$Fake)> run({
        required int shipped,
      }) async {
        final server = await ChatServer$Fake.load(
          store,
          seed: _account(shipped: shipped),
        );
        final log = await SyncSource$Fake.load(
          server: server,
          store: store,
          describe: BundledPacks.describe,
        );
        return (server, log);
      }

      Future<void> end(ChatServer$Fake server, SyncSource$Fake log) async {
        await pumpEventQueue();
        log.dispose();
        server.dispose();
      }

      final (server, log) = await run(shipped: _shipped);
      final read = log.postPeer(ada, body: 'read');
      server.markReadByUser(ada, read.id);
      final pts = log.pts;
      await end(server, log);

      const longer = _shipped + 5;
      final (server2, log2) = await run(shipped: longer);
      expect(
        await log2.difference(SyncState(pts: pts, date: DateTime.utc(2026))),
        isA<Difference$TooLong>(),
      );
      final [summary] = await log2.chatsById([ada]);
      expect(summary.topMessage?.id, longer);
      expect(summary.readInboxMaxId, longer);
      expect(summary.unreadCount, 0);
      expect(log2.postPeer(ada, body: 'new').id, longer + 1);
      final [after] = await log2.chatsById([ada]);
      expect(after.unreadCount, 1);
      final pts2 = log2.pts;
      await end(server2, log2);

      final (server3, log3) = await run(shipped: longer);
      expect(log3.pts, pts2);
      await end(server3, log3);
    });

    test('a user taken out of a chat: it is out of the list, and nothing '
        'brings it back', () async {
      final (server, log) = await _logOver();
      final pts = log.pts;
      server
        ..removeFromChat(ada)
        ..removeFromChat(const ChatId('nobody'));

      expect(await since(log, pts), [const SyncUpdate.chatRemoved(ada)]);
      log.postPeer(ada, body: 'hello');
      expect(await log.chatsById([ada]), isEmpty);
    });
  });

  group("the user's own changes to the list", () {
    test('a draft is a draft update; the same one again is not', () async {
      final (_, log) = await _logOver();
      final before = await log.state();
      log
        ..putDraft(const ChatId('ada'), const RichText.plain('half'))
        ..putDraft(const ChatId('ada'), const RichText.plain('half'))
        ..putDraft(const ChatId('ada'), const RichText.plain('  '));
      final difference = await log.difference(before);
      final updates = switch (difference) {
        Difference$Complete(:final updates) => updates,
        _ => const <SyncUpdate>[],
      };
      expect(updates, hasLength(2));
      expect(updates.first, isA<SyncUpdate$Draft>());
      expect((updates.last as SyncUpdate$Draft).draft, isNull);
    });

    test(
      'a draft dates and shows in the summary until the user sends',
      () async {
        final (server, log) = await _logOver();
        log.putDraft(const ChatId('grace'), const RichText.plain('typing'));
        var summary = (await log.chatsById([
          const CachedChatId('grace'),
        ])).single;
        expect(summary.draft?.text.plain, 'typing');
        server.open(const ChatId('grace'), nextId: _shipped);
        server.postPeer(const ChatId('grace'), body: 'x');
        log.postPeer(const ChatId('grace'), body: 'peer');
        summary = (await log.chatsById([const CachedChatId('grace')])).single;
        expect(summary.draft?.text.plain, 'typing');
      },
    );

    test('pins and mutes are updates and outlive the run', () async {
      final store = FakeKeyValueStore();
      final (server, first) = await _logOver(store: store);
      first
        ..setPinned(const ChatId('grace'), pinned: true)
        ..setPinned(const ChatId('ada'), pinned: true)
        ..setMuted(const ChatId('ada'), muted: true);
      await pumpEventQueue();
      final summaries = await first.chatsById([
        const CachedChatId('ada'),
        const CachedChatId('grace'),
      ]);
      expect([for (final s in summaries) s.pinnedRank], [0, 1]);
      expect(summaries.first.muted, isTrue);

      final second = await SyncSource$Fake.load(
        server: server,
        store: store,
        describe: BundledPacks.describe,
      );
      addTearDown(second.dispose);
      expect(second.isPinned(const ChatId('grace')), isTrue);
      expect(second.isMuted(const ChatId('ada')), isTrue);
    });
  });

  group('the chat list\'s commands', () {
    Future<List<SyncUpdate>> updatesOf(
      SyncSource$Fake log,
      void Function() act,
    ) async {
      final heard = <SyncUpdate>[];
      final stop = log.listen(
        onBatch: (batch) => heard.addAll(batch.updates),
        onResubscribed: () {},
      );
      addTearDown(stop);
      act();
      await pumpEventQueue();
      return heard;
    }

    test('mark unread and archive are the chat\'s summary again, and '
        'outlive the run', () async {
      final store = FakeKeyValueStore();
      final (server, log) = await _logOver(store: store);
      final updates = await updatesOf(log, () {
        log
          ..setMarkedUnread(const ChatId('ada'), marked: true)
          ..setArchived(const ChatId('grace'), archived: true);
      });
      expect(updates, [
        isA<SyncUpdate$ChatSummary>(),
        isA<SyncUpdate$ChatSummary>(),
      ]);
      final summaries = await log.chatsById([
        const CachedChatId('ada'),
        const CachedChatId('grace'),
      ]);
      expect(summaries.first.markedUnread, isTrue);
      expect(summaries.last.folder, ChatFolder.archive);

      final second = await SyncSource$Fake.load(
        server: server,
        store: store,
        describe: BundledPacks.describe,
      );
      addTearDown(second.dispose);
      expect(second.isMarkedUnread(const ChatId('ada')), isTrue);
      expect(second.isArchived(const ChatId('grace')), isTrue);
    });

    test('the seed goes in once: a later unarchive outlives the run', () async {
      final store = FakeKeyValueStore();
      final server = ChatServer$Fake(
        seed: _account(seeded: true),
        peerDelay: Duration.zero,
      );
      addTearDown(server.dispose);
      Future<SyncSource$Fake> load() async {
        final log = await SyncSource$Fake.load(
          server: server,
          store: store,
          describe: BundledPacks.describe,
        );
        addTearDown(log.dispose);
        return log;
      }

      final first = await load();
      expect(first.isArchived(const ChatId('grace')), isTrue);
      expect(first.isMarkedUnread(const ChatId('grace')), isTrue);
      expect(first.isArchived(const ChatId('ada')), isFalse);
      first.setArchived(const ChatId('grace'), archived: false);
      await pumpEventQueue();
      final second = await load();
      expect(second.isArchived(const ChatId('grace')), isFalse);
    });

    test('a store kept from before the seed takes it, with the seeded '
        "chats' summaries in the log", () async {
      final store = FakeKeyValueStore();
      final (_, log) = await _logOver(store: store);
      log.setMuted(const ChatId('ada'), muted: true);
      await pumpEventQueue();
      final before = log.pts;
      final updated = ChatServer$Fake(
        seed: _account(seeded: true),
        peerDelay: Duration.zero,
      );
      addTearDown(updated.dispose);
      final seeded = await SyncSource$Fake.load(
        server: updated,
        store: store,
        describe: BundledPacks.describe,
      );
      addTearDown(seeded.dispose);
      expect(seeded.isArchived(const ChatId('grace')), isTrue);
      final difference = await seeded.difference(
        SyncState(pts: before, date: DateTime.utc(2026)),
      );
      final updates = switch (difference) {
        Difference$Complete(:final updates) ||
        Difference$Slice(:final updates) => updates,
        _ => const <SyncUpdate>[],
      };
      expect(updates, [
        isA<SyncUpdate$ChatSummary>().having(
          (update) => update.summary.chat,
          'chat',
          const CachedChatId('grace'),
        ),
      ]);
    });

    test('each of the user\'s messages a peer reacted to is one more unread '
        'reaction in the summary; seeing them clears it, once', () async {
      final (_, log) = await _logOver();
      void reacts(ChatId chatId, int id, int peer) => log.peerReacts(
        chatId,
        id,
        peer: UserId(SeedPerson.firstId + peer),
        reactions: const [Reaction.emoji('👍')],
        toUser: true,
      );
      final updates = await updatesOf(log, () {
        reacts(const ChatId('ada'), 1, 0);
        // The same message: not one more.
        reacts(const ChatId('ada'), 1, 1);
        reacts(const ChatId('ada'), 2, 0);
        log
          ..readReactions(const ChatId('ada'))
          ..readReactions(const ChatId('ada'));
        reacts(const ChatId('nobody'), 1, 0);
      });
      expect(
        [
          for (final update in updates)
            if (update case SyncUpdate$ChatSummary(:final summary))
              summary.unreadReactions,
        ],
        [1, 2, 0],
      );
      expect(log.unreadReactionsOf(const ChatId('ada')), 0);
    });

    test('deleted for me: removed, out of the list until a new '
        'message', () async {
      final (_, log) = await _logOver();
      final updates = await updatesOf(
        log,
        () => log.deleteChat(const ChatId('ada'), ChatDeletion.forMe),
      );
      expect(updates.single, isA<SyncUpdate$ChatRemoved>());
      expect(log.isGone(const ChatId('ada')), isTrue);
      expect(await log.chatsById([const CachedChatId('ada')]), isEmpty);
      final page = await log.chats(limit: 10);
      expect([for (final c in page.chats) c.chat.value], ['grace']);

      log.postPeer(const ChatId('ada'), body: 'back');
      await pumpEventQueue();
      expect(log.isGone(const ChatId('ada')), isFalse);
      final back = (await log.chatsById([const CachedChatId('ada')])).single;
      expect(back.unreadCount, 1, reason: 'the cleared history is not counted');
    });

    test('left: stays gone, a new message brings nothing', () async {
      final (_, log) = await _logOver();
      log
        ..deleteChat(const ChatId('grace'), ChatDeletion.leave)
        ..postPeer(const ChatId('grace'), body: 'still here?');
      await pumpEventQueue();
      expect(log.isGone(const ChatId('grace')), isTrue);
      expect(await log.chatsById([const CachedChatId('grace')]), isEmpty);
    });

    test('deleted for everyone: the server\'s messages go too', () async {
      final (server, log) = await _logOver();
      log.postPeer(const ChatId('ada'), body: 'one');
      await pumpEventQueue();
      expect(server.history(const ChatId('ada')), isNotEmpty);
      log.deleteChat(const ChatId('ada'), ChatDeletion.forEveryone);
      await pumpEventQueue();
      expect(server.history(const ChatId('ada')), isEmpty);
      expect(log.isGone(const ChatId('ada')), isTrue);
    });
  });

  group('chat filters and contacts', () {
    test('a first run starts with the demo filters, a filters update in '
        'the log; a kept run with its own', () async {
      final store = FakeKeyValueStore();
      final (server, first) = await _logOver(store: store);
      expect(first.chatFilters, SyncSource$Fake.seedFilters);
      expect(await first.filters(), SyncSource$Fake.seedFilters);
      final difference = await first.difference(
        SyncState(pts: 0, date: DateTime.utc(2026)),
      );
      expect((difference as Difference$Complete).updates, [
        SyncUpdate.filters(SyncSource$Fake.seedFilters),
      ]);

      first.deleteFilter(const ChatFilterId(3));
      await pumpEventQueue();
      final second = await SyncSource$Fake.load(
        server: server,
        store: store,
        describe: BundledPacks.describe,
      );
      addTearDown(second.dispose);
      expect(second.chatFilters.ids, [const ChatFilterId(2)]);
      expect(second.pts, first.pts, reason: 'no first-run update again');
    });

    test('each change is the whole list once; none for no change', () async {
      final (_, log) = await _logOver();
      final heard = <SyncUpdate>[];
      final stop = log.listen(
        onBatch: (batch) => heard.addAll(batch.updates),
        onResubscribed: () {},
      );
      addTearDown(stop);
      final filter = ChatFilter(id: const ChatFilterId(4), title: 'Four');

      log
        ..saveFilter(filter)
        ..saveFilter(filter)
        ..pinInFilter(filter.id, const ChatId('ada'), pinned: true)
        ..pinInFilter(filter.id, const ChatId('grace'), pinned: true)
        ..reorderFilterPinned(filter.id, [const ChatId('grace')])
        // The ones a reorder does not name go first.
        ..reorderFilters([const ChatFilterId(2)]);
      await pumpEventQueue();

      expect(heard, hasLength(5));
      expect(heard.last, SyncUpdate.filters(log.chatFilters));
      expect(log.chatFilters.ids, [
        const ChatFilterId(3),
        filter.id,
        const ChatFilterId(2),
      ]);
      expect(log.chatFilters.byId(filter.id)?.pinned, [
        const CachedChatId('ada'),
        const CachedChatId('grace'),
      ]);
    });

    test('a contact added or removed is the chat\'s summary again', () async {
      final (_, log) = await _logOver();
      final heard = <SyncUpdate>[];
      final stop = log.listen(
        onBatch: (batch) => heard.addAll(batch.updates),
        onResubscribed: () {},
      );
      addTearDown(stop);

      log
        ..setContact(const ChatId('ada'), contact: true)
        ..setContact(const ChatId('ada'), contact: true);
      await pumpEventQueue();
      expect(heard, hasLength(1));
      expect((heard.single as SyncUpdate$ChatSummary).summary.contact, isTrue);

      log.setContact(const ChatId('ada'), contact: false);
      await pumpEventQueue();
      final [summary] = await log.chatsById([const CachedChatId('ada')]);
      expect(summary.contact, isFalse);
    });
  });
}
