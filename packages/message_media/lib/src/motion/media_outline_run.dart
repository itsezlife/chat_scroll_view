import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart' show Curve, Curves;
import 'package:meta/meta.dart';

/// How a stroke runs round the box of a button at work.
///
/// Angles are in degrees, clockwise from the middle of the top side.
@immutable
sealed class MediaOutlineRun {
  /// A stroke that grows and shrinks as it goes round, [segments] times in a
  /// [period].
  const factory MediaOutlineRun.breathing({
    Duration period,
    int segments,
    double turn,
    double swing,
    double tail,
    double shortest,
    double rate,
  }) = MediaOutlineRun$Breathing;

  /// A stroke [share] of the way round long, going round once in [turn].
  const factory MediaOutlineRun.steady({
    Duration turn,
    double share,
    Curve curve,
  }) = MediaOutlineRun$Steady;

  const MediaOutlineRun._();

  /// Where the stroke is [elapsed] after it began.
  (double from, double to) at(Duration elapsed);

  /// The path of the stroke from [from] to [to] round [box], whose corners
  /// have [radius].
  static Path along(RRect box, double from, double to) {
    final whole = Path()
      ..moveTo(box.center.dx, box.top)
      ..lineTo(box.right - box.trRadiusX, box.top)
      ..arcToPoint(
        Offset(box.right, box.top + box.trRadiusY),
        radius: box.trRadius,
      )
      ..lineTo(box.right, box.bottom - box.brRadiusY)
      ..arcToPoint(
        Offset(box.right - box.brRadiusX, box.bottom),
        radius: box.brRadius,
      )
      ..lineTo(box.left + box.blRadiusX, box.bottom)
      ..arcToPoint(
        Offset(box.left, box.bottom - box.blRadiusY),
        radius: box.blRadius,
      )
      ..lineTo(box.left, box.top + box.tlRadiusY)
      ..arcToPoint(
        Offset(box.left + box.tlRadiusX, box.top),
        radius: box.tlRadius,
      )
      ..close();
    final span = to - from;
    if (span <= 0) return Path();
    if (span >= 360) return whole;
    final metric = whole.computeMetrics().first;
    final start = _lengthAt(box, from % 360, metric.length);
    final end = _lengthAt(box, to % 360, metric.length);
    if (end > start) return metric.extractPath(start, end);
    return metric.extractPath(start, metric.length)
      ..extendWithPath(metric.extractPath(0, end), Offset.zero);
  }

  // Where on the outline an angle from the centre is. The angles of the
  // corners' ends share the sides and the corners out, each run through at
  // an even pace.
  static double _lengthAt(RRect box, double angle, double length) {
    double degrees(double opposite, double adjacent) =>
        math.atan2(opposite, adjacent) * 180 / math.pi;
    final half = box.width / 2;
    final up = box.height / 2;
    final radius = box.trRadiusX;
    final a = degrees(half - radius, up);
    final b = degrees(half, up - radius);
    final side = half - radius;
    final flank = 2 * (up - radius);
    final corner = (length - 4 * side - 2 * flank) / 4;
    var at = 0.0;
    var past = 0.0;
    for (final (end, run) in [
      (a, side),
      (b, corner),
      (180 - b, flank),
      (180 - a, corner),
      (180 + a, 2 * side),
      (180 + b, corner),
      (360 - b, flank),
      (360 - a, corner),
      (360.0, side),
    ]) {
      if (angle <= end) {
        final span = end - past;
        return span <= 0 ? at + run : at + run * (angle - past) / span;
      }
      past = end;
      at += run;
    }
    return length;
  }
}

/// [MediaOutlineRun.breathing].
final class MediaOutlineRun$Breathing extends MediaOutlineRun {
  /// See [MediaOutlineRun.breathing].
  const MediaOutlineRun$Breathing({
    this.period = const Duration(milliseconds: 5400),
    this.segments = 4,
    this.turn = 1520,
    this.swing = 250,
    this.tail = 20,
    this.shortest = 40,
    this.rate = 0.75,
  }) : super._();

  /// One round of all the segments, before [rate].
  final Duration period;

  /// How many times it grows and shrinks in a [period].
  final int segments;

  /// The degrees it goes in a [period] by itself.
  final double turn;

  /// The degrees it grows by, and then catches up.
  final double swing;

  /// Its length before it grows.
  final double tail;

  /// It is never shorter.
  final double shortest;

  /// The share of the time that counts.
  final double rate;

  @override
  (double, double) at(Duration elapsed) {
    final whole = period.inMicroseconds / 1000;
    final t = elapsed.inMicroseconds / 1000 * rate % whole;
    final step = whole / segments;
    // Growing takes just under half of a segment, and so does catching up.
    final rise = step * 667 / 1350;
    double eased(double at) =>
        Curves.fastOutSlowIn.transform((at / rise).clamp(0.0, 1.0));
    var from = turn * t / whole - tail;
    var to = from + tail;
    for (var index = 0; index < segments; index++) {
      to += eased(t - step * index) * swing;
      from += eased(t - rise - step * index) * swing;
    }
    return (math.min(from, to - shortest), to);
  }

  @override
  bool operator ==(Object other) =>
      other is MediaOutlineRun$Breathing &&
      other.period == period &&
      other.segments == segments &&
      other.turn == turn &&
      other.swing == swing &&
      other.tail == tail &&
      other.shortest == shortest &&
      other.rate == rate;

  @override
  int get hashCode =>
      Object.hash(period, segments, turn, swing, tail, shortest, rate);
}

/// [MediaOutlineRun.steady].
final class MediaOutlineRun$Steady extends MediaOutlineRun {
  /// See [MediaOutlineRun.steady].
  const MediaOutlineRun$Steady({
    this.turn = const Duration(seconds: 1),
    this.share = 0.32,
    this.curve = Curves.easeInOut,
  }) : super._();

  /// How long it takes to go round.
  final Duration turn;

  /// Its length, a share of the way round.
  final double share;

  /// Its pace within a turn.
  final Curve curve;

  @override
  (double, double) at(Duration elapsed) {
    final from =
        360 * curve.transform(elapsed.inMicroseconds / turn.inMicroseconds % 1);
    return (from, from + 360 * share);
  }

  @override
  bool operator ==(Object other) =>
      other is MediaOutlineRun$Steady &&
      other.turn == turn &&
      other.share == share &&
      other.curve == curve;

  @override
  int get hashCode => Object.hash(turn, share, curve);
}
