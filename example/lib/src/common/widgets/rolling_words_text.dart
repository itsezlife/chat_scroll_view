import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// One line of words whose changed words roll as the text changes: the
/// words the old and the new text share at their end stay (sliding to
/// their new place), and the others slide down as they fade out, the new
/// ones coming down from above as they fade in. "3 messages" to "4
/// messages" rolls the number alone; "1 message" to "2 messages" rolls both.
///
/// The roll always moves down, whether the text grows or shrinks, by
/// [distance] of the font size, over [motion] (its duration scaled by the
/// motion scope's speed). A change that lands while a roll is on is
/// queued: it plays once the roll ends, from the text the roll ended on,
/// and a later change replaces a queued one.
///
/// Measured and painted with one text pipeline per word, so the line never
/// shifts between measuring and painting; the box is as wide as the line,
/// its width moving with the roll.
class RollingWordsText extends StatefulWidget {
  /// [text] in [style].
  const RollingWordsText({
    required this.text,
    required this.style,
    required this.motion,
    required this.distance,
    super.key,
  });

  /// The words shown.
  final String text;

  /// Their style.
  final TextStyle style;

  /// The roll's duration and curve.
  final MotionSpec motion;

  /// How far a rolling word moves, as a fraction of the font size.
  final double distance;

  @override
  State<RollingWordsText> createState() => _RollingWordsTextState();
}

class _RollingWordsTextState extends State<RollingWordsText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _$roll = AnimationController(vsync: this)
    ..addStatusListener(_onStatus);
  late String _from = widget.text;
  late String _to = widget.text;
  String? _$queued;

  @override
  void didUpdateWidget(RollingWordsText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text == _to && _$queued == null) return;
    if (_$roll.isAnimating) {
      _$queued = widget.text == _to ? null : widget.text;
      return;
    }
    _start(widget.text);
  }

  void _start(String text) {
    if (text == _to) return;
    _from = _to;
    _to = text;
    final speed = ChromeMotionScope.of(context).speed;
    _$roll
      ..duration = speed.scale(widget.motion.duration)
      ..forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final queued = _$queued;
    _$queued = null;
    if (queued != null && mounted) _start(queued);
  }

  // The laid-out words of the roll, kept while what they were laid out from
  // holds: a frame of the roll repaints them, never lays them out again.
  _RollLine? _$line;
  Object? _$lineOf;

  @override
  void dispose() {
    _$line?.dispose();
    _$roll.dispose();
    super.dispose();
  }

  _RollLine _lineFor(TextScaler scaler, TextDirection direction) {
    final of = (_from, _to, widget.style, scaler, direction);
    if (_$line case final line? when _$lineOf == of) return line;
    _$line?.dispose();
    _$lineOf = of;
    return _$line = _RollLine(
      from: _from,
      to: _to,
      style: widget.style,
      scaler: scaler,
      direction: direction,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      label: _to,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _$roll,
        builder: (context, _) {
          final t = _$roll.isAnimating
              ? widget.motion.curve.transform(_$roll.value)
              : 1.0;
          final line = _lineFor(scaler, Directionality.of(context));
          final size = line.sizeAt(t);
          return CustomPaint(
            size: size,
            painter: _RollPainter(
              line: line,
              t: t,
              distance: widget.distance * (widget.style.fontSize ?? 14),
            ),
          );
        },
      ),
    );
  }
}

// The two lines of one roll, word by word.
final class _RollLine {
  _RollLine({
    required String from,
    required String to,
    required TextStyle style,
    required TextScaler scaler,
    required TextDirection direction,
  }) {
    TextPainter paint(String text) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final space = paint(' ');
    _space = space.width;
    _height = space.height;
    space.dispose();
    old = [for (final word in _words(from)) paint(word)];
    now = [for (final word in _words(to)) paint(word)];
    for (final painter in [...old, ...now]) {
      _height = math.max(_height, painter.height);
    }
    // Words shared from the end stay; the rest roll.
    var shared = 0;
    final oldWords = _words(from);
    final newWords = _words(to);
    while (shared < oldWords.length &&
        shared < newWords.length &&
        oldWords[oldWords.length - 1 - shared] ==
            newWords[newWords.length - 1 - shared]) {
      shared++;
    }
    this.shared = shared;
  }

  late final List<TextPainter> old;
  late final List<TextPainter> now;
  late final int shared;
  double _space = 0;
  double _height = 0;

  static List<String> _words(String text) =>
      text.isEmpty ? const [] : text.split(' ');

  List<double> _offsets(List<TextPainter> words) {
    final offsets = <double>[];
    var x = 0.0;
    for (final word in words) {
      offsets.add(x);
      x += word.width + _space;
    }
    return offsets;
  }

  double _width(List<TextPainter> words) => words.isEmpty
      ? 0
      : words.fold<double>(0, (sum, word) => sum + word.width) +
            _space * (words.length - 1);

  Size sizeAt(double t) =>
      Size(lerpDouble(_width(old), _width(now), t)!, _height);

  void paint(Canvas canvas, double t, double distance) {
    final oldX = _offsets(old);
    final nowX = _offsets(now);
    double top(TextPainter word) => (_height - word.height) / 2;
    // The words that roll out and in.
    for (var i = 0; i < old.length - shared; i++) {
      _paintFaded(
        canvas,
        old[i],
        Offset(oldX[i], top(old[i]) + distance * t),
        1 - t,
      );
    }
    for (var i = 0; i < now.length - shared; i++) {
      _paintFaded(
        canvas,
        now[i],
        Offset(nowX[i], top(now[i]) - distance * (1 - t)),
        t,
      );
    }
    // The shared ones slide to their new place.
    for (var k = 0; k < shared; k++) {
      final i = old.length - shared + k;
      final j = now.length - shared + k;
      final x = lerpDouble(oldX[i], nowX[j], t)!;
      now[j].paint(canvas, Offset(x, top(now[j])));
    }
  }

  void _paintFaded(Canvas canvas, TextPainter word, Offset at, double alpha) {
    if (alpha <= 0) return;
    if (alpha >= 1) {
      word.paint(canvas, at);
      return;
    }
    canvas.saveLayer(
      at & word.size,
      Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
    );
    word.paint(canvas, at);
    canvas.restore();
  }

  void dispose() {
    for (final painter in [...old, ...now]) {
      painter.dispose();
    }
  }
}

class _RollPainter extends CustomPainter {
  _RollPainter({required this.line, required this.t, required this.distance});

  final _RollLine line;
  final double t;
  final double distance;

  @override
  void paint(Canvas canvas, Size size) => line.paint(canvas, t, distance);

  @override
  bool shouldRepaint(_RollPainter oldDelegate) =>
      !identical(oldDelegate.line, line) ||
      oldDelegate.t != t ||
      oldDelegate.distance != distance;
}
