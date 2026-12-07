import 'package:chrome_foundation/src/glass/glass_material.dart';
import 'package:flutter/widgets.dart';

/// Where a **glass menu** stands against its anchor.
enum GlassMenuPlacement {
  /// Hanging from the anchor: the menu's top end corner on the anchor's
  /// (risen by [GlassMenuStyle.rise]), so it covers the anchor and grows
  /// down and toward the start. For a control at the top of the screen.
  below,

  /// Standing on the anchor: the menu's bottom on the anchor's, centred on
  /// it, so it grows up. For a control at the bottom of the screen.
  above,
}

/// The geometry of a **glass menu**: what its rows, its padding and its
/// placement measure. A value with `copyWith`; [standard] is the Android
/// glass menu's.
@immutable
final class GlassMenuStyle {
  /// A style; the defaults are [standard]'s.
  const GlassMenuStyle({
    this.rowHeight = 48,
    this.rowInset = 18,
    this.labelInset = 43,
    this.iconSize = 24,
    this.fontSize = 16,
    this.verticalPadding = 5,
    this.gapHeight = 8,
    this.minWidth = 196,
    this.rise = 8,
    this.screenMargin = 8,
    this.disabledOpacity = 0.5,
    this.anchorMaterial = GlassMaterial.button,
    this.material = GlassMaterial.menu,
  });

  /// The Android glass menu: 48 tall rows, an icon of 24 at 18 in, the
  /// label 43 after the icon's start at 16, 5 above and below the rows, an
  /// 8 tall gap, at least 196 wide, 8 above its anchor and 8 from the
  /// screen's sides.
  static const GlassMenuStyle standard = GlassMenuStyle();

  /// An action row's height.
  final double rowHeight;

  /// From a side of the row to the icon, and from the label to the other.
  final double rowInset;

  /// From the icon's start to the label's.
  final double labelInset;

  /// The icon's size.
  final double iconSize;

  /// The label's font size.
  final double fontSize;

  /// Above the first row and below the last.
  final double verticalPadding;

  /// The height of a gap between groups.
  final double gapHeight;

  /// The narrowest the menu gets.
  final double minWidth;

  /// How far the top of a menu hanging below its anchor rises above the
  /// anchor's top.
  final double rise;

  /// The least room between the menu and a side of the screen (and its
  /// top or bottom).
  final double screenMargin;

  /// How opaque a disabled row is.
  final double disabledOpacity;

  /// The glass of the anchor the menu grows out of; the shape's glass moves
  /// from it to [material] as it grows.
  final GlassMaterial anchorMaterial;

  /// The open menu's glass.
  final GlassMaterial material;

  /// This style with the given fields replaced.
  GlassMenuStyle copyWith({
    double? rowHeight,
    double? rowInset,
    double? labelInset,
    double? iconSize,
    double? fontSize,
    double? verticalPadding,
    double? gapHeight,
    double? minWidth,
    double? rise,
    double? screenMargin,
    double? disabledOpacity,
    GlassMaterial? anchorMaterial,
    GlassMaterial? material,
  }) => GlassMenuStyle(
    rowHeight: rowHeight ?? this.rowHeight,
    rowInset: rowInset ?? this.rowInset,
    labelInset: labelInset ?? this.labelInset,
    iconSize: iconSize ?? this.iconSize,
    fontSize: fontSize ?? this.fontSize,
    verticalPadding: verticalPadding ?? this.verticalPadding,
    gapHeight: gapHeight ?? this.gapHeight,
    minWidth: minWidth ?? this.minWidth,
    rise: rise ?? this.rise,
    screenMargin: screenMargin ?? this.screenMargin,
    disabledOpacity: disabledOpacity ?? this.disabledOpacity,
    anchorMaterial: anchorMaterial ?? this.anchorMaterial,
    material: material ?? this.material,
  );

  @override
  bool operator ==(Object other) =>
      other is GlassMenuStyle &&
      other.rowHeight == rowHeight &&
      other.rowInset == rowInset &&
      other.labelInset == labelInset &&
      other.iconSize == iconSize &&
      other.fontSize == fontSize &&
      other.verticalPadding == verticalPadding &&
      other.gapHeight == gapHeight &&
      other.minWidth == minWidth &&
      other.rise == rise &&
      other.screenMargin == screenMargin &&
      other.disabledOpacity == disabledOpacity &&
      other.anchorMaterial == anchorMaterial &&
      other.material == material;

  @override
  int get hashCode => Object.hash(
    rowHeight,
    rowInset,
    labelInset,
    iconSize,
    fontSize,
    verticalPadding,
    gapHeight,
    minWidth,
    rise,
    screenMargin,
    disabledOpacity,
    anchorMaterial,
    material,
  );
}
