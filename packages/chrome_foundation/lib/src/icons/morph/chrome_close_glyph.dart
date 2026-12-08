import 'dart:math' as math;

import 'package:chrome_foundation/src/icons/morph/chrome_morph_glyph.dart';
import 'package:chrome_foundation/src/motion/chrome_glyph_timing.dart';
import 'package:flutter/animation.dart';

/// The states of [ChromeCloseGlyph].
enum ChromeCloseGlyphState {
  /// The close X (a clear button's).
  close,

  /// Busy: the X winds into a turning ring and back.
  progress,
}

/// A close X that turns into a busy ring while something loads, and back.
///
/// The X is four arms of [side] from the centre. Busy, a ring of radius
/// [side] grows from the top right arm's end as the arms draw in one after
/// another, a quarter turn each; then the ring shrinks and the arms grow
/// back. One such cycle takes [cycle], over and over. The busy state starts
/// at once; leaving it lets the cycle run out, so the X comes back whole
/// rather than cut off: the motion is all in the cycle, and a change of
/// state has no morph of its own.
final class ChromeCloseGlyph extends ChromeMorphGlyph<ChromeCloseGlyphState> {
  /// The glyph, stroke [weight] and arms of [side] on 24, one cycle a
  /// [cycle].
  const ChromeCloseGlyph({
    super.weight = 2,
    this.side = 8,
    this.cycle = ChromeGlyphTiming.closeCycle,
  }) : super(motion: ChromeGlyphTiming.none);

  /// The X of a search field's clear button: stroke 1.25, arms of 7.
  const ChromeCloseGlyph.field({super.weight = 1.25, this.side = 7})
    : cycle = ChromeGlyphTiming.closeCycle,
      super(motion: ChromeGlyphTiming.none);

  /// The length of each arm, and the ring's radius, in grid units.
  final double side;

  /// One wind into the ring and out again.
  final Duration cycle;

  /// Points along the ring: its chord sags under a fiftieth of a unit.
  static const int ringPoints = 48;

  static const Offset _centre = Offset(12, 12);

  // The arms' directions, the X turned an eighth back: down-right,
  // down-left, up-left, up-right.
  static final List<Offset> _arms = [
    for (final degrees in const [45.0, 135.0, 225.0, 315.0])
      Offset.fromDirection(degrees * math.pi / 180),
  ];

  @override
  bool spins(ChromeCloseGlyphState state) =>
      state == ChromeCloseGlyphState.progress;

  @override
  double get spinLead => 0;

  // Three quarters wound: the ring three quarters round beside one arm.
  @override
  Duration get stillSpin => cycle * (270 / 720);

  @override
  Duration departureAt(
    ChromeCloseGlyphState from,
    ChromeCloseGlyphState to,
    Duration spin,
  ) {
    final cycles = (spin.inMicroseconds / cycle.inMicroseconds).ceil();
    return cycle * cycles;
  }

  @override
  List<List<Offset>> strokesAt(
    ChromeCloseGlyphState from,
    ChromeCloseGlyphState to,
    double value,
    Duration? spin,
  ) {
    // Degrees into the cycle: 0 to 360 winds in, 360 to 720 winds out.
    final angle = spin == null
        ? 0.0
        : (spin.inMicroseconds % cycle.inMicroseconds) /
              cycle.inMicroseconds *
              720;
    double phase(double from) => ((angle - from) / 90).clamp(0.0, 1.0);
    // How much of each arm shows, from the centre out (the last one from
    // its end in).
    final double p1;
    final double p2;
    final double p3;
    final double p4;
    if (angle < 360) {
      p1 = 1 - phase(0);
      p2 = 1 - phase(90);
      p3 = 1 - phase(180);
      p4 = phase(270);
    } else {
      p4 = 1 - phase(360);
      p1 = phase(450);
      p2 = phase(540);
      p3 = phase(630);
    }
    Offset at(int arm, double length) => _centre + _arms[arm] * length;
    final start = angle < 360 ? 0.0 : angle - 360;
    final sweep = angle < 360 ? angle : 720 - angle;
    // The ring runs one way round all cycle (winding in it starts at the
    // last arm's end, winding out it ends there), so its points never jump
    // across it as the cycle turns.
    final ring = sweep <= 0
        ? ChromeMorphGlyph.collapsed(at(3, side), ringPoints)
        : ChromeMorphGlyph.arc(
            _centre,
            side,
            (start - 45) * math.pi / 180,
            sweep * math.pi / 180,
            ringPoints,
          );
    // The arms as two strokes, each straight through the centre while its
    // arms show: two strokes ending side by side at the centre would leave
    // a seam there. The last arm draws in from its end, and never while the
    // second shows, so the second stroke runs from the second arm's end (or
    // from the last arm's start) through the last arm.
    final lastStart = p4 > 0 ? at(3, side * p4) : at(1, side * p2);
    return [
      [at(2, side * p3), _centre, at(0, side * p1)],
      [lastStart, if (p4 > 0) lastStart else _centre, at(3, side)],
      ring,
    ];
  }
}
