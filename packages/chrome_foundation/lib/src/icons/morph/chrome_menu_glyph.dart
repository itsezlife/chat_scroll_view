import 'dart:math' as math;

import 'package:chrome_foundation/src/icons/morph/chrome_morph_glyph.dart';
import 'package:chrome_foundation/src/motion/chrome_glyph_timing.dart';
import 'package:flutter/animation.dart';

/// The states of [ChromeMenuGlyph].
enum ChromeMenuGlyphState {
  /// Three bars: the menu.
  menu,

  /// The back arrow, pointing to the start edge.
  back,
}

/// The menu's three bars that turn into a back arrow and back.
///
/// The outer bars swing into the arrow's wings and the middle bar shortens
/// into its shaft as the whole glyph turns half round; turning back, it
/// turns the other way. The arrow points to the start edge, so the glyph
/// mirrors under a right-to-left direction.
///
/// The bars' ends sit a half stroke inside the 18-unit span, so with round
/// caps the bars measure 18. At the arrow the wings and the shaft end on
/// one point: their round caps make one round tip.
final class ChromeMenuGlyph extends ChromeMorphGlyph<ChromeMenuGlyphState> {
  /// The glyph, stroke 2 on 24, morphing over 200 ms, decelerating.
  const ChromeMenuGlyph({
    super.weight = 2,
    super.motion = ChromeGlyphTiming.menu,
  });

  @override
  bool get followsDirection => true;

  @override
  List<List<Offset>> strokesAt(
    ChromeMenuGlyphState from,
    ChromeMenuGlyphState to,
    double value,
    Duration? spin,
  ) {
    final (r, degrees) = switch ((from, to)) {
      (ChromeMenuGlyphState.menu, ChromeMenuGlyphState.menu) => (0.0, 0.0),
      (ChromeMenuGlyphState.back, ChromeMenuGlyphState.back) => (1.0, 180.0),
      (ChromeMenuGlyphState.menu, ChromeMenuGlyphState.back) => (
        value,
        value * 180,
      ),
      (ChromeMenuGlyphState.back, ChromeMenuGlyphState.menu) => (
        1 - value,
        (1 - value) * -180,
      ),
    };
    final cap = weight / 2 * (1 - r);
    // In the glyph's own frame (x from the bars' start, y from the middle);
    // the frame sits 9 left of the centre, one more as it turns.
    final origin = Offset(12 - 9 - r, 12);
    final pivot = origin + const Offset(9, 0);
    final barStart = 0.5 * r + cap;
    final barEnd = 18 - 3 * r - cap;
    final wingStart = Offset(7.5 * r + cap, 5 + 1.75 * r);
    final wingEnd = Offset(barEnd, 5 * (1 - r));
    List<Offset> place(List<Offset> points) => ChromeMorphGlyph.turned(
      [for (final p in points) p + origin],
      degrees * math.pi / 180,
      pivot,
    );
    return [
      place([
        Offset(wingStart.dx, -wingStart.dy),
        Offset(wingEnd.dx, -wingEnd.dy),
      ]),
      place([Offset(barStart, 0), Offset(barEnd, 0)]),
      place([wingStart, wingEnd]),
    ];
  }
}
