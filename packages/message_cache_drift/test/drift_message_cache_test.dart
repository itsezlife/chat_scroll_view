import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:message_cache_drift/message_cache_drift.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  MessageCacheContract.run(
    () => DriftMessageCache(NativeDatabase.memory()),
    close: (cache) => (cache as DriftMessageCache).close(),
  );

  test('a write that breaks a rule leaves the cache as it was', () async {
    final cache = DriftMessageCache(NativeDatabase.memory());
    addTearDown(cache.close);
    const chat = CachedChatId('c');
    final kept = CachedMessage(
      id: 1,
      sender: 's',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      body: 'b',
    );
    await cache.write(chat, 0, 63, [kept]);

    await expectLater(
      cache.write(chat, 0, 63, [kept, kept]),
      throwsArgumentError,
    );

    final span = await cache.read(chat, 0, 63);
    expect(span.messages, [kept]);
    expect(span.complete, isTrue);
  });
}
