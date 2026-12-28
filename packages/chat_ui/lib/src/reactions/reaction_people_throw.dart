import 'dart:math' as math;
import 'dart:ui';

import 'package:chat_ui/src/reactions/reaction_swarm.dart';
import 'package:flutter/foundation.dart';

/// The pictures of who reacted, thrown out of the chip beside its effect:
/// how a group's unread reaction says whose it is.
///
/// Drawn from its random once; where a picture is is then a function of the
/// time alone. Each rises from the middle of the effect's box to a place of
/// its own, away from the others, sinks slowly, and shrinks to nothing
/// before the effect is over.
@immutable
final class ReactionPeopleThrow {
  /// Throws [count] pictures in a box of [extent], beside an effect that
  /// [lasts] this long.
  factory ReactionPeopleThrow({
    required int count,
    required double extent,
    required Duration lasts,
    required math.Random random,
  }) {
    final thrown = <_Thrown>[];
    for (var i = 0; i < count; i++) {
      thrown.add((
        to: _placeBeside(thrown, random),
        jump: 0.3 + 0.1 * random.nextDouble(),
        scale: 0.8 + 0.4 * random.nextDouble(),
        turn: _turn * random.nextDouble(),
        leavesAt: lasts - Duration(milliseconds: 400 + random.nextInt(200)),
      ));
    }
    return ReactionPeopleThrow._(extent, thrown);
  }

  const ReactionPeopleThrow._(this._extent, this._thrown);

  /// A picture's side before its scale.
  static const double side = 16;

  /// How long a picture is on its way out.
  static const Duration out = Duration(milliseconds: 350);

  /// How long it takes to shrink away.
  static const Duration leaving = Duration(milliseconds: 150);

  static const double _turn = math.pi / 3;
  static const Duration _turning = Duration(seconds: 4);

  /// How far a picture sinks in a second, once it is out.
  static const double _sinks = 40;

  final double _extent;
  final List<_Thrown> _thrown;

  /// How many pictures there are.
  int get count => _thrown.length;

  /// The largest side a picture reaches.
  double get largest => side * 1.2;

  /// The [index]th picture [elapsed] after the start.
  ReactionSwarmCopy pictureAt(int index, Duration elapsed) {
    final thrown = _thrown[index];
    final t = (elapsed.inMicroseconds / out.inMicroseconds).clamp(0.0, 1.0);
    final left =
        ((elapsed - thrown.leavesAt).inMicroseconds / leaving.inMicroseconds)
            .clamp(0.0, 1.0);
    final past = math.max(0, (elapsed - out).inMicroseconds);
    final jump = thrown.jump * (1 - (2 * t - 1).abs());
    return ReactionSwarmCopy(
      center: Offset(
        _extent * lerpDouble(0.5, thrown.to.dx, t)!,
        _extent * (lerpDouble(0.5, thrown.to.dy, t)! - jump) +
            _sinks * past / Duration.microsecondsPerSecond,
      ),
      size: side * thrown.scale * t * (1 - left),
      angle: thrown.turn * elapsed.inMicroseconds / _turning.inMicroseconds,
    );
  }

  // The first goes anywhere in the upper part; each other to the one of ten
  // places the farthest from those before it.
  static Offset _placeBeside(List<_Thrown> thrown, math.Random random) {
    double x() => 0.2 + 0.6 * random.nextDouble();
    if (thrown.isEmpty) return Offset(x(), 0.4 * random.nextDouble());
    double room(Offset place) => thrown
        .map((other) => (other.to - place).distanceSquared)
        .reduce(math.min);
    return [
      for (var i = 0; i < 10; i++) Offset(x(), 0.2 + 0.4 * random.nextDouble()),
    ].reduce((best, place) => room(place) > room(best) ? place : best);
  }
}

typedef _Thrown = ({
  Offset to,
  double jump,
  double scale,
  double turn,
  Duration leavesAt,
});
