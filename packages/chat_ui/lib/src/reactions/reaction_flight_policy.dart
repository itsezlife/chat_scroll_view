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
    required this.quickLead,
    required this.move,
    required this.effectFrom,
    required this.fade,
    required this.effectExtent,
  });

  /// A straight move, the effect before it lands; one run in a chat.
  const factory ReactionFlightPolicy.mobile({
    Duration lead,
    Duration quickLead,
    Duration move,
    double effectFrom,
    Duration fade,
    double effectExtent,
    double landing,
  }) = ReactionFlightPolicy$Mobile;

  /// An arc, the effect as it lands; one run on a chip.
  const factory ReactionFlightPolicy.desktop({
    Duration lead,
    Duration quickLead,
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

  /// From the choice to the start of a move.
  final Duration lead;

  /// From a quick reaction (a double press) to its effect in place: the
  /// message changes first.
  final Duration quickLead;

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

  /// The effect's box around the chip's [picture].
  Rect effectBoxAt(Rect picture);

  /// All a run draws at one moment, its chip's picture at [to] now. The
  /// picture leaves [from] (null for an effect in place) and is [way] of the
  /// way; the effect has played for [effect], null before it starts; the run
  /// has been giving way for [fading], null while it does not.
  ReactionFlightFrame frameAt({
    required Rect? from,
    required Rect to,
    required double way,
    Duration? effect,
    Duration? fading,
  }) => ReactionFlightFrame(
    picture: switch (from) {
      final from? when way < 1 => pictureAt(from, to, way),
      _ => null,
    },
    effect: switch (effect) {
      final elapsed? => ReactionFlightEffect(
        box: effectBoxAt(to),
        elapsed: elapsed,
      ),
      null => null,
    },
    opacity: opacityAt(fading),
  );

  /// How much shows of a run that has been giving way for [fading].
  double opacityAt(Duration? fading) => switch (fading) {
    final since? =>
      1 -
          (since.inMicroseconds / math.max(1, fade.inMicroseconds)).clamp(
            0.0,
            1.0,
          ),
    null => 1,
  };
}

/// The effect of a run at one moment.
@immutable
final class ReactionFlightEffect {
  /// An effect in [box].
  const ReactionFlightEffect({required this.box, required this.elapsed});

  /// Its box.
  final Rect box;

  /// How long it has played.
  final Duration elapsed;
}

/// All a run draws at one moment, on the screen: what is in the effect's box
/// is a function of how long it has played (`ReactionSwarm`,
/// `ReactionPeopleThrow`).
@immutable
final class ReactionFlightFrame {
  /// A frame.
  const ReactionFlightFrame({
    required this.picture,
    required this.effect,
    required this.opacity,
  });

  /// The picture on its way, over the effect; null before it leaves and once
  /// it has landed.
  final Rect? picture;

  /// The effect; null before it starts.
  final ReactionFlightEffect? effect;

  /// How much of all of it shows.
  final double opacity;
}

/// A phone's.
final class ReactionFlightPolicy$Mobile extends ReactionFlightPolicy {
  /// The phone rule.
  const ReactionFlightPolicy$Mobile({
    super.lead = Duration.zero,
    super.quickLead = const Duration(milliseconds: 50),
    super.move = const Duration(milliseconds: 350),
    super.effectFrom = 0.7,
    super.fade = const Duration(milliseconds: 150),
    super.effectExtent = 80,
    this.landing = 20,
  }) : super._();

  /// The side the picture lands with, at the top left of the chip's picture,
  /// and whose middle is the effect's. A custom emoji's picture is larger.
  final double landing;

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
    // The corner moves, not the middle: the side follows the way across.
    return Rect.fromLTWH(
      from.left * (1 - across) + to.left * across,
      from.top * (1 - down) + to.top * down,
      from.width * (1 - across) + landing * across,
      from.height * (1 - across) + landing * across,
    );
  }

  @override
  Rect effectBoxAt(Rect picture) => Rect.fromCenter(
    center: picture.topLeft + Offset(landing / 2, landing / 2),
    width: effectExtent,
    height: effectExtent,
  );
}

/// A desktop's.
final class ReactionFlightPolicy$Desktop extends ReactionFlightPolicy {
  /// The desktop rule.
  const ReactionFlightPolicy$Desktop({
    super.lead = Duration.zero,
    super.quickLead = Duration.zero,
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

  @override
  Rect effectBoxAt(Rect picture) => Rect.fromCenter(
    center: picture.center,
    width: effectExtent,
    height: effectExtent,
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
