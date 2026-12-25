import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// All a chip's picture draws at one moment of its activation: the still one,
/// and what plays over it.
@immutable
final class ReactionActivationFrame {
  /// A frame.
  const ReactionActivationFrame({
    required this.still,
    this.stillOpacity = 1,
    this.played,
    this.playedOpacity = 1,
  });

  /// Where the still picture is.
  final Rect still;

  /// How much of it shows.
  final double stillOpacity;

  /// Where the content that plays is; null while there is none.
  final Rect? played;

  /// How much of it shows.
  final double playedOpacity;
}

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

  // Of a still picture that has no content to play over it.
  double _stillScaleAt(Duration elapsed);

  /// What the chip whose picture is at [picture] draws [elapsed] after the
  /// first frame was there to play, null before; [hasContent] is whether
  /// there is content to play, and [fading] how long ago it ended.
  ///
  /// Before the start this is [picture] alone, where a flight's picture
  /// lands; the first frame played takes its place there.
  ReactionActivationFrame frameAt(
    Rect picture, {
    Duration? elapsed,
    bool hasContent = true,
    Duration? fading,
  }) {
    Rect scaled(double scale) => Rect.fromCenter(
      center: picture.center,
      width: picture.width * scale,
      height: picture.height * scale,
    );
    return switch (elapsed) {
      null => ReactionActivationFrame(still: picture),
      final elapsed when !hasContent => ReactionActivationFrame(
        still: scaled(_stillScaleAt(elapsed)),
      ),
      final elapsed => ReactionActivationFrame(
        still: picture,
        stillOpacity: fading == null ? 0 : 1,
        played: scaled(scaleAt(elapsed)),
        playedOpacity: switch (fading) {
          final since? =>
            1 -
                (since.inMicroseconds / math.max(1, fade.inMicroseconds)).clamp(
                  0.0,
                  1.0,
                ),
          null => 1,
        },
      ),
    };
  }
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
  double _stillScaleAt(Duration elapsed) => scaleAt(elapsed);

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
  double _stillScaleAt(Duration elapsed) => 1;

  @override
  double get largest => scale * artwork;

  @override
  Duration get duration => Duration.zero;

  @override
  double scaleAt(Duration elapsed) => largest;
}
