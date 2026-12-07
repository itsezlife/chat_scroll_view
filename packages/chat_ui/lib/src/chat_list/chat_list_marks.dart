import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A small drawn mark of a chat list row.
enum ChatListMarkKind {
  /// One check, 14 × 12.
  sent(Size(14, 12)),

  /// Two checks, the second 5.5 after the first, 19.5 × 12.
  read(Size(19.5, 12)),

  /// A clock face, 12 × 12.
  sending(Size(12, 12)),

  /// A muted speaker, 12 × 12.
  muted(Size(12, 12)),

  /// A pin, 14 × 14.
  pinned(Size(14, 14)),

  /// An archive box, 24 × 24.
  archive(Size(24, 24));

  const ChatListMarkKind(this.size);

  /// The mark's drawn size.
  final Size size;
}

/// Draws one [ChatListMarkKind] in [color], at its own size.
class ChatListMark extends StatelessWidget {
  /// The mark [kind] in [color].
  const ChatListMark(this.kind, {required this.color, super.key});

  /// Which mark.
  final ChatListMarkKind kind;

  /// Its colour.
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: kind.size, painter: _MarkPainter(kind, color));
}

final class _MarkPainter extends CustomPainter {
  _MarkPainter(this.kind, this.color);

  final ChatListMarkKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    switch (kind) {
      case ChatListMarkKind.sent:
        canvas.drawPath(_check(0), stroke);
      case ChatListMarkKind.read:
        canvas
          ..drawPath(_check(0), stroke)
          // The second check draws its long stroke only: its short one
          // would sit under the first check's long stroke.
          ..drawLine(const Offset(18.2, 2), const Offset(10.2, 10.2), stroke);
      case ChatListMarkKind.sending:
        final c = size.center(Offset.zero);
        canvas
          ..drawCircle(c, 5.2, stroke..strokeWidth = 1.2)
          ..drawLine(c, c.translate(0, -3.2), stroke)
          ..drawLine(c, c.translate(2.4, 0), stroke);
      case ChatListMarkKind.muted:
        final speaker = Path()
          ..moveTo(1, 4.2)
          ..lineTo(3.4, 4.2)
          ..lineTo(6.6, 1.4)
          ..lineTo(6.6, 10.6)
          ..lineTo(3.4, 7.8)
          ..lineTo(1, 7.8)
          ..close();
        canvas
          ..drawPath(speaker, fill)
          ..drawLine(
            const Offset(8.4, 4.4),
            const Offset(11.2, 7.6),
            stroke..strokeWidth = 1.3,
          )
          ..drawLine(const Offset(11.2, 4.4), const Offset(8.4, 7.6), stroke);
      case ChatListMarkKind.pinned:
        canvas
          ..save()
          ..translate(size.width / 2, size.height / 2)
          ..rotate(math.pi / 4);
        final head = RRect.fromLTRBR(
          -2.6,
          -6,
          2.6,
          0.6,
          const Radius.circular(1),
        );
        canvas
          ..drawRRect(head, fill)
          ..drawRect(const Rect.fromLTRB(-4.4, 0.2, 4.4, 1.6), fill)
          ..drawLine(
            const Offset(0, 1.6),
            const Offset(0, 6),
            stroke..strokeWidth = 1.2,
          )
          ..restore();
      case ChatListMarkKind.archive:
        canvas
          ..drawRRect(
            RRect.fromLTRBR(5, 6, 19, 9.5, const Radius.circular(1)),
            fill,
          )
          ..drawRRect(
            RRect.fromLTRBR(6, 10.5, 18, 18.5, const Radius.circular(1.5)),
            fill,
          )
          ..drawLine(
            const Offset(10, 13),
            const Offset(14, 13),
            Paint()
              ..color = const Color(0x66000000)
              ..strokeWidth = 1.4
              ..strokeCap = StrokeCap.round,
          );
    }
  }

  static Path _check(double dx) => Path()
    ..moveTo(dx + 1.6, 6.4)
    ..lineTo(dx + 5, 9.8)
    ..lineTo(dx + 12.6, 2);

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.kind != kind || old.color != color;
}

/// A chat list badge: a pill of [height] holding [text] in one painter, at
/// least a circle, or a dot with no text.
///
/// The text is measured and drawn by one [TextPainter] pipeline (the same
/// span, style and scale), so the pill fits its digits whatever the font's
/// metrics.
class ChatListBadge extends StatelessWidget {
  /// A badge reading [text] (empty for a dot) on [fill].
  const ChatListBadge({
    required this.text,
    required this.fill,
    required this.textStyle,
    this.height = 20.666,
    this.padding = 6.333,
    this.minTextWidth = 8,
    super.key,
  });

  /// The digits, "@", "!" or nothing.
  final String text;

  /// The pill's colour.
  final Color fill;

  /// The text's style.
  final TextStyle textStyle;

  /// The pill's height.
  final double height;

  /// The padding each side of the text.
  final double padding;

  /// The narrowest the text slot gets.
  final double minTextWidth;

  // The pill is a fixed size: its digits do not follow the text scale, or
  // a large scale would burst it.
  static TextPainter _painter(TextSpan span) => TextPainter(
    text: span,
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
    maxLines: 1,
  )..layout();

  @override
  Widget build(BuildContext context) {
    final span = TextSpan(text: text, style: textStyle);
    final painter = _painter(span);
    final width = math.max(minTextWidth, painter.width) + padding * 2;
    painter.dispose();
    return Semantics(
      excludeSemantics: true,
      child: CustomPaint(
        size: Size(width, height),
        painter: _BadgePainter(span, fill),
      ),
    );
  }
}

final class _BadgePainter extends CustomPainter {
  _BadgePainter(this.span, this.fill);

  final TextSpan span;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(size.height / 2),
      ),
      Paint()..color = fill,
    );
    final text = ChatListBadge._painter(span);
    text
      ..paint(
        canvas,
        Offset((size.width - text.width) / 2, (size.height - text.height) / 2),
      )
      ..dispose();
  }

  @override
  bool shouldRepaint(_BadgePainter old) => old.fill != fill || old.span != span;
}
