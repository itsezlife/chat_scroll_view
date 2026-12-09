import 'package:chrome_foundation/src/icons/morph/chrome_morph_glyph.dart';
import 'package:chrome_foundation/src/motion/chrome_glyph_timing.dart';
import 'package:flutter/animation.dart';

/// The states of [ChromeChevronGlyph].
enum ChromeChevronGlyphState {
  /// Pointing up (expand upwards, or collapse what is open below).
  up,

  /// Pointing down.
  down,
}

/// A chevron that flips between up and down, flattening to a bar halfway
/// and dropping by a stroke as it turns down, so it keeps its place in the
/// box's optical centre.
final class ChromeChevronGlyph
    extends ChromeMorphGlyph<ChromeChevronGlyphState> {
  /// The glyph, stroke 2 on 26, flipping in 180 ms, linear.
  const ChromeChevronGlyph({
    super.weight = 2,
    super.motion = ChromeGlyphTiming.chevron,
  }) : super(grid: 26);

  @override
  List<List<Offset>> strokesAt(
    ChromeChevronGlyphState from,
    ChromeChevronGlyphState to,
    double value,
    Duration? spin,
  ) {
    // a runs up (0) to down (1); p is the same from -1 to 1.
    final a = switch ((from, to)) {
      (ChromeChevronGlyphState.up, ChromeChevronGlyphState.up) => 0.0,
      (ChromeChevronGlyphState.down, ChromeChevronGlyphState.down) => 1.0,
      (ChromeChevronGlyphState.up, ChromeChevronGlyphState.down) => value,
      (ChromeChevronGlyphState.down, ChromeChevronGlyphState.up) => 1 - value,
    };
    final p = a * 2 - 1;
    return [
      [
        Offset(4.5, 12 - 4 * p + 2 * a),
        Offset(13, 12 + 4 * p + 2 * a),
        Offset(21.5, 12 - 4 * p + 2 * a),
      ],
    ];
  }
}
