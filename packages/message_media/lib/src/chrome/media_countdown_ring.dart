import 'dart:async';
import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/chrome/media_sparks.dart';

/// The time a photo or a video has left, by the clock that ends it.
///
/// Give a tear-off for the clock, not a new closure in each build, or the
/// cell is built again each time.
typedef MediaRunningCountdown = ({
  MediaCountdown countdown,
  DateTime Function() now,
});

/// How a ring that runs with a countdown is drawn, one preset per platform's
/// row.
@immutable
final class MediaCountdownRingLook {
  /// A ring [width] thick, its middle [inset] inside the box's edge.
  const MediaCountdownRingLook({
    this.width = 2,
    this.inset = 5,
    this.sparks = const MediaSparkLook(
      most: 40,
      perStep: 3,
      thins: 12,
      speed: (min: 35.6, max: 42.7),
      life: (min: 0.4, max: 0.5),
      fades: MediaSparkFade.early,
      size: 2,
    ),
  });

  /// A thinner ring at the box's edge, with few slow sparks.
  const MediaCountdownRingLook.ios()
    : this(
        width: 1.75,
        inset: 3.375,
        sparks: const MediaSparkLook(
          most: 90,
          perStep: 1,
          speed: (min: 10, max: 12),
          life: (min: 0.4, max: 1.4),
          fades: MediaSparkFade.early,
          size: 1.3,
        ),
      );

  /// A thicker ring, with fast sparks.
  const MediaCountdownRingLook.desktop()
    : this(
        width: 3,
        inset: 3,
        sparks: const MediaSparkLook(
          most: 40,
          perStep: 3,
          thins: 12,
          speed: (min: 100, max: 120),
          life: (min: 0.4, max: 0.5),
          fades: MediaSparkFade.early,
          size: 1.66,
        ),
      );

  /// How thick it is.
  final double width;

  /// How far inside the box.
  final double inset;

  /// What flies off its end; null for nothing.
  final MediaSparkLook? sparks;

  @override
  bool operator ==(Object other) =>
      other is MediaCountdownRingLook &&
      other.width == width &&
      other.inset == inset &&
      other.sparks == sparks;

  @override
  int get hashCode => Object.hash(width, inset, sparks);
}

/// The arc of a [MediaCountdownRing] and where its sparks start, at one share
/// of the time left.
///
/// The ring starts at the top and goes against the clock, so that it burns
/// down with the clock, back to the top.
@immutable
final class MediaCountdownRingFrame {
  /// The arc in a box of [size] with [share] of the time left.
  factory MediaCountdownRingFrame.at(
    Size size,
    MediaCountdownRingLook look,
    double share,
  ) {
    const start = -math.pi / 2;
    final sweep = -2 * math.pi * share.clamp(0.0, 1.0);
    final circle = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: math.max(0, size.shortestSide / 2 - look.inset),
    );
    final end = start + sweep;
    return MediaCountdownRingFrame._(
      circle: circle,
      start: start,
      sweep: sweep,
      from: circle.center + Offset.fromDirection(end, circle.width / 2),
      heading: end - math.pi / 2,
    );
  }

  const MediaCountdownRingFrame._({
    required this.circle,
    required this.start,
    required this.sweep,
    required this.from,
    required this.heading,
  });

  /// The circle of the arc's middle line.
  final Rect circle;

  /// Where it starts, in radians.
  final double start;

  /// How far it goes; less than nothing, for it goes against the clock.
  final double sweep;

  /// Its burning end.
  final Offset from;

  /// Where that end looks, in radians.
  final double heading;
}

/// A ring that empties with a countdown, with sparks off its end.
///
/// It draws on each frame until the time is over, and nothing after it.
/// Where the app shows no motion it has no sparks.
class MediaCountdownRing extends StatefulWidget {
  /// The ring of [running] in [color].
  const MediaCountdownRing({
    required this.running,
    required this.look,
    this.color = const Color(0xFFFFFFFF),
    this.child,
    super.key,
  });

  /// The time it shows; null for a whole ring that stands, without sparks.
  final MediaRunningCountdown? running;

  /// Its measures.
  final MediaCountdownRingLook look;

  /// Its colour.
  final Color color;

  /// What is under it.
  final Widget? child;

  @override
  State<MediaCountdownRing> createState() => _MediaCountdownRingState();
}

class _MediaCountdownRingState extends State<MediaCountdownRing>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  Duration _last = Duration.zero;
  MediaSparks? _sparks;

  bool get _isRunning => switch (widget.running) {
    (:final countdown, :final now) => !countdown.isOverAt(now()),
    null => false,
  };

  double get _share => switch (widget.running) {
    (:final countdown, :final now) => countdown.shareAt(now()),
    null => 1,
  };

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(MediaCountdownRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  void _follow() {
    final look = widget.look.sparks;
    final isStill = ChromeMotionScope.of(context).speed.isInstant;
    if (look == null || isStill) {
      _sparks = null;
    } else if (_sparks?.look != look) {
      _sparks = MediaSparks(look);
    }
    if (_isRunning && !_ticker.isActive) {
      _last = Duration.zero;
      unawaited(_ticker.start());
    }
  }

  void _tick(Duration time) {
    final passed = time - _last;
    _last = time;
    final sparks = _sparks;
    final size = context.size;
    if (sparks != null && size != null) {
      final frame = _isRunning
          ? MediaCountdownRingFrame.at(size, widget.look, _share)
          : null;
      sparks.advance(
        passed,
        from: switch (frame) {
          final frame? => frame.from & Size.zero,
          null => null,
        },
        heading: frame?.heading ?? 0,
      );
    }
    _frame.value++;
    if (!_isRunning && (sparks == null || sparks.length == 0)) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _RingPainter(
      look: widget.look,
      color: widget.color,
      share: () => _share,
      sparks: _sparks,
      repaint: _frame,
    ),
    child: widget.child ?? const SizedBox.expand(),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.look,
    required this.color,
    required this.share,
    required this.sparks,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final MediaCountdownRingLook look;
  final Color color;
  final ValueGetter<double> share;
  final MediaSparks? sparks;

  @override
  void paint(Canvas canvas, Size size) {
    final left = share();
    if (left > 0) {
      final frame = MediaCountdownRingFrame.at(size, look, left);
      canvas.drawArc(
        frame.circle,
        frame.start,
        frame.sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = look.width
          ..color = color,
      );
    }
    sparks?.paint(canvas, color);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => true;
}

/// Builds with the whole seconds a countdown has left, once for each.
class MediaCountdownSeconds extends StatefulWidget {
  /// Builds [builder] with the seconds of [running].
  const MediaCountdownSeconds({
    required this.running,
    required this.builder,
    super.key,
  });

  /// The time it counts.
  final MediaRunningCountdown running;

  /// Builds with the seconds left; 0 once the time is over.
  final Widget Function(BuildContext context, int seconds) builder;

  @override
  State<MediaCountdownSeconds> createState() => _MediaCountdownSecondsState();
}

class _MediaCountdownSecondsState extends State<MediaCountdownSeconds> {
  Timer? _next;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void didUpdateWidget(MediaCountdownSeconds oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.running != widget.running) _wait();
  }

  int get _seconds => widget.running.countdown.secondsAt(widget.running.now());

  void _wait() {
    _next?.cancel();
    final left = widget.running.countdown.leftAt(widget.running.now());
    if (left == Duration.zero) return;
    final part = left.inMicroseconds % Duration.microsecondsPerSecond;
    _next = Timer(Duration(microseconds: part == 0 ? 1000000 : part), () {
      if (mounted) setState(_wait);
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _seconds);
}
