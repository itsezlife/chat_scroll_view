/// The player's speeds and places in the host's key-value store.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

void main() {
  late FakeKeyValueStore storage;

  Future<ChatPlaybackStore> load({int maxPositions = 100}) async {
    final store = ChatPlaybackStore(
      namespace: 'player',
      maxPositions: maxPositions,
    );
    await store.load(storage);
    return store;
  }

  PlaybackItemKey key(int id) => PlaybackItemKey('chat', '$id');

  setUp(() => storage = FakeKeyValueStore());

  PlaybackStoreContract.run(load, reopen: (_) => load());

  test('places kept in one go are one write', () async {
    final store = await load();
    for (var i = 0; i < 5; i++) {
      store.keepPosition(key(i), Duration(seconds: i));
    }
    expect(storage.writeCount, 0);
    await pumpEventQueue();
    expect(storage.writeCount, 1);
  });

  test('a write that failed is made up for by the next', () async {
    final store = await load();
    storage.failure = Exception('full');
    store.keepPosition(key(1), const Duration(seconds: 1));
    await pumpEventQueue();
    expect(store.positionOf(key(1)), const Duration(seconds: 1));
    storage.failure = null;
    store.keepPosition(key(2), const Duration(seconds: 2));
    await pumpEventQueue();
    final next = await load();
    expect(next.positionOf(key(1)), const Duration(seconds: 1));
    expect(next.positionOf(key(2)), const Duration(seconds: 2));
  });

  test('before it is read nothing is remembered; after it everything is, and '
      'what was kept or forgotten meanwhile wins', () async {
    (await load())
      ..keepSpeed(PlaybackSlotKind.voice, const PlaybackKeptSpeed(1.5))
      ..keepPosition(key(1), const Duration(minutes: 12))
      ..keepPosition(key(2), const Duration(minutes: 3));
    await pumpEventQueue();

    final store = ChatPlaybackStore(namespace: 'player');
    expect(store.speedOf(PlaybackSlotKind.voice), isNull);
    expect(store.positionOf(key(1)), isNull);
    store
      ..keepPosition(key(1), const Duration(minutes: 14))
      ..forgetPosition(key(2));
    await store.load(storage);
    expect(store.speedOf(PlaybackSlotKind.voice)?.speed, 1.5);
    expect(store.positionOf(key(1)), const Duration(minutes: 14));
    expect(store.positionOf(key(2)), isNull);

    final next = await load();
    expect(next.positionOf(key(1)), const Duration(minutes: 14));
    expect(next.positionOf(key(2)), isNull);
  });

  test('a storage that cannot be read leaves what this run kept', () async {
    final store = ChatPlaybackStore(namespace: 'player')
      ..keepPosition(key(1), const Duration(minutes: 14));
    await store.load(storage..failure = Exception('no storage'));
    expect(store.positionOf(key(1)), const Duration(minutes: 14));
  });

  test('a write that failed is told', () async {
    final store = await load();
    final events = RecordingDiagnostics.install();
    final failure = storage.failure = Exception('full');
    store.keepPosition(key(1), const Duration(seconds: 1));
    await pumpEventQueue();
    expect([for (final event in events.events) event.error], [failure]);
  });

  test('the places kept longest ago make room', () async {
    final store = await load(maxPositions: 2);
    store
      ..keepPosition(key(1), const Duration(seconds: 1))
      ..keepPosition(key(2), const Duration(seconds: 2))
      ..keepPosition(key(1), const Duration(seconds: 3))
      ..keepPosition(key(3), const Duration(seconds: 4));
    expect(store.positionOf(key(1)), const Duration(seconds: 3));
    expect(store.positionOf(key(2)), isNull);
    expect(store.positionOf(key(3)), const Duration(seconds: 4));
  });

  test('a record it cannot read is as none', () async {
    for (final stored in const [
      StoredValue('not json', version: 1),
      StoredValue('{"speeds": 4, "positions": [{"at": "x"}]}', version: 1),
      StoredValue('{"speeds": {"voice": {"speed": 2}}}', version: 99),
    ]) {
      await storage.write('player', 'playback', stored);
      final store = await load();
      expect(store.speedOf(PlaybackSlotKind.voice), isNull);
      expect(store.positionOf(key(1)), isNull);
    }
  });
}
