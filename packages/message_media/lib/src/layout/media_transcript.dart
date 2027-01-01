import 'dart:math' as math;
import 'dart:ui' show Path, Rect, Size, TextDirection;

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

  /// Its model arrives: [received] of [total] bytes, for [language] once that
  /// is known.
  const factory MediaTranscriptText.downloading({
    required int received,
    required int total,
    TranscribedLanguage? language,
  }) = MediaTranscriptText$Downloading;

  /// It could not be made, because of [reason], which is about [language]
  /// where it names one.
  const factory MediaTranscriptText.failed(
    TranscriptionFailure reason, {
    TranscribedLanguage? language,
  }) = MediaTranscriptText$Failed;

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

/// [MediaTranscriptText.downloading].
final class MediaTranscriptText$Downloading extends MediaTranscriptText {
  /// See [MediaTranscriptText.downloading].
  const MediaTranscriptText$Downloading({
    required this.received,
    required this.total,
    this.language,
  }) : super._();

  /// The bytes that are here.
  final int received;

  /// The bytes there will be.
  final int total;

  /// The language it is for, or null.
  final TranscribedLanguage? language;

  @override
  bool get isNotice => true;

  @override
  String? shownIn(MediaStrings strings) => strings.transcriptDownloading?.call(
    _nameIn(strings, language),
    strings.size(received),
    strings.size(total),
  );

  @override
  bool operator ==(Object other) =>
      other is MediaTranscriptText$Downloading &&
      other.received == received &&
      other.total == total &&
      other.language == language;

  @override
  int get hashCode =>
      Object.hash(MediaTranscriptText$Downloading, received, total, language);

  @override
  String toString() =>
      'MediaTranscriptText.downloading($received of $total, $language)';
}

/// [MediaTranscriptText.failed].
final class MediaTranscriptText$Failed extends MediaTranscriptText {
  /// See [MediaTranscriptText.failed].
  const MediaTranscriptText$Failed(this.reason, {this.language}) : super._();

  /// Why.
  final TranscriptionFailure reason;

  /// The language the reason is about, or null.
  final TranscribedLanguage? language;

  @override
  bool get isNotice => true;

  @override
  String? shownIn(MediaStrings strings) =>
      switch (reason) {
        TranscriptionFailure.tooLong => strings.transcriptTooLong,
        TranscriptionFailure.modelMissing =>
          strings.transcriptModelMissing?.call(_nameIn(strings, language)),
        TranscriptionFailure.downloadFailed => strings.transcriptDownloadFailed,
        TranscriptionFailure.languageUnknown =>
          strings.transcriptLanguageUnknown,
        TranscriptionFailure.languageNotSupported =>
          strings.transcriptLanguageNotSupported?.call(
            _nameIn(strings, language),
          ),
        TranscriptionFailure.locked ||
        TranscriptionFailure.hidden ||
        TranscriptionFailure.unreachable ||
        TranscriptionFailure.tooMany ||
        TranscriptionFailure.mediaMissing ||
        TranscriptionFailure.other => null,
      } ??
      strings.transcriptFailed;

  @override
  bool operator ==(Object other) =>
      other is MediaTranscriptText$Failed &&
      other.reason == reason &&
      other.language == language;

  @override
  int get hashCode => Object.hash(MediaTranscriptText$Failed, reason, language);

  @override
  String toString() => 'MediaTranscriptText.failed(${reason.name}, $language)';
}

String? _nameIn(MediaStrings strings, TranscribedLanguage? language) =>
    switch (language) {
      TranscribedLanguage(:final tag) => strings.languageName?.call(tag),
      null => null,
    };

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
  /// Text at [rect] in a stack [across] wide that ends [below] it, which
  /// [keepsTop] or not.
  const MediaTranscriptBox({
    required this.rect,
    required this.across,
    required this.below,
    this.time,
    this.keepsTop = false,
  });

  /// The text's box, in layout coordinates: as wide as the row lets it be,
  /// as high as its lines.
  final Rect rect;

  /// The width of the stack the text is in.
  final double across;

  /// What the stack has under the text: its padding, and the line of the
  /// message's time when the last line has no room for it.
  final double below;

  /// The room at the end of the last line that is the message's time's, or
  /// null while the time is not on that line.
  final Size? time;

  /// Whether the row's top stays where it is as the text opens
  /// (`MediaTranscriptLook.keepsTop`).
  final bool keepsTop;

  /// How far the text is from [rect] while the stack is as wide as [stack], on
  /// its way to [across]: it keeps to the side the lines start on.
  double shiftIn(Rect stack, TextDirection direction) => switch (direction) {
    TextDirection.ltr => 0,
    TextDirection.rtl => stack.width - across,
  };

  /// What is seen of the text, in its own box, while the stack is at [stack],
  /// on its way to the size it is laid out for: the lines there is a bubble
  /// under, without the corner the message's time has, which moves with the
  /// bubble's. Null when all of it is seen.
  Path? shownIn(Rect stack, TextDirection direction) {
    final bottom = stack.bottom - below - rect.top;
    final width = rect.width - (across - stack.width);
    if (bottom >= rect.height && width >= rect.width) return null;
    // The end of the lines is the side the time is on.
    Rect lines(double top, double bottom, double width) {
      final end = math.max<double>(0, width);
      final low = math.max(top, bottom);
      return switch (direction) {
        TextDirection.ltr => Rect.fromLTRB(0, top, end, low),
        TextDirection.rtl => Rect.fromLTRB(
          rect.width - end,
          top,
          rect.width,
          low,
        ),
      };
    }

    final corner = time ?? Size.zero;
    final line = math.max<double>(0, bottom - corner.height);
    return Path()
      ..addRect(lines(0, line, width))
      ..addRect(lines(line, bottom, width - corner.width));
  }

  @override
  bool operator ==(Object other) =>
      other is MediaTranscriptBox &&
      other.rect == rect &&
      other.across == across &&
      other.below == below &&
      other.time == time &&
      other.keepsTop == keepsTop;

  @override
  int get hashCode => Object.hash(rect, across, below, time, keepsTop);

  @override
  String toString() => 'MediaTranscriptBox($rect, keepsTop: $keepsTop)';
}
