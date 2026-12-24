import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// How one platform family sends a chosen reaction to its chip: the times of
/// a run, the way it takes, and the effect at its end.
///
/// Pure: the run's session asks it where the picture is, a test asks the
/// same.
@immutable
sealed class ReactionFlightPolicy {
  const ReactionFlightPolicy._({
    required this.lead,
    required this.placeLead,
    required this.move,
    required this.effectFrom,
    required this.fade,
    required this.effectExtent,
  });

  /// A straight move, the effect before it lands; one run in a chat.
  const factory ReactionFlightPolicy.mobile({
    Duration lead,
    Duration placeLead,
    Duration move,
    double effectFrom,
    Duration fade,
    double effectExtent,
  }) = ReactionFlightPolicy$Mobile;

  /// An arc, the effect as it lands; one run on a chip.
  const factory ReactionFlightPolicy.desktop({
    Duration lead,
    Duration placeLead,
    Duration move,
    double effectFrom,
    Duration fade,
    double effectExtent,
  }) = ReactionFlightPolicy$Desktop;

  /// The longest an effect plays, whatever its content.
  static const Duration effectCap = Duration(milliseconds: 2000);

  /// How long a run waits for a chip that is not on the screen yet: a row
  /// not laid out again by then is not going to be.
  static const Duration patience = Duration(milliseconds: 500);

  /// From the choice to the start of the move.
  final Duration lead;

  /// How long the small copies wait when the effect plays in place: a new
  /// chip is coming in there.
  final Duration placeLead;

  /// How long the picture is on its way.
  final Duration move;

  /// How much of the way is behind when the effect starts.
  final double effectFrom;

  /// How long a run that gives way takes to fade.
  final Duration fade;

  /// Whether a new run takes the place of every other of the chat, or only
  /// of one on the same chip.
  bool get onePerChat;

  /// Whether an effect may throw out the pictures of who reacted.
  bool get throwsPeople;

  /// The side of the effect's box, centred on the chip's picture.
  final double effectExtent;

  /// Where the picture is at [t] of its way between two places.
  Rect pictureAt(Rect from, Rect to, double t);
}

/// A phone's.
final class ReactionFlightPolicy$Mobile extends ReactionFlightPolicy {
  /// The phone rule.
  const ReactionFlightPolicy$Mobile({
    super.lead = const Duration(milliseconds: 50),
    super.placeLead = const Duration(milliseconds: 60),
    super.move = const Duration(milliseconds: 350),
    super.effectFrom = 0.7,
    super.fade = const Duration(milliseconds: 150),
    super.effectExtent = 80,
  }) : super._();

  static const Curve _default = Cubic(0.25, 0.1, 0.25, 1);
  static const Curve _quint = Cubic(0.23, 1, 0.32, 1);

  @override
  bool get onePerChat => true;

  @override
  bool get throwsPeople => true;

  @override
  Rect pictureAt(Rect from, Rect to, double t) {
    final eased = _default.transform(t);
    final across = _quint.transform(eased);
    final down = _default.transform(eased);
    return Rect.fromCenter(
      center: Offset(
        from.center.dx + (to.center.dx - from.center.dx) * across,
        from.center.dy + (to.center.dy - from.center.dy) * down,
      ),
      width: from.width + (to.width - from.width) * across,
      height: from.height + (to.height - from.height) * across,
    );
  }
}

/// A desktop's.
final class ReactionFlightPolicy$Desktop extends ReactionFlightPolicy {
  /// The desktop rule.
  const ReactionFlightPolicy$Desktop({
    super.lead = Duration.zero,
    super.placeLead = Duration.zero,
    super.move = const Duration(milliseconds: 300),
    super.effectFrom = 1,
    super.fade = Duration.zero,
    super.effectExtent = 64,
  }) : super._();

  /// How far above the higher of its ends the arc goes.
  static const double rise = 50;

  @override
  bool get onePerChat => false;

  @override
  bool get throwsPeople => false;

  @override
  Rect pictureAt(Rect from, Rect to, double t) => Rect.fromLTWH(
    from.left + (to.left - from.left) * t,
    from.top + ReactionArc.at(to.top - from.top, rise: rise, t: t),
    from.width + (to.width - from.width) * t,
    from.height + (to.height - from.height) * t,
  );
}

/// A thrown thing's height over time: a parabola through its two ends.
abstract final class ReactionArc {
  /// The distance below the start at [t], for an end [drop] below it (above,
  /// when negative) and a top [rise] over the higher of the two.
  static double at(double drop, {required double rise, required double t}) {
    final top = math.min(0, drop) - rise;
    // y = a t² + b t, through (1, drop), its lowest value `top`.
    final b = -2 * (math.sqrt(top * top - top * drop) - top);
    return (drop - b) * t * t + b * t;
  }
}
