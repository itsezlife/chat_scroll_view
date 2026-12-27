import 'dart:io';

import 'package:account_cache_drift/account_cache_drift.dart';
import 'package:account_cache_drift/src/account_cache_tables.dart';
import 'package:content_model/content_model.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:test/test.dart';

import 'support/message_extras.drift.dart';
import 'support/test_database.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  late File file;

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('account_cache_');
    addTearDown(() => dir.delete(recursive: true));
    file = File('${dir.path}/app.sqlite');
    // Version 1 of the host's database: a cached message, a chat summary and
    // the sync state, and a row of the host's own table.
    final first = TestDatabase(NativeDatabase(file));
    await DriftMessageCache(first).write(const CachedChatId('c'), 0, 63, [
      CachedMessage(
        id: 1,
        sender: 's',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        body: 'b',
      ),
    ]);
    await first
        .into(first.messageExtras)
        .insert(MessageExtrasCompanion.insert(chatId: 'c', id: 1, note: 'n'));
    await DriftSyncStore(first).apply(
      SyncApplication(
        state: SyncState(pts: 4, date: DateTime.utc(2026)),
        chats: [ChatSummary(chat: const CachedChatId('c'), title: 't')],
      ),
    );
    await first.close();
  });

  // The database at version 2, upgraded by [onUpgrade].
  Future<TestDatabase> upgrade(OnUpgrade onUpgrade) async {
    final database = TestDatabase(
      NativeDatabase(file),
      schemaVersion: 2,
      onUpgrade: onUpgrade,
    );
    addTearDown(database.close);
    await database.customSelect('SELECT 1').get();
    return database;
  }

  Future<List<int>> cachedIds(TestDatabase database) async => [
    for (final message in (await DriftMessageCache(
      database,
    ).read(const CachedChatId('c'), 0, 63)).messages)
      message.id,
  ];

  // Expects the sync state [state] and the chats [chats] in [database].
  Future<void> expectSynced(
    TestDatabase database,
    SyncState? state,
    List<CachedChatId> chats,
  ) async {
    final store = DriftSyncStore(database);
    expect(await store.readState(), state);
    expect([
      for (final summary in await store.readChats()) summary.chat,
    ], chats);
  }

  test('a step of the cache that succeeds keeps its rows', () async {
    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      await account.step(
        () => m.database.customStatement(
          'CREATE INDEX cached_messages_sender ON cached_messages (sender)',
        ),
      );
      await account.finish(from, to);
    });

    expect(await cachedIds(database), [1]);
    await expectSynced(database, SyncState(pts: 4, date: DateTime.utc(2026)), [
      const CachedChatId('c'),
    ]);
    expect(dropped, isEmpty);
  });

  test('the peer column added by its step keeps the chat list and reads '
      'null for the rows stored before it', () async {
    // The chat list as a version before the column made it.
    final old = TestDatabase(NativeDatabase(file));
    await old.customStatement(
      'ALTER TABLE chat_summaries DROP COLUMN peer_user_id',
    );
    await old.close();

    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      await account.step(() => _addPeer(m));
      await account.finish(from, to);
    });

    final store = DriftSyncStore(database);
    expect(dropped, isEmpty);
    expect(
      [for (final summary in await store.readChats()) summary.peer],
      [null],
    );
    await store.apply(
      SyncApplication(
        state: SyncState(pts: 5, date: DateTime.utc(2026)),
        chats: [
          ChatSummary(
            chat: const CachedChatId('c'),
            title: 't',
            peer: const UserId(9),
          ),
        ],
      ),
    );
    expect(
      [for (final summary in await store.readChats()) summary.peer],
      [const UserId(9)],
    );
  });

  test('a peer column step that fails drops only the cache group', () async {
    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      // The column is already there: adding it again fails.
      await account.step(() => _addPeer(m));
      await account.finish(from, to);
    });

    expect(dropped, hasLength(1));
    await expectSynced(database, null, []);
    expect(await database.select(database.messageExtras).get(), hasLength(1));
  });

  test(
    'the contact and bot columns and the filters table added by their '
    'step keep the chat list, reading false for the rows before them',
    () async {
      // The account cache as a version before them made it.
      final old = TestDatabase(NativeDatabase(file));
      await old.customStatement(
        'ALTER TABLE chat_summaries DROP COLUMN contact',
      );
      await old.customStatement('ALTER TABLE chat_summaries DROP COLUMN bot');
      await old.customStatement('DROP TABLE chat_filters');
      await old.close();

      final dropped = <Object?>[];
      final database = await upgrade((m, from, to) async {
        final account = AccountCacheMigration(
          m,
          onDropped: (_, _, error, _) => dropped.add(error),
        );
        await account.step(() => _addFilters(m));
        await account.finish(from, to);
      });

      final store = DriftSyncStore(database);
      expect(dropped, isEmpty);
      final [before] = await store.readChats();
      expect((before.contact, before.bot), (false, false));
      expect(await store.readFilters(), ChatFilters.empty);

      final filters = ChatFilters([
        ChatFilter(
          id: const ChatFilterId(3),
          title: 'Bots',
          kinds: ChatFilterKinds.bots,
          pinned: const [CachedChatId('c')],
        ),
      ]);
      await store.apply(
        SyncApplication(
          state: SyncState(pts: 5, date: DateTime.utc(2026)),
          chats: [
            ChatSummary(
              chat: const CachedChatId('c'),
              title: 't',
              contact: true,
              bot: true,
            ),
          ],
          filters: filters,
        ),
      );
      final [after] = await store.readChats();
      expect((after.contact, after.bot), (true, true));
      expect(await store.readFilters(), filters);
    },
  );

  test('a filters step that fails drops only the cache group, the filters '
      'with it', () async {
    final first = TestDatabase(NativeDatabase(file));
    await DriftSyncStore(first).apply(
      SyncApplication(
        state: SyncState(pts: 4, date: DateTime.utc(2026)),
        filters: ChatFilters([
          ChatFilter(id: const ChatFilterId(1), title: 'Kept?'),
        ]),
      ),
    );
    await first.close();

    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      // The columns are there already: adding them again fails.
      await account.step(() => _addFilters(m));
      await account.finish(from, to);
    });

    expect(dropped, hasLength(1));
    await expectSynced(database, null, []);
    expect(await DriftSyncStore(database).readFilters(), ChatFilters.empty);
    expect(await database.select(database.messageExtras).get(), hasLength(1));
  });

  test('the saved and rights columns added by their step keep the chat list, '
      'reading false and null for the rows before them', () async {
    // The chat list as a version before the columns made it.
    final old = TestDatabase(NativeDatabase(file));
    await old.customStatement('ALTER TABLE chat_summaries DROP COLUMN rights');
    await old.customStatement('ALTER TABLE chat_summaries DROP COLUMN saved');
    await old.close();

    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      await account.step(() => _addRights(m));
      await account.finish(from, to);
    });

    final store = DriftSyncStore(database);
    expect(dropped, isEmpty);
    expect(await cachedIds(database), [1]);
    final [before] = await store.readChats();
    expect((before.saved, before.rights), (false, null));

    const rights = EncodedChatRights('the host\'s text');
    await store.apply(
      SyncApplication(
        state: SyncState(pts: 5, date: DateTime.utc(2026)),
        chats: [before.copyWith(saved: true, rights: () => rights)],
      ),
    );
    final [after] = await store.readChats();
    expect((after.saved, after.rights), (true, rights));
  });

  test('a rights step that fails drops only the cache group', () async {
    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      // The columns are there already: adding them again fails.
      await account.step(() => _addRights(m));
      await account.finish(from, to);
    });

    expect(dropped, hasLength(1));
    expect(await cachedIds(database), isEmpty);
    await expectSynced(database, null, []);
    expect(await database.select(database.messageExtras).get(), hasLength(1));
  });

  test('the reactions column added by its step keeps the messages, without '
      'reactions until they are written', () async {
    // The messages as a version before the column made them.
    final old = TestDatabase(NativeDatabase(file));
    await old.customStatement(
      'ALTER TABLE cached_messages DROP COLUMN reactions',
    );
    await old.close();

    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      await account.step(() => _addReactions(m));
      await account.finish(from, to);
    });

    const chat = CachedChatId('c');
    final store = DriftSyncStore(database);
    expect(dropped, isEmpty);
    final before = await store.messages.read(chat, 0, 63);
    expect(before.complete, isTrue);
    expect([for (final m in before.messages) (m.id, m.reactions)], [(1, null)]);

    final reactions = MessageReactions(const [
      ReactionCount(Reaction.emoji('\u{2764}'), count: 2),
    ]);
    await store.apply(
      SyncApplication(
        state: SyncState(pts: 5, date: DateTime.utc(2026)),
        reactions: {
          chat: {1: reactions},
        },
      ),
    );
    final after = await store.messages.read(chat, 0, 63);
    expect(after.messages.single.reactions, reactions);
  });

  test('a reactions column step that fails drops only the cache '
      'group', () async {
    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      // The column is already there: adding it again fails.
      await account.step(() => _addReactions(m));
      await account.finish(from, to);
    });

    expect(dropped, hasLength(1));
    expect(await cachedIds(database), isEmpty);
    await expectSynced(database, null, []);
    expect(await database.select(database.messageExtras).get(), hasLength(1));
  });

  // The versions a host may come from: which columns of the messages it did
  // not have yet, and the steps that add them.
  for (final (name, missing, steps) in [
    (
      'the opened column',
      ['content_opened_at', 'content_opened'],
      [_addContentOpened, _addContentOpenedAt],
    ),
    (
      'the opened column after the reactions one',
      ['content_opened_at', 'content_opened', 'reactions'],
      [_addReactions, _addContentOpened, _addContentOpenedAt],
    ),
    ('the opened time column', ['content_opened_at'], [_addContentOpenedAt]),
  ]) {
    test('$name added by its step keeps the messages, not opened until '
        'they are marked', () async {
      final old = TestDatabase(NativeDatabase(file));
      for (final column in missing) {
        await old.customStatement(
          'ALTER TABLE cached_messages DROP COLUMN $column',
        );
      }
      await old.close();

      final dropped = <Object?>[];
      final database = await upgrade((m, from, to) async {
        final account = AccountCacheMigration(
          m,
          onDropped: (_, _, error, _) => dropped.add(error),
        );
        for (final step in steps) {
          await account.step(() => step(m));
        }
        await account.finish(from, to);
      });

      const chat = CachedChatId('c');
      final openedAt = DateTime.utc(2026, 1, 1, 12);
      final store = DriftSyncStore(database);
      expect(dropped, isEmpty);
      final before = await store.messages.read(chat, 0, 63);
      expect(before.complete, isTrue);
      expect(before.messages.single.contentOpened, isFalse);
      await expectSynced(
        database,
        SyncState(pts: 4, date: DateTime.utc(2026)),
        [chat],
      );

      await store.apply(
        SyncApplication(
          state: SyncState(pts: 5, date: DateTime.utc(2026)),
          opened: {
            chat: {1: openedAt},
          },
        ),
      );
      final after = await store.messages.read(chat, 0, 63);
      expect(after.messages.single.contentOpened, isTrue);
      expect(after.messages.single.contentOpenedAt, openedAt);
    });
  }

  test('an opened time column step that fails drops only the cache '
      'group', () async {
    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      // The column is already there: adding it again fails.
      await account.step(() => _addContentOpenedAt(m));
      await account.finish(from, to);
    });

    expect(dropped, hasLength(1));
    expect(await cachedIds(database), isEmpty);
    await expectSynced(database, null, []);
    expect(await database.select(database.messageExtras).get(), hasLength(1));
  });

  test('an opened column step that fails drops only the cache '
      'group', () async {
    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      // The column is already there: adding it again fails.
      await account.step(() => _addContentOpened(m));
      await account.finish(from, to);
    });

    expect(dropped, hasLength(1));
    expect(await cachedIds(database), isEmpty);
    await expectSynced(database, null, []);
    expect(await database.select(database.messageExtras).get(), hasLength(1));
  });

  test('a step of the cache that fails drops the whole group (messages, chat '
      'list, sync state), makes it anew and keeps the host\'s', () async {
    final dropped = <(int, int, Object?)>[];
    final database = await upgrade((m, from, to) async {
      final account = AccountCacheMigration(
        m,
        onDropped: (from, to, error, _) => dropped.add((from, to, error)),
      );
      await m.database.transaction(() async {
        await account.step(() async {
          await m.database.customStatement(
            "UPDATE cached_messages SET body = 'half done'",
          );
          throw StateError('the step broke');
        });
        // A step of the host's own table after it still runs.
        await m.database.customStatement(
          "UPDATE message_extras SET note = 'migrated'",
        );
        await account.finish(from, to);
      });
    });

    expect(await cachedIds(database), isEmpty);
    await expectSynced(database, null, []);
    expect(dropped, hasLength(1));
    expect(dropped.single.$1, 1);
    expect(dropped.single.$2, 2);
    expect(dropped.single.$3, isA<StateError>());
    expect(await database.select(database.messageExtras).get(), [
      const ExtraRow(chatId: 'c', id: 1, note: 'migrated'),
    ]);
    // Made anew at the current schema: the cache works.
    await DriftMessageCache(database).write(const CachedChatId('c'), 0, 9, []);
    expect(
      (await DriftMessageCache(
        database,
      ).read(const CachedChatId('c'), 0, 9)).complete,
      isTrue,
    );
  });

  test(
    'a missing step of the cache is a rebuild, told without an error',
    () async {
      final dropped = <Object?>[];
      final database = await upgrade((m, from, to) async {
        final account = AccountCacheMigration(
          m,
          onDropped: (_, _, error, _) => dropped.add(error ?? 'none'),
        )..rebuild();
        await account.finish(from, to);
      });

      expect(await cachedIds(database), isEmpty);
      await expectSynced(database, null, []);
      expect(dropped, ['none']);
      expect(await database.select(database.messageExtras).get(), hasLength(1));
    },
  );

  test('a step of the host\'s own table that fails surfaces', () async {
    final database = TestDatabase(
      NativeDatabase(file),
      schemaVersion: 2,
      onUpgrade: (m, from, to) async {
        final account = AccountCacheMigration(m);
        await m.database.transaction(() async {
          await m.database.customStatement('ALTER TABLE nowhere ADD x INT');
          await account.finish(from, to);
        });
      },
    );
    addTearDown(database.close);

    await expectLater(
      database.customSelect('SELECT 1').get(),
      throwsA(isA<SqliteException>()),
    );
  });
}

// The host's step for the peer column, as a host writes it.
Future<void> _addPeer(Migrator m) {
  final tables = AccountCacheTables(m.database);
  return m.addColumn(tables.chatSummaries, tables.chatSummaries.peerUserId);
}

// The host's step for the reactions column.
Future<void> _addReactions(Migrator m) {
  final tables = AccountCacheTables(m.database);
  return m.addColumn(tables.cachedMessages, tables.cachedMessages.reactions);
}

// The host's step for the opened column.
Future<void> _addContentOpened(Migrator m) {
  final tables = AccountCacheTables(m.database);
  return m.addColumn(
    tables.cachedMessages,
    tables.cachedMessages.contentOpened,
  );
}

// The host's step for the opened time column.
Future<void> _addContentOpenedAt(Migrator m) {
  final tables = AccountCacheTables(m.database);
  return m.addColumn(
    tables.cachedMessages,
    tables.cachedMessages.contentOpenedAt,
  );
}

// The host's step for the saved and rights columns.
Future<void> _addRights(Migrator m) async {
  final tables = AccountCacheTables(m.database);
  await m.addColumn(tables.chatSummaries, tables.chatSummaries.saved);
  await m.addColumn(tables.chatSummaries, tables.chatSummaries.rights);
}

// The host's step for the contact and bot columns and the filters table.
Future<void> _addFilters(Migrator m) async {
  final tables = AccountCacheTables(m.database);
  await m.addColumn(tables.chatSummaries, tables.chatSummaries.contact);
  await m.addColumn(tables.chatSummaries, tables.chatSummaries.bot);
  await m.createTable(tables.chatFilterTable);
}
