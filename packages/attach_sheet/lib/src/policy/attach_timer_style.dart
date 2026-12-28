import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// How the control that says how long an item stays after it is opened looks
/// and moves in the viewer's caption.
@immutable
final class AttachTimerStyle {
  /// A control's look.
  const AttachTimerStyle({
    this.extent = 44,
    this.markSize = 21,
    this.fontSize = 12,
    this.change = const MotionSpec(
      Duration(milliseconds: 350),
      Curves.easeOutQuint,
    ),
    this.reveal = const MotionSpec(
      Duration(milliseconds: 200),
      Curves.easeInOut,
    ),
    this.hintHold = const Duration(milliseconds: 3500),
    this.hintGap = 4,
    this.hintMetrics = const ChromeTooltipMetrics(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      radius: 12,
      fontSize: 14,
      maxWidth: 260,
    ),
    this.menuWidth = 200,
    this.aboutHeight = 48,
    this.aboutFontSize = 13,
  });

  /// The square a press takes.
  final double extent;

  /// How wide the ring and the disc are.
  final double markSize;

  /// The size of the seconds on the disc.
  final double fontSize;

  /// How the ring turns into the disc and back.
  final MotionSpec change;

  /// How it leaves while the keyboard is up, and how its words come and go.
  final MotionSpec reveal;

  /// How long the words over it stay after a choice.
  final Duration hintHold;

  /// The room between the words and the control.
  final double hintGap;

  /// The box of the words.
  final ChromeTooltipMetrics hintMetrics;

  /// The least the menu is wide.
  final double menuWidth;

  /// The height of what the menu asks, over its values.
  final double aboutHeight;

  /// The text size of it.
  final double aboutFontSize;
}
