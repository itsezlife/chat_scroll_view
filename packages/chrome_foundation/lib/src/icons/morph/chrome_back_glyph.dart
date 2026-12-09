import 'dart:math' as math;

import 'package:chrome_foundation/src/icons/morph/chrome_morph_glyph.dart';
import 'package:chrome_foundation/src/motion/chrome_glyph_timing.dart';
import 'package:flutter/animation.dart';

/// The states of [ChromeBackGlyph].
enum ChromeBackGlyphState {
  /// The back arrow, pointing to the start edge.
  back,

  /// The close X (a selection or a mode the back ends).
  close,
}

/// The back arrow that turns into a close X and back.
///
/// The shaft and wings turn by 135 degrees as the wings fold into one line
/// across the shaft. Turning back from a settled X, the glyph goes on round
/// by 225 degrees rather than unwinding. The arrow points to the start edge,
/// so it mirrors under a right-to-left direction.
///
/// The wings are one stroke through the tip: two segments meeting there
/// with round caps would leave a bump at the tip.
final class ChromeBackGlyph extends ChromeMorphGlyph<ChromeBackGlyphState> {
  /// The glyph, stroke 2 on 24, morphing over 300 ms, decelerating.
  const ChromeBackGlyph({
    super.weight = 2,
    super.motion = ChromeGlyphTiming.back,
  });

  // About the turn's pivot: the wings 6.5 out from a tip 7.25 behind it,
  // the shaft from just inside the tip to 7 ahead (its end held a half
  // stroke short of 8, the wings a quarter stroke short of 7).
  static const List<List<Offset>> _arrow = [
    [Offset(0, -6.5), Offset(-7.25, 0), Offset(0, 6.5)],
    [Offset(-6.75, 0), Offset(7, 0)],
  ];

  // The X before its turn: the wings folded into one line across the
  // shaft, both 16 long.
  static const List<List<Offset>> _cross = [
    [Offset(0, -8), Offset.zero, Offset(0, 8)],
    [Offset(-8, 0), Offset(8, 0)],
  ];

  // The pivot sits a little before the centre, as the arrow's mass does.
  static const Offset _pivot = Offset(12 - 0.66, 12);

  @override
  bool get followsDirection => true;

  @override
  List<List<Offset>> strokesAt(
    ChromeBackGlyphState from,
    ChromeBackGlyphState to,
    double value,
    Duration? spin,
  ) {
    // r runs arrow (0) to X (1); returning, the turn goes on round.
    final (r, degrees) = switch ((from, to)) {
      (ChromeBackGlyphState.back, ChromeBackGlyphState.back) => (0.0, 0.0),
      (ChromeBackGlyphState.close, ChromeBackGlyphState.close) => (1.0, 135.0),
      (ChromeBackGlyphState.back, ChromeBackGlyphState.close) => (
        value,
        value * 135,
      ),
      (ChromeBackGlyphState.close, ChromeBackGlyphState.back) => (
        1 - value,
        (1 - value) * -225,
      ),
    };
    final angle = degrees * math.pi / 180;
    return [
      for (var i = 0; i < _arrow.length; i++)
        ChromeMorphGlyph.turned(
          [
            for (var j = 0; j < _arrow[i].length; j++)
              Offset.lerp(_arrow[i][j], _cross[i][j], r)! + _pivot,
          ],
          angle,
          _pivot,
        ),
    ];
  }
}
