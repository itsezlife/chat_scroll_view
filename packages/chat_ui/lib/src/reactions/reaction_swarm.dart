import 'dart:math' as math;

import 'package:chat_ui/src/reactions/reaction_flight_policy.dart';
import 'package:content_model/content_model.dart';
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

/// Which copies a phone throws around a chip whose reaction has no content
/// for an effect.
enum ReactionThrow {
  /// Twelve small copies out of the picture, up and then down past the chip,
  /// the lowest first (`ReactionSwarm.burst`); of a custom emoji the [spread].
  burst,

  /// Seven large copies over the width of the effect's box, for every
  /// reaction (`ReactionSwarm.mobile`).
  spread,
}

/// The effect around a chip whose reaction has no content for one: small
/// copies of the reaction thrown out of the chip, falling and gone.
///
/// A swarm is drawn from its [math.Random] once; where its copies are is
/// then a function of the time alone.
@immutable
sealed class ReactionSwarm {
  const ReactionSwarm._();

  /// The swarm of [reaction] as [policy]'s family throws it.
  factory ReactionSwarm.of(
    ReactionFlightPolicy policy,
    Reaction reaction,
    math.Random random,
  ) => switch ((policy, reaction)) {
    (
      ReactionFlightPolicy$Mobile(thrown: ReactionThrow.burst),
      Reaction$Emoji(),
    ) =>
      ReactionSwarm.burst(extent: policy.effectExtent, random: random),
    (ReactionFlightPolicy$Mobile(), _) => ReactionSwarm.mobile(
      extent: policy.effectExtent,
      random: random,
    ),
    (ReactionFlightPolicy$Desktop(), _) => ReactionSwarm.desktop(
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

  /// A phone's: many small copies out of the picture, up to places of their
  /// own over it, then down past the chip, the lowest first.
  factory ReactionSwarm.burst({
    required double extent,
    required math.Random random,
    int count,
  }) = ReactionSwarm$Burst;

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

typedef _Burst = ({
  double toX,
  double topY,
  double driftX,
  double size,
  double angle,
  bool mirrored,
  Duration life,
});

/// A phone's swarm of a set emoji.
final class ReactionSwarm$Burst extends ReactionSwarm {
  /// Throws [count] copies out of the middle of a box of [extent].
  factory ReactionSwarm$Burst({
    required double extent,
    required math.Random random,
    int count = 12,
  }) {
    double between(double from, double to) =>
        from + (to - from) * random.nextDouble();
    // A place in each part of the width and one in each of the height, so
    // that no two copies are together.
    final heights = [for (var i = 0; i < count; i++) i]..shuffle(random);
    return ReactionSwarm$Burst._(extent, [
      for (var i = 0; i < count; i++)
        () {
          final across = (i + between(0.2, 0.8)) / count * 2 - 1;
          final low = (heights[i] + between(0.2, 0.8)) / count;
          return (
            toX: extent * _reach * across,
            topY: extent * (_highest + (_lowest - _highest) * low),
            driftX: extent * _drift * across,
            size: extent * between(0.11, _largest),
            angle: between(-_turn, _turn),
            mirrored: random.nextBool(),
            life: _longest - (_longest - _shortest) * low,
          );
        }(),
    ]);
  }

  const ReactionSwarm$Burst._(this._extent, this._copies) : super._();

  // As parts of the box: how far to each side a copy rises and then drifts,
  // between which heights it stops, and where it is gone.
  static const double _reach = 0.28;
  static const double _drift = 0.14;
  static const double _highest = 0.08;
  static const double _lowest = 0.36;
  static const double _bottom = 0.87;

  static const double _turn = 20 * math.pi / 180;
  static const Duration _rise = Duration(milliseconds: 230);
  static const Duration _shortest = Duration(milliseconds: 620);
  static const Duration _longest = Duration(milliseconds: 1200);

  /// The largest copy, as a part of the box.
  static const double _largest = 0.17;

  /// How much of the fall a copy fades over.
  static const double _fading = 0.15;

  final double _extent;
  final List<_Burst> _copies;

  @override
  int get count => _copies.length;

  @override
  Duration get duration => _longest;

  @override
  double get largest => _extent * _largest;

  @override
  ReactionSwarmCopy copyAt(int index, Duration elapsed) {
    final copy = _copies[index];
    final middle = _extent / 2;
    if (elapsed <= Duration.zero || elapsed >= copy.life) {
      return ReactionSwarmCopy(
        center: Offset(middle, middle),
        size: 0,
        opacity: 0,
      );
    }
    final up = Curves.easeOutCubic.transform(
      (elapsed.inMicroseconds / _rise.inMicroseconds).clamp(0.0, 1.0),
    );
    final down =
        ((elapsed - _rise).inMicroseconds / (copy.life - _rise).inMicroseconds)
            .clamp(0.0, 1.0);
    return ReactionSwarmCopy(
      center: Offset(
        middle + copy.toX * up + copy.driftX * down,
        middle +
            (copy.topY - middle) * up +
            (_extent * _bottom - copy.topY) * math.pow(down, 1.6),
      ),
      size: copy.size * (0.4 + 0.6 * up),
      opacity: ((1 - down) / _fading).clamp(0.0, 1.0),
      angle: copy.angle * up,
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
