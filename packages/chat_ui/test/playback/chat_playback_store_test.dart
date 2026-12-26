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

  Future<ChatPlaybackStore> load({int maxPositions = 100}) =>
      ChatPlaybackStore.load(
        storage,
        namespace: 'player',
        maxPositions: maxPositions,
      );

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
