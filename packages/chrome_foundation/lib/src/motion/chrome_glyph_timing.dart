import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/animation.dart';

/// Timing of the morph glyphs: the defaults each family is built with. A
/// host that wants other timing builds the family with its own.
abstract final class ChromeGlyphTiming {
  /// The back arrow turning into the close X and back: 300 ms, decelerating.
  static const MotionSpec back = MotionSpec(
    Duration(milliseconds: 300),
    Curves.decelerate,
  );

  /// The menu's bars turning into the back arrow and back: 200 ms,
  /// decelerating.
  static const MotionSpec menu = MotionSpec(
    Duration(milliseconds: 200),
    Curves.decelerate,
  );

  /// The search glyph's morphs: 350 ms, decelerating sharply.
  static const MotionSpec search = MotionSpec(
    Duration(milliseconds: 350),
    Curves.easeOutQuint,
  );

  /// How long busy waits before the search glyph shows it: a search that
  /// answers sooner never flashes the arc.
  static const Duration searchBusyDelay = Duration(milliseconds: 65);

  /// One cycle of the search glyph's busy arc.
  static const Duration searchSpinCycle = Duration(milliseconds: 5400);

  /// Where a still busy arc (instant motion) stands: three quarters round.
  static const Duration searchStillSpin = Duration(milliseconds: 667);

  /// The step at which a glyph looks ahead for its spinner to come round.
  static const Duration spinLookAhead = Duration(milliseconds: 4);

  /// One wind of the close glyph into its ring and out again.
  static const Duration closeCycle = Duration(seconds: 1);

  /// The chevron flipping between up and down: 180 ms, linear.
  static const MotionSpec chevron = MotionSpec(
    Duration(milliseconds: 180),
    Curves.linear,
  );

  /// An action's glyph and its cover coming over a small picture under the
  /// pointer, and going: 160 ms, linear.
  static const MotionSpec pictureAction = MotionSpec(
    Duration(milliseconds: 160),
    Curves.linear,
  );

  /// The play triangle turning into the pause bars and back: 300 ms,
  /// linear (the glyph eases its own timeline: the lean, the turn and the
  /// shape each ease in and out over their part of it).
  static const MotionSpec playPause = MotionSpec(
    Duration(milliseconds: 300),
    Curves.linear,
  );

  /// The same morph on a media viewer's play button: 200 ms, linear.
  static const MotionSpec playPauseQuick = MotionSpec(
    Duration(milliseconds: 200),
    Curves.linear,
  );

  /// A change of state with no morph of its own (the motion is in a cycle).
  static const MotionSpec none = MotionSpec(Duration.zero, Curves.linear);
}
