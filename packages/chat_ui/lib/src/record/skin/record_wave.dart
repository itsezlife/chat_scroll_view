import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:flutter/painting.dart';

/// A loudness that follows its target at an even speed: up within one time,
/// down within another.
final class RecordLevelEase {
  /// Creates an ease that rises in [rise] and falls in [fall] milliseconds.
  RecordLevelEase({required this.rise, required this.fall});

  /// The time to a louder target, in milliseconds.
  final double rise;

  /// The time to a quieter target, in milliseconds.
  final double fall;

  double _target = 0;
  double _speed = 0;

  /// The level now, 0 to 1.
  double get value => _value;
  double _value = 0;

  /// Moves [milliseconds] on towards [level].
  void advance(double milliseconds, double level) {
    final target = level.clamp(0.0, 1.0);
    if (target != _target) {
      _target = target;
      final time = target > _value ? rise : fall;
      _speed = time <= 0 ? double.infinity : (target - _value) / time;
    }
    if (_value == _target) return;
    if (_speed.isInfinite) {
      _value = _target;
      return;
    }
    _value += _speed * milliseconds;
    if (_speed > 0 ? _value > _target : _value < _target) _value = _target;
  }

  /// Back to silence at once.
  void reset() {
    _target = 0;
    _speed = 0;
    _value = 0;
  }
}

/// One wave of a level blob, moving: any control that shows a loudness can
/// draw it, around any centre.
///
/// Its points wander on their own; the louder it is the faster they do, and
/// the larger the whole line is drawn ([scale]).
final class RecordWave {
  /// A wave of [spec]. The same [random] gives the same wave.
  RecordWave(this.spec, {math.Random? random})
    : _random = random ?? math.Random(),
      _level = RecordLevelEase(rise: spec.rise, fall: spec.fall) {
    _points = [for (var i = 0; i < spec.points; i++) _WavePoint(this, i)];
  }

  /// What it is made of.
  final RecordWaveSpec spec;

  final math.Random _random;
  final RecordLevelEase _level;
  late final List<_WavePoint> _points;

  /// The level it shows now, 0 to 1.
  double get level => _level.value;

  /// The scale to draw [path] with.
  double get scale => spec.restScale + spec.levelScale * level;

  /// Moves [seconds] on towards [target], 0 to 1.
  void advance(double seconds, double target) {
    _level.advance(seconds * 1000, target);
    final way = seconds * (spec.idleSpeed + spec.levelSpeed * level);
    for (final point in _points) {
      point.advance(way);
    }
  }

  /// The closed line around the origin, before [scale].
  Path path() {
    final count = _points.length;
    final handle = 4 / 3 * math.tan(math.pi / (2 * count));
    final path = Path();
    for (var i = 0; i < count; i++) {
      final from = _points[i];
      final to = _points[(i + 1) % count];
      final r1 = from.radius;
      final r2 = to.radius;
      final length = handle * (r1 + r2) / 2;
      final start = _turn(0, -r1, from.angle);
      final out = _turn(length, -r1, from.angle);
      final into = _turn(-length, -r2, to.angle);
      final end = _turn(0, -r2, to.angle);
      if (i == 0) path.moveTo(start.dx, start.dy);
      path.cubicTo(out.dx, out.dy, into.dx, into.dy, end.dx, end.dy);
    }
    return path..close();
  }

  static Offset _turn(double x, double y, double angle) {
    final sin = math.sin(angle);
    final cos = math.cos(angle);
    return Offset(x * cos - y * sin, x * sin + y * cos);
  }
}

final class _WavePoint {
  _WavePoint(this._wave, this._index) {
    _shiftNext();
    _shiftNext();
  }

  final RecordWave _wave;
  final int _index;

  double _progress = 0;
  double _speed = 1;
  double _radius = 0;
  double _angle = 0;
  double _nextRadius = 0;
  double _nextAngle = 0;

  double get radius => _radius + (_nextRadius - _radius) * _progress;
  double get angle => _angle + (_nextAngle - _angle) * _progress;

  void advance(double way) {
    _progress += way * _speed;
    if (_progress < 1) return;
    _progress = 0;
    _shiftNext();
  }

  void _shiftNext() {
    final spec = _wave.spec;
    final random = _wave._random;
    _radius = _nextRadius;
    _angle = _nextAngle;
    _nextRadius =
        spec.minRadius +
        random.nextDouble() * (spec.maxRadius - spec.minRadius);
    _nextAngle =
        (_index + (random.nextDouble() * 2 - 1) * spec.wobble) *
        2 *
        math.pi /
        spec.points;
    _speed = 1 + random.nextDouble() * spec.speedSpread;
  }
}
