import 'dart:ui';

/// The lock of a cell the user may not choose: a white lock on a translucent
/// dark disc in the cell's bottom end corner.
abstract final class CatalogLeafLock {
  /// The disc's diameter.
  static const double extent = 16.66;

  static const Color _disc = Color(0x80000000);
  static const Color _lock = Color(0xFFFFFFFF);

  // The lock in a square of [extent]: the body and the shackle, one path.
  static final Path _path = Path.combine(
    PathOperation.union,
    Path.combine(
      PathOperation.difference,
      Path()..addRRect(
        RRect.fromLTRBR(5.4, 3.8, 11.26, 11, const Radius.circular(2.93)),
      ),
      Path()..addRRect(
        RRect.fromLTRBR(6.7, 5.1, 9.96, 12, const Radius.circular(1.63)),
      ),
    ),
    Path()..addRRect(
      RRect.fromLTRBR(4.4, 7.6, 12.26, 12.8, const Radius.circular(1.2)),
    ),
  );

  /// Draws the lock of [cell], its end edge the right one in a left to right
  /// [direction].
  static void paint(Canvas canvas, Rect cell, TextDirection direction) {
    final box = Rect.fromLTWH(
      direction == TextDirection.ltr ? cell.right - extent : cell.left,
      cell.bottom - extent,
      extent,
      extent,
    );
    canvas
      ..drawCircle(box.center, extent / 2, Paint()..color = _disc)
      ..drawPath(_path.shift(box.topLeft), Paint()..color = _lock);
  }
}
