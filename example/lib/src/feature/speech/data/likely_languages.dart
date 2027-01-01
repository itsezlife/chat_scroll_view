import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:mpx_core/mpx_core.dart' show SoundPlatform, SpokenLanguage;
import 'package:mpx_speech/mpx_speech.dart' show SpeechCandidates;

/// The languages the user is likely to speak, from what this device says.
///
/// What the keyboards tell stays here: they are asked for live speech alone,
/// which this device hears itself, and never for a recording, which a server
/// may hear.
final class LikelyLanguages {
  /// Likely by [keyboards], and by what [app] gives: the app's own language
  /// before the system's.
  ///
  /// A browser of [platform] knows no keyboards and gives its own languages in
  /// their place, which are the app's then.
  const LikelyLanguages({
    required SoundPlatform platform,
    required ValueListenable<List<Locale>> keyboards,
    required Iterable<Locale> Function() app,
  }) : _platform = platform,
       _keyboards = keyboards,
       _app = app;

  final SoundPlatform _platform;
  final ValueListenable<List<Locale>> _keyboards;
  final Iterable<Locale> Function() _app;

  /// Those of who speaks now, likeliest first.
  List<SpokenLanguage> get ofSpeaker {
    final keyboards = _spoken(_keyboards.value);
    return switch (_platform) {
      SoundPlatform.web => SpeechCandidates.of(
        app: [...keyboards, ..._spoken(_app())],
      ),
      SoundPlatform.android || SoundPlatform.ios || SoundPlatform.desktop =>
        SpeechCandidates.of(keyboards: keyboards, app: _spoken(_app())),
    };
  }

  /// Those of a recording, whoever spoke it.
  List<SpokenLanguage> get ofRecording =>
      SpeechCandidates.of(app: _spoken(_app()));

  static List<SpokenLanguage> _spoken(Iterable<Locale> locales) => [
    for (final locale in locales) SpokenLanguage(locale.toLanguageTag()),
  ];
}
