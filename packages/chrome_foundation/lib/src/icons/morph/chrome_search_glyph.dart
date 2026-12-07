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
///   starts (its right, where the shaft grows out), and the arc shrinks
///   into it as the shape grows out, so the ring is never cut off
///   mid-turn. Into busy, the shapes shrink into the arc's start.
/// - No stroke shrinks into a dot of its own: the lens unwinds into the
///   shaft's start (where the chevron's point is), the chevron folds into
///   it, and a shape meeting busy shrinks into the arc's end, which turns
///   with the handle so it stays on the shaft. What is left below half the
///   stroke's width is not drawn (`ChromeMorphGlyph.isDot`).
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
  double get spinLead => 0.6;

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
    // The first moment the arc covers the next shape's start (its right,
    // 0 degrees) having been off it since the request: an arc already over
    // it goes round once.
    bool covers(Duration at) {
      final (head, tail) = segmentsAt(
        at.inMilliseconds % spinCycle.inMilliseconds,
      );
      return _containsAngle(0, _arcFrom + tail, _arcFrom + head);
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

  // Whether [angle] lies on the arc from [from] to [to] (degrees), the arc's
  // ends taken round to one turn.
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
    // Into or out of busy, the shapes take their share squared: they
    // shrink into (or grow out of) the arc's end faster than they move, so
    // in the last frames of an eased morph they are under the arc's ink,
    // not a dot beside it.
    final (s, b) = progress > 0
        ? (search * search, back * back)
        : (search, back);
    final p = 1 - s - b;
    // Where the shapes meet busy: the arc's end it leaves from (its right),
    // or its start it grows from (its left).
    final rest = from == ChromeSearchGlyphState.progress
        ? 12 + progressRadius
        : 12 - progressRadius;
    final turn = search * math.pi / 4;

    // The handle / shaft, level, then turned by the magnifier's share of
    // an eighth. Busy holds it at a point on the arc's end. The arc turns
    // with it, so the point the shapes meet it at stays on their ink.
    double lerp3(double atSearch, double atBack, double atBusy) =>
        atSearch * s + atBack * b + atBusy * p;
    const tip = 5.7816;
    // The shaft's start (left, level): the chevron's tip in back.
    final ax = lerp3(15.792, tip, rest);
    final shaft = ChromeMorphGlyph.turned(
      [Offset(lerp3(21.936, 18.3312, rest), 12), Offset(ax, 12)],
      turn,
      _centre,
    );

    // The chevron's point, which is also where the lens opens: on the
    // lens's ring in the magnifier, on the shaft's start otherwise (the
    // chevron's tip in back, the arc's end in busy). A lens that shrinks
    // unwinds into it along the chevron's upper wing and a chevron that
    // folds folds into it, so neither leaves a dot of its own. The point
    // leaves the ring for the shaft at the square of the magnifier's
    // share, so a small lens is already on the shaft.
    final level = ChromeMorphGlyph.turned([Offset(ax, 12)], turn, _centre)[0];
    final anchor = Offset.lerp(level, _lensSeam, search * search)!;
    final fold = b * (1 - s);
    final arm = 5.8848 * fold;
    final chevron = [
      for (final point in ChromeMorphGlyph.turned(
        [
          Offset(ax + arm, lerpDouble(12, 6, fold)!),
          Offset(ax, 12),
          Offset(ax + arm, lerpDouble(12, 18, fold)!),
        ],
        turn,
        _centre,
      ))
        point - level + anchor,
    ];

    // The lens: a ring through [anchor], its radius and its sweep the
    // magnifier's share, the anchor end held. It leaves the anchor up and
    // to the right, along the chevron's upper wing.
    final lensRadius = _lensRadius * search;
    const lensAt = 5 * math.pi / 4;
    final lens = lensRadius <= 0
        ? ChromeMorphGlyph.collapsed(anchor, curvePoints)
        : ChromeMorphGlyph.arc(
            anchor - Offset.fromDirection(lensAt, lensRadius),
            lensRadius,
            lensAt,
            2 * math.pi * search,
            curvePoints,
          );

    return [
      lens,
      shaft,
      chevron,
      ChromeMorphGlyph.turned(_arc(to, progress, spin), turn, _centre),
    ];
  }

  static const double _lensRadius = 4.992;

  // Where the magnifier's lens opens: the point of its ring an eighth past
  // the left, where the chevron's point lies in the magnifier.
  static final Offset _lensSeam =
      const Offset(10.656, 10.656) +
      Offset.fromDirection(5 * math.pi / 4, _lensRadius);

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
      // Leaving: the arc runs no further than the next shape's start (its
      // right, the last time its head passed it: the departure waited for
      // that), and its tail catches up with its head as the shape grows.
      // Capped at the tail's turn instead, an arc whose tail had passed the
      // right once would be capped behind itself and vanish at once.
      final end =
          math.max<double>(0, ((head - 180) / 360).floorToDouble()) * 360 + 180;
      head = math.min(head, end);
      tail = math.min(tail, end);
      tail = lerpDouble(head, tail, progress)!;
    }
    final sweep = head - tail;
    if (sweep <= 0) return ChromeMorphGlyph.collapsed(rest, curvePoints);
    return ChromeMorphGlyph.arc(
      _centre,
      progressRadius,
      (_arcFrom + tail) * math.pi / 180,
      sweep * math.pi / 180,
      curvePoints,
    );
  }
}
