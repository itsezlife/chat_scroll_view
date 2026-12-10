import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/animation.dart';

/// Timing of a **rolling text** (`ChromeRollingMotion`): how long a changed
/// part takes to roll out and the new one in.
abstract final class ChromeTextRollTiming {
  /// A changing label: 320 ms, ease out quint.
  static const MotionSpec standard = MotionSpec(
    Duration(milliseconds: 320),
    Curves.easeOutQuint,
  );

  /// A value that changes as a control moves (a speed slider's): 165 ms,
  /// ease out quint.
  static const MotionSpec quick = MotionSpec(
    Duration(milliseconds: 165),
    Curves.easeOutQuint,
  );

  /// A number rolling digit by digit (`ChromeNumberText`): 150 ms.
  static const Duration number = Duration(milliseconds: 150);

  /// A "#N" number rolling digit by digit: 180 ms.
  static const Duration numberPrefixed = Duration(milliseconds: 180);
}
