import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

/// What the rows of a **chrome menu** measure, whatever its look: a value
/// with `copyWith`; [standard] is the reference's menu row, which the glass
/// menu and the classic popup share.
///
/// The one measure the looks do not share is [verticalPadding], the room
/// above the first row and below the last: the classic popup has none (its
/// first row starts at the card's edge, [standard]), the glass menu has 5
/// ([glass]). Each look starts from its own; a site that differs says so
/// with `copyWith`.
@immutable
final class ChromeMenuStyle {
  /// A style; the defaults are [standard]'s.
  const ChromeMenuStyle({
    this.rowHeight = 48,
    this.rowInset = 18,
    this.labelInset = 43,
    this.iconSize = 24,
    this.fontSize = 16,
    this.verticalPadding = 0,
    this.gapHeight = 8,
    this.subheaderHeight = 34,
    this.subheaderFontSize = 14,
    this.checkSize = 22,
    this.detailFontSize = 13,
    this.detailGap = 8,
    this.detailDrop = 0,
    this.minWidth = 196,
    this.maxWidth = double.infinity,
    this.screenMargin = 8,
    this.disabledOpacity = 0.5,
    this.cards,
  });

  /// The reference's menu row: 48 tall, an icon of 24 at 18 in, the label
  /// 43 after the icon's start at 16, an 8 tall gap, at least 196 wide, 8
  /// from the screen's sides; nothing above the first row or below the last
  /// (the classic popup's card).
  static const ChromeMenuStyle standard = ChromeMenuStyle();

  /// [standard] with 5 above the first row and below the last: the glass
  /// menu, whose rows sit inside its rounder shape.
  static const ChromeMenuStyle glass = ChromeMenuStyle(verticalPadding: 5);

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

  /// Above the first row and below the last: none on the classic popup, 5
  /// on the glass menu.
  final double verticalPadding;

  /// The height of a gap between groups.
  final double gapHeight;

  /// A subheader's height.
  final double subheaderHeight;

  /// A subheader's font size.
  final double subheaderFontSize;

  /// The check mark's slot at the end of a row that has one.
  final double checkSize;

  /// The font size of a row's detail (the words after its label).
  final double detailFontSize;

  /// From a row's label to its detail.
  final double detailGap;

  /// How far a row's detail stands below the middle of its label.
  final double detailDrop;

  /// The narrowest the menu gets.
  final double minWidth;

  /// The widest the menu gets, before the screen's own limit.
  final double maxWidth;

  /// The least room between the menu and a side of the screen.
  final double screenMargin;

  /// How opaque a disabled row is.
  final double disabledOpacity;

  /// The cards the groups of the classic popup stand on, one each, with the
  /// screen between them; null for one card under all, its gaps bands.
  final ChromeMenuCards? cards;

  /// This style with the given fields replaced.
  ChromeMenuStyle copyWith({
    double? rowHeight,
    double? rowInset,
    double? labelInset,
    double? iconSize,
    double? fontSize,
    double? verticalPadding,
    double? gapHeight,
    double? subheaderHeight,
    double? subheaderFontSize,
    double? checkSize,
    double? detailFontSize,
    double? detailGap,
    double? detailDrop,
    double? minWidth,
    double? maxWidth,
    double? screenMargin,
    double? disabledOpacity,
    ChromeMenuCards? Function()? cards,
  }) => ChromeMenuStyle(
    rowHeight: rowHeight ?? this.rowHeight,
    rowInset: rowInset ?? this.rowInset,
    labelInset: labelInset ?? this.labelInset,
    iconSize: iconSize ?? this.iconSize,
    fontSize: fontSize ?? this.fontSize,
    verticalPadding: verticalPadding ?? this.verticalPadding,
    gapHeight: gapHeight ?? this.gapHeight,
    subheaderHeight: subheaderHeight ?? this.subheaderHeight,
    subheaderFontSize: subheaderFontSize ?? this.subheaderFontSize,
    checkSize: checkSize ?? this.checkSize,
    detailFontSize: detailFontSize ?? this.detailFontSize,
    detailGap: detailGap ?? this.detailGap,
    detailDrop: detailDrop ?? this.detailDrop,
    minWidth: minWidth ?? this.minWidth,
    maxWidth: maxWidth ?? this.maxWidth,
    screenMargin: screenMargin ?? this.screenMargin,
    disabledOpacity: disabledOpacity ?? this.disabledOpacity,
    cards: cards == null ? this.cards : cards(),
  );

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuStyle &&
      other.rowHeight == rowHeight &&
      other.rowInset == rowInset &&
      other.labelInset == labelInset &&
      other.iconSize == iconSize &&
      other.fontSize == fontSize &&
      other.verticalPadding == verticalPadding &&
      other.gapHeight == gapHeight &&
      other.subheaderHeight == subheaderHeight &&
      other.subheaderFontSize == subheaderFontSize &&
      other.checkSize == checkSize &&
      other.detailFontSize == detailFontSize &&
      other.detailGap == detailGap &&
      other.detailDrop == detailDrop &&
      other.minWidth == minWidth &&
      other.maxWidth == maxWidth &&
      other.screenMargin == screenMargin &&
      other.disabledOpacity == disabledOpacity &&
      other.cards == cards;

  @override
  int get hashCode => Object.hash(
    rowHeight,
    rowInset,
    labelInset,
    iconSize,
    fontSize,
    verticalPadding,
    gapHeight,
    subheaderHeight,
    subheaderFontSize,
    checkSize,
    detailFontSize,
    detailGap,
    detailDrop,
    minWidth,
    maxWidth,
    screenMargin,
    disabledOpacity,
    cards,
  );
}

/// The cards of a popup whose groups stand apart.
@immutable
final class ChromeMenuCards {
  /// Cards with corners of [radius].
  const ChromeMenuCards({
    this.radius = 12,
    this.customRadius = 6,
    this.shadows = const [
      BoxShadow(
        color: Color(0x3F000000),
        blurRadius: 1.33,
        offset: Offset(0, 0.33),
      ),
    ],
  });

  /// Each card, for a test that looks for them.
  static const Key cardKey = ValueKey('chrome-menu-card');

  /// The corners of a group with rows to choose from.
  final double radius;

  /// The corners of a group of custom rows alone (a slider).
  final double customRadius;

  /// The shadow of each.
  final List<BoxShadow> shadows;

  @override
  bool operator ==(Object other) =>
      other is ChromeMenuCards &&
      other.radius == radius &&
      other.customRadius == customRadius &&
      listEquals(other.shadows, shadows);

  @override
  int get hashCode =>
      Object.hash(radius, customRadius, Object.hashAll(shadows));
}

/// The colours of a **chrome menu**'s rows, from the palette by the look.
@immutable
final class ChromeMenuColors {
  /// Colours given one by one.
  const ChromeMenuColors({
    required this.text,
    required this.icon,
    required this.destructive,
    required this.muted,
    required this.press,
    required this.gap,
    required this.accent,
  });

  /// The glass menu's: text and icon on surface, the press on surface at
  /// 6%, the gap a band of on surface at 6%.
  factory ChromeMenuColors.glass(ChromePalette palette) => ChromeMenuColors(
    text: palette.onSurface,
    icon: palette.onSurface,
    destructive: palette.destructive,
    muted: palette.onSurfaceMuted,
    press: palette.onSurface.withAlpha(0x0F),
    gap: palette.onSurface.withValues(alpha: 0.06),
    accent: palette.accent,
  );

  /// The classic popup's: text on surface, icons idle, the press on surface
  /// at 6%, the gap the separator band.
  factory ChromeMenuColors.classic(ChromePalette palette) => ChromeMenuColors(
    text: palette.onSurface,
    icon: palette.iconActive,
    destructive: palette.destructive,
    muted: palette.onSurfaceMuted,
    press: palette.onSurface.withAlpha(0x0F),
    gap: Color.alphaBlend(palette.separator, palette.surfaceDim),
    accent: palette.accent,
  );

  /// A row's label.
  final Color text;

  /// A row's icon.
  final Color icon;

  /// A destructive row's label and icon.
  final Color destructive;

  /// A subheader, and a page row's value.
  final Color muted;

  /// The row under a press or a sliding finger.
  final Color press;

  /// The band of a gap.
  final Color gap;

  /// A check mark, and a custom row's accent.
  final Color accent;
}
