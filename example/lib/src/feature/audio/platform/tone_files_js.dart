import 'package:chat_scroll_view_example/src/feature/audio/data/tone_ports.dart';

/// The web hook: a page keeps no tones, and its rules take none.
ToneFiles $toneFiles() => const _NoToneFiles();

final class _NoToneFiles implements ToneFiles {
  const _NoToneFiles();

  @override
  Future<void> keep(Uri from, String name) =>
      Future.error(UnsupportedError('A page keeps no tones'));

  @override
  Future<Uri?> find(String name) async => null;

  @override
  Future<void> drop(String name) async {}
}
