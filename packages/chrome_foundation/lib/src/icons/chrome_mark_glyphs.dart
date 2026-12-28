import 'dart:math' as math;
import 'dart:ui';

import 'package:chrome_foundation/src/icons/chrome_stroke_glyph.dart';

/// The pinned mark: a filled pin tilted towards its head, drawn as one
/// filled outline, so no part of it overlaps another into a darker spot.
///
/// A mark rather than an action: it sits at the size of a line of small
/// text (a list row's date), where an outlined pin reads as thin lines. The
/// action of pinning keeps the outlined `ChromeIconId.pin`.
abstract final class ChromePinnedGlyph {
  // The outline on a 42 grid, clockwise from the head's top corner, each
  // corner with its rounding radius: the head, the body under it, the
  // needle, the wing.
  static const List<(Offset, double)> _corners = [
    (Offset(27, 6.4), 2.6),
    (Offset(35.8, 15.2), 2.6),
    (Offset(29.6, 21.6), 1.2),
    (Offset(26, 34.4), 1.6),
    (Offset(19.5, 27.8), 1),
    (Offset(7.8, 34.4), 1.4),
    (Offset(14.2, 23.2), 1),
    (Offset(7.2, 15.8), 1.8),
    (Offset(20, 12.2), 1.2),
  ];

  static const double _grid = 42;

  static Path? _outline;

  /// The outline on the 42 grid, each corner rounded through a quadratic
  /// curve from a point [radius] back along one edge to a point as far
  /// along the next.
  static Path _build() {
    final path = Path();
    for (var i = 0; i < _corners.length; i++) {
      final (corner, radius) = _corners[i];
      final previous = _corners[(i - 1) % _corners.length].$1;
      final next = _corners[(i + 1) % _corners.length].$1;
      final from = _towards(corner, previous, radius);
      final to = _towards(corner, next, radius);
      if (i == 0) {
        path.moveTo(from.dx, from.dy);
      } else {
        path.lineTo(from.dx, from.dy);
      }
      path.quadraticBezierTo(corner.dx, corner.dy, to.dx, to.dy);
    }
    return path..close();
  }

  // The point [distance] from [a] towards [b], at most halfway.
  static Offset _towards(Offset a, Offset b, double distance) {
    final edge = b - a;
    final length = edge.distance;
    return a + edge * (math.min(distance, length / 2) / length);
  }

  /// Paints the mark in [color], filling `Offset.zero & size`'s square.
  static void paint(Canvas canvas, Size size, Color color) {
    final outline = _outline ??= _build();
    final scale = size.shortestSide / _grid;
    canvas
      ..save()
      ..translate(
        (size.width - _grid * scale) / 2,
        (size.height - _grid * scale) / 2,
      )
      ..scale(scale)
      ..drawPath(outline, Paint()..color = color)
      ..restore();
  }
}

/// The reorder handle: two bars, one over the other, as one filled path of
/// two shapes that never touch.
///
/// The bars are 16 of the box's 23 wide and 2 tall, 4 apart, centred.
abstract final class ChromeReorderGlyph {
  static const double _grid = 23;

  static Path? _outline;

  static Path _build() => Path()
    ..addRect(const Rect.fromLTWH(3.5, 8, 16, 2))
    ..addRect(const Rect.fromLTWH(3.5, 14, 16, 2));

  /// Paints the handle in [color], filling `Offset.zero & size`'s square.
  static void paint(Canvas canvas, Size size, Color color) {
    final outline = _outline ??= _build();
    final scale = size.shortestSide / _grid;
    canvas
      ..save()
      ..translate(
        (size.width - _grid * scale) / 2,
        (size.height - _grid * scale) / 2,
      )
      ..scale(scale)
      ..drawPath(outline, Paint()..color = color)
      ..restore();
  }
}

/// The reaction mark: a filled heart, one closed outline, so no part of it
/// overlaps another into a darker spot.
///
/// A mark rather than an action: it sits on a list row's badge line, where
/// an outlined heart reads as thin lines. On its 24 grid the heart is 18.6
/// wide and 16.3 tall, centred, its point rounded.
///
/// [outline] is the same heart as one stroke, for a control.
abstract final class ChromeReactionGlyph {
  /// The heart as one closed stroke.
  static const ChromeStrokeGlyph outline = ChromeStrokeGlyph.pathData(
    'M11.1 19.55 C6.9 16.1 2.7 12.7 2.7 8.55 C2.7 5.75 4.9 3.6 7.65 3.6 '
    'C9.45 3.6 11.05 4.55 12 6 C12.95 4.55 14.55 3.6 16.35 3.6 '
    'C19.1 3.6 21.3 5.75 21.3 8.55 C21.3 12.7 17.1 16.1 12.9 19.55 '
    'C12.4 19.95 11.6 19.95 11.1 19.55 Z',
  );

  static const double _grid = 24;

  static Path? _outline;

  // From the point's left shoulder, up the left lobe, into the cleft, over
  // the right lobe and down to the point's right shoulder.
  static Path _build() => Path()
    ..moveTo(11.1, 19.55)
    ..cubicTo(6.9, 16.1, 2.7, 12.7, 2.7, 8.55)
    ..cubicTo(2.7, 5.75, 4.9, 3.6, 7.65, 3.6)
    ..cubicTo(9.45, 3.6, 11.05, 4.55, 12, 6)
    ..cubicTo(12.95, 4.55, 14.55, 3.6, 16.35, 3.6)
    ..cubicTo(19.1, 3.6, 21.3, 5.75, 21.3, 8.55)
    ..cubicTo(21.3, 12.7, 17.1, 16.1, 12.9, 19.55)
    ..cubicTo(12.4, 19.95, 11.6, 19.95, 11.1, 19.55)
    ..close();

  /// Paints the heart in [color], its grid filling `Offset.zero & size`'s
  /// square.
  static void paint(Canvas canvas, Size size, Color color) {
    final outline = _outline ??= _build();
    final scale = size.shortestSide / _grid;
    canvas
      ..save()
      ..translate(
        (size.width - _grid * scale) / 2,
        (size.height - _grid * scale) / 2,
      )
      ..scale(scale)
      ..drawPath(outline, Paint()..color = color)
      ..restore();
  }
}

/// Adding something: a plus, one stroked path.
abstract final class ChromeAddGlyph {
  /// The plus on a 24 grid.
  static const ChromeStrokeGlyph outline = ChromeStrokeGlyph.pathData(
    'M5 12 L19 12 M12 5 L12 19',
  );
}

/// The mark of something that opens only once: a one in a ring, whole on the
/// left and broken into dashes on the right. One stroked path.
abstract final class ChromeViewOnceGlyph {
  /// The mark on a 24 grid.
  static const ChromeStrokeGlyph outline = ChromeStrokeGlyph.pathData(
    'M12 21.6 C6.7 21.6 2.4 17.3 2.4 12 C2.4 6.7 6.7 2.4 12 2.4 '
    'M15.17 2.94 C15.85 3.18 16.5 3.49 17.11 3.87 '
    'M19.51 6.01 C19.95 6.58 20.34 7.19 20.65 7.83 '
    'M21.54 10.93 C21.62 11.64 21.62 12.36 21.54 13.07 '
    'M20.65 16.17 C20.34 16.81 19.95 17.42 19.51 17.99 '
    'M17.11 20.13 C16.5 20.51 15.85 20.82 15.17 21.06 '
    'M10.5 9.3 L12.7 7.9 L12.7 16.1',
  );

  /// A flame on a 24 grid, one closed line.
  static const ChromeStrokeGlyph flame = ChromeStrokeGlyph.pathData(
    'M8.5 14.5 C9.881 14.5 11 13.381 11 12 C11 10.62 10.5 10 10 9 '
    'C8.928 6.857 9.776 4.946 12 3 C12.5 5.5 14 7.9 16 9.5 '
    'C18 11.1 19 13 19 15 C19 18.866 15.866 22 12 22 '
    'C8.134 22 5 18.866 5 15 C5 13.847 5.433 12.706 6 12 '
    'C6 13.381 7.119 14.5 8.5 14.5 Z',
  );
}
