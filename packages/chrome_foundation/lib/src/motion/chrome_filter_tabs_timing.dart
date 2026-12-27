import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/animation.dart';

/// Timing of the folder tabs over the chat list: a tap's slide to its
/// folder, the strip showing and hiding, the strip keeping the shown tab in
/// view, and the edit mode's wiggle. A skin scales each by the ambient
/// motion speed.
abstract final class ChromeFilterTabsTiming {
  /// A tab's tap: the pages and the indicator slide to its folder, 320 ms,
  /// decelerating sharply. Taps on the strip are refused meanwhile.
  static const MotionSpec tap = MotionSpec(
    Duration(milliseconds: 320),
    Curves.easeOutQuint,
  );

  /// The strip showing as the first folder comes, or hiding as the last
  /// goes: 350 ms, decelerating sharply (alpha, and a scale from 0.98).
  static const MotionSpec visibility = MotionSpec(
    Duration(milliseconds: 350),
    Curves.easeOutQuint,
  );

  /// The scale the strip shows from and hides to.
  static const double hiddenScale = 0.98;

  /// The strip scrolling the shown tab into view: at least 180 ms,
  /// decelerating; it overshoots the tab by [keepVisibleOvershoot].
  static const MotionSpec keepVisible = MotionSpec(
    Duration(milliseconds: 180),
    Curves.decelerate,
  );

  /// How far past the shown tab the strip scrolls, so the next tab peeks.
  static const double keepVisibleOvershoot = 60;

  /// How close to an end of the strip the shown tab may stand before the
  /// strip scrolls it in.
  static const double keepVisibleEdge = 21;

  /// The edit mode coming and going (the counters turning into remove
  /// marks): 180 ms.
  static const MotionSpec edit = MotionSpec(
    Duration(milliseconds: 180),
    Curves.easeInOut,
  );

  /// Half a wiggle of a tab in the edit mode: 840 ms, there and back.
  static const Duration wiggleHalf = Duration(milliseconds: 840);

  /// A tab's turn at the wiggle's peak, in degrees.
  static const double wiggleDegrees = 1.4;

  /// The tab's drift while it wiggles, in logical pixels.
  static const double wiggleDrift = 0.33;
}
