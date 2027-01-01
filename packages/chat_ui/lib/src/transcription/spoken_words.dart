import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart';

/// The media set's words of speech in the words of [Transcription].
abstract final class SpokenWords {
  /// When each word of [text] is said; none where the recogniser told no times.
  static List<TranscribedWord> wordsOf(SpokenText text) {
    if (!text.isTimed) return const [];
    final ranges = text.ranges;
    return List.unmodifiable([
      for (final (index, SpokenWord(start: from, end: to))
          in text.words.indexed)
        if (ranges[index] case (:final start, :final end) when end > start)
          TranscribedWord(start: start, end: end, from: from, to: to),
    ]);
  }

  /// [language] as a transcript names it.
  static TranscribedLanguage? languageOf(SpokenLanguage? language) =>
      switch (language) {
        SpokenLanguage(:final tag) => TranscribedLanguage(tag),
        null => null,
      };

  /// [language] as a recogniser is asked for it.
  static SpokenLanguage? spoken(TranscribedLanguage? language) =>
      switch (language) {
        TranscribedLanguage(:final tag) => SpokenLanguage(tag),
        null => null,
      };

  /// Why there is no transcript, and the language that is about.
  ///
  /// [SpeechFailure.noSpeech] is none of these: it is a transcript without a
  /// word.
  static ({TranscriptionFailure reason, TranscribedLanguage? language})
  failureOf(SpeechFailure failure) => switch (failure) {
    SpeechFailure$NoModel(:final language, :final fetchFailed) => (
      reason: fetchFailed
          ? TranscriptionFailure.downloadFailed
          : TranscriptionFailure.modelMissing,
      language: languageOf(language),
    ),
    SpeechFailure$LanguageNotSupported(:final language) => (
      reason: TranscriptionFailure.languageNotSupported,
      language: languageOf(language),
    ),
    SpeechFailure$LanguageUnknown() => _of(
      TranscriptionFailure.languageUnknown,
    ),
    SpeechFailure$TooLong() => _of(TranscriptionFailure.tooLong),
    SpeechFailure$Unreachable() => _of(TranscriptionFailure.unreachable),
    SpeechFailure$TooMany() => _of(TranscriptionFailure.tooMany),
    SpeechFailure$SoundNotSupported() => _of(TranscriptionFailure.mediaMissing),
    SpeechFailure$Unavailable() ||
    SpeechFailure$NoSpeech() ||
    SpeechFailure$Failed() => _of(TranscriptionFailure.other),
  };

  static ({TranscriptionFailure reason, TranscribedLanguage? language}) _of(
    TranscriptionFailure reason,
  ) => (reason: reason, language: null);
}
