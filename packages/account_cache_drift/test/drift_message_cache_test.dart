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

  MessageCacheContract.run(() {
    final database = TestDatabase(NativeDatabase.memory());
    final cache = DriftMessageCache(database);
    databases[cache] = database;
    return cache;
  }, close: (cache) => databases[cache]!.close());

  CachedMessage message(int id, {DateTime? updatedAt}) => CachedMessage(
    id: id,
    sender: 's',
    createdAt: DateTime.utc(2026),
    updatedAt: updatedAt ?? DateTime.utc(2026),
    body: 'b$id',
  );

  late TestDatabase database;
  late DriftMessageCache cache;

  setUp(() {
    database = TestDatabase(NativeDatabase.memory());
    cache = DriftMessageCache(database);
  });
  tearDown(() => database.close());

  test('a write that breaks a rule leaves the cache as it was', () async {
    const chat = CachedChatId('c');
    final kept = message(1);
    await cache.write(chat, 0, 63, [kept]);

    await expectLater(
      cache.write(chat, 0, 63, [kept, kept]),
      throwsArgumentError,
    );

    final span = await cache.read(chat, 0, 63);
    expect(span.messages, [kept]);
    expect(span.complete, isTrue);
  });

  test('reactions bytes that do not decode read as none, the message '
      'kept and the event told', () async {
    final diagnostics = RecordingDiagnostics.install();
    const chat = CachedChatId('c');
    final message = CachedMessage(
      id: 1,
      sender: 's',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      body: 'b',
    );
    await cache.write(chat, 0, 63, [message]);
    await database.customStatement(
      "UPDATE cached_messages SET reactions = x'00'",
    );

    expect((await cache.read(chat, 0, 63)).messages, [message]);
    expect(diagnostics.events, [
      isChatEvent(
        level: ChatEventLevel.warning,
        op: AccountCacheOp.reactionsUnreadable,
        correlation: const ChatCorrelation(chatId: 'c', scrollId: '1'),
        error: isFormatException,
      ),
    ]);
  });

  test('the tables are STRICT: a value of another type is refused', () async {
    await expectLater(
      database.customStatement(
        'INSERT INTO cached_messages VALUES '
        "('c', 'one', 's', 1, 1, 0, 'b', NULL, 0)",
      ),
      throwsA(isA<SqliteException>()),
    );
    await expectLater(
      database.customStatement(
        'INSERT INTO cached_messages VALUES '
        "('c', 1, 's', 1, 1, 0, 'b', NULL, 2)",
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('the host\'s own table beside the cache\'s is left alone by clear and '
      'clearChat', () async {
    const chat = CachedChatId('c');
    await cache.write(chat, 0, 63, [message(1)]);
    await database
        .into(database.messageExtras)
        .insert(
          MessageExtrasCompanion.insert(chatId: 'c', id: 1, note: 'pinned'),
        );

    await cache.clearChat(chat);
    await cache.clear();

    expect((await cache.read(chat, 0, 63)).messages, isEmpty);
    expect(await database.select(database.messageExtras).get(), [
      const ExtraRow(chatId: 'c', id: 1, note: 'pinned'),
    ]);
  });

  group('trim', () {
    test('clears whole chats, the least recently changed first, until the '
        'messages fit', () async {
      await cache.write(const CachedChatId('old'), 0, 63, [
        for (var id = 1; id <= 3; id++)
          message(id, updatedAt: DateTime.utc(2024)),
      ]);
      await cache.write(const CachedChatId('mid'), 0, 63, [
        for (var id = 1; id <= 3; id++)
          message(id, updatedAt: DateTime.utc(2025)),
      ]);
      await cache.write(const CachedChatId('new'), 0, 63, [
        for (var id = 1; id <= 3; id++)
          message(id, updatedAt: DateTime.utc(2026)),
      ]);

      await cache.trim(maxMessages: 6);

      expect(await cache.readChats(), unorderedEquals(['mid', 'new']));
      expect(
        (await cache.read(const CachedChatId('old'), 0, 63)).complete,
        isFalse,
      );
      expect(
        (await cache.read(const CachedChatId('mid'), 0, 63)).complete,
        isTrue,
      );
    });

    test('counts tombstones, and leaves a cache that fits as it is', () async {
      const chat = CachedChatId('c');
      await cache.write(chat, 0, 63, [message(1), message(2)]);
      await cache.delete(chat, [2]);

      await cache.trim(maxMessages: 2);
      expect(await cache.readChats(), [chat]);

      await cache.trim(maxMessages: 1);
      expect(await cache.readChats(), isEmpty);
    });
  });
}
