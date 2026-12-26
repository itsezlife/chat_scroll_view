/// What the player remembers over a restart, read behind the first frame.
///
/// **Seam:** `PlaybackMemory` over a key-value store.
library;

import 'package:chat_scroll_view_example/src/feature/audio/data/playback_memory.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

void main() {
  const long = PlaybackItemKey('chat', '1.0');
  const other = PlaybackItemKey('chat', '2.0');

  late FakeKeyValueStore storage;
  setUp(() => storage = FakeKeyValueStore());

  Future<PlaybackMemory> read() async {
    final memory = PlaybackMemory();
    await memory.load(storage);
    return memory;
  }

  PlaybackStoreContract.run(
    read,
    reopen: (_) async {
      await pumpEventQueue();
      return read();
    },
  );

  test('before it is read nothing is remembered; after it everything is, and '
      'what was kept meanwhile wins', () async {
    (await read())
      ..keepSpeed(PlaybackSlotKind.voice, const PlaybackKeptSpeed(1.5))
      ..keepPosition(long, const Duration(minutes: 12))
      ..keepPosition(other, const Duration(minutes: 3));
    await pumpEventQueue();

    final memory = PlaybackMemory();
    expect(memory.speedOf(PlaybackSlotKind.voice), isNull);
    expect(memory.positionOf(long), isNull);
    memory
      ..keepPosition(long, const Duration(minutes: 14))
      ..forgetPosition(other);
    await memory.load(storage);

    expect(memory.speedOf(PlaybackSlotKind.voice)?.speed, 1.5);
    expect(memory.positionOf(long), const Duration(minutes: 14));
    expect(memory.positionOf(other), isNull);
  });

  test('a storage that cannot be read leaves what this run kept', () async {
    final memory = PlaybackMemory();
    memory.keepPosition(long, const Duration(minutes: 14));

    await memory.load(storage..failure = Exception('no storage'));

    expect(memory.positionOf(long), const Duration(minutes: 14));
  });
}
