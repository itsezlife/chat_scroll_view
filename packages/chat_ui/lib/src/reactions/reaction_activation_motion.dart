import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// How a chip's picture swells while it plays what a reaction does as it is
/// chosen (`ReactionRole.activate`): its side over time, as a part of the
/// picture's own.
///
/// Pure: the chip asks it for a scale, a test asks the same.
@immutable
sealed class ReactionActivationMotion {
  const ReactionActivationMotion._({required this.fade});

  /// For content drawn to its edges: the picture itself swells to [peak],
  /// holds, dips to [dip] and comes to rest.
  const factory ReactionActivationMotion.swell({
    double peak,
    double dip,
    Duration rise,
    Duration hold,
    Duration fall,
    Duration settle,
    Duration fade,
  }) = ReactionActivationMotion$Swell;

  /// For content that swells inside a margin of its own: a box of [scale]
  /// times the picture, as it is. Its last frame then falls on the still
  /// picture it fades to. [artwork] makes up for content without that margin.
  const factory ReactionActivationMotion.framed({
    double scale,
    double artwork,
    Duration fade,
  }) = ReactionActivationMotion$Framed;

  /// How long the played picture takes to fade over the still one once it
  /// has ended.
  final Duration fade;

  /// The largest scale: what the content is decoded for.
  double get largest;

  /// How long the scale moves; what plays may go on after it.
  Duration get duration;

  /// The scale [elapsed] after the start.
  double scaleAt(Duration elapsed);
}

/// The picture itself swells.
final class ReactionActivationMotion$Swell extends ReactionActivationMotion {
  /// See [ReactionActivationMotion.swell].
  const ReactionActivationMotion$Swell({
    this.peak = 1.45,
    this.dip = 0.85,
    this.rise = const Duration(milliseconds: 130),
    this.hold = const Duration(milliseconds: 170),
    this.fall = const Duration(milliseconds: 180),
    this.settle = const Duration(milliseconds: 120),
    super.fade = const Duration(milliseconds: 200),
  }) : super._();

  /// The scale at the top.
  final double peak;

  /// The scale it falls to before it rests at 1.
  final double dip;

  /// From the start to the [peak].
  final Duration rise;

  /// How long it stays there.
  final Duration hold;

  /// From the [peak] to the [dip].
  final Duration fall;

  /// From the [dip] to rest.
  final Duration settle;

  @override
  double get largest => peak;

  @override
  Duration get duration => rise + hold + fall + settle;

  @override
  double scaleAt(Duration elapsed) {
    double part(Duration from, Duration lasts) => lasts == Duration.zero
        ? 1
        : ((elapsed - from).inMicroseconds / lasts.inMicroseconds).clamp(
            0.0,
            1.0,
          );
    double between(double from, double to, double t) => from + (to - from) * t;
    if (elapsed < rise) {
      return between(1, peak, Curves.easeOut.transform(part(.zero, rise)));
    }
    if (elapsed < rise + hold) return peak;
    if (elapsed < rise + hold + fall) {
      final t = Curves.easeInOut.transform(part(rise + hold, fall));
      return between(peak, dip, t);
    }
    final t = Curves.easeOut.transform(part(rise + hold + fall, settle));
    return between(dip, 1, t);
  }
}

/// The content swells inside its own margin.
final class ReactionActivationMotion$Framed extends ReactionActivationMotion {
  /// See [ReactionActivationMotion.framed].
  const ReactionActivationMotion$Framed({
    this.scale = 2,
    this.artwork = 1,
    super.fade = const Duration(milliseconds: 200),
  }) : super._();

  /// The side of the content's box, as a part of the picture's.
  final double scale;

  /// The side of the content in that box, as a part of it: 1 for content
  /// drawn with a margin of half the box, half for content drawn to its
  /// edges, which then rests as large as the still picture.
  final double artwork;

  @override
  double get largest => scale * artwork;

  @override
  Duration get duration => Duration.zero;

  @override
  double scaleAt(Duration elapsed) => largest;
}
