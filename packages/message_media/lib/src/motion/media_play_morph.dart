import 'dart:math' as math;
import 'dart:ui' show Offset, Path, PathOperation, Size;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// One outline of the half glyph a [MediaPlayMorph] draws twice, mirrored:
/// where its path stands at [time].
@immutable
final class MediaMorphKey {
  /// The outline [points] at [time]: a start, then three points a curve.
  const MediaMorphKey(this.time, this.points);

  /// When it stands, on the morph's own time.
  final double time;

  /// The points, two numbers each, in the glyph's units.
  final List<double> points;

  @override
  bool operator ==(Object other) =>
      other is MediaMorphKey &&
      other.time == time &&
      listEquals(other.points, points);

  @override
  int get hashCode => Object.hash(time, Object.hashAll(points));
}

/// What the play glyph is at one moment of its turn into the pause glyph or
/// back.
@immutable
final class MediaPlayMorphFrame {
  /// A frame turned by [degrees], moved [shift] to the right, its outline at
  /// [time].
  const MediaPlayMorphFrame({
    required this.degrees,
    required this.shift,
    required this.time,
  });

  /// How far the glyph is turned, clockwise.
  final double degrees;

  /// How far it stands right of the control's centre.
  final double shift;

  /// Which outline it has, on the keys' time.
  final double time;

  @override
  bool operator ==(Object other) =>
      other is MediaPlayMorphFrame &&
      other.degrees == degrees &&
      other.shift == shift &&
      other.time == time;

  @override
  int get hashCode => Object.hash(degrees, shift, time);

  @override
  String toString() => 'MediaPlayMorphFrame($degrees°, $shift, $time)';
}

/// The play glyph turning into the pause glyph: one path that changes its
/// shape while it turns a quarter round.
@immutable
final class MediaPlayMorph {
  /// A morph of the given parts.
  const MediaPlayMorph({
    this.duration = const Duration(milliseconds: 300),
    this.swap = const Duration(milliseconds: 220),
    this.span = 500,
    this.turn = 384,
    this.settle = 100,
    this.overshoot = 5,
    this.lead = 100,
    this.shift = 1,
    this.scale = 0.293,
    this.origin = const Offset(26, 28),
    this.keys = stockKeys,
  });

  /// The outlines of the default glyph.
  static const List<MediaMorphKey> stockKeys = [
    MediaMorphKey(166, [
      34.141, 16.042, 37.384, 17.921, 40.886, 20.001, 44.211, 21.965, //
      46.139, 23.104, 49.285, 24.729, 49.586, 25.917, //
      50.289, 28.687, 48.484, 30, 46.274, 30, //
      46.274, 30, 6, 30.021, 6, 30.021, //
      3.79, 30.021, 2.075, 30.023, 2, 26.021, //
      2, 26.021, 2.009, 3.417, 2.009, 3.417, //
      2.009, 0.417, 5.326, -0.58, 7.068, 0.417, //
      10.545, 2.406, 25.024, 10.761, 34.141, 16.042, //
    ]),
    MediaMorphKey(200, [
      37.843, 17.769, 41.143, 19.508, 44.131, 21.164, 47.429, 23.117, //
      48.542, 23.775, 49.623, 24.561, 49.761, 25.993, //
      50.074, 28.708, 48.557, 30, 46.347, 30, //
      46.347, 30, 6, 30.012, 6, 30.012, //
      3.79, 30.012, 2, 28.222, 2, 26.012, //
      2, 26.012, 2.009, 4.609, 2.009, 4.609, //
      2.009, 1.626, 5.276, 0.664, 7.074, 1.541, //
      10.608, 3.309, 28.488, 12.842, 37.843, 17.769, //
    ]),
    MediaMorphKey(217, [
      40.644, 18.756, 43.986, 20.389, 49.867, 23.108, 49.884, 25.534, //
      49.897, 27.154, 49.88, 24.441, 49.894, 26.059, //
      49.911, 28.733, 48.6, 30, 46.39, 30, //
      46.39, 30, 6, 30.013, 6, 30.013, //
      3.79, 30.013, 2, 28.223, 2, 26.013, //
      2, 26.013, 2.008, 5.52, 2.008, 5.52, //
      2.008, 2.55, 5.237, 1.614, 7.079, 2.401, //
      10.656, 4, 31.106, 14.097, 40.644, 18.756, //
    ]),
    MediaMorphKey(234, [
      43.782, 19.218, 47.117, 20.675, 50.075, 21.538, 50.041, 24.796, //
      50.022, 26.606, 50.038, 24.309, 50.039, 26.104, //
      50.038, 28.736, 48.663, 30, 46.453, 30, //
      46.453, 30, 6, 29.986, 6, 29.986, //
      3.79, 29.986, 2, 28.196, 2, 25.986, //
      2, 25.986, 2.008, 6.491, 2.008, 6.491, //
      2.008, 3.535, 5.196, 2.627, 7.085, 3.316, //
      10.708, 4.731, 33.992, 14.944, 43.782, 19.218, //
    ]),
    MediaMorphKey(267, [
      47.421, 16.941, 50.544, 18.191, 50.783, 19.91, 50.769, 22.706, //
      50.761, 24.484, 50.76, 23.953, 50.79, 26.073, //
      50.814, 27.835, 49.334, 30, 47.124, 30, //
      47.124, 30, 5, 30.01, 5, 30.01, //
      2.79, 30.01, 1, 28.22, 1, 26.01, //
      1, 26.01, 1.001, 10.823, 1.001, 10.823, //
      1.001, 8.218, 3.532, 6.895, 5.572, 7.26, //
      7.493, 8.01, 47.421, 16.941, 47.421, 16.941, //
    ]),
    MediaMorphKey(300, [
      47.641, 17.125, 50.641, 18.207, 51.09, 19.935, 51.078, 22.653, //
      51.07, 24.191, 51.062, 21.23, 51.088, 23.063, //
      51.109, 24.886, 49.587, 27, 47.377, 27, //
      47.377, 27, 5, 27.009, 5, 27.009, //
      2.79, 27.009, 1, 25.219, 1, 23.009, //
      1, 23.009, 0.983, 11.459, 0.983, 11.459, //
      0.983, 8.908, 3.414, 7.522, 5.476, 7.838, //
      7.138, 8.486, 47.641, 17.125, 47.641, 17.125, //
    ]),
    MediaMorphKey(383, [
      48, 7, 50.21, 7, 52, 8.79, 52, 11, //
      52, 19, 52, 19, 52, 19, //
      52, 21.21, 50.21, 23, 48, 23, //
      48, 23, 4, 23, 4, 23, //
      1.79, 23, 0, 21.21, 0, 19, //
      0, 19, 0, 11, 0, 11, //
      0, 8.79, 1.79, 7, 4, 7, //
      48, 7, 48, 7, 48, 7, //
    ]),
  ];

  /// How long the glyph takes from one to the other.
  final Duration duration;

  /// How long it takes to come in and to go when the control shows something
  /// else before or after (a download, a cancel).
  final Duration swap;

  /// The morph's own time from end to end.
  final double span;

  /// How much of [span] the turn takes, past its end by [overshoot].
  final double turn;

  /// How much of [span] it takes to come back from there.
  final double settle;

  /// How many degrees the turn goes too far.
  final double overshoot;

  /// How far ahead of the turn the outline is on the way to the pause glyph.
  final double lead;

  /// How far right of the centre the play glyph stands, so its weight is in
  /// the middle.
  final double shift;

  /// The size of one glyph unit on a 44 control.
  final double scale;

  /// The glyph's middle in its own units.
  final Offset origin;

  /// The outlines on the way, from the play glyph to the pause glyph.
  final List<MediaMorphKey> keys;

  /// The glyph at rest.
  MediaPlayMorphFrame restingAt({required bool pause}) => pause
      ? MediaPlayMorphFrame(degrees: 90, shift: 0, time: span)
      : MediaPlayMorphFrame(degrees: 0, shift: shift, time: 0);

  /// The glyph [t], 0 to 1, of the way to the pause glyph ([toPause]) or to
  /// the play glyph.
  ///
  /// | | Turn | Outline |
  /// | --- | --- | --- |
  /// | to pause | 0° to 95° in [turn], back to 90° in [settle] | its keys, [lead] ahead |
  /// | to play | 90° down to −5°, up to 0° in the last [settle] | its keys back |
  MediaPlayMorphFrame at(double t, {required bool toPause}) {
    if (t >= 1) return restingAt(pause: toPause);
    final share = toPause ? t : 1 - t;
    final time = span * share;
    final quarter = 90 + overshoot;
    const ease = Curves.easeInOut;
    final double degrees;
    if (toPause) {
      degrees = switch (time) {
        _ when time < turn => quarter * ease.transform(time / turn),
        _ when time < turn + settle =>
          quarter - overshoot * ease.transform((time - turn) / settle),
        _ => 90,
      };
    } else {
      degrees = switch (time) {
        _ when time < settle => -overshoot * ease.transform(time / settle),
        _ when time < turn + settle =>
          -overshoot + quarter * ease.transform((time - settle) / turn),
        _ => 90,
      };
    }
    return MediaPlayMorphFrame(
      degrees: degrees,
      shift: shift * (1 - share),
      time: toPause ? time + lead : time,
    );
  }

  /// Half of the glyph at [time], around the origin on a 44 control; the
  /// other half is its mirror over the horizontal.
  Path outlineAt(double time) {
    var before = keys.first;
    var after = keys.last;
    for (final key in keys) {
      if (key.time <= time) before = key;
    }
    for (final key in keys.reversed) {
      if (key.time >= time) after = key;
    }
    final t = after.time <= before.time
        ? (time >= before.time ? 0.0 : 1.0)
        : (time - before.time) / (after.time - before.time);
    double at(int index) {
      final raw =
          before.points[index] +
          (after.points[index] - before.points[index]) * t;
      return (raw - (index.isEven ? origin.dx : origin.dy)) * scale;
    }

    final path = Path()..moveTo(at(0), at(1));
    for (var index = 2; index + 5 < before.points.length; index += 6) {
      path.cubicTo(
        at(index),
        at(index + 1),
        at(index + 2),
        at(index + 3),
        at(index + 4),
        at(index + 5),
      );
    }
    return path..close();
  }

  /// The whole glyph of [frame] in a control of [size].
  Path glyphOf(MediaPlayMorphFrame frame, Size size) {
    final unit = size.shortestSide / 44;
    final half = outlineAt(frame.time);
    final angle = frame.degrees * math.pi / 180;
    final cos = math.cos(angle) * unit;
    final sin = math.sin(angle) * unit;
    final centre = size.center(Offset(frame.shift * unit, 0));
    Path placed(double mirror) => half.transform(
      Float64List.fromList([
        cos, sin, 0, 0, //
        -sin * mirror, cos * mirror, 0, 0, //
        0, 0, 1, 0, //
        centre.dx, centre.dy, 0, 1, //
      ]),
    );
    // The halves overlap in the play glyph.
    return Path.combine(PathOperation.union, placed(1), placed(-1));
  }

  /// This morph with some parts replaced.
  MediaPlayMorph copyWith({
    Duration? duration,
    Duration? swap,
    double? shift,
    double? scale,
    Offset? origin,
    List<MediaMorphKey>? keys,
  }) => MediaPlayMorph(
    duration: duration ?? this.duration,
    swap: swap ?? this.swap,
    span: span,
    turn: turn,
    settle: settle,
    overshoot: overshoot,
    lead: lead,
    shift: shift ?? this.shift,
    scale: scale ?? this.scale,
    origin: origin ?? this.origin,
    keys: keys ?? this.keys,
  );

  List<Object?> get _values => [
    duration,
    swap,
    span,
    turn,
    settle,
    overshoot,
    lead,
    shift,
    scale,
    origin,
  ];

  @override
  bool operator ==(Object other) =>
      other is MediaPlayMorph &&
      listEquals(other._values, _values) &&
      listEquals(other.keys, keys);

  @override
  int get hashCode => Object.hash(Object.hashAll(_values), keys.length);
}
