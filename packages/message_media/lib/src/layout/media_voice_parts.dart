import 'dart:ui';

import 'package:message_media/src/policy/row/media_voice_row_look.dart';
import 'package:meta/meta.dart';

/// Where the parts only a voice row has are, in the row's own coordinates;
/// the control, the clock and what answers a seek are the `MediaFileRow`'s.
@immutable
final class MediaVoiceParts {
  /// Parts at the given rects.
  const MediaVoiceParts({
    required this.waveform,
    required this.clock,
    required this.mark,
    this.once = false,
    this.speed,
    this.transcriptButton,
  });

  /// The waveform's bars.
  final Rect waveform;

  /// The time line, as wide as its widest text.
  final Rect clock;

  /// The mark of an item nobody heard yet.
  final MediaUnlistenedDot mark;

  /// Whether the item is heard once, so its control has the mark of it.
  final bool once;

  /// The speed button, or null for none.
  final Rect? speed;

  /// The transcribe button, or null for none.
  final Rect? transcriptButton;

  /// Where [mark] is after a time [clockWidth] wide.
  Rect dotAt(double clockWidth) => Rect.fromCircle(
    center: Offset(
      clock.left + clockWidth + mark.gap + mark.diameter / 2,
      clock.center.dy + mark.drop,
    ),
    radius: mark.diameter / 2,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaVoiceParts &&
      other.waveform == waveform &&
      other.clock == clock &&
      other.mark == mark &&
      other.once == once &&
      other.speed == speed &&
      other.transcriptButton == transcriptButton;

  @override
  int get hashCode =>
      Object.hash(waveform, clock, mark, once, speed, transcriptButton);
}
