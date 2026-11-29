import 'package:flutter/widgets.dart';

/// The disc a file row draws in its box while it shows no picture: a
/// filled circle of [color] with a filled document glyph, its corner
/// folded, in [iconColor].
///
/// It is the file's picture: the status control (download, progress,
/// cancel) draws over it while the file is not on the device, and it shows
/// alone once the file is. Every platform fills it with one colour for the
/// conversation side, never by the file's extension.
class MediaFileDisc extends StatelessWidget {
  /// A disc of [color] with the glyph in [iconColor].
  const MediaFileDisc({
    required this.color,
    this.iconColor = const Color(0xFFFFFFFF),
    super.key,
  });

  /// The disc's fill.
  final Color color;

  /// The glyph's colour.
  final Color iconColor;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _DiscPainter(color, iconColor));
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter(this.color, this.iconColor);

  final Color color;
  final Color iconColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    canvas.drawCircle(centre, radius, Paint()..color = color);
    // A filled page with its top-right corner folded, on a 24 grid centred
    // on a 44 disc (scaled with the disc): the page spans 5..21 across and
    // 3..21 down, the fold cuts 7 off its corner, and the fold's own
    // triangle is cut back out in the disc's colour. A stroked outline at
    // this size read as no icon on a bubble of a near colour.
    final unit = size.shortestSide / 44;
    canvas
      ..save()
      ..translate(centre.dx - 12 * unit, centre.dy - 12 * unit)
      ..scale(unit);
    const r = 2.0;
    final page = Path()
      ..moveTo(7, 3)
      ..lineTo(14, 3)
      ..lineTo(21, 10)
      ..lineTo(21, 19)
      ..arcToPoint(const Offset(19, 21), radius: const Radius.circular(r))
      ..lineTo(7, 21)
      ..arcToPoint(const Offset(5, 19), radius: const Radius.circular(r))
      ..lineTo(5, 5)
      ..arcToPoint(const Offset(7, 3), radius: const Radius.circular(r))
      ..close();
    final fold = Path()
      ..moveTo(14, 5)
      ..lineTo(19, 10)
      ..lineTo(14, 10)
      ..close();
    canvas
      ..drawPath(page, Paint()..color = iconColor)
      ..drawPath(fold, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_DiscPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.iconColor != iconColor;
}
