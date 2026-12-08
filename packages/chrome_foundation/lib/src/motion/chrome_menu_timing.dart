import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/animation.dart';

/// Timing of a **chrome menu** apart from its look's open and close.
///
/// The hold and the double-tap window are pointer timing, which a motion
/// speed does not stretch; the page turn and the slider's settle are motion,
/// which it does.
abstract final class ChromeMenuTiming {
  /// How long a press is held on a control to open its menu: the platform's
  /// long press (400 ms on Android).
  static const Duration hold = Duration(milliseconds: 400);

  /// How soon after the open a press inside the control's box closes the
  /// menu: the second tap of a double tap on the control.
  static const Duration doubleTapWindow = Duration(milliseconds: 300);

  /// A page of the menu opening or closing: 300 ms on the ease
  /// `cubic-bezier(0.25, 0.1, 0.25, 1)`, the rows sliding in from the side
  /// the page opens on while the menu resizes.
  static const MotionSpec page = MotionSpec(
    Duration(milliseconds: 300),
    Curves.ease,
  );

  /// A speed slider's value set from outside sliding to its place: 220 ms
  /// ease out quint.
  static const MotionSpec sliderSettle = MotionSpec(
    Duration(milliseconds: 220),
    Curves.easeOutQuint,
  );
}
