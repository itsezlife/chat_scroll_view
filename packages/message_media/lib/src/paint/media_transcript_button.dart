import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/layout/media_transcript.dart';
import 'package:message_media/src/motion/media_outline_run.dart';
import 'package:message_media/src/policy/row/media_transcript_look.dart';

/// What stands on the transcribe button: speech turning into text, or the
/// way to close it; a stroke that runs round the box while the transcript is
/// made; a lock on a button the user may not use now.
///
/// A new state comes in as [look] says; under reduced motion it is there at
/// once and the stroke stands still.
class MediaTranscriptGlyph extends StatefulWidget {
  /// The picture of [transcript] in [color].
  const MediaTranscriptGlyph({
    required this.transcript,
    required this.look,
    required this.color,
    super.key,
  });

  /// What the button shows.
  final MediaTranscript transcript;

  /// The button's look.
  final MediaTranscriptLook look;

  /// The colour of all of it.
  final Color color;

  /// Closed: an arrow to a letter.
  static const ChromeStrokeGlyph closed = ChromeStrokeGlyph.pathData(
    'M 3 12 L 9 12 M 6.5 9 L 9.5 12 L 6.5 15 '
    'M 12 17 L 16.5 7 L 21 17 M 13.6 13.5 L 19.4 13.5',
  );

  /// Open: a way back up.
  static const ChromeStrokeGlyph open = ChromeStrokeGlyph.pathData(
    'M 5.9 15.4 L 12 9.3 L 18.1 15.4',
  );

  /// How thick [open] is drawn, in the units of its grid.
  static const double openWeight = 1.8;

  @override
  State<MediaTranscriptGlyph> createState() => _MediaTranscriptGlyphState();
}

class _MediaTranscriptGlyphState extends State<MediaTranscriptGlyph>
    with TickerProviderStateMixin {
  late final AnimationController _open = _controller(widget.transcript.isOpen);
  late final AnimationController _lock = _controller(
    _wearsLock(widget.transcript),
  );
  late final AnimationController _work = _controller(
    widget.transcript.isLoading,
  );
  late final Ticker _ticker = createTicker((time) => _elapsed.value = time);
  final ValueNotifier<Duration> _elapsed = ValueNotifier(Duration.zero);
  bool _still = false;

  static bool _wearsLock(MediaTranscript transcript) =>
      transcript.isLocked && !transcript.isOpen && !transcript.isLoading;

  AnimationController _controller(bool on) =>
      AnimationController(vsync: this, value: on ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _work.addStatusListener((_) => _run());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _run();
  }

  @override
  void didUpdateWidget(MediaTranscriptGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    final MediaTranscriptMotion(:turn, :change) = widget.look.motion;
    final was = oldWidget.transcript;
    final now = widget.transcript;
    _go(_open, from: was.isOpen, to: now.isOpen, over: turn);
    _go(_lock, from: _wearsLock(was), to: _wearsLock(now), over: change);
    _go(_work, from: was.isLoading, to: now.isLoading, over: change);
    _run();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _open.dispose();
    _lock.dispose();
    _work.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  // Only a change starts a motion: the row is built again on every frame
  // while it opens, and one started anew each time would never keep its time.
  void _go(
    AnimationController controller, {
    required bool from,
    required bool to,
    required Duration over,
  }) {
    final target = to ? 1.0 : 0.0;
    if (_still) {
      controller.value = target;
    } else if (from != to) {
      controller.animateTo(target, duration: over).ignore();
    }
  }

  void _run() {
    final runs = !_still && (_work.isAnimating || widget.transcript.isLoading);
    if (runs && !_ticker.isActive) {
      _ticker.start().ignore();
    } else if (!runs && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _TranscriptGlyphPainter(
      look: widget.look,
      color: widget.color,
      open: _open,
      lock: _lock,
      work: _work,
      elapsed: _elapsed,
    ),
  );
}

class _TranscriptGlyphPainter extends CustomPainter {
  _TranscriptGlyphPainter({
    required this.look,
    required this.color,
    required this.open,
    required this.lock,
    required this.work,
    required this.elapsed,
  }) : super(repaint: Listenable.merge([open, lock, work, elapsed]));

  final MediaTranscriptLook look;
  final Color color;
  final Animation<double> open;
  final Animation<double> lock;
  final Animation<double> work;
  final ValueListenable<Duration> elapsed;

  // The lock on a box 26 large: its body, the bow above it, the field of
  // nothing round it, which takes the letter it stands for.
  static const double _box = 26;
  static const Size _body = Size(6.67, 5);
  static const double _bodyRadius = 1.33;
  static const double _bow = 1.67;
  static const double _bowRise = 1.5;
  static const double _clear = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final curve = look.motion.changeCurve;
    final locked = curve.transform(lock.value);
    final glyph = ChromeStrokeGlyph.lerp(
      MediaTranscriptGlyph.closed,
      MediaTranscriptGlyph.open,
      open.value,
    );
    final weight = lerpDouble(
      ChromeStrokeGlyph.defaultWeight,
      MediaTranscriptGlyph.openWeight,
      open.value,
    )!;
    final box = Size.square(look.glyphExtent);
    canvas
      ..save()
      ..translate((size.width - box.width) / 2, (size.height - box.height) / 2);
    if (locked > 0) {
      canvas.saveLayer(Offset.zero & box, Paint());
      glyph.paint(canvas, box, color, weight: weight);
      _paintLock(canvas, box, locked);
      canvas.restore();
    } else {
      glyph.paint(canvas, box, color, weight: weight);
    }
    canvas.restore();
    final power = curve.transform(work.value);
    if (power > 0) _paintRun(canvas, size, power);
  }

  void _paintLock(Canvas canvas, Size box, double shown) {
    final fill = Paint()..color = color;
    canvas
      ..translate(
        look.lockAt.dx * box.width / _box,
        look.lockAt.dy * box.height / _box,
      )
      ..scale(shown * box.width / _box);
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(0, _body.height / 2),
        width: _body.width,
        height: _body.height,
      ),
      const Radius.circular(_bodyRadius),
    );
    final bow = Path()
      ..moveTo(-_bow, 0)
      ..lineTo(-_bow, -_bowRise)
      ..arcToPoint(
        const Offset(_bow, -_bowRise),
        radius: const Radius.circular(_bow),
      )
      ..lineTo(_bow, 0);
    canvas
      ..drawRRect(
        RRect.fromLTRBR(
          body.left - _clear,
          -_bowRise - _bow - _clear,
          body.right + _clear,
          body.bottom + _clear,
          const Radius.circular(_bodyRadius + _clear),
        ),
        Paint()..blendMode = BlendMode.clear,
      )
      ..drawRRect(body, fill)
      ..drawPath(
        bow,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
  }

  void _paintRun(Canvas canvas, Size size, double power) {
    final half = look.outline / 2;
    final box = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(half),
      Radius.circular((look.radius - half).clamp(0, double.infinity)),
    );
    final (from, to) = look.motion.run.at(elapsed.value);
    canvas.drawPath(
      MediaOutlineRun.along(box, lerpDouble(to, from, power)!, to),
      Paint()
        ..color = color.withValues(alpha: color.a * power)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = look.outline,
    );
  }

  @override
  bool shouldRepaint(_TranscriptGlyphPainter oldDelegate) =>
      oldDelegate.look != look || oldDelegate.color != color;
}
