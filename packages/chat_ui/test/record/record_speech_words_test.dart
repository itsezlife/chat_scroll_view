/// What is said where nothing was written down, reason by reason.
///
/// **Seam:** `RecordSpeechWords` over the host's strings.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  const german = SpokenLanguage('de');
  const unknown = SpokenLanguage('xx');
  final strings = ChromeStringsPresets.english;
  final words = RecordSpeechWords(
    record: strings.record!,
    media: strings.media!,
  );
  final speech = strings.record!.speech!;

  for (final (reason, text) in [
    (const SpeechFailure.noSpeech(), 'No text recognized'),
    (
      const SpeechFailure.noModel(language: german),
      'Download German to see the words',
    ),
    (
      const SpeechFailure.noModel(language: german, fetchFailed: true),
      'Could not download the speech model',
    ),
    (const SpeechFailure.noModel(), 'Download a language to see the words'),
    (const SpeechFailure.languageUnknown(), speech.languageUnknown),
    (
      const SpeechFailure.languageNotSupported(unknown),
      speech.languageNotSupported('xx'),
    ),
    (const SpeechFailure.tooLong(), speech.tooLong),
    (const SpeechFailure.unavailable(), 'Could not write down the words'),
    (const SpeechFailure.soundNotSupported(), speech.failed),
    (const SpeechFailure.unreachable(), speech.failed),
    (const SpeechFailure.tooMany(), speech.failed),
    (const SpeechFailure.failed(), speech.failed),
  ]) {
    test('$reason', () => expect(words.failure(reason), text));
  }

  test('a language stands by itself with a capital, in every script', () {
    final russian = ChromeStringsPresets.russian;
    final words = RecordSpeechWords(
      record: russian.record!,
      media: russian.media!,
    );
    expect(words.nameOf(german), 'немецкий');
    expect(words.titleOf(german), 'Немецкий');
    expect(words.nameOf(unknown), 'xx');
  });
}
