import 'dart:math' as math;

import 'package:chrome_foundation/src/icons/morph/chrome_morph_glyph.dart';
import 'package:chrome_foundation/src/motion/chrome_glyph_timing.dart';
import 'package:flutter/animation.dart';

/// The states of [ChromePlayPauseGlyph].
enum ChromePlayPauseGlyphState {
  /// The play triangle, pointing to the right: what a tap on a paused
  /// player does.
  play,

  /// The pause bars: what a tap on a playing player does.
  pause,
}

/// A play triangle that turns into the pause bars and back.
///
/// The triangle is two halves, its top and its bottom, each one stroke: the
/// top half from the middle of the back edge, up to the top corner, on to
/// the tip and back along the top edge; the bottom half its mirror. Toward pause the glyph first
/// leans back a little, then turns a quarter round as each half flattens
/// into one bar, the run back along the edge pulling in to become the
/// bar's inner side; the top half becomes the right bar, the bottom
/// half the left. Toward play it runs the other way. The timeline is the
/// whole morph's: the lean over its first fifth, the turn to 97%, the shape
/// between a third and three quarters of the way.
///
/// The triangle's back edge stands at 6 on the 24 grid and its tip at 20
/// (from 4 to 20 high), so the triangle's box is a unit right of the
/// centre, which centres it to the eye; the bars stand 4 wide from 4 to 20
/// high, 4 apart.
final class ChromePlayPauseGlyph
    extends ChromeMorphGlyph<ChromePlayPauseGlyphState> {
  /// The glyph, stroke 2 on 24, morphing over 300 ms.
  const ChromePlayPauseGlyph({
    super.weight = 2,
    super.motion = ChromeGlyphTiming.playPause,
  });

  static const Offset _centre = Offset(12, 12);

  // The top half's points in the glyph's own frame (x toward the tip, y up
  // negative), the centre at the origin: play, then the bar it becomes
  // before the quarter turn. After the tip the play stroke runs back over
  // its own top edge to the corner, covering nothing new (points left
  // waiting on the tip would make zero-length segments, whose joins bulge
  // a pixel past the tip); in the bar those points are its inner side,
  // closing it.
  static const List<Offset> _half = [
    Offset(-6, 0),
    Offset(-6, -8),
    Offset(8, 0),
    Offset(8 - 14 / 3, -8 / 3),
    Offset(8 - 28 / 3, -16 / 3),
    Offset(-6, -8),
  ];
  static const List<Offset> _bar = [
    Offset(-8, -2),
    Offset(-8, -6),
    Offset(8, -6),
    Offset(8, -2),
    Offset(0, -2),
    Offset(-8, -2),
  ];

  @override
  List<List<Offset>> strokesAt(
    ChromePlayPauseGlyphState from,
    ChromePlayPauseGlyphState to,
    double value,
    Duration? spin,
  ) {
    // How far toward pause: the morph toward play runs the same timeline
    // backwards.
    final p = switch ((from, to)) {
      (ChromePlayPauseGlyphState.play, ChromePlayPauseGlyphState.play) => 0.0,
      (ChromePlayPauseGlyphState.pause, ChromePlayPauseGlyphState.pause) => 1.0,
      (ChromePlayPauseGlyphState.play, ChromePlayPauseGlyphState.pause) =>
        value,
      (ChromePlayPauseGlyphState.pause, ChromePlayPauseGlyphState.play) =>
        1 - value,
    };
    final (shape, degrees) = poseAt(p);
    final angle = degrees * math.pi / 180;
    List<Offset> place(double side) => ChromeMorphGlyph.turned(
      [
        for (var i = 0; i < _half.length; i++)
          switch (Offset.lerp(_half[i], _bar[i], shape)!) {
            final q => _centre + Offset(q.dx, q.dy * side),
          },
      ],
      angle,
      _centre,
    );
    return [place(1), place(-1)];
  }

  /// The shape's progress (0 the triangle, 1 the bars) and the turn in
  /// degrees at [p] of the way from play to pause, on the timeline of a
  /// 500-step morph: a lean back of 5 degrees over steps 0 to 100, the turn
  /// to 90 over steps 100 to 484 (both easing in and out), the shape over
  /// steps 166 to 383.
  static (double, double) poseAt(double p) {
    final step = 500 * p.clamp(0.0, 1.0);
    final shape = ((step - 166) / (383 - 166)).clamp(0.0, 1.0);
    final degrees = switch (step) {
      < 100 => -5 * Curves.easeInOut.transform(step / 100),
      < 484 => -5 + 95 * Curves.easeInOut.transform((step - 100) / 384),
      _ => 90.0,
    };
    return (shape, degrees);
  }
}
