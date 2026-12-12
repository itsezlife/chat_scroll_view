import 'package:chrome_foundation/src/motion/appear_motion.dart'
    show AccelerateDecelerateCurve;
import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/animation.dart';

/// Timing of a list row swiped aside to reveal its action: the row's way
/// back or out, and what plays under it.
abstract final class ChromeSwipeTiming {
  /// The row returning to rest after a release (committed or not): 200 ms,
  /// slow at both ends.
  static const MotionSpec springBack = MotionSpec(
    Duration(milliseconds: 200),
    AccelerateDecelerateCurve.instance,
  );

  /// The row flying out of the list from where it was released: 120 ms,
  /// slow at both ends. The rows below then rise as the list's rows move.
  static const MotionSpec flyOut = MotionSpec(
    Duration(milliseconds: 120),
    AccelerateDecelerateCurve.instance,
  );

  /// The reveal colour's circle growing from the action's glyph once the
  /// row passes its threshold, and shrinking back under it: 300 ms, its
  /// radius accelerating.
  static const MotionSpec reveal = MotionSpec(
    Duration(milliseconds: 300),
    AccelerateCurve.instance,
  );

  /// The action's glyph bouncing as the row passes its threshold: 170 ms;
  /// the bounce's shape is the skin's.
  static const MotionSpec bounce = MotionSpec(
    Duration(milliseconds: 170),
    Curves.linear,
  );

  /// The row's trailing corners rounding as it leaves rest, and squaring
  /// as it comes back: 150 ms, linear.
  static const MotionSpec corners = MotionSpec(
    Duration(milliseconds: 150),
    Curves.linear,
  );

  /// How long a row flown out waits for its action to take it out of the
  /// list before it comes back (a refused action): 500 ms. Not a motion: a
  /// window, unscaled by the motion speed.
  static const Duration flyOutHold = Duration(milliseconds: 500);
}

/// `t²`: starts slowly and speeds up, Android's accelerate interpolator.
class AccelerateCurve extends Curve {
  /// The curve.
  const AccelerateCurve();

  /// The one instance.
  static const AccelerateCurve instance = AccelerateCurve();

  @override
  double transformInternal(double t) => t * t;
}
