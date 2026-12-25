import 'package:flutter/painting.dart';

/// The pill of a cell that stands for the rest of its section
/// (`CatalogLeaf.more`): "+12" in the middle of the cell.
abstract final class CatalogLeafMore {
  /// The size of the text.
  static const double fontSize = 12;

  /// The room around the text.
  static const EdgeInsets padding = EdgeInsets.fromLTRB(4, 1.66, 4, 2);

  /// The corners.
  static const double radius = 11;

  /// How opaque the pill is, in the colour of the titles.
  static const double fillOpacity = 99 / 255;

  static const Color _text = Color(0xFFFFFFFF);

  /// What the pill says for [count].
  static String textOf(int count) => '+$count';

  /// Draws the pill of [count] in [cell], as large as [scale], from the
  /// titles' style [title].
  static void paint(
    Canvas canvas,
    Rect cell,
    int count, {
    required TextStyle title,
    double scale = 1,
  }) {
    final text = TextPainter(
      text: TextSpan(
        text: textOf(count),
        style: title.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: _text,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final size = padding.inflateSize(text.size);
    canvas
      ..save()
      ..translate(cell.center.dx, cell.center.dy)
      ..scale(scale)
      ..translate(-size.width / 2, -size.height / 2)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(radius),
        ),
        Paint()..color = (title.color ?? _text).withValues(alpha: fillOpacity),
      );
    text
      ..paint(canvas, padding.topLeft)
      ..dispose();
    canvas.restore();
  }
}
