import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/src/icons/morph/chrome_morph_glyph.dart';
import 'package:chrome_foundation/src/motion/chrome_glyph_timing.dart';
import 'package:flutter/animation.dart';

/// The states of [ChromeSearchGlyph].
enum ChromeSearchGlyphState {
  /// The magnifier.
  search,

  /// A chevron pointing back: a settled query the glyph clears.
  back,

  /// A turning arc: a search in flight.
  progress,
}

/// A search field's leading glyph: a magnifier, a back chevron, and a
/// busy arc while a search is in flight.
///
/// The magnifier's handle is the chevron's shaft: turned an eighth, it
/// grows out of the lens; level, the chevron's wings open from its end. The
/// arc follows a busy rhythm (a head and a tail each catching up in four
/// steps a cycle, the cycle [spinCycle]).
///
/// - Busy comes after a delay ([progressDelay]): a search that answers at
///   once never shows it.
/// - Leaving busy waits for the arc to come round to where the next shape
///   starts (the handle's end for the magnifier, the chevron's for back),
///   and the arc shrinks into it as the shape grows out, so the ring is
///   never cut off mid-turn.
/// - A stroke shorter than [minStroke] is not drawn, so nothing shows as a
///   dot at the start or end of a morph.
final class ChromeSearchGlyph extends ChromeMorphGlyph<ChromeSearchGlyphState> {
  /// The glyph, stroke 1.333 on 24, morphing over 350 ms, decelerating
  /// sharply.
  const ChromeSearchGlyph({
    super.weight = 1.333,
    super.motion = ChromeGlyphTiming.search,
    this.progressDelay = ChromeGlyphTiming.searchBusyDelay,
  });

  /// How long busy waits before it shows.
  final Duration progressDelay;

  /// One cycle of the busy arc's rhythm.
  static const Duration spinCycle = ChromeGlyphTiming.searchSpinCycle;

  /// The arc's radius, in grid units: a quarter of the grid.
  static const double progressRadius = 6;

  /// The shortest stroke drawn, in grid units.
  static const double minStroke = 1.8;

  /// Points along the lens and along the arc.
  static const int curvePoints = 48;

  // The arc starts from the left; the shape after it from the right (the
  // magnifier's handle turned an eighth, or the chevron's shaft).
  static const double _arcFrom = 180;

  static const Offset _centre = Offset(12, 12);

  @override
  bool spins(ChromeSearchGlyphState state) =>
      state == ChromeSearchGlyphState.progress;

  @override
  double get spinLead => 0.8;

  // Two thirds of a second in: the arc three quarters round.
  @override
  Duration get stillSpin => ChromeGlyphTiming.searchStillSpin;

  @override
  Duration delayInto(ChromeSearchGlyphState state) =>
      state == ChromeSearchGlyphState.progress ? progressDelay : Duration.zero;

  @override
  Duration departureAt(
    ChromeSearchGlyphState from,
    ChromeSearchGlyphState to,
    Duration spin,
  ) {
    // The first moment the arc covers the next shape's start having been
    // off it since the request: an arc already over it goes round once.
    final angle = _angleTo(to);
    bool covers(Duration at) {
      final (head, tail) = segmentsAt(
        at.inMilliseconds % spinCycle.inMilliseconds,
      );
      return _containsAngle(angle, _arcFrom + tail, _arcFrom + head);
    }

    final limit = spin + spinCycle * 2;
    var t = spin;
    var off = !covers(t);
    while (t < limit) {
      final over = covers(t);
      if (!over) {
        off = true;
      } else if (off) {
        return t;
      }
      t += ChromeGlyphTiming.spinLookAhead;
    }
    return spin;
  }

  /// The busy arc at [ms] into its cycle: its head and tail, in degrees from
  /// where it starts. Four steps of 250 degrees each a cycle, the tail one
  /// step behind, both on a steady drift.
  static (double head, double tail) segmentsAt(num ms) {
    final t = ms.toDouble();
    var tail = math.max<double>(0, 1520 * t / 5400 - 20);
    var head = 1520 * t / 5400;
    for (var i = 0; i < 4; i++) {
      head +=
          Curves.fastOutSlowIn.transform(
            ((t - i * 1350) / 667).clamp(0.0, 1.0),
          ) *
          250;
      tail +=
          Curves.fastOutSlowIn.transform(
            ((t - (667 + i * 1350)) / 667).clamp(0.0, 1.0),
          ) *
          250;
    }
    return (head, tail);
  }

  static double _angleTo(ChromeSearchGlyphState state) =>
      state == ChromeSearchGlyphState.search ? -45 : 0;

  // Whether [angle] lies on the arc from [from] to [to] (degrees), the arc's
  // ends taken round to one turn. The angle is not: the magnifier's -45
  // counts as on an arc only when the arc wraps past the right.
  static bool _containsAngle(double angle, double from, double to) {
    var a = from % 360;
    if (a < 0) a += 360;
    var b = to % 360;
    if (b < 0) b += 360;
    if (a > b) return angle >= a || angle <= b;
    return angle >= a && angle <= b;
  }

  @override
  List<List<Offset>> strokesAt(
    ChromeSearchGlyphState from,
    ChromeSearchGlyphState to,
    double value,
    Duration? spin,
  ) {
    double share(ChromeSearchGlyphState state) {
      if (to == state) return from == state ? 1 : value;
      return from == state ? 1 - value : 0;
    }

    final search = share(ChromeSearchGlyphState.search);
    final back = share(ChromeSearchGlyphState.back);
    final progress = share(ChromeSearchGlyphState.progress);
    final fromProgress = from == ChromeSearchGlyphState.progress;
    const progressEdge = 12 + progressRadius;

    // The lens.
    final lensCentre = Offset(
      lerpDouble(6, 10.656, search)!,
      lerpDouble(12, 10.656, search)!,
    );
    final lensRadius = 4.992 * search;
    final lens = lensRadius < minStroke
        ? ChromeMorphGlyph.collapsed(lensCentre, curvePoints)
        : ChromeMorphGlyph.arc(
            lensCentre,
            lensRadius,
            0,
            2 * math.pi,
            curvePoints,
          );

    // The handle / shaft and the chevron, level, then turned by the
    // magnifier's share of an eighth.
    double lerp3(double a, double b, double c) =>
        a * search + b * back + c * progress;
    const tip = 5.7816;
    final rest = fromProgress ? progressEdge : tip;
    final x1 = lerp3(21.936, 18.3312, rest);
    final x2 = lerp3(15.792, tip, rest);
    final shaft = (x1 - x2).abs() <= minStroke
        ? ChromeMorphGlyph.collapsed(Offset(x2, 12), 2)
        : [Offset(x1, 12), Offset(x2, 12)];
    final ax = fromProgress ? lerpDouble(progressEdge, tip, back)! : tip;
    final arm = 5.8848 * back;
    final top = Offset(ax + arm, lerpDouble(12, 6, back)!);
    final point = Offset(ax, 12);
    final bottom = Offset(ax + arm, lerpDouble(12, 18, back)!);
    final chevron =
        math.max((top - point).distance, (bottom - point).distance) <= minStroke
        ? ChromeMorphGlyph.collapsed(point, 3)
        : [top, point, bottom];
    final turn = search * math.pi / 4;

    return [
      lens,
      ChromeMorphGlyph.turned(shaft, turn, _centre),
      ChromeMorphGlyph.turned(chevron, turn, _centre),
      _arc(to, progress, spin),
    ];
  }

  List<Offset> _arc(
    ChromeSearchGlyphState to,
    double progress,
    Duration? spin,
  ) {
    const rest = Offset(12 + progressRadius, 12);
    if (progress <= 0 || spin == null) {
      return ChromeMorphGlyph.collapsed(rest, curvePoints);
    }
    var (head, tail) = segmentsAt(
      spin.inMilliseconds % spinCycle.inMilliseconds,
    );
    if (to != ChromeSearchGlyphState.progress) {
      // Leaving: the arc runs no further than the next shape's start, and
      // its tail catches up with its head as the shape grows.
      final end =
          math.max(0, ((tail - 180) / 360).floorToDouble()) * 360 +
          180 +
          _angleTo(to);
      head = math.min(head, end);
      tail = math.min(tail, end);
      tail = lerpDouble(head, tail, progress)!;
    }
    final sweep = head - tail;
    if (sweep * math.pi / 180 * progressRadius < 1e-3) {
      return ChromeMorphGlyph.collapsed(rest, curvePoints);
    }
    return ChromeMorphGlyph.arc(
      _centre,
      progressRadius,
      (_arcFrom + tail) * math.pi / 180,
      sweep * math.pi / 180,
      curvePoints,
    );
  }
}
