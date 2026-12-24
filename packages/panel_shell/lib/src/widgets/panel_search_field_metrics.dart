import 'package:flutter/foundation.dart';

/// The measures of a `PanelSearchField`: the row it stands in, the pill, and
/// what is in the pill.
///
/// The defaults are the panel's. A surface that shows the field in a row of
/// another size gives its own through the `PanelSearchFieldScope`, which the
/// field and the page that keeps room for it both read.
@immutable
final class PanelSearchFieldMetrics {
  /// The panel's measures, each to be replaced.
  const PanelSearchFieldMetrics({
    this.height = 50,
    this.pillHeight = 36,
    this.pillMargin = 10,
    this.pillMarginTop = 6,
    this.iconBox = 36,
    this.iconSize = 24,
    this.clearSize = 24,
    this.fontSize = 16,
    this.pressRadius = 15,
  }) : assert(
         pillMarginTop + pillHeight <= height,
         'The pill stands inside the row.',
       );

  /// Height of the row.
  final double height;

  /// Height of the painted pill, its ends round.
  final double pillHeight;

  /// Space left and right of the pill.
  final double pillMargin;

  /// Space above the pill.
  final double pillMarginTop;

  /// Side of the hit box of the leading and trailing controls.
  final double iconBox;

  /// Size of the leading icon.
  final double iconSize;

  /// Size of the clear glyph.
  final double clearSize;

  /// Size of the text and of the hint.
  final double fontSize;

  /// Radius of the press a control shows.
  final double pressRadius;

  @override
  bool operator ==(Object other) =>
      other is PanelSearchFieldMetrics &&
      other.height == height &&
      other.pillHeight == pillHeight &&
      other.pillMargin == pillMargin &&
      other.pillMarginTop == pillMarginTop &&
      other.iconBox == iconBox &&
      other.iconSize == iconSize &&
      other.clearSize == clearSize &&
      other.fontSize == fontSize &&
      other.pressRadius == pressRadius;

  @override
  int get hashCode => Object.hash(
    height,
    pillHeight,
    pillMargin,
    pillMarginTop,
    iconBox,
    iconSize,
    clearSize,
    fontSize,
    pressRadius,
  );
}
