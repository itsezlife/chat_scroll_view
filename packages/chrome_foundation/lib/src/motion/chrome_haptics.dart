import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The chrome's haptic feedback: one rule per gesture for every surface
/// that plays it, so a hold a menu, a peek and a list each accept is felt
/// the same.
abstract final class ChromeHaptics {
  /// A long press was accepted (a menu or a peek opened by a hold, a row
  /// selected by one): the platform's long-press feedback on Android, a
  /// medium impact on iOS, nothing where there is no motor to drive.
  static Future<void> longPress() => switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.fuchsia => HapticFeedback.vibrate(),
    TargetPlatform.iOS => HapticFeedback.mediumImpact(),
    _ => Future<void>.value(),
  };
}
