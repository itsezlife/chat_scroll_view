import 'package:chrome_foundation/src/icons/chrome_stroke_glyph.dart';
import 'package:flutter/widgets.dart';

/// Draws a custom icon: paint into [canvas] within `Offset.zero & size`, using
/// [color] as the icon's single colour.
typedef ChromeIconPaint = void Function(Canvas canvas, Size size, Color color);

/// How one **chrome icon** is drawn.
///
/// Three forms: a font glyph (what the stock icons are), which morphs into
/// another font glyph; a stroke glyph (a hand-drawn glyph, or a host's
/// stroke icon), which morphs into another stroke glyph; and a custom paint
/// callback, which cross-fades. Any change between two
/// forms cross-fades. Hosts register any of them for their own ids.
///
/// A stroke or font glyph can be turned and scaled within its icon box, so a
/// host whose icon set needs a tilted glyph (a send arrow pointing up a
/// little) or a smaller one (an icon font that fills its em box) keeps the
/// morph.
@immutable
sealed class ChromeIconPainter {
  const ChromeIconPainter();

  /// A glyph from an icon font. Two font painters morph into each other.
  ///
  /// The glyph is turned clockwise by [turn] radians about the centre of the
  /// icon box and drawn at [scale] times the box's size; the box keeps the
  /// size it is given. Between two font painters the turn animates with the
  /// morph.
  const factory ChromeIconPainter.font(
    IconData icon, {
    double turn,
    double scale,
  }) = ChromeIconPainter$Font;

  /// A [glyph] of strokes, [weight] wide in its grid's units (2 on a 24
  /// grid by default, so the stroke scales with the icon), with round joins
  /// and caps.
  ///
  /// The glyph is turned clockwise by [turn] radians about the centre of the
  /// icon box and drawn at [scale] times the box's size. Between two stroke
  /// painters the glyph, its weight, turn and scale all morph.
  const factory ChromeIconPainter.stroke(
    ChromeStrokeGlyph glyph, {
    double weight,
    double turn,
    double scale,
  }) = ChromeIconPainter$Stroke;

  /// A custom painted icon.
  ///
  /// [paint] must be a stable function: a different callback is a different
  /// painter, and the icon repaints when it changes.
  const factory ChromeIconPainter.paint(ChromeIconPaint paint) =
      ChromeIconPainter$Paint;

  /// Draws the icon within `Offset.zero & size` in [color], where there is no
  /// widget to do it: in a painter of the caller's own. Elsewhere it is
  /// `ChromeIcon`.
  void draw(Canvas canvas, Size size, Color color);

  // Runs [draw] turned and scaled about the centre of [size].
  static void _within(
    Canvas canvas,
    Size size, {
    required double turn,
    required double scale,
    required VoidCallback draw,
  }) {
    final centre = size.center(Offset.zero);
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(turn)
      ..scale(scale)
      ..translate(-centre.dx, -centre.dy);
    draw();
    canvas.restore();
  }
}

/// A [ChromeIconPainter] backed by an icon-font glyph.
final class ChromeIconPainter$Font extends ChromeIconPainter {
  /// A painter for [icon], turned by [turn] and drawn at [scale].
  const ChromeIconPainter$Font(this.icon, {this.turn = 0, this.scale = 1})
    : assert(scale > 0, 'a glyph needs a positive scale');

  /// The glyph.
  final IconData icon;

  /// Clockwise turn in radians about the centre of the icon box.
  final double turn;

  /// The drawn glyph's size as a fraction of the icon box.
  final double scale;

  @override
  void draw(Canvas canvas, Size size, Color color) => ChromeIconPainter._within(
    canvas,
    size,
    turn: turn,
    scale: scale,
    draw: () {
      final glyph = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            inherit: false,
            color: color,
            fontSize: size.shortestSide,
            height: 1,
            leadingDistribution: TextLeadingDistribution.even,
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
          ),
        ),
      )..layout();
      glyph
        ..paint(
          canvas,
          size.center(Offset.zero) - glyph.size.center(Offset.zero),
        )
        ..dispose();
    },
  );

  @override
  bool operator ==(Object other) =>
      other is ChromeIconPainter$Font &&
      other.icon == icon &&
      other.turn == turn &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(icon, turn, scale);
}

/// A [ChromeIconPainter] backed by a [ChromeStrokeGlyph].
final class ChromeIconPainter$Stroke extends ChromeIconPainter {
  /// A painter stroking [glyph] [weight] wide, turned by [turn] and drawn at
  /// [scale].
  const ChromeIconPainter$Stroke(
    this.glyph, {
    this.weight = ChromeStrokeGlyph.defaultWeight,
    this.turn = 0,
    this.scale = 1,
  }) : assert(weight > 0, 'a stroke needs a positive weight'),
       assert(scale > 0, 'a glyph needs a positive scale');

  /// The glyph.
  final ChromeStrokeGlyph glyph;

  /// The stroke width in the glyph's grid units.
  final double weight;

  /// Clockwise turn in radians about the centre of the icon box.
  final double turn;

  /// The drawn glyph's size as a fraction of the icon box.
  final double scale;

  @override
  void draw(Canvas canvas, Size size, Color color) => ChromeIconPainter._within(
    canvas,
    size,
    turn: turn,
    scale: scale,
    draw: () => glyph.paint(canvas, size, color, weight: weight),
  );

  @override
  bool operator ==(Object other) =>
      other is ChromeIconPainter$Stroke &&
      other.glyph == glyph &&
      other.weight == weight &&
      other.turn == turn &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(glyph, weight, turn, scale);
}

/// A [ChromeIconPainter] backed by a paint callback.
final class ChromeIconPainter$Paint extends ChromeIconPainter {
  /// A painter calling [paint].
  const ChromeIconPainter$Paint(this.paint);

  /// Draws the icon.
  final ChromeIconPaint paint;

  @override
  void draw(Canvas canvas, Size size, Color color) =>
      paint(canvas, size, color);

  @override
  bool operator ==(Object other) =>
      other is ChromeIconPainter$Paint && other.paint == paint;

  @override
  int get hashCode => paint.hashCode;
}
