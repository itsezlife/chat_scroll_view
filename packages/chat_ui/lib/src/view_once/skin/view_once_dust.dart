import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:flutter/painting.dart';

/// A message's picture as the dust it crumbles into, by a
/// [ViewOnceDustLook]. Where each square is at a time is a pure function of
/// the time.
final class ViewOnceDust {
  /// The dust of a picture [size] large.
  factory ViewOnceDust(
    Size size,
    ViewOnceDustLook look, {
    math.Random? random,
  }) {
    final dice = random ?? math.Random();
    final area = math.max(1, size.width * size.height);
    final side = math.max(look.least, math.sqrt(area / look.most));
    final across = math.max(1, (size.width / side).ceil());
    final down = math.max(1, (size.height / side).ceil());
    double between(({double min, double max}) range) =>
        range.min + (range.max - range.min) * dice.nextDouble();
    return ViewOnceDust._(
      size,
      look,
      side: side,
      across: across,
      down: down,
      squares: [
        for (var index = 0; index < across * down; index++)
          (
            way: Offset.fromDirection(
              dice.nextDouble() * 2 * math.pi,
              between(look.speed),
            ),
            life: between(look.life),
          ),
      ],
    );
  }

  ViewOnceDust._(
    this.size,
    this.look, {
    required this.side,
    required int across,
    required int down,
    required List<_Square> squares,
  }) : _across = across,
       _down = down,
       _squares = squares;

  /// How large the message was.
  final Size size;

  /// How it flies.
  final ViewOnceDustLook look;

  /// The side of a square.
  final double side;

  final int _across;
  final int _down;
  final List<_Square> _squares;

  /// How many squares there are.
  int get length => _squares.length;

  /// When nothing is left.
  Duration get lasts => Duration(
    microseconds: ((look.life.max / look.decay + look.sweep + look.ramp) * 1e6)
        .ceil(),
  );

  /// The square at [index], [time] after the message went.
  ({Offset at, double alpha}) squareAt(int index, Duration time) =>
      _squareAt(index, _flown((index % _across) / _across, _secondsOf(time)));

  static double _secondsOf(Duration time) => time.inMicroseconds / 1e6;

  ({Offset at, double alpha}) _squareAt(int index, double flown) {
    final home = Offset((index % _across) * side, (index ~/ _across) * side);
    final square = _squares[index];
    return (
      at: home + square.way * flown + Offset(0, look.pull * flown * flown / 2),
      alpha: ((square.life - look.decay * flown) / look.tail).clamp(0.0, 1.0),
    );
  }

  /// How long a square [along] the message has flown by [time], in seconds:
  /// one comes loose over [ViewOnceDustLook.ramp], and flies less until then.
  double _flown(double along, double time) {
    final start = along * look.sweep - look.early;
    double until(double since) => since <= 0
        ? 0
        : since < look.ramp
        ? since * since / (look.ramp * 2)
        : look.ramp / 2 + since - look.ramp;
    return until(time - start) - until(-start);
  }

  /// Draws [picture], the message's own, as it is [time] after it went.
  void paint(Canvas canvas, ui.Image picture, Duration time) {
    final scale = picture.width / size.width;
    final transforms = Float32List(length * 4);
    final rects = Float32List(length * 4);
    final colors = Int32List(length);
    final seconds = _secondsOf(time);
    // A column's squares come loose together.
    final flown = [
      for (var column = 0; column < _across; column++)
        _flown(column / _across, seconds),
    ];
    var count = 0;
    for (var index = 0; index < length; index++) {
      final (:at, :alpha) = _squareAt(index, flown[index % _across]);
      if (alpha <= 0) continue;
      final left = (index % _across) * side * scale;
      final top = (index ~/ _across) * side * scale;
      final slot = count * 4;
      transforms[slot] = 1 / scale;
      transforms[slot + 2] = at.dx;
      transforms[slot + 3] = at.dy;
      rects[slot] = left;
      rects[slot + 1] = top;
      rects[slot + 2] = math.min(left + side * scale, picture.width.toDouble());
      rects[slot + 3] = math.min(top + side * scale, picture.height.toDouble());
      colors[count] = ((alpha * 255).round() << 24) | 0xFFFFFF;
      count++;
    }
    if (count == 0) return;
    canvas.drawRawAtlas(
      picture,
      Float32List.sublistView(transforms, 0, count * 4),
      Float32List.sublistView(rects, 0, count * 4),
      Int32List.sublistView(colors, 0, count),
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  String toString() => 'ViewOnceDust($_across × $_down)';
}

typedef _Square = ({Offset way, double life});
