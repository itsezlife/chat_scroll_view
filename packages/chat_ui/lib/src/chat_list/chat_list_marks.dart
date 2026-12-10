import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart' show ChromeIconId;
import 'package:flutter/widgets.dart';

/// The drawn sizes of a chat list row's marks, each a stock chrome icon
/// ([ChromeIconId.muted], [ChromeIconId.pinned], [ChromeIconId.reorder],
/// [ChromeIconId.sending], [ChromeIconId.sent], [ChromeIconId.read],
/// [ChromeIconId.archive]). A font glyph's box is the row's mark square
/// plus the glyph's inset (a font glyph draws within 20 of its 24 box); a
/// filled mark (pinned, reorder) fills its box. Every mark is one glyph of
/// one fill, so no two strokes of it overlap into a darker spot.
abstract final class ChatListMarks {
  /// The muted speaker after the title: a 12 square, a 14 box.
  static const double muted = 14;

  /// The pinned mark in the date's pill: a filled 14 square, its own box.
  static const double pin = 14;

  /// The reorder handle of a pinned chat while selecting: a 23 square.
  static const double reorder = 23;

  /// The clock of a message on its way: a 12 square, a 14 box.
  static const double clock = 14;

  /// The check of a sent or read message: a 14 wide square, a 16 box.
  static const double check = 16;

  /// The archive row's box in its avatar: 24.
  static const double archive = 24;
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
