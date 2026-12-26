import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:flutter/painting.dart';

/// The sparks that fly off what burns down, as a [ViewOnceSparkLook] says.
///
/// One set lives as long as what burns. It is told how much time passed and
/// where the burning end is, and then painted.
final class ViewOnceSparks {
  /// No sparks yet.
  ViewOnceSparks(this.look, {math.Random? random})
    : _random = random ?? math.Random();

  /// How they fly.
  final ViewOnceSparkLook look;
  final math.Random _random;

  final List<_Spark> _sparks = [];
  double _due = 0;
  Offset? _last;

  // A longer gap between two frames is no time the sparks have flown.
  static const double _longest = 0.1;

  /// How many there are.
  int get length => _sparks.length;

  /// Where each is, and how much of it is left.
  Iterable<({Offset at, double alpha})> get sparks =>
      _sparks.map((spark) => (at: spark.at, alpha: _alphaOf(spark)));

  double _alphaOf(_Spark spark) =>
      look.alpha * look.fades.at((spark.age / spark.life).clamp(0.0, 1.0));

  /// Moves them on by [passed]; new ones start in [from], the way of
  /// [heading] in radians, or none without it.
  void advance(Duration passed, {Rect? from, double heading = 0}) {
    final time = math.min(_longest, passed.inMicroseconds / 1e6);
    for (final spark in _sparks) {
      spark
        ..age += time
        ..at += spark.way * (spark.speed * time)
        ..way -= Offset(0, look.lift * time);
    }
    _sparks.removeWhere((spark) => spark.age >= spark.life);
    if (from == null) {
      _due = 0;
      _last = null;
      return;
    }
    // Half a microsecond more, or a frame of just a step falls short of it.
    _due += time * look.steps + 1e-4;
    for (; _due >= 1; _due--) {
      final free = look.most - _sparks.length;
      final starts = switch (look.thins) {
        final thins? => (free ~/ thins).clamp(1, look.perStep),
        null => look.perStep,
      };
      final count = math.min(starts, free);
      final behind = look.trails && _last != null
          ? _last! - from.topLeft
          : Offset.zero;
      for (var i = 1; i <= count; i++) {
        _sparks.add(_start(from.shift(behind * (1 - i / count)), heading));
      }
      _last = from.topLeft;
    }
  }

  _Spark _start(Rect from, double heading) {
    double between(({double min, double max}) range) =>
        range.min + (range.max - range.min) * _random.nextDouble();
    final spread = look.spread;
    final turn = between((min: spread.from, max: spread.to)) * math.pi / 180;
    final way = Offset.fromDirection(heading + turn);
    return _Spark(
      at:
          from.topLeft +
          Offset(
            from.width * _random.nextDouble(),
            from.height * _random.nextDouble(),
          ),
      way: way.scale(look.stretch.dx, look.stretch.dy) + look.shift,
      speed: between(look.speed),
      life: between(look.life),
    );
  }

  /// Draws them in [color].
  void paint(Canvas canvas, Color color) {
    if (_sparks.isEmpty) return;
    final levels = List.generate(_levels, (_) => <Offset>[]);
    for (final spark in _sparks) {
      final alpha = _alphaOf(spark);
      levels[(alpha * (_levels - 1)).round().clamp(0, _levels - 1)].add(
        spark.at,
      );
    }
    final paint = Paint()
      ..strokeCap = look.cap
      ..strokeWidth = look.size;
    for (final (level, points) in levels.indexed) {
      if (level == 0 || points.isEmpty) continue;
      final raw = Float32List(points.length * 2);
      for (final (index, point) in points.indexed) {
        raw[index * 2] = point.dx;
        raw[index * 2 + 1] = point.dy;
      }
      canvas.drawRawPoints(
        PointMode.points,
        raw,
        paint..color = color.withValues(alpha: color.a * level / (_levels - 1)),
      );
    }
  }

  static const int _levels = 17;
}

final class _Spark {
  _Spark({
    required this.at,
    required this.way,
    required this.speed,
    required this.life,
  });

  Offset at;
  Offset way;
  final double speed;
  final double life;
  double age = 0;
}
