import 'package:chat_scroll_view_example/src/common/storage/database.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v5.dart' as v5;
import 'generated/schema_v6.dart' as v6;
import 'generated/schema_v7.dart' as v7;
import 'generated/schema_v8.dart' as v8;

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    verifier = SchemaVerifier(GeneratedHelper());
  });
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  test('the database made anew is the snapshot of its version', () async {
    final database = Database.connect(NativeDatabase.memory());
    addTearDown(database.close);

    await verifier.migrateAndValidate(database, database.schemaVersion);
  });

  group('every older schema migrates to every newer one', () {
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      for (final toVersion in versions.skip(i + 1)) {
        test('$fromVersion to $toVersion', () async {
          final schema = await verifier.schemaAt(fromVersion);
          final database = Database.connect(schema.newConnection());
          addTearDown(database.close);
          await verifier.migrateAndValidate(database, toVersion);
        });
      }
    }
  });

  test('1 to 2 keeps the message cache and the app\'s values, and adds '
      'the sync tables empty', () async {
    final dropped = <Object?>[];
    const message = (chat: 'c', id: 1, sender: 's', at: 5, body: 'b');
    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: (executor) => Database.connect(
        executor,
        onAccountCacheDropped: (_, _, error, _) => dropped.add(error),
      ),
      createItems: (batch, old) {
        batch
          ..insert(
            old.cachedMessages,
            v1.CachedMessagesCompanion.insert(
              chatId: message.chat,
              id: message.id,
              sender: message.sender,
              createdAt: message.at,
              updatedAt: message.at,
              body: message.body,
            ),
          )
          ..insert(old.kv, v1.KvCompanion.insert(k: 'k'));
      },
      validateItems: (database) async {
        expect(await database.select(database.cachedMessages).get(), [
          const v2.CachedMessagesData(
            chatId: 'c',
            id: 1,
            sender: 's',
            createdAt: 5,
            updatedAt: 5,
            deleted: 0,
            body: 'b',
          ),
        ]);
        expect(await database.select(database.kv).get(), hasLength(1));
        expect(await database.select(database.syncState).get(), isEmpty);
        expect(await database.select(database.chatSummaries).get(), isEmpty);
      },
    );

    expect(dropped, isEmpty);
  });

  test('2 to 3 keeps the chat list, its rows without a peer', () async {
    final dropped = <Object?>[];
    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: (executor) => Database.connect(
        executor,
        onAccountCacheDropped: (_, _, error, _) => dropped.add(error),
      ),
      createItems: (batch, old) {
        batch.insert(
          old.chatSummaries,
          v2.ChatSummariesCompanion.insert(
            chatId: 'c',
            title: 't',
            kind: 'direct',
            unreadCount: 0,
            unreadMentions: 0,
            unreadReactions: 0,
            readInboxMaxId: 0,
            readOutboxMaxId: 0,
            markedUnread: 0,
            folder: 0,
            muted: 0,
          ),
        );
      },
      validateItems: (database) async {
        final rows = await database.select(database.chatSummaries).get();
        expect(
          [for (final row in rows) (row.chatId, row.peerUserId)],
          [('c', null)],
        );
      },
    );

    expect(dropped, isEmpty);
  });

  test('3 to 4 keeps the chat list, its rows neither contact nor bot, and '
      'adds the filters empty', () async {
    final dropped = <Object?>[];
    await verifier.testWithDataIntegrity(
      oldVersion: 3,
      newVersion: 4,
      createOld: v3.DatabaseAtV3.new,
      createNew: v4.DatabaseAtV4.new,
      openTestedDatabase: (executor) => Database.connect(
        executor,
        onAccountCacheDropped: (_, _, error, _) => dropped.add(error),
      ),
      createItems: (batch, old) {
        batch.insert(
          old.chatSummaries,
          v3.ChatSummariesCompanion.insert(
            chatId: 'c',
            title: 't',
            kind: 'direct',
            unreadCount: 0,
            unreadMentions: 0,
            unreadReactions: 0,
            readInboxMaxId: 0,
            readOutboxMaxId: 0,
            markedUnread: 0,
            folder: 0,
            muted: 0,
          ),
        );
      },
      validateItems: (database) async {
        final rows = await database.select(database.chatSummaries).get();
        expect(
          [for (final row in rows) (row.chatId, row.contact, row.bot)],
          [('c', 0, 0)],
        );
        expect(await database.select(database.chatFilters).get(), isEmpty);
      },
    );

    expect(dropped, isEmpty);
  });

  test('4 to 5 keeps the cached messages, their rows without '
      'reactions', () async {
    final dropped = <Object?>[];
    await verifier.testWithDataIntegrity(
      oldVersion: 4,
      newVersion: 5,
      createOld: v4.DatabaseAtV4.new,
      createNew: v5.DatabaseAtV5.new,
      openTestedDatabase: (executor) => Database.connect(
        executor,
        onAccountCacheDropped: (_, _, error, _) => dropped.add(error),
      ),
      createItems: (batch, old) {
        batch.insert(
          old.cachedMessages,
          v4.CachedMessagesCompanion.insert(
            chatId: 'c',
            id: 1,
            sender: 's',
            createdAt: 5,
            updatedAt: 5,
            body: 'b',
          ),
        );
      },
      validateItems: (database) async {
        final rows = await database.select(database.cachedMessages).get();
        expect(
          [for (final row in rows) (row.chatId, row.id, row.reactions)],
          [('c', 1, null)],
        );
      },
    );

    expect(dropped, isEmpty);
  });

  test('5 to 6 keeps the chat list, its rows not saved and without '
      'rights', () async {
    final dropped = <Object?>[];
    await verifier.testWithDataIntegrity(
      oldVersion: 5,
      newVersion: 6,
      createOld: v5.DatabaseAtV5.new,
      createNew: v6.DatabaseAtV6.new,
      openTestedDatabase: (executor) => Database.connect(
        executor,
        onAccountCacheDropped: (_, _, error, _) => dropped.add(error),
      ),
      createItems: (batch, old) {
        batch
          ..insert(
            old.chatSummaries,
            v5.ChatSummariesCompanion.insert(
              chatId: 'c',
              title: 't',
              kind: 'direct',
              unreadCount: 0,
              unreadMentions: 0,
              unreadReactions: 0,
              readInboxMaxId: 0,
              readOutboxMaxId: 0,
              markedUnread: 0,
              folder: 0,
              muted: 0,
            ),
          )
          ..insert(old.kv, v5.KvCompanion.insert(k: 'k'));
      },
      validateItems: (database) async {
        final rows = await database.select(database.chatSummaries).get();
        expect(
          [for (final row in rows) (row.chatId, row.saved, row.rights)],
          [('c', 0, null)],
        );
        expect(await database.select(database.kv).get(), hasLength(1));
      },
    );

    expect(dropped, isEmpty);
  });

  // A drop makes the tables as this build has them, so the database goes on to
  // its version.
  test('5 to 6 on a chat list its step cannot change drops the account cache '
      'alone', () async {
    final dropped = <Object?>[];
    final schema = await verifier.schemaAt(5);
    schema.rawDatabase
      ..execute('ALTER TABLE chat_summaries ADD COLUMN saved INTEGER')
      ..execute("INSERT INTO kv (k, vstring) VALUES ('k', 'v')")
      ..execute(
        'INSERT INTO cached_messages '
        '(chat_id, id, sender, created_at, updated_at, body) '
        "VALUES ('c', 1, 's', 5, 5, 'b')",
      );
    final database = Database.connect(
      schema.newConnection(),
      onAccountCacheDropped: (_, _, error, _) => dropped.add(error),
    );
    addTearDown(database.close);

    await verifier.migrateAndValidate(database, database.schemaVersion);

    expect(dropped, [isNotNull]);
    expect(await database.select(database.cachedMessages).get(), isEmpty);
    expect(await database.select(database.kv).get(), hasLength(1));
  });

  test('6 to 7 keeps the chat list and the cached messages, their rows not '
      'opened', () async {
    final dropped = <Object?>[];
    await verifier.testWithDataIntegrity(
      oldVersion: 6,
      newVersion: 7,
      createOld: v6.DatabaseAtV6.new,
      createNew: v7.DatabaseAtV7.new,
      openTestedDatabase: (executor) => Database.connect(
        executor,
        onAccountCacheDropped: (_, _, error, _) => dropped.add(error),
      ),
      createItems: (batch, old) {
        batch
          ..insert(
            old.cachedMessages,
            v6.CachedMessagesCompanion.insert(
              chatId: 'c',
              id: 1,
              sender: 's',
              createdAt: 5,
              updatedAt: 5,
              body: 'b',
            ),
          )
          ..insert(
            old.chatSummaries,
            v6.ChatSummariesCompanion.insert(
              chatId: 'c',
              title: 't',
              kind: 'direct',
              unreadCount: 0,
              unreadMentions: 0,
              unreadReactions: 0,
              readInboxMaxId: 0,
              readOutboxMaxId: 0,
              markedUnread: 0,
              folder: 0,
              muted: 0,
              saved: const Value(1),
              rights: const Value('r'),
            ),
          )
          ..insert(old.kv, v6.KvCompanion.insert(k: 'k'));
      },
      validateItems: (database) async {
        final messages = await database.select(database.cachedMessages).get();
        expect(
          [for (final row in messages) (row.chatId, row.id, row.contentOpened)],
          [('c', 1, 0)],
        );
        final chats = await database.select(database.chatSummaries).get();
        expect(
          [for (final row in chats) (row.chatId, row.saved, row.rights)],
          [('c', 1, 'r')],
        );
        expect(await database.select(database.kv).get(), hasLength(1));
      },
    );

    expect(dropped, isEmpty);
  });

  test('6 to 7 on messages its step cannot change drops the account cache '
      'alone', () async {
    final dropped = <Object?>[];
    final schema = await verifier.schemaAt(6);
    schema.rawDatabase
      ..execute('ALTER TABLE cached_messages ADD COLUMN content_opened INTEGER')
      ..execute("INSERT INTO kv (k, vstring) VALUES ('k', 'v')")
      ..execute(
        'INSERT INTO cached_messages '
        '(chat_id, id, sender, created_at, updated_at, body) '
        "VALUES ('c', 1, 's', 5, 5, 'b')",
      );
    final database = Database.connect(
      schema.newConnection(),
      onAccountCacheDropped: (_, _, error, _) => dropped.add(error),
    );
    addTearDown(database.close);

    await verifier.migrateAndValidate(database, database.schemaVersion);

    expect(dropped, [isNotNull]);
    expect(await database.select(database.cachedMessages).get(), isEmpty);
    expect(await database.select(database.kv).get(), hasLength(1));
  });

  test('7 to 8 keeps the cached messages, their opened ones opened nobody '
      'knows when', () async {
    final dropped = <Object?>[];
    await verifier.testWithDataIntegrity(
      oldVersion: 7,
      newVersion: 8,
      createOld: v7.DatabaseAtV7.new,
      createNew: v8.DatabaseAtV8.new,
      openTestedDatabase: (executor) => Database.connect(
        executor,
        onAccountCacheDropped: (_, _, error, _) => dropped.add(error),
      ),
      createItems: (batch, old) {
        batch
          ..insertAll(old.cachedMessages, [
            for (final (id, opened) in const [(1, 0), (2, 1)])
              v7.CachedMessagesCompanion.insert(
                chatId: 'c',
                id: id,
                sender: 's',
                createdAt: 5,
                updatedAt: 5,
                body: 'b',
                contentOpened: Value(opened),
              ),
          ])
          ..insert(old.kv, v7.KvCompanion.insert(k: 'k'));
      },
      validateItems: (database) async {
        final messages = await database.select(database.cachedMessages).get();
        expect(
          [
            for (final row in messages)
              (row.id, row.contentOpened, row.contentOpenedAt),
          ],
          [(1, 0, null), (2, 1, null)],
        );
        expect(await database.select(database.kv).get(), hasLength(1));
      },
    );

    expect(dropped, isEmpty);
  });

  test('7 to 8 on messages its step cannot change drops the account cache '
      'alone', () async {
    final dropped = <Object?>[];
    final schema = await verifier.schemaAt(7);
    schema.rawDatabase
      ..execute(
        'ALTER TABLE cached_messages ADD COLUMN content_opened_at INTEGER',
      )
      ..execute("INSERT INTO kv (k, vstring) VALUES ('k', 'v')")
      ..execute(
        'INSERT INTO cached_messages '
        '(chat_id, id, sender, created_at, updated_at, body) '
        "VALUES ('c', 1, 's', 5, 5, 'b')",
      );
    final database = Database.connect(
      schema.newConnection(),
      onAccountCacheDropped: (_, _, error, _) => dropped.add(error),
    );
    addTearDown(database.close);

    await verifier.migrateAndValidate(database, database.schemaVersion);

    expect(dropped, [isNotNull]);
    expect(await database.select(database.cachedMessages).get(), isEmpty);
    expect(await database.select(database.kv).get(), hasLength(1));
  });

  test('the latest snapshot is this build\'s version', () {
    final database = Database.memory();
    addTearDown(database.close);

    expect(GeneratedHelper.versions.last, database.schemaVersion);
  });
}
