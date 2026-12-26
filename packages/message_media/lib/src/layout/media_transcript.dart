import 'dart:ui' show Rect;

import 'package:chrome_foundation/chrome_foundation.dart' show MediaStrings;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What stands in the place of an open transcript.
@immutable
sealed class MediaTranscriptText {
  /// What was heard: [text], whole or so far, with when its [words] are
  /// said where that is known.
  const factory MediaTranscriptText.heard(
    String text, {
    List<TranscribedWord> words,
  }) = MediaTranscriptText$Heard;

  /// Nothing was recognised.
  const factory MediaTranscriptText.nothing() = MediaTranscriptText$Nothing;

  /// It could not be made, because of [reason].
  const factory MediaTranscriptText.failed(TranscriptionFailure reason) =
      MediaTranscriptText$Failed;

  const MediaTranscriptText._();

  /// Whether it is a notice of the app's rather than words of the message:
  /// it is not selected and not copied.
  bool get isNotice;

  /// What is shown, in the words of [strings]; null when there is nothing to
  /// show.
  String? shownIn(MediaStrings strings);
}

/// [MediaTranscriptText.heard].
final class MediaTranscriptText$Heard extends MediaTranscriptText {
  /// See [MediaTranscriptText.heard].
  const MediaTranscriptText$Heard(this.text, {this.words = const []})
    : super._();

  /// The words, as the recogniser or the host wrote them.
  final String text;

  /// When each is said, or empty.
  final List<TranscribedWord> words;

  @override
  bool get isNotice => false;

  @override
  String? shownIn(MediaStrings strings) => text.isEmpty ? null : text;

  @override
  bool operator ==(Object other) =>
      other is MediaTranscriptText$Heard &&
      other.text == text &&
      listEquals(other.words, words);

  @override
  int get hashCode => Object.hash(text, Object.hashAll(words));

  // The words are user content: they stay out of logs.
  @override
  String toString() => 'MediaTranscriptText.heard(${text.length} long)';
}

/// [MediaTranscriptText.nothing].
final class MediaTranscriptText$Nothing extends MediaTranscriptText {
  /// See [MediaTranscriptText.nothing].
  const MediaTranscriptText$Nothing() : super._();

  @override
  bool get isNotice => true;

  @override
  String? shownIn(MediaStrings strings) => strings.transcriptEmpty;

  @override
  bool operator ==(Object other) => other is MediaTranscriptText$Nothing;

  @override
  int get hashCode => (MediaTranscriptText$Nothing).hashCode;

  @override
  String toString() => 'MediaTranscriptText.nothing';
}

/// [MediaTranscriptText.failed].
final class MediaTranscriptText$Failed extends MediaTranscriptText {
  /// See [MediaTranscriptText.failed].
  const MediaTranscriptText$Failed(this.reason) : super._();

  /// Why.
  final TranscriptionFailure reason;

  @override
  bool get isNotice => true;

  @override
  String? shownIn(MediaStrings strings) => switch (reason) {
    TranscriptionFailure.tooLong =>
      strings.transcriptTooLong ?? strings.transcriptFailed,
    _ => strings.transcriptFailed,
  };

  @override
  bool operator ==(Object other) =>
      other is MediaTranscriptText$Failed && other.reason == reason;

  @override
  int get hashCode => Object.hash(MediaTranscriptText$Failed, reason);

  @override
  String toString() => 'MediaTranscriptText.failed(${reason.name})';
}

/// The transcribe button of one item and what it opened: what the layout
/// and the row read of a transcript.
///
/// `MediaTranscripts` makes it from the host's transcription; a host with
/// states of its own makes it itself. An item with none has no button.
@immutable
final class MediaTranscript {
  /// A button that is [isLocked] or not, at work or not, with [text] open.
  const MediaTranscript({
    this.isLocked = false,
    this.isLoading = false,
    this.text,
  });

  /// Whether the button wears a lock.
  final bool isLocked;

  /// Whether the transcript is being made.
  final bool isLoading;

  /// What is open, or null while the transcript is closed.
  final MediaTranscriptText? text;

  /// Whether the transcript is open.
  bool get isOpen => text != null;

  /// What the message's Copy takes of it, or null for nothing: words that
  /// were heard and are open.
  String? get copied => switch (text) {
    MediaTranscriptText$Heard(:final text) when text.isNotEmpty => text,
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is MediaTranscript &&
      other.isLocked == isLocked &&
      other.isLoading == isLoading &&
      other.text == text;

  @override
  int get hashCode => Object.hash(isLocked, isLoading, text);

  @override
  String toString() =>
      'MediaTranscript(locked: $isLocked, loading: $isLoading, $text)';
}

/// Where an open transcript's text was laid out.
@immutable
final class MediaTranscriptBox {
  /// Text at [rect], which [keepsTop] or not.
  const MediaTranscriptBox({required this.rect, this.keepsTop = false});

  /// The text's box, in layout coordinates: as wide as the row lets it be,
  /// as high as its lines.
  final Rect rect;

  /// Whether the row's top stays where it is as the text opens
  /// (`MediaTranscriptLook.keepsTop`).
  final bool keepsTop;

  @override
  bool operator ==(Object other) =>
      other is MediaTranscriptBox &&
      other.rect == rect &&
      other.keepsTop == keepsTop;

  @override
  int get hashCode => Object.hash(rect, keepsTop);

  @override
  String toString() => 'MediaTranscriptBox($rect, keepsTop: $keepsTop)';
}
