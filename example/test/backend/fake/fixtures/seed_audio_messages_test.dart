/// The demo's messages that sound: voices, music and round videos, and the
/// bundled files behind them.
///
/// **Seam:** `SeedMediaMessages.all` as a chat of the in-process server has
/// it, and the files of `BundledAccount.seed` with the bundle.
library;

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_people.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const SeedPerson _ann = BundledPeople.ada;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<MediaItem> itemsOf(MediaItemKind kind) => [
    for (final (index, seed) in SeedMediaMessages.all.indexed)
      ...seed
          .toMessage(id: index, sender: _ann, time: DateTime(2026))
          .media
          .where((item) => item.kind == kind),
  ];

  test('a chat has voices with a waveform, music with its tags, and rounds, '
      'two of each at least, so that one goes on to the next', () {
    final voices = itemsOf(MediaItemKind.voice);
    final music = itemsOf(MediaItemKind.audio);
    final rounds = itemsOf(MediaItemKind.round);

    expect(voices.length, greaterThanOrEqualTo(2));
    expect(music.length, greaterThanOrEqualTo(2));
    expect(rounds.length, greaterThanOrEqualTo(2));
    for (final voice in voices) {
      expect(voice.descriptor.mimeType, 'audio/ogg');
      expect(voice.descriptor.duration, isNotNull);
      expect(
        (voice.audio as AudioDetails$Voice?)?.waveform.peaks,
        hasLength(Waveform.standardLength),
      );
    }
    for (final track in music) {
      expect((track.audio as AudioDetails$Track?)?.title, isNotEmpty);
    }
    for (final round in rounds) {
      final size = round.descriptor.size;
      expect(size?.width, size?.height);
    }
  });

  test('one voice can be played once only', () {
    expect(
      itemsOf(MediaItemKind.voice).where((item) => item.lifetime.isLimited),
      hasLength(1),
    );
  });

  test('every file is in the bundle, as large as its message says', () async {
    final files = {
      for (final file in BundledAccount.seed().files) file.key: file,
    };
    for (final kind in [
      MediaItemKind.voice,
      MediaItemKind.audio,
      MediaItemKind.round,
    ]) {
      for (final MediaItem(:descriptor) in itemsOf(kind)) {
        final file = files[descriptor.key];
        expect(file, isNotNull, reason: '${descriptor.key}');
        final bytes = await rootBundle.load(file!.assetPath);
        expect(bytes.lengthInBytes, descriptor.byteSize);
      }
    }
  });
}
