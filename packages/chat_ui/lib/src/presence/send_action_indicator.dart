import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';

/// Which looping mark stands before a send action's words.
///
/// Several send actions share one: choosing a location or a contact reads
/// as typing ([dots]); every upload but a round video marches ([upload]).
/// Which action takes which is the presence rules' map; this is only the
/// look. Each carries its box: the indicator is as big whatever it draws.
enum SendActionAnimation {
  /// Three dots swelling one after another: typing.
  dots(Size(18, 18)),

  /// Arcs widening away from a point: recording a voice message.
  record(Size(18, 14)),

  /// Chevrons marching on: a photo, video, file or audio on its way.
  upload(Size(18, 14)),

  /// One dot fading up and down: a round video recorded or on its way.
  round(Size(12, 10)),

  /// Two eyes looking one way, then the other: choosing a sticker.
  eyes(Size(20, 18));

  const SendActionAnimation(this.size);

  /// The indicator's box.
  final Size size;
}

/// The looping mark of a send action, in [color], drawn in its
/// [SendActionAnimation.size] box.
///
/// It loops while it shows (a ticker, so it rests under a disabled
/// `TickerMode`) and starts from its rest frame each time it is built or
/// its [animation] changes; the typing dots start one after another. The
/// motion scope's speed scales the loop; at no motion it stands still on
/// its rest frame. With [group] the marks sit a little higher, as in a
/// group chat's header.
///
/// Every shape is one filled or stroked path of its own, never two strokes
/// over each other, so a translucent [color] reads evenly.
class SendActionIndicator extends StatefulWidget {
  /// The [animation]'s mark in [color].
  const SendActionIndicator({
    required this.animation,
    required this.color,
    this.group = false,
    super.key,
  });

  /// Which mark loops.
  final SendActionAnimation animation;

  /// Its colour.
  final Color color;

  /// Whether the marks sit as in a group chat's header: the dots 0.8 and
  /// the arcs, chevrons and round dot 1 higher.
  final bool group;

  @override
  State<SendActionIndicator> createState() => _SendActionIndicatorState();
}

class _SendActionIndicatorState extends State<SendActionIndicator>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<Duration> _$elapsed = ValueNotifier(Duration.zero);
  late final Ticker _$ticker = createTicker(_onTick);
  ChromeMotionSpeed _speed = ChromeMotionSpeed.normal;

  void _onTick(Duration elapsed) {
    // The loop's own time: the motion speed scales it, as it scales every
    // role duration.
    final second = _speed.scale(const Duration(seconds: 1)).inMicroseconds;
    _$elapsed.value = Duration(
      microseconds: (elapsed.inMicroseconds * 1000000 / second).round(),
    );
  }

  void _restart() {
    _$ticker.stop();
    _$elapsed.value = Duration.zero;
    if (!_speed.isInstant) _$ticker.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final speed = ChromeMotionScope.of(context).speed;
    if (speed != _speed || !_$ticker.isActive) {
      _speed = speed;
      _restart();
    }
  }

  @override
  void didUpdateWidget(SendActionIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) _restart();
  }

  @override
  void dispose() {
    _$ticker.dispose();
    _$elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: widget.animation.size,
      painter: SendActionPainter(
        animation: widget.animation,
        color: widget.color,
        group: widget.group,
        elapsed: _$elapsed,
      ),
    ),
  );
}

/// Paints one frame of a send action's mark: [animation] at [elapsed] since
/// it started, in [color].
///
/// The frame is a pure function of the time, so a host that keeps its own
/// clock (a row painting several marks) paints with this, and a test paints
/// any phase.
class SendActionPainter extends CustomPainter {
  /// The [animation]'s frame at [elapsed].
  SendActionPainter({
    required this.animation,
    required this.color,
    required this.elapsed,
    this.group = false,
  }) : super(repaint: elapsed);

  /// Which mark.
  final SendActionAnimation animation;

  /// Its colour.
  final Color color;

  /// How long it has looped.
  final ValueListenable<Duration> elapsed;

  /// Whether the marks sit as in a group chat's header.
  final bool group;

  @override
  void paint(Canvas canvas, Size size) {
    final ms = elapsed.value.inMicroseconds / 1000;
    switch (animation) {
      case SendActionAnimation.dots:
        _dots(canvas, ms);
      case SendActionAnimation.record:
        _record(canvas, ms);
      case SendActionAnimation.upload:
        _upload(canvas, ms);
      case SendActionAnimation.round:
        _round(canvas, ms);
      case SendActionAnimation.eyes:
        _eyes(canvas, ms);
    }
  }

  static double _ms(Duration d) => d.inMicroseconds / 1000;

  Paint get _fill => Paint()
    ..color = color
    ..isAntiAlias = true;

  Paint _stroke(double width, double opacity) => Paint()
    ..color = color.withValues(alpha: color.a * opacity)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  // --- Typing dots ----------------------------------------------------------
  //
  // Three dots 6 apart; each rests at radius 1.33, grows by 1 decelerating
  // over the pulse and shrinks back as long, then rests to the end of its
  // cycle. Each trails the one before by the lag from the start, and keeps
  // that lag.

  void _dots(Canvas canvas, double ms) {
    final cycle = _ms(ChromeSendActionTiming.dotsCycle);
    final pulse = _ms(ChromeSendActionTiming.dotsPulse);
    final lag = _ms(ChromeSendActionTiming.dotsLag);
    final y = group ? 8.5 : 9.3;
    final paint = _fill;
    for (var i = 0; i < 3; i++) {
      final since = ms - lag * i;
      var radius = 1.33;
      if (since > 0) {
        final phase = since % cycle;
        if (phase <= pulse) {
          radius += Curves.decelerate.transform(phase / pulse);
        } else if (phase <= pulse * 2) {
          radius += 1 - Curves.decelerate.transform((phase - pulse) / pulse);
        }
      }
      canvas.drawCircle(Offset(3.0 + 6 * i, y), radius, paint);
    }
  }

  // --- Recording arcs -------------------------------------------------------
  //
  // Four 30° arcs about a point at the box's start, 4 apart, widening by 4
  // over the loop: the innermost fades in as it grows from the point, the
  // outermost fades out.

  void _record(Canvas canvas, double ms) {
    final p =
        (ms % _ms(ChromeSendActionTiming.record)) /
        _ms(ChromeSendActionTiming.record);
    final centre = Offset(0, 7.0 + (group ? 1 : 2));
    for (var a = 0; a < 4; a++) {
      final opacity = switch (a) {
        0 => p,
        3 => 1 - p,
        _ => 1.0,
      };
      final radius = 4.0 * a + 4 * p;
      if (radius <= 0 || opacity <= 0) continue;
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: radius),
        -15 * math.pi / 180,
        30 * math.pi / 180,
        false,
        _stroke(2, opacity),
      );
    }
  }

  // --- Upload chevrons ------------------------------------------------------
  //
  // Three chevrons 5 apart, each one stroked path (its two strokes meet in a
  // round join, never overlap), marching 5 over the loop: the first fades in,
  // the last fades out.

  void _upload(Canvas canvas, double ms) {
    final p =
        (ms % _ms(ChromeSendActionTiming.upload)) /
        _ms(ChromeSendActionTiming.upload);
    final top = group ? 3.0 : 4.0;
    for (var a = 0; a < 3; a++) {
      final opacity = switch (a) {
        0 => p,
        2 => 1 - p,
        _ => 1.0,
      };
      if (opacity <= 0) continue;
      final x = 5.0 * a + 5 * p;
      canvas.drawPath(
        Path()
          ..moveTo(x, top)
          ..lineTo(x + 4, top + 4)
          ..lineTo(x, top + 8),
        _stroke(2, opacity),
      );
    }
  }

  // --- Round video dot ------------------------------------------------------
  //
  // A dot of radius 4 whose opacity runs from 55/255 to full and back, each
  // way over the loop.

  void _round(Canvas canvas, double ms) {
    final way = _ms(ChromeSendActionTiming.round);
    final phase = ms % (way * 2);
    final p = phase < way ? phase / way : 1 - (phase - way) / way;
    canvas.drawCircle(
      Offset(6, group ? 8 : 9),
      4,
      Paint()
        ..color = color.withValues(alpha: color.a * (55 + 200 * p) / 255)
        ..isAntiAlias = true,
    );
  }

  // --- Sticker eyes ---------------------------------------------------------
  //
  // Two 7 × 11 eyes 9 apart, each one filled path: the 0.8 ring (outer oval
  // less inner) united with its pupil, so the pupil touching the ring adds no
  // second layer. Over the first 30% of a look the pupils swing across
  // (ease in) and the eyes squint by 0.5; the squint eases back over the
  // rest, then the look holds as long. Looks alternate sides; the eyes drift
  // 1.5 the same way over a whole look.

  void _eyes(Canvas canvas, double ms) {
    final step = _ms(ChromeSendActionTiming.eyesLook);
    final look = (ms / (step * 2)).floor();
    final toStart = look.isEven;
    final progress = (ms - look * step * 2) / step; // 0..2
    final shown = math.min<double>(progress, 1);
    const k = 0.3;
    final p = Curves.easeIn.transform(shown < k ? shown / k : 1);
    final p2 = Curves.easeOut.transform(shown < k ? 0 : (shown - k) / (1 - k));
    final double cx;
    final double drift;
    if (toStart) {
      cx = 2.1 * p + 4.9 * (1 - p);
      drift = 1.5 * (1 - Curves.easeOut.transform(progress / 2));
    } else {
      cx = 2.1 * (1 - p) + 4.9 * p;
      drift = 1.5 * Curves.easeOutQuint.transform(progress / 2);
    }
    final squint = 0.5 * p - 0.5 * p2;
    const stroke = 0.8;
    final paint = _fill;
    for (var i = 0; i < 2; i++) {
      final origin = Offset(stroke / 2 + drift + 9 * i + 0.2, stroke / 2 + 2);
      final oval = Rect.fromLTRB(0, squint, 7, 11 - squint).shift(origin);
      final ring = Path.combine(
        PathOperation.difference,
        Path()..addOval(oval.inflate(stroke / 2)),
        Path()..addOval(oval.deflate(stroke / 2)),
      );
      final pupil = Path()
        ..addOval(Rect.fromCircle(center: origin + Offset(cx, 5.5), radius: 2));
      canvas.drawPath(Path.combine(PathOperation.union, ring, pupil), paint);
    }
  }

  @override
  bool shouldRepaint(SendActionPainter oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.color != color ||
      oldDelegate.group != group ||
      oldDelegate.elapsed != elapsed;
}
