import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  SyncStoreContract.run(
    FakeSyncStore.new,
    refuseWrites: (store) =>
        (store as FakeSyncStore).failure = Exception('refused'),
  );

  group('FakeSyncStore', () {
    final state = SyncState(pts: 1, date: DateTime.utc(2026));

    test(
      'fails every call with the given exception, changing nothing',
      () async {
        final store = FakeSyncStore();
        final down = Exception('storage down');
        store.failure = down;

        await expectLater(store.readState(), throwsA(down));
        await expectLater(store.readChats(), throwsA(down));
        await expectLater(
          store.apply(SyncApplication(state: state)),
          throwsA(down),
        );
        await expectLater(store.reset(), throwsA(down));

        store.failure = null;
        expect(await store.readState(), isNull);
        expect(store.applied, isEmpty);
      },
    );

    test('records each application committed', () async {
      final store = FakeSyncStore();
      final application = SyncApplication(state: state);

      await store.apply(application);

      expect(store.applied, [same(application)]);
    });

    test('holds a write at its gate until released', () async {
      final store = FakeSyncStore()..gate.pause();
      var done = false;

      final write = store
          .apply(SyncApplication(state: state))
          .then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      expect(await store.readState(), isNull);

      store.gate.resume();
      await write;
      expect(await store.readState(), state);
    });

    test('writes through the message cache it was given', () async {
      final cache = FakeMessageCache();
      final store = FakeSyncStore(messages: cache);
      const chat = CachedChatId('chat');
      final message = CachedMessage(
        id: 1,
        sender: 's',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        body: 'b',
      );

      await store.apply(
        SyncApplication(
          state: state,
          puts: {
            chat: [message],
          },
        ),
      );

      expect(identical(store.messages, cache), isTrue);
      expect((await cache.read(chat, 0, 9)).messages, [message]);
    });
  });
}
