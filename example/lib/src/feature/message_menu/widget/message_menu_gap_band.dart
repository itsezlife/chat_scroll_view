import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The band between the Android message menu's rows and an entry below them
/// in the same card: 8 tall across the card, the text colour at 6% over the
/// glass, with the platform's grey divider shadow (black at 8%, 4% and 1%
/// down its top three, 1% on its bottom one).
class MessageMenuGapBand extends StatelessWidget {
  /// A band.
  const MessageMenuGapBand({super.key});

  /// Its height.
  static const double height = 8;

  /// The opacity of the text colour it is filled with.
  static const double fillOpacity = 0.06;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _GapBandPainter(
          fill: palette.onSurface.withValues(alpha: fillOpacity),
          shadow: palette.shadow,
        ),
      ),
    );
  }
}

class _GapBandPainter extends CustomPainter {
  const _GapBandPainter({required this.fill, required this.shadow});

  final Color fill;
  final Color shadow;

  // The divider's alpha, of 255, on its top lines and its bottom one.
  static const List<int> _top = [20, 10, 3];
  static const int _bottom = 3;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = fill);
    for (var i = 0; i < _top.length; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, i.toDouble(), size.width, 1),
        Paint()..color = shadow.withAlpha(_top[i]),
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 1, size.width, 1),
      Paint()..color = shadow.withAlpha(_bottom),
    );
  }

  @override
  bool shouldRepaint(_GapBandPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.shadow != shadow;
}
