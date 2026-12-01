import 'package:content_model/content_model.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:message_cache_drift/message_cache_drift.dart';
import 'package:message_cache_drift/src/message_cache_database.dart';
import 'package:test/test.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    verifier = SchemaVerifier(GeneratedHelper());
  });
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  group('every older schema migrates to every newer one', () {
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      for (final toVersion in versions.skip(i + 1)) {
        test('$fromVersion to $toVersion', () async {
          final schema = await verifier.schemaAt(fromVersion);
          final db = MessageCacheDatabase(schema.newConnection());
          await verifier.migrateAndValidate(db, toVersion);
          await db.close();
        });
      }
    }
  });

  test('1 to 2 keeps every row', () async {
    const message = v1.CachedMessagesData(
      chatId: 'c',
      id: 3,
      sender: 's',
      createdAt: 10,
      updatedAt: 20,
      deleted: 0,
      body: '{"v":1}',
    );
    const span = v1.CompleteSpansData(chatId: 'c', fromId: 0, toId: 63);
    const bounds = v1.ChatBoundsData(
      chatId: 'c',
      oldestId: 1,
      newestId: 3,
      reachedOldest: 1,
      reachedNewest: 0,
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: MessageCacheDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insert(oldDb.cachedMessages, message)
          ..insert(oldDb.completeSpans, span)
          ..insert(oldDb.chatBounds, bounds);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.cachedMessages).get(), [
          const v2.CachedMessagesData(
            chatId: 'c',
            id: 3,
            sender: 's',
            createdAt: 10,
            updatedAt: 20,
            deleted: 0,
            body: '{"v":1}',
          ),
        ]);
        expect(await newDb.select(newDb.completeSpans).get(), [
          const v2.CompleteSpansData(chatId: 'c', fromId: 0, toId: 63),
        ]);
        expect(await newDb.select(newDb.chatBounds).get(), [
          const v2.ChatBoundsData(
            chatId: 'c',
            oldestId: 1,
            newestId: 3,
            reachedOldest: 1,
            reachedNewest: 0,
          ),
        ]);
      },
    );
  });

  test('2 to 3 keeps every row and starts without cursors', () async {
    const message = v2.CachedMessagesData(
      chatId: 'c',
      id: 3,
      sender: 's',
      createdAt: 10,
      updatedAt: 20,
      deleted: 1,
      body: '{"v":1}',
    );
    const bounds = v2.ChatBoundsData(
      chatId: 'c',
      oldestId: 1,
      newestId: 3,
      reachedOldest: 1,
      reachedNewest: 1,
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: MessageCacheDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insert(oldDb.cachedMessages, message)
          ..insert(
            oldDb.completeSpans,
            const v2.CompleteSpansData(chatId: 'c', fromId: 0, toId: 63),
          )
          ..insert(oldDb.chatBounds, bounds);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.cachedMessages).get(), [
          const v3.CachedMessagesData(
            chatId: 'c',
            id: 3,
            sender: 's',
            createdAt: 10,
            updatedAt: 20,
            deleted: 1,
            body: '{"v":1}',
          ),
        ]);
        expect(await newDb.select(newDb.completeSpans).get(), [
          const v3.CompleteSpansData(chatId: 'c', fromId: 0, toId: 63),
        ]);
        expect(await newDb.select(newDb.chatBounds).get(), [
          const v3.ChatBoundsData(
            chatId: 'c',
            oldestId: 1,
            newestId: 3,
            reachedOldest: 1,
            reachedNewest: 1,
          ),
        ]);
        expect(await newDb.select(newDb.catchUpCursors).get(), isEmpty);
      },
    );
  });

  group('a database no step leads from is dropped and made anew', () {
    // A database left by a newer build of the app, which this build cannot
    // read: its version is past this build's.
    Future<NativeDatabase> newerDatabase() async {
      final schema = await verifier.schemaAt(1);
      final raw = schema.rawDatabase
        ..execute(
          "INSERT INTO cached_messages VALUES ('c', 1, 's', 1, 1, 0, 'b')",
        )
        ..execute('PRAGMA user_version = 99');
      return NativeDatabase.opened(raw);
    }

    test('the cache opens empty and works', () async {
      final dropped = <(int, int, Object?)>[];
      final cache = DriftMessageCache(
        await newerDatabase(),
        onDropped: (from, to, error, _) => dropped.add((from, to, error)),
      );
      addTearDown(cache.close);
      const chat = CachedChatId('c');

      expect((await cache.read(chat, 0, 63)).messages, isEmpty);
      expect(dropped, [(99, 3, null)]);

      await cache.write(chat, 0, 63, [
        CachedMessage(
          id: 2,
          sender: 's',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
          body: 'b',
        ),
      ]);
      expect((await cache.read(chat, 0, 63)).complete, isTrue);
    });

    test('a step that fails drops the database too', () async {
      // Version 1's tables, but a stray index already named as the one
      // version 2 creates: the step fails on it.
      final schema = await verifier.schemaAt(1);
      final raw = schema.rawDatabase
        ..execute(
          'CREATE INDEX cached_messages_updated ON cached_messages (body)',
        )
        ..execute(
          "INSERT INTO cached_messages VALUES ('c', 1, 's', 1, 1, 0, 'b')",
        );
      final dropped = <(int, int, Object?)>[];
      final cache = DriftMessageCache(
        NativeDatabase.opened(raw),
        onDropped: (from, to, error, _) => dropped.add((from, to, error)),
      );
      addTearDown(cache.close);

      expect(
        (await cache.read(const CachedChatId('c'), 0, 63)).messages,
        isEmpty,
      );
      expect(dropped, hasLength(1));
      expect(dropped.single.$1, 1);
      expect(dropped.single.$3, isNotNull);
    });
  });
}
