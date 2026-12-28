import 'package:chat_ui/src/floating/skin/floating_media_drag_motion.dart';
import 'package:chat_ui/src/floating/skin/floating_media_passage.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// How a floating picture hides for a while, and comes back.
@immutable
final class FloatingMediaHiding {
  /// It fades and shrinks to [scale] by [spec].
  const FloatingMediaHiding({required this.spec, this.scale = .8});

  /// Its time and curve, both ways.
  final MotionSpec spec;

  /// Its size while hidden.
  final double scale;
}

/// How a floating picture moves.
///
/// | Moment | [android] | [ios] | [desktop] |
/// | --- | --- | --- | --- |
/// | comes, goes | grows in its place, 250 ms | slides by its side, 300 ms | slides by the nearest edge and fades, 240 ms |
/// | hides | fades and shrinks, 150 ms | as it goes | as it goes |
/// | past an edge | fades by the sides | — | by the share inside |
/// | settles | on a spring, with the finger's speed | 300 ms | 240 ms |
/// | thrown out | 150 ms, fading | 300 ms, at its corner's height | 240 ms |
@immutable
final class FloatingMediaMotion {
  /// A motion of the given parts.
  const FloatingMediaMotion({
    required this.passage,
    required this.enter,
    required this.leave,
    required this.settle,
    required this.out,
    this.hiding,
    this.fade = const FloatingMediaFade$None(),
    this.fadeBack,
  });

  static const Curve _ease = Cubic(.25, .1, .25, 1);
  static const Curve _slide = Cubic(.38, .7, .125, 1);

  /// See the table.
  static const FloatingMediaMotion android = FloatingMediaMotion(
    passage: FloatingMediaPassage$Grow(),
    enter: MotionSpec(Duration(milliseconds: 250), _ease),
    leave: MotionSpec(Duration(milliseconds: 250), _ease),
    hiding: FloatingMediaHiding(
      spec: MotionSpec(Duration(milliseconds: 150), _ease),
    ),
    fade: FloatingMediaFade$Sides(),
    fadeBack: MotionSpec(Duration(milliseconds: 150), _ease),
    settle: FloatingMediaSettle$Spring(),
    out: FloatingMediaThrow(
      spec: MotionSpec(Duration(milliseconds: 150), _ease),
      fades: true,
    ),
  );

  /// See the table.
  static const FloatingMediaMotion ios = FloatingMediaMotion(
    passage: FloatingMediaPassage$Slide(past: 4),
    enter: MotionSpec(Duration(milliseconds: 300), _slide),
    leave: MotionSpec(Duration(milliseconds: 300), _slide),
    settle: FloatingMediaSettle$Timed(
      MotionSpec(Duration(milliseconds: 300), _slide),
    ),
    out: FloatingMediaThrow(
      spec: MotionSpec(Duration(milliseconds: 300), _slide),
      past: 4,
      fromRest: true,
    ),
  );

  /// See the table.
  static const FloatingMediaMotion desktop = FloatingMediaMotion(
    passage: FloatingMediaPassage$Slide(sidesOnly: false, fades: true),
    enter: MotionSpec(Duration(milliseconds: 240), EaseOutCirc()),
    leave: MotionSpec(Duration(milliseconds: 240), Curves.linear),
    fade: FloatingMediaFade$Inside(),
    settle: FloatingMediaSettle$Timed(
      MotionSpec(
        Duration(milliseconds: 240),
        AccelerateDecelerateCurve.instance,
      ),
    ),
    out: FloatingMediaThrow(
      spec: MotionSpec(
        Duration(milliseconds: 240),
        AccelerateDecelerateCurve.instance,
      ),
    ),
  );

  /// The way it comes and goes.
  final FloatingMediaPassage passage;

  /// Its time and curve on the way in.
  final MotionSpec enter;

  /// Its time and curve on the way out.
  final MotionSpec leave;

  /// How it hides for a while; null for as it goes.
  final FloatingMediaHiding? hiding;

  /// How it fades past the window's edges.
  final FloatingMediaFade fade;

  /// How it gets its opacity back once let go; null for by where it is.
  final MotionSpec? fadeBack;

  /// How it gets to where it rests.
  final FloatingMediaSettle settle;

  /// How it leaves when thrown out.
  final FloatingMediaThrow out;

  /// This motion with some parts replaced.
  FloatingMediaMotion copyWith({
    FloatingMediaPassage? passage,
    MotionSpec? enter,
    MotionSpec? leave,
    FloatingMediaHiding? hiding,
    FloatingMediaFade? fade,
    MotionSpec? fadeBack,
    FloatingMediaSettle? settle,
    FloatingMediaThrow? out,
  }) => FloatingMediaMotion(
    passage: passage ?? this.passage,
    enter: enter ?? this.enter,
    leave: leave ?? this.leave,
    hiding: hiding ?? this.hiding,
    fade: fade ?? this.fade,
    fadeBack: fadeBack ?? this.fadeBack,
    settle: settle ?? this.settle,
    out: out ?? this.out,
  );
}
