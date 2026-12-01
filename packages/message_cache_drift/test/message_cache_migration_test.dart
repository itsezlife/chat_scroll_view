import 'dart:io';

import 'package:content_model/content_model.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:message_cache_drift/message_cache_drift.dart';
import 'package:test/test.dart';

import 'support/message_extras.drift.dart';
import 'support/test_database.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  late File file;

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('message_cache_');
    addTearDown(() => dir.delete(recursive: true));
    file = File('${dir.path}/app.sqlite');
    // Version 1 of the host's database: a cached message, and a row of the
    // host's own table.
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

  test('a step of the cache that succeeds keeps its rows', () async {
    final dropped = <Object?>[];
    final database = await upgrade((m, from, to) async {
      final messages = MessageCacheMigration(
        m,
        onDropped: (_, _, error, _) => dropped.add(error),
      );
      await messages.step(
        () => m.database.customStatement(
          'CREATE INDEX cached_messages_sender ON cached_messages (sender)',
        ),
      );
      await messages.finish(from, to);
    });

    expect(await cachedIds(database), [1]);
    expect(dropped, isEmpty);
  });

  test('a step of the cache that fails drops the cache\'s tables, makes them '
      'anew and keeps the host\'s', () async {
    final dropped = <(int, int, Object?)>[];
    final database = await upgrade((m, from, to) async {
      final messages = MessageCacheMigration(
        m,
        onDropped: (from, to, error, _) => dropped.add((from, to, error)),
      );
      await m.database.transaction(() async {
        await messages.step(() async {
          await m.database.customStatement(
            "UPDATE cached_messages SET body = 'half done'",
          );
          throw StateError('the step broke');
        });
        // A step of the host's own table after it still runs.
        await m.database.customStatement(
          "UPDATE message_extras SET note = 'migrated'",
        );
        await messages.finish(from, to);
      });
    });

    expect(await cachedIds(database), isEmpty);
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
        final messages = MessageCacheMigration(
          m,
          onDropped: (_, _, error, _) => dropped.add(error ?? 'none'),
        )..rebuild();
        await messages.finish(from, to);
      });

      expect(await cachedIds(database), isEmpty);
      expect(dropped, ['none']);
      expect(await database.select(database.messageExtras).get(), hasLength(1));
    },
  );

  test('a step of the host\'s own table that fails surfaces', () async {
    final database = TestDatabase(
      NativeDatabase(file),
      schemaVersion: 2,
      onUpgrade: (m, from, to) async {
        final messages = MessageCacheMigration(m);
        await m.database.transaction(() async {
          await m.database.customStatement('ALTER TABLE nowhere ADD x INT');
          await messages.finish(from, to);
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
