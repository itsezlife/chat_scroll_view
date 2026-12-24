import 'dart:math' as math;

import 'package:chat_ui/src/reactions/reaction_flight_policy.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// One copy of the swarm at one moment, placed in the effect's box.
@immutable
final class ReactionSwarmCopy {
  /// A copy.
  const ReactionSwarmCopy({
    required this.center,
    required this.size,
    this.opacity = 1,
    this.angle = 0,
    this.mirrored = false,
  });

  /// Its middle; past the box's edges as it is thrown.
  final Offset center;

  /// Its side; 0 before it comes and after it goes.
  final double size;

  /// How much of it shows.
  final double opacity;

  /// Its turn, in radians.
  final double angle;

  /// Whether it is drawn left to right reversed.
  final bool mirrored;
}

/// The effect around a chip whose reaction has no content for one: small
/// copies of the reaction thrown out of the chip, falling and gone.
///
/// A swarm is drawn from its [math.Random] once; where its copies are is
/// then a function of the time alone.
@immutable
sealed class ReactionSwarm {
  const ReactionSwarm._();

  /// A swarm as [policy]'s family throws it.
  factory ReactionSwarm.of(ReactionFlightPolicy policy, math.Random random) =>
      switch (policy) {
        ReactionFlightPolicy$Mobile() => ReactionSwarm.mobile(
          extent: policy.effectExtent,
          random: random,
        ),
        ReactionFlightPolicy$Desktop() => ReactionSwarm.desktop(
          extent: policy.effectExtent,
          random: random,
        ),
      };

  /// A phone's: copies spread over the box's width, turned and mirrored,
  /// shrinking as they leave its bottom.
  factory ReactionSwarm.mobile({
    required double extent,
    required math.Random random,
  }) = ReactionSwarm$Mobile;

  /// A desktop's: upright copies on arcs of their own, each with its own
  /// life.
  factory ReactionSwarm.desktop({
    required double extent,
    required math.Random random,
  }) = ReactionSwarm$Desktop;

  /// How many copies there are.
  int get count;

  /// When the last copy is gone.
  Duration get duration;

  /// The largest side a copy reaches.
  double get largest;

  /// The [index]th copy [elapsed] after the start.
  ReactionSwarmCopy copyAt(int index, Duration elapsed);
}

typedef _Thrown = ({
  double fromY,
  double toX,
  double topY,
  double fromSize,
  double toSize,
  double angle,
  bool mirrored,
});

/// A phone's swarm.
final class ReactionSwarm$Mobile extends ReactionSwarm {
  /// Throws the copies in a box of [extent].
  factory ReactionSwarm$Mobile({
    required double extent,
    required math.Random random,
  }) {
    final copies = <_Thrown>[];
    for (var i = 0; i < _count; i++) {
      final end = _freest(copies, extent, random);
      final size = extent * (0.05 + 0.1 * random.nextDouble());
      copies.add((
        fromY: extent * (0.45 + 0.1 * random.nextDouble()),
        toX: end.dx,
        topY: end.dy,
        fromSize: size,
        toSize: size * (1.5 + 0.5 * random.nextDouble()),
        angle: _turn * (random.nextDouble() * 2 - 1),
        mirrored: random.nextBool(),
      ));
    }
    return ReactionSwarm$Mobile._(extent, copies);
  }

  const ReactionSwarm$Mobile._(this._extent, this._copies) : super._();

  static const int _count = 7;

  @override
  int get count => _count;

  /// The largest turn: 20 degrees.
  static const double _turn = 20 * math.pi / 180;

  /// How much of the time a copy rises.
  static const double _rising = 0.3;

  /// The way past the box's lower part on which a copy shrinks to nothing.
  static const double _vanish = 16;

  static const Curve _out = Cubic(0, 0, 0.58, 1);
  static const Curve _in = Cubic(0.42, 0, 1, 1);

  final double _extent;
  final List<_Thrown> _copies;

  // Of twenty places the one farthest from the copies so far.
  static Offset _freest(
    List<_Thrown> copies,
    double extent,
    math.Random random,
  ) {
    var best = Offset.zero;
    var free = -1.0;
    for (var i = 0; i < 20; i++) {
      final place = Offset(
        extent * random.nextDouble(),
        extent * 0.5 * random.nextDouble(),
      );
      final nearest = copies.fold(
        double.infinity,
        (nearest, copy) => math.min(
          nearest,
          (Offset(copy.toX, copy.topY) - place).distanceSquared,
        ),
      );
      if (nearest > free) {
        free = nearest;
        best = place;
      }
    }
    return best;
  }

  @override
  Duration get duration => const Duration(milliseconds: 1028);

  @override
  double get largest => _extent * 0.15 * 2;

  @override
  ReactionSwarmCopy copyAt(int index, Duration elapsed) {
    final copy = _copies[index];
    final t = (elapsed.inMicroseconds / duration.inMicroseconds).clamp(
      0.0,
      1.0,
    );
    final out = _out.transform(t);
    final x = _extent / 2 + (copy.toX - _extent / 2) * out;
    final y = t < _rising
        ? copy.fromY + (copy.topY - copy.fromY) * _out.transform(t / _rising)
        : copy.topY + _extent * _in.transform((t - _rising) / (1 - _rising));
    final left = (1 - (y - _extent * 0.8) / _vanish).clamp(0.0, 1.0);
    return ReactionSwarmCopy(
      center: Offset(x, y),
      size: (copy.fromSize + (copy.toSize - copy.fromSize) * out) * left,
      opacity: t == 1 ? 0 : left * (t / 0.2).clamp(0.0, 1.0),
      angle: copy.angle,
      mirrored: copy.mirrored,
    );
  }
}

typedef _Arc = ({
  double scale,
  Duration life,
  double rise,
  double toX,
  double toY,
});

/// A desktop's swarm.
final class ReactionSwarm$Desktop extends ReactionSwarm {
  /// Throws the copies from the middle of a box of [extent].
  factory ReactionSwarm$Desktop({
    required double extent,
    required math.Random random,
  }) {
    // How far a copy is thrown: 48 of a box of 64.
    final reach = extent * 0.75;
    double between(double from, double to) =>
        from + (to - from) * random.nextDouble();
    return ReactionSwarm$Desktop._(extent, [
      for (var i = 0; i < _count; i++)
        () {
          final scale = between(0.6, 0.9);
          return (
            scale: scale,
            life: Duration(milliseconds: between(700, 1400).round()),
            rise: between(
              reach / 4,
              math.max(reach - _side * scale / 2, reach / 4 + 1),
            ),
            toX: between(-reach, reach),
            toY: between(reach * 0.75, reach),
          );
        }(),
    ]);
  }

  const ReactionSwarm$Desktop._(this._extent, this._copies) : super._();

  static const int _count = 7;

  @override
  int get count => _count;

  /// A copy's side before its scale: the picture of a custom emoji's chip.
  static const double _side = 20;

  static const Duration _scaling = Duration(milliseconds: 200);

  final double _extent;
  final List<_Arc> _copies;

  @override
  Duration get duration => const Duration(milliseconds: 1400);

  @override
  double get largest => _side * 0.9;

  @override
  ReactionSwarmCopy copyAt(int index, Duration elapsed) {
    final copy = _copies[index];
    final middle = Offset(_extent / 2, _extent / 2);
    if (elapsed >= copy.life) {
      return ReactionSwarmCopy(center: middle, size: 0, opacity: 0);
    }
    final t = elapsed.inMicroseconds / copy.life.inMicroseconds;
    final scaling = _scaling.inMicroseconds;
    final there = math.min(
      1,
      math.min(
        elapsed.inMicroseconds / scaling,
        (copy.life - elapsed).inMicroseconds / scaling,
      ),
    );
    return ReactionSwarmCopy(
      center:
          middle +
          Offset(copy.toX * t, ReactionArc.at(copy.toY, rise: copy.rise, t: t)),
      size: _side * copy.scale * there,
    );
  }
}
