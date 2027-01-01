import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:chat_ui/src/record/skin/record_field_motion.dart';
import 'package:chat_ui/src/record/skin/record_transcript.dart';
import 'package:chat_ui/src/record/skin/record_transcript_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// The words of the field as they are laid out: once for each text and width,
/// however many frames show them.
final class RecordFieldWords {
  /// Lays [text] out.
  RecordFieldWords({
    required this.text,
    required this.style,
    required this.scaler,
    required this.width,
    required TextDirection ambient,
  }) : painter = TextPainter(
         text: TextSpan(text: text, style: style),
         textDirection: directionOf(text, ambient),
         textScaler: scaler,
         textAlign: ambient == TextDirection.rtl
             ? TextAlign.right
             : TextAlign.left,
       )..layout(minWidth: width, maxWidth: width);

  /// The words.
  final String text;

  /// Their style.
  final TextStyle style;

  /// How much they are scaled.
  final TextScaler scaler;

  /// How wide they may be.
  final double width;

  /// The layout.
  final TextPainter painter;

  /// The words a trim takes away.
  List<TextRange> marked = const [];

  /// The words of [transcript] in one text.
  static String textOf(RecordTranscript transcript) =>
      transcript.words.words.map((word) => word.text).join().trimLeft();

  /// The marked words of [transcript] that stand side by side, as ranges of
  /// [textOf].
  static List<TextRange> markedIn(RecordTranscript transcript) {
    if (transcript.kept == null) return const [];
    final marked = <TextRange>[];
    var at = 0;
    for (final word in transcript.words.words) {
      final text = at == 0 ? word.text.trimLeft() : word.text;
      final start = at;
      at += text.length;
      if (!transcript.isMarked(word)) continue;
      if (marked.lastOrNull case final last? when last.end == start) {
        marked.last = TextRange(start: last.start, end: at);
      } else {
        marked.add(
          TextRange(
            start: start + text.length - text.trimLeft().length,
            end: at,
          ),
        );
      }
    }
    return marked;
  }

  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);
  static final RegExp _rightToLeft = RegExp(
    '[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]',
  );

  /// The way [text] runs, by its first letter; [otherwise] without one.
  static TextDirection directionOf(String text, TextDirection otherwise) =>
      switch (_letter.stringMatch(text)) {
        null => otherwise,
        final first =>
          _rightToLeft.hasMatch(first) ? TextDirection.rtl : TextDirection.ltr,
      };

  /// The boxes of [range], as tall as their lines.
  List<Rect> boxesOf(TextRange range) => [
    for (final box in painter.getBoxesForSelection(
      TextSelection(baseOffset: range.start, extentOffset: range.end),
      boxHeightStyle: ui.BoxHeightStyle.max,
    ))
      box.toRect(),
  ];

  /// Lets the layout go.
  void dispose() => painter.dispose();
}

/// Draws the words of a field, each in the colour and as far in as
/// [RecordFieldMotion] has it, and the caret behind the last.
///
/// A word that stands is part of one drawing of the whole text; only those
/// that come in, settle or are marked are drawn by themselves, out of the same
/// layout, so that nothing moves as they change.
final class RecordFieldWordsPainter extends CustomPainter {
  /// Draws [words], which took the place of [old].
  RecordFieldWordsPainter({
    required this.motion,
    required this.words,
    required this.old,
    required this.start,
    required this.accent,
    required this.isGlowing,
    required Listenable frame,
  }) : super(repaint: frame);

  /// The field.
  final RecordFieldMotion motion;

  /// Its words; null while there are none.
  final RecordFieldWords? words;

  /// Those that go.
  final RecordFieldWords? old;

  /// Where they begin, from the left.
  final double start;

  /// The colour of a new word, of the marks and of the caret.
  final Color accent;

  /// Whether a new word is lit, as on a dark field.
  final bool isGlowing;

  RecordTranscriptSpec get _spec => motion.spec;

  /// Between the edge of the field and what is scrolled under it.
  static const double _edge = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final field = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, _edge, size.width, size.height - _edge));
    final fades = motion.fadeAbove > 0 || motion.fadeBelow > 0;
    if (fades) canvas.saveLayer(field, Paint());
    if (old case final old? when motion.oldText > 0) {
      // It is at its end, where it was.
      final above = math.max(
        0,
        old.painter.height - old.painter.preferredLineHeight * _spec.maxLines,
      );
      _faded(canvas, field, motion.oldText, () {
        canvas.translate(start, motion.padding - above);
        _text(canvas, old, isOld: true);
      });
    }
    if (words case final words?) {
      _faded(canvas, field, motion.newText, () {
        canvas.translate(start, motion.wordsTop);
        _text(canvas, words, isOld: false);
        _caret(canvas, words, size);
      });
    }
    if (fades) {
      _dissolve(canvas, field, motion.fadeAbove, isTop: true);
      _dissolve(canvas, field, motion.fadeBelow, isTop: false);
      canvas.restore();
    }
    canvas.restore();
  }

  void _faded(Canvas canvas, Rect field, double alpha, VoidCallback draw) {
    if (alpha <= 0) return;
    if (alpha < 1) {
      canvas.saveLayer(
        field,
        Paint()..color = const Color(0xFF000000).withValues(alpha: alpha),
      );
    } else {
      canvas.save();
    }
    draw();
    canvas.restore();
  }

  void _dissolve(
    Canvas canvas,
    Rect field,
    double strength, {
    required bool isTop,
  }) {
    if (strength <= 0) return;
    const black = Color(0xFF000000);
    final depth = _spec.edgeFade;
    final band = isTop
        ? Rect.fromLTWH(0, _edge, field.width, depth)
        : Rect.fromLTWH(0, field.height - _edge - depth, field.width, depth);
    canvas.drawRect(
      band,
      Paint()
        ..blendMode = BlendMode.dstOut
        ..shader = LinearGradient(
          begin: isTop ? Alignment.topCenter : Alignment.bottomCenter,
          end: isTop ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [
            black.withValues(alpha: strength),
            black.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
  }

  void _text(Canvas canvas, RecordFieldWords words, {required bool isOld}) {
    final base = words.style.color!;
    final marked = isOld ? 1.0 : motion.markedColor;
    final tints = <({List<Rect> boxes, Color color, double glow})>[
      if (marked > 0)
        for (final range in words.marked)
          (
            boxes: words.boxesOf(range),
            color: Color.lerp(base, accent, marked)!,
            glow: 0,
          ),
      if (!isOld)
        for (final fade in motion.fades)
          if (motion.lookOf(fade) case (
            :final alpha,
            :final settled,
          ) when alpha < 1 || settled < 1)
            (
              boxes: words.boxesOf(TextRange(start: fade.start, end: fade.end)),
              color: Color.lerp(
                accent,
                base,
                settled,
              )!.withValues(alpha: alpha),
              glow: isGlowing ? _spec.wordGlowAlpha * (1 - settled) * alpha : 0,
            ),
    ];
    if (words.marked.isNotEmpty)
      _marks(canvas, words, isOld ? 1 : motion.marks);
    if (tints.isEmpty) {
      words.painter.paint(canvas, Offset.zero);
      return;
    }
    // Hard edges: each pixel is drawn by exactly one of them.
    canvas.save();
    for (final tint in tints) {
      for (final box in tint.boxes) {
        canvas.clipRect(box, clipOp: ui.ClipOp.difference, doAntiAlias: false);
      }
    }
    words.painter.paint(canvas, Offset.zero);
    canvas.restore();
    for (final tint in tints) {
      for (final box in tint.boxes) {
        if (tint.glow > 0) _glow(canvas, words, box, tint.glow);
        canvas
          ..save()
          ..clipRect(box, doAntiAlias: false)
          ..saveLayer(
            box,
            Paint()
              ..colorFilter = ColorFilter.mode(tint.color, BlendMode.srcIn),
          );
        words.painter.paint(canvas, Offset.zero);
        canvas
          ..restore()
          ..restore();
      }
    }
  }

  void _glow(Canvas canvas, RecordFieldWords words, Rect box, double alpha) {
    final sigma = Shadow.convertRadiusToSigma(_spec.wordGlow);
    canvas
      ..saveLayer(
        box.inflate(sigma * 3),
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: TileMode.decal,
          )
          ..colorFilter = ColorFilter.mode(
            accent.withValues(alpha: alpha),
            BlendMode.srcIn,
          ),
      )
      ..clipRect(box, doAntiAlias: false);
    words.painter.paint(canvas, Offset.zero);
    canvas.restore();
  }

  void _marks(Canvas canvas, RecordFieldWords words, double strength) {
    if (strength <= 0) return;
    final paint = Paint()
      ..color = accent.withValues(alpha: _spec.markAlpha * strength);
    for (final range in words.marked) {
      final lines = <double, Rect>{};
      for (final box in words.boxesOf(range)) {
        lines[box.top] = lines[box.top]?.expandToInclude(box) ?? box;
      }
      for (final line in lines.values) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              line.left - 3,
              line.top + 1,
              line.right + 3,
              line.bottom - 1,
            ),
            Radius.circular(_spec.markRadius),
          ),
          paint,
        );
      }
    }
  }

  void _caret(Canvas canvas, RecordFieldWords words, Size size) {
    final alpha = motion.caret;
    if (alpha <= 0 || words.text.isEmpty) return;
    final painter = words.painter;
    final end = TextPosition(offset: words.text.length);
    final place = painter.getOffsetForCaret(end, Rect.zero);
    final height = painter.getFullHeightForCaret(end, Rect.zero);
    final isMirrored = painter.textDirection == TextDirection.rtl;
    // It stays in the field behind a line that is full.
    final left = isMirrored
        ? math.max(place.dx - _caretGap - _caretWidth, 10 - start)
        : math.min(place.dx + _caretGap, size.width - 10 - start);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, place.dy + 2, _caretWidth, height - 4),
        const Radius.circular(1),
      ),
      Paint()..color = accent.withValues(alpha: accent.a * alpha),
    );
  }

  static const double _caretGap = 2;
  static const double _caretWidth = 2;

  @override
  bool shouldRepaint(RecordFieldWordsPainter oldDelegate) =>
      oldDelegate.motion != motion ||
      oldDelegate.words != words ||
      oldDelegate.old != old ||
      oldDelegate.start != start ||
      oldDelegate.accent != accent ||
      oldDelegate.isGlowing != isGlowing;
}
