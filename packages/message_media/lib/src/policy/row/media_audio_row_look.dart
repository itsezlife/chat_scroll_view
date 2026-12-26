import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:message_media/src/policy/media_file_stack_policy.dart';
import 'package:message_media/src/policy/media_file_text.dart';

/// The geometry, type and cover of an audio row; what is null is the file
/// row's own (`MediaFileStackPolicy`), so an audio item stands in a stack of
/// files as one of them.
@immutable
final class MediaAudioRowLook {
  /// A look of the given parts.
  const MediaAudioRowLook({
    this.metrics,
    this.groupedMetrics,
    this.text,
    this.timeSize,
    this.minWidth,
    this.timeGrowth,
    this.nameMaxLines = 1,
    this.elidesMiddle = true,
    this.coverScrim = const Color(0x4D000000),
  });

  /// Where the row's parts are; its `linkTop` is the top of the time line,
  /// where the row has one. Null is the file row's without a thumbnail.
  final MediaFileRowMetrics? metrics;

  /// [metrics] in a stack of two or more; null is [metrics], or the file
  /// row's where that is null too.
  final MediaFileRowMetrics? groupedMetrics;

  /// The type of the name and the info line; null is the file row's.
  final MediaFileText? text;

  /// The time line's font size; null is the info line's.
  final double? timeSize;

  /// The least width of a track alone in its message, where there is room:
  /// it widens to its text and caption. Null is the file stack's width rule.
  final double? minWidth;

  /// How the last row grows for the message's time; null is the file row's.
  final MediaFileTimeGrowth? timeGrowth;

  /// The most lines of the name.
  final int nameMaxLines;

  /// Whether a long name is cut in its middle rather than at its end.
  final bool elidesMiddle;

  /// What darkens a cover under the control's icon.
  final Color coverScrim;

  /// This look with some parts replaced.
  MediaAudioRowLook copyWith({
    MediaFileRowMetrics? metrics,
    MediaFileRowMetrics? groupedMetrics,
    MediaFileText? text,
    double? timeSize,
    double? minWidth,
    MediaFileTimeGrowth? timeGrowth,
    int? nameMaxLines,
    bool? elidesMiddle,
    Color? coverScrim,
  }) => MediaAudioRowLook(
    metrics: metrics ?? this.metrics,
    groupedMetrics: groupedMetrics ?? this.groupedMetrics,
    text: text ?? this.text,
    timeSize: timeSize ?? this.timeSize,
    minWidth: minWidth ?? this.minWidth,
    timeGrowth: timeGrowth ?? this.timeGrowth,
    nameMaxLines: nameMaxLines ?? this.nameMaxLines,
    elidesMiddle: elidesMiddle ?? this.elidesMiddle,
    coverScrim: coverScrim ?? this.coverScrim,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaAudioRowLook &&
      other.metrics == metrics &&
      other.groupedMetrics == groupedMetrics &&
      other.text == text &&
      other.timeSize == timeSize &&
      other.minWidth == minWidth &&
      other.timeGrowth == timeGrowth &&
      other.nameMaxLines == nameMaxLines &&
      other.elidesMiddle == elidesMiddle &&
      other.coverScrim == coverScrim;

  @override
  int get hashCode => Object.hash(
    metrics,
    groupedMetrics,
    text,
    timeSize,
    minWidth,
    timeGrowth,
    nameMaxLines,
    elidesMiddle,
    coverScrim,
  );
}

/// The host's words for a track that does not say what it is.
@immutable
final class MediaAudioWords {
  /// The given words; without one the row says what it knows: the file's
  /// name or kind for the title, the size for the performer.
  const MediaAudioWords({this.unknownTitle, this.unknownPerformer});

  /// For a track without a title and a file name.
  final String? unknownTitle;

  /// For a track without a performer.
  final String? unknownPerformer;

  @override
  bool operator ==(Object other) =>
      other is MediaAudioWords &&
      other.unknownTitle == unknownTitle &&
      other.unknownPerformer == unknownPerformer;

  @override
  int get hashCode => Object.hash(unknownTitle, unknownPerformer);
}
