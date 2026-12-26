/// The bundle's voices, music and round videos as player sources: a file of
/// its bytes; everything else is asked elsewhere.
///
/// **Seam:** `BundledSoundSources` over a folder of the test.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/bundled_sound_sources.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory folder;
  late PlayerSourcesOf sourcesOf;
  final elsewhere = PlayerSource.local(Uri.file('/elsewhere'));

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('bundled-sounds-');
    addTearDown(() => folder.delete(recursive: true));
    final files = {for (final sound in BundledSounds.all) sound.key: sound};
    sourcesOf = BundledSoundSources(
      itemOf: (key) => files[key],
      folder: () => folder.path,
    ).route((_) => [elsewhere]);
  });

  test('a bundled sound plays from one local file of its bytes, with its '
      'type', () async {
    final key = BundledSounds.hello.key.mediaKey;

    final [source] = await sourcesOf(key);

    expect(source.kind, PlayerSourceKind.local);
    expect(source.mimeType, 'audio/ogg');
    final bundled = await rootBundle.load(BundledSounds.hello.assetPath);
    expect(
      await File.fromUri(source.request.url).readAsBytes(),
      bundled.buffer.asUint8List(),
    );
    expect(await sourcesOf(key), [source]);
  });

  test('what is not in the bundle is asked elsewhere', () async {
    expect(await sourcesOf(const ContentKey.document('other').mediaKey), [
      elsewhere,
    ]);
  });
}
