import 'package:chat_ui/src/record/record_live_text_policy.dart';
import 'package:chat_ui/src/record/skin/record_transcript.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// What is said of a recording that is written down, in the host's strings:
/// a host tells a refused dictation (`RecordRefusal$Speech`) in the same words
/// as the field does.
@immutable
final class RecordSpeechWords {
  /// Words of [record], with the languages named by [media].
  const RecordSpeechWords({required this.record, required this.media});

  /// The words of the strings above [context].
  RecordSpeechWords.of(BuildContext context)
    : record = ChromeStringsScope.recordOf(context),
      media = ChromeStringsScope.mediaOf(context);

  /// What a recording says.
  final RecordStrings record;

  /// The names of the languages.
  final MediaStrings media;

  /// The name of [language], as it stands in a sentence; its tag where the
  /// host has none.
  String nameOf(SpokenLanguage language) =>
      media.languageName?.call(language.tag) ?? language.tag;

  /// The same where it stands by itself, with a capital.
  String titleOf(SpokenLanguage language) {
    final name = nameOf(language);
    final first = name.characters.firstOrNull;
    return first == null
        ? name
        : first.toUpperCase() + name.substring(first.length);
  }

  /// Why nothing is written down.
  String failure(SpeechFailure reason) {
    final speech = record.speech;
    if (speech == null) return record.noWords;
    String? name(SpokenLanguage? language) =>
        language == null ? null : nameOf(language);
    return switch (reason) {
      SpeechFailure$NoSpeech() => record.noWords,
      SpeechFailure$NoModel(fetchFailed: true) => speech.downloadFailed,
      SpeechFailure$NoModel(:final language) => speech.noModel(name(language)),
      SpeechFailure$LanguageUnknown() => speech.languageUnknown,
      SpeechFailure$LanguageNotSupported(:final language) =>
        speech.languageNotSupported(name(language)),
      SpeechFailure$TooLong() => speech.tooLong,
      SpeechFailure$Unavailable() ||
      SpeechFailure$SoundNotSupported() ||
      SpeechFailure$Unreachable() ||
      SpeechFailure$TooMany() ||
      SpeechFailure$Failed() => speech.failed,
    };
  }

  /// What [note] says in place of the words, a download told as [download].
  String note(
    RecordTranscriptNote note, {
    RecordDownloadForm download = RecordDownloadForm.megabytes,
  }) {
    final speech = record.speech;
    return switch (note) {
      RecordTranscriptNote$Downloading(download: final it)
          when speech != null =>
        switch (download) {
          RecordDownloadForm.percent => speech.downloadingShare(
            (it.share * 100).floor(),
          ),
          RecordDownloadForm.megabytes ||
          RecordDownloadForm.hidden => speech.downloading(
            it.received ~/ _megabyte,
            (it.total / _megabyte).ceil(),
          ),
        },
      RecordTranscriptNote$NeedsModel(:final language) when speech != null =>
        speech.modelMissing(nameOf(language)),
      RecordTranscriptNote$LastWords() when speech != null => speech.lastWords,
      RecordTranscriptNote$NoWords() => record.noWords,
      RecordTranscriptNote$Failed(:final reason) => failure(reason),
      RecordTranscriptNote$Listening() ||
      RecordTranscriptNote$Downloading() ||
      RecordTranscriptNote$NeedsModel() ||
      RecordTranscriptNote$LastWords() => record.listening,
    };
  }

  static const int _megabyte = 1000000;
}
