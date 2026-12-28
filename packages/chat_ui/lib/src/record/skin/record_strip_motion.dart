import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/record_preview_frames.dart';
import 'package:chat_ui/src/record/skin/record_preview_style.dart';
import 'package:chat_ui/src/record/skin/record_trim_line.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';

/// What on the trim line of a voice message eases from one state to the next:
/// the bars that are cut and given back, the grains where they were, the grips
/// and the time.
///
/// It has no clock: [follow] tells it where things are, [advance] how much time
/// has passed.
final class RecordStripMotion {
  /// The motion of a line of [wave]. The same [random] gives the same grains.
  RecordStripMotion(this.wave, {math.Random? random})
    : _random = random ?? math.Random(),
      _played = _Eased(wave.played),
      _grips = [_Eased(wave.grip), _Eased(wave.grip)],
      _press = _Eased(wave.pressed),
      _full = _Eased(wave.fold),
      _shown = _Eased(wave.fade);

  /// What the line is made of.
  final RecordTrimWaveSpec wave;

  final math.Random _random;
  final _Eased _played;
  final List<_Eased> _grips;
  final _Eased _press;
  final _Eased _full;
  final _Eased _shown;

  RecordStripFrame? _frame;
  List<double> _heights = const [];

  /// How far each bar has gone, 0 to 1 at an even speed.
  List<double> _cut = const [];
  List<List<_Mote>> _motes = const [];
  final List<_Spark> _sparks = [];

  // The most grains that float where one bar was.
  static const int _most = 18;

  /// The line is at [frame] now, its bars as high as [heights] tell.
  /// [isHeard] while the take plays or stands where it was stopped, [isPressed]
  /// while a finger is on the time, [held] the handle that is dragged.
  void follow(
    RecordStripFrame frame, {
    required List<double> heights,
    bool isHeard = false,
    bool isPressed = false,
    RecordTrimHandle? held,
  }) {
    final isFirst = _frame == null;
    _frame = frame;
    _heights = heights;
    if (_cut.length != frame.count) {
      _cut = [for (var i = 0; i < frame.count; i++) frame.isCut(i) ? 1 : 0];
      _motes = [for (var i = 0; i < frame.count; i++) []];
      _sparks.clear();
    }
    _played.target = isHeard ? 1 : 0;
    _press.target = isPressed ? 1 : 0;
    _grips[0].target = held == RecordTrimHandle.start ? 1 : 0;
    _grips[1].target = held == RecordTrimHandle.end ? 1 : 0;
    _full.target = frame.fitsTime ? 1 : 0;
    _shown.target = frame.fitsChip ? 1 : 0;
    if (isFirst) finish();
  }

  /// Everything is where it goes, at once.
  void finish() {
    for (final eased in _all) {
      eased.finish();
    }
    final frame = _frame;
    if (frame == null) return;
    for (var i = 0; i < _cut.length; i++) {
      _cut[i] = frame.isCut(i) ? 1 : 0;
      _motes[i].clear();
    }
    _sparks.clear();
  }

  List<_Eased> get _all => [_played, ..._grips, _press, _full, _shown];

  /// How far the bars that were heard are told from the others.
  double get played => _played.value;

  /// How far the time is pressed.
  double get press => _press.value;

  /// How much of the time is spelt out beside its glyph.
  double get chipFull => _full.value;

  /// How much of the time there is at all.
  double get chipShown => _shown.value;

  /// How far [handle] is held.
  double gripOf(RecordTrimHandle handle) => _grips[handle.index].value;

  /// How far any handle is held.
  double get held => math.max(_grips[0].value, _grips[1].value);

  /// Whether another frame would look different.
  bool get isMoving {
    final frame = _frame;
    if (frame == null) return false;
    if (_sparks.isNotEmpty || _all.any((eased) => !eased.isDone)) return true;
    for (var i = 0; i < _cut.length; i++) {
      final target = frame.isCut(i) ? 1 : 0;
      if (_cut[i] != target || _motes[i].isNotEmpty) return true;
    }
    return false;
  }

  /// The scale of the bar at [index] and its opacity.
  ({double scale, double alpha}) barAt(int index) {
    final t = _cut[index];
    if (t <= 0) return (scale: 1, alpha: 1);
    if (!wave.cutsToDust) return (scale: 1, alpha: 1 + (wave.cutAlpha - 1) * t);
    if (t >= 1) return (scale: 0.55, alpha: 0);
    if (_frame!.isCut(index)) {
      final e = Curves.easeOut.transform(t);
      return (scale: 1 - 0.45 * e, alpha: (1 - e) * (1 - e));
    }
    final g = -t;
    return (
      scale: math.max(0, 1 + 2.4 * g * g * g + 1.4 * g * g),
      alpha: ((1 - t) * 2.5).clamp(0.0, 1.0),
    );
  }

  /// Moves everything [passed] on.
  void advance(Duration passed) {
    for (final eased in _all) {
      eased.advance(passed);
    }
    final frame = _frame;
    if (frame == null) return;
    final seconds = math.min(0.064, passed.inMicroseconds / 1e6);
    double step(Duration whole) =>
        whole <= Duration.zero ? 1 : seconds * 1e6 / whole.inMicroseconds;
    final out = step(wave.cut);
    final back = step(wave.uncut);
    for (var i = 0; i < _cut.length; i++) {
      final isCut = frame.isCut(i);
      final was = _cut[i];
      _cut[i] = (was + (isCut ? out : -back)).clamp(0.0, 1.0);
      if (!wave.cutsToDust) continue;
      if (isCut && was <= 0) _burst(frame, i);
      if (_cut[i] <= 0 || (!isCut && _cut[i] < 1)) {
        _motes[i].clear();
      } else {
        _float(frame, i, seconds);
      }
    }
    for (final spark in _sparks) {
      spark.advance(seconds);
    }
    _sparks.removeWhere((spark) => spark.isGone);
  }

  double _heightOf(int bar) =>
      wave.barLow + (wave.barHigh - wave.barLow) * _loudness(bar);
  double _loudness(int bar) => bar < _heights.length ? _heights[bar] : 0;
  double _dice() => _random.nextDouble() - 0.5;

  /// The bar falls into sparks, away from the kept part.
  void _burst(RecordStripFrame frame, int bar) {
    final loud = _loudness(bar);
    final x = frame.waveStart + (bar + 0.5) * frame.pitch;
    final way = frame.shareOf(bar) < (frame.from + frame.to) / 2 ? -1 : 1;
    for (var n = (16 + 44 * loud).round(); n > 0; n--) {
      final y = _dice();
      final speed = (0.3 + _random.nextDouble()) * 13;
      _sparks.add(
        _Spark(
          at: Offset(
            x + _dice() * frame.pitch * 1.1,
            frame.kept.center.dy + y * _heightOf(bar) * 1.05,
          ),
          speed: Offset(
            way * speed * (0.4 + _random.nextDouble() * 0.8),
            -5 - _random.nextDouble() * 17 + y * 8,
          ),
          life: 0.55 + _random.nextDouble() * 0.45,
        ),
      );
    }
  }

  /// The grains where the bar was wander about their homes.
  void _float(RecordStripFrame frame, int bar, double seconds) {
    final loud = _loudness(bar);
    final x = frame.waveStart + (bar + 0.5) * frame.pitch;
    final isBefore = frame.shareOf(bar) < (frame.from + frame.to) / 2;
    final away = ((isBefore ? frame.kept.left - x : x - frame.kept.right) / 52)
        .clamp(0.0, 1.0);
    final count = (5 + loud * 13 * (1 - 0.35 * away)).round().clamp(3, _most);
    final motes = _motes[bar];
    while (motes.length < count) {
      motes.add(_Mote());
    }
    if (motes.length > count) motes.length = count;
    final damp = math.pow(0.2, seconds).toDouble();
    final limit = frame.kept.height / 2 - 1.2;
    final height = _heightOf(bar);
    for (final mote in motes) {
      mote.age += seconds;
      if (mote.age >= mote.life) {
        final isFirst = mote.life == 0;
        mote
          ..homeX = _dice() * (frame.barWidth + 1 + away * 10)
          ..homeY = _dice() * height * (1 + 0.6 * away)
          ..speedX = _dice() * 6
          ..speedY = _dice() * 6
          ..life = 0.7 + _random.nextDouble() * 1.3
          ..alpha = (0.2 + _random.nextDouble() * 0.45) * (1 - 0.35 * away);
        mote
          ..age = isFirst ? _random.nextDouble() * mote.life * 0.5 : 0
          ..x = isFirst ? _dice() * frame.barWidth : mote.homeX + _dice() * 2
          ..y = isFirst ? _dice() * height : mote.homeY + _dice() * 2;
      }
      double pull(double speed, double home, double at) =>
          ((speed + (_dice() * 70 + (home - at) * 3.2) * seconds) * damp).clamp(
            -9.0,
            9.0,
          );
      mote
        ..speedX = pull(mote.speedX, mote.homeX, mote.x)
        ..speedY = pull(mote.speedY, mote.homeY, mote.y);
      mote
        ..x += mote.speedX * seconds
        ..y = (mote.y + mote.speedY * seconds).clamp(-limit, limit);
    }
  }

  /// The grains outside of the kept part of [frame], with their opacity.
  List<({Offset at, double alpha})> grains(RecordStripFrame frame) {
    final found = <({Offset at, double alpha})>[];
    final middle = frame.kept.center.dy;
    bool isOutside(double x) =>
        x < frame.kept.left + 2 || x > frame.kept.right - 2;
    for (var i = 0; i < math.min(_motes.length, frame.count); i++) {
      if (_cut[i] < 1) continue;
      final x = frame.waveStart + (i + 0.5) * frame.pitch;
      for (final mote in _motes[i]) {
        final at = Offset(x + mote.x, middle + mote.y);
        final alpha = mote.alpha * math.sin(math.pi * mote.age / mote.life);
        if (alpha >= 0.02 && isOutside(at.dx)) {
          found.add((at: at, alpha: alpha));
        }
      }
    }
    return found;
  }

  /// The sparks of the bars that were cut just now, outside of the kept part
  /// of [frame]; they rise over the line.
  List<({Offset at, double alpha})> sparks(RecordStripFrame frame) => [
    for (final spark in _sparks)
      if (spark.at.dx < frame.kept.left || spark.at.dx > frame.kept.right)
        (at: spark.at, alpha: spark.alpha),
  ];
}

/// A value on its way to its target, on a curve that starts anew whenever the
/// target changes.
final class _Eased {
  _Eased(this.spec);

  final MotionSpec spec;
  double _from = 0;
  double _to = 0;
  Duration _passed = Duration.zero;
  double value = 0;

  // It reads as what it is.
  // ignore: avoid_setters_without_getters
  set target(double target) {
    if (target == _to) return;
    _from = value;
    _to = target;
    _passed = Duration.zero;
  }

  bool get isDone => value == _to;

  void finish() => value = _to;

  void advance(Duration passed) {
    if (isDone) return;
    _passed += passed;
    if (_passed >= spec.duration) return finish();
    value =
        _from +
        (_to - _from) *
            spec.curve.transform(
              _passed.inMicroseconds / spec.duration.inMicroseconds,
            );
  }
}

/// One grain that floats where a bar was, around the middle of it.
final class _Mote {
  double x = 0;
  double y = 0;
  double homeX = 0;
  double homeY = 0;
  double speedX = 0;
  double speedY = 0;
  double age = 0;
  double life = 0;
  double alpha = 0;
}

/// One grain a bar falls into.
final class _Spark {
  _Spark({required this.at, required this.speed, required this.life});

  Offset at;
  Offset speed;
  final double life;
  double age = 0;

  bool get isGone => age >= life;
  double get alpha {
    final u = age / life;
    return (u < 0.08 ? u / 0.08 : 1) * (1 - u);
  }

  void advance(double seconds) {
    age += seconds;
    at += speed * seconds;
    speed *= math.pow(0.35, seconds).toDouble();
  }
}
