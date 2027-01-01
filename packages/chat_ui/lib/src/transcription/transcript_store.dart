import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show SpeechPlace;

/// What the host keeps of transcripts between launches, by the recording they
/// are of, so that a restart and a forwarded copy are not heard again.
///
/// Fake: `FakeTranscriptStore` in `testing.dart`, whose
/// `TranscriptStoreContract` a host's own is held to.
abstract interface class TranscriptStore {
  /// What is kept of the recording [key], or null. A store that has it in
  /// memory answers at once, and a row then shows it in its first frame.
  FutureOr<KeptTranscript?> read(ContentKey key);

  /// Keeps [transcript] of the recording [key], in place of an earlier one.
  Future<void> keep(ContentKey key, KeptTranscript transcript);
}

/// A transcript as it is kept: the text, its language and who wrote it.
@immutable
final class KeptTranscript {
  /// A transcript. One kept by an earlier build may lack all but its [text].
  const KeptTranscript(
    this.text, {
    this.words = const [],
    this.language,
    this.place,
    this.writer,
  });

  /// The text; empty when nothing is said in the recording.
  final String text;

  /// When its words are said; empty when that is not known.
  final List<TranscribedWord> words;

  /// The language it is in, where that is known.
  final TranscribedLanguage? language;

  /// Where it was written.
  final SpeechPlace? place;

  /// The model with its version, or the service.
  final String? writer;

  @override
  bool operator ==(Object other) =>
      other is KeptTranscript &&
      other.text == text &&
      listEquals(other.words, words) &&
      other.language == language &&
      other.place == place &&
      other.writer == writer;

  @override
  int get hashCode =>
      Object.hash(text, Object.hashAll(words), language, place, writer);

  // The text is user content: it stays out of logs.
  @override
  String toString() =>
      'KeptTranscript(${text.length} long, $language, ${place?.name}, $writer)';
}
