import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  MessageCacheContract.run(FakeMessageCache.new);

  group('FakeMessageCache', () {
    const chat = CachedChatId('chat');
    final kept = CachedMessage(
      id: 1,
      sender: 'a',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      body: '{}',
    );
    late FakeMessageCache cache;

    setUp(() async {
      cache = FakeMessageCache();
      await cache.write(chat, 0, 63, [kept]);
    });

    test(
      'fails every call with the given exception, changing nothing',
      () async {
        final down = Exception('storage down');
        cache.failure = down;

        await expectLater(cache.read(chat, 0, 63), throwsA(down));
        await expectLater(cache.write(chat, 0, 63, const []), throwsA(down));
        await expectLater(cache.delete(chat, [1]), throwsA(down));
        await expectLater(cache.clear(), throwsA(down));

        cache.failure = null;
        expect((await cache.read(chat, 0, 63)).messages, [kept]);
      },
    );

    test('reports the complete spans, merged', () async {
      await cache.write(chat, 64, 127, const []);
      await cache.write(chat, 256, 319, const []);

      expect(cache.completeSpansOf(chat), [
        (fromId: 0, toId: 127),
        (fromId: 256, toId: 319),
      ]);
    });
  });
}
