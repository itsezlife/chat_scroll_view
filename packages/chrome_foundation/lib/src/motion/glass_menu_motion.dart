import 'dart:math' as math;
import 'dart:ui' show Size, lerpDouble;

/// How a **glass menu** grows out of its anchor and pours back into it, as
/// one shape: the anchor's glass stretched into the menu.
///
/// Every function is pure and its clock is in seconds, so a test reads the
/// shape at any moment without a ticker.
///
/// Opening, the width leads on an underdamped spring (damping 0.78, period
/// 0.30 s) and the height follows 20 ms later (0.80, 0.34 s), both passing
/// full size by a percent or two; at [openSeconds] the shape is the menu's.
/// The anchor's own content fades and shrinks to 0.85 over the first 30% of
/// the growth, and the rows fade in over its middle half.
///
/// Closing, the rows fade out first, the width shrinks over
/// [closeWidthSeconds] and the height over [closeSeconds], each on a
/// smoothstep, and the anchor's content comes back from 70% down. A glass
/// anchor then settles with a small squash ([settleWobble]) for
/// [settleSeconds].
abstract final class GlassMenuMotion {
  /// When the open is over.
  static const double openSeconds = 0.7;

  /// How long the height shrinks closing.
  static const double closeSeconds = 0.2;

  /// How long the width shrinks closing.
  static const double closeWidthSeconds = 0.17;

  /// How long a glass anchor settles after the close.
  static const double settleSeconds = 0.45;

  /// How long a press on the control is held to open the menu: the
  /// platform's long press (400 ms on Android). Pointer timing, which a
  /// motion speed does not stretch.
  static const Duration hold = Duration(milliseconds: 400);

  /// How soon after the open a tap inside the control's box closes the
  /// menu: the second tap of a double tap on the control. Pointer timing.
  static const Duration doubleTapWindow = Duration(milliseconds: 300);

  /// [seconds] of this motion's clock as a duration, before any speed.
  static Duration durationOf(double seconds) => Duration(
    microseconds: (seconds * Duration.microsecondsPerSecond).round(),
  );

  /// The open menu's corner radius.
  static const double menuRadius = 22;

  /// The dim over the screen at the open menu: black at this opacity.
  static const double dimOpacity = 0x1A / 0xFF;

  /// A spring released from 0 toward 1, [t] seconds in, with damping ratio
  /// [damping] and undamped period [period].
  static double springStep(double t, double damping, double period) {
    if (t <= 0) return 0;
    final w0 = 2 * math.pi / period;
    final root = math.sqrt(1 - damping * damping);
    final wd = w0 * root;
    return 1 -
        math.exp(-damping * w0 * t) *
            (math.cos(wd * t) + damping / root * math.sin(wd * t));
  }

  /// `3u² − 2u³` of [u] clamped to 0..1.
  static double smoothstep(double u) {
    final x = u.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  /// [x] mapped from [edge0]..[edge1] onto a smoothstep.
  static double smooth(double edge0, double edge1, double x) =>
      smoothstep((x - edge0) / (edge1 - edge0));

  /// The shape's width and height factors (0 the anchor, 1 the menu) [t]
  /// seconds into the open, which started at [from].
  static ({double width, double height}) openAt(double t, {double from = 0}) {
    if (t > openSeconds) return (width: 1, height: 1);
    return (
      width: from + (1 - from) * springStep(t, 0.78, 0.30),
      height: from + (1 - from) * springStep(t - 0.02, 0.80, 0.34),
    );
  }

  /// The shape's factors [t] seconds into the close, which started at
  /// [from].
  static ({double width, double height}) closeAt(double t, {double from = 1}) =>
      (
        width: from * (1 - smoothstep(t / closeWidthSeconds)),
        height: from * (1 - smoothstep(t / closeSeconds)),
      );

  /// A glass anchor's squash [t] seconds after the close's end, for a close
  /// that started at [from]: the anchor is `1 + w / 2` as wide and `1 − w`
  /// as tall.
  static double settleWobble(double t, {double from = 1}) {
    if (t <= 0 || t >= settleSeconds) return 0;
    return 0.07 * from * math.exp(-t / 0.11) * math.sin(2 * math.pi * t / 0.17);
  }

  /// How opaque the rows of a menu hanging below its anchor are at shape
  /// progress [m] (the larger factor).
  static double contentOpacity(double m, {required bool opening}) =>
      opening ? smooth(0.25, 0.75, m) : smooth(0.5, 0.95, m);

  /// How opaque the rows of a menu standing above its anchor are at [m]:
  /// earlier opening, later closing.
  static double contentOpacityAbove(double m, {required bool opening}) =>
      opening ? smooth(0.15, 0.6, m) : smooth(0.6, 1, m);

  /// How opaque the anchor's own content is at [m]: gone by 0.3 opening,
  /// back from 0.7 closing.
  static double anchorContentOpacity(double m, {required bool opening}) =>
      1 - (m / (opening ? 0.3 : 0.7)).clamp(0.0, 1.0);

  /// The scale of the anchor's own content at [m]: down to 0.85 by 0.3.
  static double anchorContentScale(double m) =>
      1 - 0.15 * (m / 0.3).clamp(0.0, 1.0);

  /// How opaque the glass is at [m] when the anchor has no glass of its own
  /// to stretch: it appears over the first quarter of the growth.
  static double glassOpacityWithoutAnchorGlass(double m) =>
      (m / 0.25).clamp(0.0, 1.0);

  /// The smallest scale of the rows of a menu hanging below its anchor,
  /// which grow with the shape's width.
  static const double minContentScale = 0.3;

  /// The corner radius of a shape of [size] at height factor [height], grown
  /// from an anchor of radius [anchorRadius].
  static double radiusOf(Size size, double height, double anchorRadius) =>
      math.min(
        math.min(size.width, size.height) / 2,
        lerpDouble(anchorRadius, menuRadius, height.clamp(0.0, 1.0))!,
      );
}
