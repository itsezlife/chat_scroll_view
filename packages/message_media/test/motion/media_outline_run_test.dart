/// How the stroke round a button at work runs: its angles over time, and
/// the path they are round a rounded box.
///
/// **Seam:** `MediaOutlineRun`.
library;

import 'dart:ui';

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

void main() {
  const box = Rect.fromLTWH(0, 0, 30, 24);
  final round = RRect.fromRectAndRadius(box, const Radius.circular(8));
  double lengthOf(Path path) =>
      path.computeMetrics().fold(0, (sum, metric) => sum + metric.length);

  test('the breathing stroke goes on clockwise, never shorter than its '
      'least, and is where it was a period later', () {
    const run = MediaOutlineRun.breathing();
    var last = double.negativeInfinity;
    for (var ms = 0; ms < 7190; ms += 10) {
      final (from, to) = run.at(Duration(milliseconds: ms));
      expect(to - from, greaterThanOrEqualTo(40 - 1e-9));
      expect(to - from, lessThan(280));
      expect(to, greaterThanOrEqualTo(last - 1e-9));
      last = to;
    }
    // It goes round 1520 + 4 × 250 degrees, whole turns, in a period.
    expect(1520 + 4 * 250, 7 * 360);
    final (_, begin) = run.at(Duration.zero);
    final (_, end) = run.at(const Duration(microseconds: 7199999));
    expect(end - begin, closeTo(7 * 360, .01));
  });

  test('the steady stroke keeps its length', () {
    const run = MediaOutlineRun.steady(curve: Curves.linear);
    expect(run.at(const Duration(milliseconds: 250)), (90, 90 + 360 * .32));
    expect(run.at(const Duration(milliseconds: 1250)).$1, closeTo(90, 1e-9));
  });

  test('the angles are the points of the box they look at', () {
    final whole = lengthOf(MediaOutlineRun.along(round, 0, 360));
    for (final (from, to, share, middle) in [
      (0.0, 90.0, .25, const Offset(27.66, 2.34)),
      (90.0, 180.0, .25, const Offset(27.66, 21.66)),
      (0.0, 180.0, .5, const Offset(30, 12)),
      (270.0, 450.0, .5, const Offset(15, 0)),
    ]) {
      final path = MediaOutlineRun.along(round, from, to);
      expect(lengthOf(path), closeTo(whole * share, .1));
      expect(path.getBounds().inflate(.1).contains(middle), isTrue);
    }
    expect(lengthOf(MediaOutlineRun.along(round, 10, 10)), 0);
  });

  test('a stroke over the top is one stroke', () {
    final path = MediaOutlineRun.along(round, 300, 420);
    expect(path.computeMetrics().length, 1);
  });
}
