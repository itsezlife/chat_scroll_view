import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';

/// The screen as the light of a front camera: a glow that is brightest at the
/// edges, and lets the picture through in the middle.
@immutable
final class RecordLightSpec extends Equatable {
  /// Creates a spec; the defaults are Android's.
  const RecordLightSpec({
    this.middle = const FractionalOffset(0.5, 0.4),
    this.shift = Offset.zero,
    this.reach = 1.35,
    this.reachDark = 2.7,
    this.inner = 0.22,
    this.innerDark = 0.9,
    this.outer = 1,
    this.innerAlpha = 0,
    this.isUnder = true,
    this.isOver = true,
  });

  /// iOS: one glow over the picture, all of it there from the start.
  static const RecordLightSpec ios = RecordLightSpec(
    middle: null,
    shift: Offset(0, -10),
    reach: 2,
    reachDark: 2,
    inner: 0.2,
    innerDark: 0.2,
    outer: 0.6,
    innerAlpha: 0.25,
    isUnder: false,
  );

  /// Where its middle is on the screen; null for the middle of the circle.
  final FractionalOffset? middle;

  /// How far from there it is.
  final Offset shift;

  /// Its radius, as a share of half the shorter side of the screen.
  final double reach;

  /// The radius it comes in from.
  final double reachDark;

  /// Up to where it is no brighter than in the middle, as a share of the
  /// radius.
  final double inner;

  /// The same as it comes in.
  final double innerDark;

  /// From where on it is as bright as it gets, as a share of the radius.
  final double outer;

  /// How bright its middle is, 0 to 1.
  final double innerAlpha;

  /// Whether it lies under the circle.
  final bool isUnder;

  /// Whether it lies over the circle and its ring; with [isUnder] it is there
  /// twice, and brighter around the circle.
  final bool isOver;

  /// A copy with the given values replaced. [inCircle] has its middle in the
  /// middle of the circle.
  RecordLightSpec copyWith({
    FractionalOffset? middle,
    bool inCircle = false,
    Offset? shift,
    double? reach,
    double? reachDark,
    double? inner,
    double? innerDark,
    double? outer,
    double? innerAlpha,
    bool? isUnder,
    bool? isOver,
  }) => RecordLightSpec(
    middle: inCircle ? null : middle ?? this.middle,
    shift: shift ?? this.shift,
    reach: reach ?? this.reach,
    reachDark: reachDark ?? this.reachDark,
    inner: inner ?? this.inner,
    innerDark: innerDark ?? this.innerDark,
    outer: outer ?? this.outer,
    innerAlpha: innerAlpha ?? this.innerAlpha,
    isUnder: isUnder ?? this.isUnder,
    isOver: isOver ?? this.isOver,
  );

  @override
  List<Object?> get props => [
    middle,
    shift,
    reach,
    reachDark,
    inner,
    innerDark,
    outer,
    innerAlpha,
    isUnder,
    isOver,
  ];
}

/// One layer of the light at one instant.
@immutable
final class RecordLightFrame {
  /// A frame with every value given.
  const RecordLightFrame({
    required this.centre,
    required this.radius,
    required this.inner,
    required this.outer,
    required this.innerAlpha,
    required this.alpha,
  });

  /// The light of [spec] on a [screen] whose [circle] has the picture, [light]
  /// of the way on.
  factory RecordLightFrame.at(
    double light,
    RecordLightSpec spec, {
    required Size screen,
    required Rect circle,
  }) {
    final t = light.clamp(0.0, 1.0);
    return RecordLightFrame(
      centre: (spec.middle?.alongSize(screen) ?? circle.center) + spec.shift,
      radius:
          math.min(screen.width, screen.height) /
          2 *
          lerpDouble(spec.reachDark, spec.reach, t)!,
      inner: lerpDouble(spec.innerDark, spec.inner, t)!,
      outer: spec.outer,
      innerAlpha: spec.innerAlpha,
      alpha: t,
    );
  }

  /// The middle of the glow.
  final Offset centre;

  /// Its radius.
  final double radius;

  /// Where it begins to grow brighter, as a share of [radius].
  final double inner;

  /// Where it is brightest, as a share of [radius].
  final double outer;

  /// The opacity of its middle, before [alpha].
  final double innerAlpha;

  /// The opacity of all of it.
  final double alpha;

  /// How bright this layer is at [place], 0 to 1.
  double brightnessAt(Offset place) {
    if (radius <= 0) return 0;
    final way = (place - centre).distance / radius;
    final share = outer <= inner
        ? (way < inner ? 0.0 : 1.0)
        : ((way - inner) / (outer - inner)).clamp(0.0, 1.0);
    return alpha * lerpDouble(innerAlpha, 1, share)!;
  }
}

/// Draws one layer of the light in [color].
final class RecordLightPainter extends CustomPainter {
  /// The light of [spec], [light] of the way on, around [circle].
  const RecordLightPainter({
    required this.light,
    required this.color,
    required this.circle,
    required this.spec,
  });

  /// How far it is on, 0 to 1.
  final double light;

  /// Its colour.
  final Color color;

  /// The circle with the picture.
  final Rect circle;

  /// Its form.
  final RecordLightSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RecordLightFrame.at(
      light,
      spec,
      screen: size,
      circle: circle,
    );
    if (frame.radius <= 0 || frame.alpha <= 0) return;
    final glow = Rect.fromCircle(center: frame.centre, radius: frame.radius);
    final middle = color.withValues(
      alpha: color.a * frame.innerAlpha * frame.alpha,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            middle,
            middle,
            color.withValues(alpha: color.a * frame.alpha),
          ],
          stops: [0, frame.inner, frame.outer],
        ).createShader(glow),
    );
  }

  @override
  bool shouldRepaint(RecordLightPainter oldDelegate) =>
      oldDelegate.light != light ||
      oldDelegate.color != color ||
      oldDelegate.circle != circle ||
      oldDelegate.spec != spec;
}
