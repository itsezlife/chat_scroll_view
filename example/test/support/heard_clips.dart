import 'package:mpx_core/mpx_core.dart';

/// What a recogniser on this device hears, in the words of a test.
abstract final class HeardClips {
  /// The whole of it is [text], its words a second each.
  static ClipHearing heard(String text) => ClipHearing.heard(
    HeardClip(
      text: timed(text),
      language: const SpokenLanguage('en'),
      writer: const SpeechWriter(place: SpeechPlace.device, name: 'fake'),
    ),
  );

  /// It starts with [text].
  static ClipHearing hearing(String text) => ClipHearing.hearing(timed(text));

  /// [text], a second for each word.
  static SpokenText timed(String text) => SpokenText([
    for (final (index, word) in text.split(' ').indexed)
      SpokenWord(
        index == 0 ? word : ' $word',
        start: Duration(seconds: index),
        end: Duration(seconds: index + 1),
      ),
  ]);
}
