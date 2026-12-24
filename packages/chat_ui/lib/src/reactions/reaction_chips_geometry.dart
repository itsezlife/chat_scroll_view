import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show ReactionCount;
import 'package:flutter/widgets.dart';

/// Where a message's reaction chips go: each chip's rectangle in the row, and
/// the row's size. For a host that places the row by geometry of its own (a
/// message without a bubble) before it is laid out.
@immutable
final class ReactionChipsGeometry {
  const ReactionChipsGeometry._(this.size, this.chips);

  /// The row of [counts], in the order drawn, at most [maxWidth] wide under
  /// [context]'s text style and direction. A chip that does not fit its line
  /// starts the next one.
  factory ReactionChipsGeometry.of(
    BuildContext context,
    List<ReactionCount> counts, {
    required double maxWidth,
  }) {
    final lines = <List<double>>[];
    var end = 0.0;
    for (final count in counts) {
      final width = widthOf(context, count);
      if (lines.isEmpty || end + gap + width > maxWidth) {
        lines.add([width]);
        end = width;
      } else {
        lines.last.add(width);
        end += gap + width;
      }
    }
    if (lines.isEmpty) return const ReactionChipsGeometry._(Size.zero, []);
    double widthOfLine(List<double> line) =>
        line.fold(-gap, (sum, width) => sum + gap + width);
    final row = Size(
      lines.map(widthOfLine).reduce(math.max),
      lines.length * (height + gap) - gap,
    );
    final mirrored = Directionality.of(context) == TextDirection.rtl;
    final chips = <Rect>[];
    for (final (index, line) in lines.indexed) {
      var start = 0.0;
      for (final width in line) {
        chips.add(
          Rect.fromLTWH(
            mirrored ? row.width - start - width : start,
            index * (height + gap),
            width,
            height,
          ),
        );
        start += width + gap;
      }
    }
    return ReactionChipsGeometry._(row, List.unmodifiable(chips));
  }

  /// A chip's height.
  static const double height = 26;

  /// The gap between two chips, and between two lines.
  static const double gap = 4;

  /// The room before the picture and after the count.
  static const double padding = 8;

  /// The picture's side.
  static const double picture = 20;

  /// The gap between the picture and the count.
  static const double pictureGap = 4;

  /// The narrowest a count is laid out.
  static const double minCountWidth = 12;

  /// The row's size.
  final Size size;

  /// Each chip's rectangle in the row, in the order drawn.
  final List<Rect> chips;

  /// The width of the chip of [count].
  static double widthOf(BuildContext context, ReactionCount count) {
    final painter = TextPainter(
      text: TextSpan(text: textOf(count), style: countStyleOf(context)),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = math.max(minCountWidth, painter.width.ceilToDouble());
    painter.dispose();
    return padding + picture + pictureGap + width + padding;
  }

  /// The words of [count]'s number.
  static String textOf(ReactionCount count) => '${count.count}';

  /// The count's style, without its colour.
  static TextStyle countStyleOf(BuildContext context) => ChromeTypography.of(
    context,
  ).copyWith(fontSize: 12, fontWeight: FontWeight.w600);
}
