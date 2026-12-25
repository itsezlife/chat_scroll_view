/// Where a reaction's flight and its effect are at each moment, by the
/// numbers.
///
/// **Seam:** [ReactionFlightPolicy.frameAt] and [ReactionSwarm.copyAt]: no
/// session and no widget.
library;

import 'dart:math' as math;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _slot = Rect.fromLTWH(100, 100, 34, 34);
const _place = Rect.fromLTWH(20, 400, 20, 20);

/// Always the same draw.
final class _Middle implements math.Random {
  const _Middle(this.value);

  final double value;

  @override
  double nextDouble() => value;

  @override
  bool nextBool() => false;

  @override
  int nextInt(int max) => (max * value).floor();
}

void main() {
  const phone = ReactionFlightPolicy.mobile();

  test('a phone moves the corner: across and in size ahead, down after', () {
    // The way is eased once, then again by a curve of its own for each axis.
    // The numbers are the curves solved apart from this code.
    for (final (way, left, top, side) in [
      (0.0, 100.0, 100.0, 34.0),
      (0.25, 25.61, 308.35, 20.98),
      (0.5, 20.1, 392.87, 20.02),
      (0.75, 20.0, 399.74, 20.0),
      (0.999, 20.0, 400.0, 20.0),
    ]) {
      final picture = phone.frameAt(from: _slot, to: _place, way: way).picture!;
      expect(picture.left, closeTo(left, 0.2), reason: 'left at $way');
      expect(picture.top, closeTo(top, 0.2), reason: 'top at $way');
      expect(picture.width, closeTo(side, 0.2), reason: 'side at $way');
      expect(picture.height, picture.width);
    }
    expect(phone.frameAt(from: _slot, to: _place, way: 1).picture, isNull);
    expect(phone.frameAt(from: null, to: _place, way: 0).picture, isNull);
  });

  test('it lands 20 wide at the corner of a larger picture, and the effect '
      'is around that', () {
    const larger = Rect.fromLTWH(18, 398, 24, 24);
    final frame = phone.frameAt(
      from: _slot,
      to: larger,
      way: 0.9999,
      effect: const Duration(milliseconds: 100),
    );
    expect(frame.picture!.left, closeTo(18, 0.01));
    expect(frame.picture!.width, closeTo(20, 0.01));
    expect(frame.effect!.box, const Rect.fromLTWH(-12, 368, 80, 80));
    expect(frame.effect!.elapsed, const Duration(milliseconds: 100));
  });

  test('a run that gives way clears evenly in 150 ms', () {
    for (final (ms, opacity) in [
      (0, 1.0),
      (30, 0.8),
      (75, 0.5),
      (120, 0.2),
      (150, 0.0),
      (400, 0.0),
    ]) {
      expect(
        phone.opacityAt(Duration(milliseconds: ms)),
        closeTo(opacity, 1e-9),
      );
    }
    expect(phone.opacityAt(null), 1);
  });

  test("a phone's copies: up in the first 0.3, then down by the box's "
      'height, gone 16 past 0.8 of it', () {
    // Every draw is a half: to (40, 20), from 40 down, 8 growing to 14.
    final swarm = ReactionSwarm.mobile(extent: 80, random: const _Middle(0.5));
    expect(swarm.count, 7);
    expect(swarm.duration, const Duration(milliseconds: 1028));
    ReactionSwarmCopy at(double t) => swarm.copyAt(0, swarm.duration * t);

    final first = at(0);
    expect(first.center, const Offset(40, 40));
    expect(first.size, 8);
    expect(first.opacity, 0);
    expect(at(0.1).opacity, closeTo(0.5, 0.01));
    expect(at(0.2).opacity, closeTo(1, 0.01));

    final top = at(0.3);
    expect(top.center.dy, closeTo(20, 0.05));
    expect(top.angle, 0);

    // Half of the fall by the curve is 0.3154 of the height.
    final falling = at(0.65);
    expect(falling.center.dy, closeTo(20 + 80 * 0.3154, 0.2));
    expect(falling.opacity, 1);

    // Past 64 down it goes with the way: at 72 half of it is left.
    var t = 0.65;
    while (at(t).center.dy < 72) {
      t += 0.0005;
    }
    expect(at(t).opacity, closeTo(0.5, 0.02));
    expect(at(1).opacity, 0);
  });
}
