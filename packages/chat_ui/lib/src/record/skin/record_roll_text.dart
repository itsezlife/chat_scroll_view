import 'package:flutter/widgets.dart';

/// A time whose digits roll from the ones before to the ones now.
///
/// It is drawn, not laid out: the glyphs are kept, so a frame costs no text
/// layout. It has no semantics of its own.
class RecordRollText extends StatefulWidget {
  /// Shows [text], [progress] of the way from [from].
  const RecordRollText({
    required this.text,
    required this.style,
    this.from = '',
    this.progress = 1,
    this.distance = 0,
    this.rollsLast = true,
    super.key,
  });

  /// What it says.
  final String text;

  /// What it said before. Only a text as long rolls.
  final String from;

  /// How far it has rolled, 0 to 1.
  final double progress;

  /// How far a digit goes as it rolls.
  final double distance;

  /// Whether the last digit rolls too.
  final bool rollsLast;

  /// How it looks.
  final TextStyle style;

  @override
  State<RecordRollText> createState() => _RecordRollTextState();
}

class _RecordRollTextState extends State<RecordRollText> {
  final Map<String, TextPainter> _glyphs = {};
  TextScaler _scaler = TextScaler.noScaling;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler == _scaler) return;
    _scaler = scaler;
    _clear();
  }

  @override
  void didUpdateWidget(RecordRollText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style != widget.style) _clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  void _clear() {
    for (final glyph in _glyphs.values) {
      glyph.dispose();
    }
    _glyphs.clear();
  }

  TextPainter _glyph(String character) => _glyphs[character] ??= TextPainter(
    text: TextSpan(text: character, style: widget.style),
    textDirection: TextDirection.ltr,
    textScaler: _scaler,
  )..layout();

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(
      widget.text.characters.fold(
        0,
        (width, character) => width + _glyph(character).width,
      ),
      _glyph('0').height,
    ),
    painter: _RollPainter(glyph: _glyph, roll: widget),
  );
}

class _RollPainter extends CustomPainter {
  const _RollPainter({required this.glyph, required this.roll});

  final TextPainter Function(String character) glyph;
  final RecordRollText roll;

  @override
  void paint(Canvas canvas, Size size) {
    final RecordRollText(:text, :from, :distance) = roll;
    final left = 1 - roll.progress;
    final rolls = left > 0 && from.length == text.length;
    final last = roll.rollsLast ? text.length : text.length - 1;
    var x = 0.0;
    for (var i = 0; i < text.length; i++) {
      final now = glyph(text[i]);
      if (rolls && i < last && from[i] != text[i]) {
        _faded(canvas, now, Offset(x, -distance * left), 1 - left);
        _faded(canvas, glyph(from[i]), Offset(x, distance * (1 - left)), left);
      } else {
        now.paint(canvas, Offset(x, 0));
      }
      x += now.width;
    }
  }

  static void _faded(
    Canvas canvas,
    TextPainter glyph,
    Offset at,
    double alpha,
  ) {
    if (alpha <= 0) return;
    canvas.saveLayer(
      at & glyph.size,
      Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
    );
    glyph.paint(canvas, at);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RollPainter oldDelegate) =>
      oldDelegate.roll.text != roll.text ||
      oldDelegate.roll.from != roll.from ||
      oldDelegate.roll.progress != roll.progress ||
      oldDelegate.roll.distance != roll.distance ||
      oldDelegate.roll.style != roll.style;
}
