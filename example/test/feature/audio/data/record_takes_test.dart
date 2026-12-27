/// The recordings that wait to be sent, over a restart.
///
/// **Seam:** `RecordTakes` over a key-value store.
library;

import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/feature/audio/data/record_takes.dart';
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l/l.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

void main() {
  RecordTakeStoreContract.run(
    () => RecordTakes(
      storage: FakeKeyValueStore(),
      hasFile: (path) async => true,
    ),
    first: const CachedChatId('first'),
    second: const CachedChatId('second'),
  );

  const chat = CachedChatId('chat');
  const take = RecordedTake(
    path: '/recordings/1',
    kind: RecordKind.voice,
    duration: Duration(seconds: 4),
    waveform: [0, 7, 31],
  );

  test('a take comes back at the next launch, with its kind', () async {
    final storage = FakeKeyValueStore();
    RecordTakes takes() =>
        RecordTakes(storage: storage, hasFile: (path) async => true);
    await takes().write(chat, take);
    await takes().writeKind(chat, RecordKind.round);

    expect(await takes().read(chat), take);
    expect(await takes().readKind(chat), RecordKind.round);
  });

  test('a round video comes back with its first picture', () async {
    final storage = FakeKeyValueStore();
    RecordTakes takes() =>
        RecordTakes(storage: storage, hasFile: (path) async => true);
    final round = RecordedTake(
      path: '/recordings/2',
      kind: RecordKind.round,
      duration: const Duration(seconds: 4),
      cover: Uint8List.fromList(const [1, 2, 250]),
    );
    await takes().write(chat, round);
    expect((await takes().read(chat))?.cover, [1, 2, 250]);
  });

  test(
    'one whose file is gone, or that cannot be read, is not there',
    () async {
      final storage = FakeKeyValueStore();
      final kept = RecordTakes(
        storage: storage,
        hasFile: (path) async => false,
      );
      await kept.write(chat, take);
      expect(await kept.read(chat), isNull);

      final told = <String>[];
      final hears = l.listen((message) => told.add('${message.message}'));
      addTearDown(hears.cancel);
      final broken = RecordTakes(
        storage: FakeKeyValueStore()..failure = Exception('no storage'),
        hasFile: (path) async => true,
      );
      expect(await broken.read(chat), isNull);
      expect(await broken.readKind(chat), isNull);
      await broken.write(chat, take);
      expect(await broken.read(chat), take, reason: 'this run has it');
      await broken.delete(chat);
      expect(await broken.read(chat), isNull);
      await pumpEventQueue();
      expect(told, [
        for (final what in ['read', 'read', 'kept', 'forgotten'])
          contains('was not $what'),
      ]);
    },
  );
}
