/// What the user likely speaks, for live speech and for a recording.
///
/// **Seam:** `LikelyLanguages` over made-up keyboards.
library;

import 'dart:ui';

import 'package:chat_scroll_view_example/src/feature/speech/data/likely_languages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

void main() {
  late FakeKeyboardLanguages keyboards;
  setUp(
    () => keyboards = FakeKeyboardLanguages(const [
      Locale('de', 'DE'),
      Locale('uz'),
    ]),
  );
  tearDown(() => keyboards.dispose());

  LikelyLanguages on(SoundPlatform platform) => LikelyLanguages(
    platform: platform,
    keyboards: keyboards,
    app: () => const [Locale('ru'), Locale('en', 'US')],
  );

  List<String> tags(List<SpokenLanguage> languages) => [
    for (final language in languages) language.base.tag,
  ];

  for (final platform in SoundPlatform.values) {
    test('${platform.name}: the keyboards come first for who speaks now, and '
        'say nothing of a recording', () {
      final likely = on(platform);
      expect(tags(likely.ofSpeaker), ['de', 'uz', 'ru', 'en']);
      expect(tags(likely.ofRecording), ['ru', 'en']);
      keyboards.switchTo(const Locale('uz'));
      expect(tags(likely.ofSpeaker).first, 'uz');
    });
  }
}
