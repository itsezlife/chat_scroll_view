import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/record_round_style.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// One of the two handles of a trim line.
enum RecordTrimHandle {
  /// Where the kept part begins.
  start,

  /// Where it ends.
  end,
}

/// The arithmetic of a trim line: where its handles are and what a finger on
/// one of them keeps. No widget.
///
/// Time runs from left to right, whatever way the text runs.
@immutable
final class RecordTrimLine {
  /// The line [width] wide of a take as long as [duration], of which [trim] is
  /// kept, or all of it.
  const RecordTrimLine({
    required this.width,
    required this.duration,
    required this.spec,
    this.trim,
  });

  /// How wide the line is.
  final double width;

  /// How long the whole take is.
  final Duration duration;

  /// The kept part; null for all of it.
  final RecordTrim? trim;

  /// The look.
  final RecordTrimSpec spec;

  /// Whether there is anything to cut: a take no longer than the shortest part
  /// is kept whole.
  bool get canTrim => duration > spec.shortest && _room > 0;

  double get _room => width - 2 * spec.inset;

  /// Where the kept part begins.
  Duration get start => trim?.start ?? Duration.zero;

  /// Where it ends.
  Duration get end => trim?.end ?? duration;

  /// The place of [time] on the line.
  double xOf(Duration time) => duration <= Duration.zero
      ? spec.inset
      : spec.inset + _room * time.inMicroseconds / duration.inMicroseconds;

  /// The time at [x], within the take.
  Duration timeAt(double x) => _room <= 0
      ? Duration.zero
      : duration * ((x - spec.inset) / _room).clamp(0.0, 1.0);

  /// The place of [handle].
  double placeOf(RecordTrimHandle handle) => xOf(switch (handle) {
    RecordTrimHandle.start => start,
    RecordTrimHandle.end => end,
  });

  /// The handle a finger at [x] takes, the nearer one of two; null for
  /// neither.
  RecordTrimHandle? handleAt(double x) {
    if (!canTrim) return null;
    final toStart = (x - placeOf(RecordTrimHandle.start)).abs();
    final toEnd = (x - placeOf(RecordTrimHandle.end)).abs();
    if (math.min(toStart, toEnd) > spec.grab) return null;
    return toStart <= toEnd ? RecordTrimHandle.start : RecordTrimHandle.end;
  }

  /// What is kept with [handle] at [time]: never less than the shortest part.
  /// Null for the whole take.
  RecordTrim? moved(RecordTrimHandle handle, Duration time) {
    if (!canTrim) return trim;
    Duration within(Duration time, Duration low, Duration high) =>
        time < low ? low : (time > high ? high : time);
    final (start, end) = switch (handle) {
      RecordTrimHandle.start => (
        within(time, Duration.zero, this.end - spec.shortest),
        this.end,
      ),
      RecordTrimHandle.end => (
        this.start,
        within(time, this.start + spec.shortest, duration),
      ),
    };
    return start <= Duration.zero && end >= duration
        ? null
        : RecordTrim(start, end);
  }
}
