import 'package:account_cache_drift/account_cache.drift.dart';
import 'package:account_cache_drift/account_cache_drift.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:test/test.dart';

import 'support/message_extras.drift.dart';
import 'support/test_database.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  final databases = Expando<TestDatabase>();

  SyncStoreContract.run(
    () {
      final database = TestDatabase(NativeDatabase.memory());
      final store = DriftSyncStore(database);
      databases[store] = database;
      return store;
    },
    refuseWrites: (store) => databases[store]!.customStatement(
      'CREATE TRIGGER refuse_state BEFORE INSERT ON sync_state '
      "BEGIN SELECT RAISE(ABORT, 'refused'); END",
    ),
    close: (store) => databases[store]!.close(),
  );

  const chat = CachedChatId('c');
  final at = DateTime.utc(2026, 12, 7);

  CachedMessage message(int id) => CachedMessage(
    id: id,
    sender: 's',
    createdAt: at,
    updatedAt: at,
    body: 'b$id',
  );

  // The generated table classes and the sync domain share one library
  // here, unhidden: a clash of names would not compile.
  test('the sync state table class does not take the domain\'s name', () {
    final db = TestDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    expect(db.syncStateTable, isA<SyncStateTable>());
    expect(db.syncStateTable.actualTableName, 'sync_state');
    expect(SyncState(pts: 0, date: at).pts, 0);
  });

  late TestDatabase database;
  late DriftSyncStore store;

  setUp(() {
    database = TestDatabase(NativeDatabase.memory());
    store = DriftSyncStore(database);
  });
  tearDown(() => database.close());

  Future<List<int>> messageIds() async => [
    for (final m in (await store.messages.read(chat, 0, 100)).messages) m.id,
  ];

  test('an apply that fails part way leaves the rows, the chats and the '
      'state as they were', () async {
    await store.apply(
      SyncApplication(
        state: SyncState(pts: 1, date: at),
        puts: {
          chat: [message(1)],
        },
        chats: [ChatSummary(chat: chat, title: 'kept')],
      ),
    );
    // A trigger refuses the summary, which is written after the messages
    // and before the state: the transaction must take the messages back.
    await database.customStatement(
      'CREATE TRIGGER refuse_title BEFORE INSERT ON chat_summaries '
      "WHEN NEW.title = 'refused' BEGIN SELECT RAISE(ABORT, 'refused'); END",
    );

    await expectLater(
      store.apply(
        SyncApplication(
          state: SyncState(pts: 2, date: at),
          puts: {
            chat: [message(2)],
          },
          chats: [ChatSummary(chat: const CachedChatId('d'), title: 'refused')],
        ),
      ),
      throwsA(isA<SqliteException>()),
    );

    expect(await messageIds(), [1]);
    expect(await store.readChats(), [ChatSummary(chat: chat, title: 'kept')]);
    expect(await store.readState(), SyncState(pts: 1, date: at));
  });

  test('keeps one state row however often it is applied', () async {
    for (var pts = 1; pts <= 3; pts++) {
      await store.apply(
        SyncApplication(
          state: SyncState(pts: pts, date: at),
        ),
      );
    }

    expect(await database.select(database.syncStateTable).get(), hasLength(1));
  });

  test('the sync tables are STRICT and checked', () async {
    await expectLater(
      database.customStatement("INSERT INTO sync_state VALUES (0, 'one', 1)"),
      throwsA(isA<SqliteException>()),
    );
    await expectLater(
      database.customStatement('INSERT INTO sync_state VALUES (1, 1, 1)'),
      throwsA(isA<SqliteException>()),
    );
    await expectLater(
      database.customStatement(
        'INSERT INTO chat_summaries VALUES '
        "('c', 't', 'secret', NULL, NULL, 0, 0, 0, 0, 0, 0, NULL, 0, NULL, 0)",
      ),
      throwsA(isA<SqliteException>()),
    );
    await expectLater(
      database.customStatement(
        'INSERT INTO chat_summaries VALUES '
        "('c', 't', 'group', NULL, 'not json', 0, 0, 0, 0, 0, 0, NULL, 0, "
        'NULL, 0, NULL, 0, 0, 0, NULL)',
      ),
      throwsA(isA<SqliteException>()),
    );
    await expectLater(
      database.customStatement(
        'INSERT INTO chat_filters VALUES '
        "(1, 0, 't', 32, 0, 0, 0, '[]', '[]', '[]')",
      ),
      throwsA(isA<SqliteException>()),
    );
    await expectLater(
      database.customStatement(
        'INSERT INTO chat_filters VALUES '
        "(1, 0, 't', 1, 0, 0, 0, 'not json', '[]', '[]')",
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('a summary part this build cannot read fails the read', () async {
    await database.customStatement(
      'INSERT INTO chat_summaries VALUES '
      "('c', 't', 'group', NULL, '{\"v\": 2}', 0, 0, 0, 0, 0, 0, NULL, 0, "
      'NULL, 0, NULL, 0, 0, 0, NULL)',
    );

    await expectLater(store.readChats(), throwsFormatException);
  });

  test('the host\'s own table is left alone by apply and reset', () async {
    await database
        .into(database.messageExtras)
        .insert(
          MessageExtrasCompanion.insert(chatId: 'c', id: 1, note: 'mine'),
        );
    await store.apply(
      SyncApplication(
        state: SyncState(pts: 1, date: at),
        chats: [ChatSummary(chat: chat, title: 't')],
      ),
    );
    await store.apply(
      SyncApplication(
        state: SyncState(pts: 2, date: at),
        removedChats: const {chat},
      ),
    );

    await store.reset();

    expect(await database.select(database.messageExtras).get(), [
      const ExtraRow(chatId: 'c', id: 1, note: 'mine'),
    ]);
  });

  test('reset empties every table of the group, catch-up cursors and '
      'bounds included', () async {
    await store.messages.writeCursor(chat, 'cursor');
    await store.messages.writeBounds(
      chat,
      const CachedChatBounds(
        oldestId: 1,
        newestId: 1,
        reachedOldest: true,
        reachedNewest: true,
      ),
    );
    await store.apply(
      SyncApplication(
        state: SyncState(pts: 1, date: at),
        puts: {
          chat: [message(1)],
        },
        chats: [ChatSummary(chat: chat, title: 't')],
        filters: ChatFilters([
          ChatFilter(id: const ChatFilterId(1), title: 'f'),
        ]),
      ),
    );

    await store.reset();

    for (final table in AccountCacheMigration.entityNames) {
      if (table == 'cached_messages_updated') continue;
      final rows = await database
          .customSelect('SELECT COUNT(*) AS n FROM $table')
          .getSingle();
      expect(rows.read<int>('n'), 0, reason: table);
    }
  });
}
