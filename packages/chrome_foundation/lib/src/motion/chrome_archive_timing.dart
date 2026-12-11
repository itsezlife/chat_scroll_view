import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/animation.dart';

/// Timing of the chat list's archive row: the pull that reveals it while
/// it is hidden, the row's avatar between hidden and pinned, and the list
/// moving it out of view. A skin scales each by the ambient motion speed.
abstract final class ChromeArchiveTiming {
  /// The pull's colour circle growing from the arrow as it arms, or
  /// shrinking back: 230 ms, accelerating.
  static const MotionSpec pullArm = MotionSpec(
    Duration(milliseconds: 230),
    Curves.easeIn,
  );

  /// The pull's arrow turning to point up as it arms, or back: 250 ms,
  /// easing both ways.
  static const MotionSpec pullArrow = MotionSpec(
    Duration(milliseconds: 250),
    Curves.easeInOut,
  );

  /// The pull's words swapping between "pull" and "release": 170 ms.
  static const MotionSpec pullWords = MotionSpec(
    Duration(milliseconds: 170),
    Curves.easeInOut,
  );

  /// The pull's cover going as the row is revealed, its circle closing onto
  /// the avatar: 250 ms, decelerating sharply.
  static const MotionSpec pullOut = MotionSpec(
    Duration(milliseconds: 250),
    Curves.easeOutQuint,
  );

  /// The list settling after a pull (the row aligned at the top, or sent
  /// back above it), and the list scrolling a row just hidden away: 250 ms,
  /// decelerating sharply.
  static const MotionSpec settle = MotionSpec(
    Duration(milliseconds: 250),
    Curves.easeOutQuint,
  );

  /// The avatar's pinned grey growing over its hidden blue, or shrinking
  /// off it: 230 ms, decelerating sharply.
  static const MotionSpec avatar = MotionSpec(
    Duration(milliseconds: 230),
    Curves.easeOutQuint,
  );

  /// How long the list takes back from [over] past the row's top, with a
  /// band [band] long: 350 ms less 120 ms for a whole band, never under
  /// 100 ms.
  static Duration bandBack(double over, double band) {
    final share = band <= 0 ? 0.0 : (over / band).clamp(0.0, 1.0);
    final ms = (350 - 120 * share).round();
    return Duration(milliseconds: ms < 100 ? 100 : ms);
  }
}
