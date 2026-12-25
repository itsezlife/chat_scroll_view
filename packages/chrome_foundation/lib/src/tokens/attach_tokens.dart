import 'dart:ui' show Brightness, Color;

import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:chrome_foundation/src/tokens/attach_files_tokens.dart';
import 'package:meta/meta.dart';

/// Colours of the **attach sheet**: the mobile container a user picks media
/// and files to send from.
///
/// The sheet's geometry and motion (insets, radius, springs, how dark the
/// dim gets) belong to the sheet's platform policy, not to this group.
@immutable
final class AttachTokens {
  /// A token group with every colour given.
  const AttachTokens({
    required this.scrim,
    required this.background,
    required this.grabber,
    required this.header,
    required this.tabSelected,
    required this.tabSelectedLabel,
    required this.tabUnselected,
    required this.tabIndicator,
    required this.tabPressed,
    required this.files,
    required this.dropCard,
    required this.dropText,
    required this.dropTextTarget,
    required this.dropShadow,
  });

  /// The group derived from [palette]: the sheet on the raised surface, a
  /// black scrim, and the grabber in the text colour at 7 % on a light
  /// palette and 20 % on a dark one. The shown tab is in the accent, marked
  /// by the accent at 9 %; the others are in the text colour, and a tab
  /// held down is washed with it at 6 % (0x0F). A drop card is on the base
  /// surface in the muted text colour, and in the accent under the pointer,
  /// over a shadow of 23 %.
  factory AttachTokens.fromPalette(ChromePalette palette) => AttachTokens(
    scrim: const Color(0xFF000000),
    background: palette.surfaceRaised,
    grabber: palette.onSurface.withValues(
      alpha: palette.brightness == Brightness.light ? 0.07 : 0.2,
    ),
    header: palette.surfaceRaised,
    tabSelected: palette.accent,
    tabSelectedLabel: palette.accent,
    tabUnselected: palette.onSurface,
    tabIndicator: palette.accent.withValues(alpha: 0.09),
    tabPressed: palette.onSurface.withAlpha(0x0F),
    files: AttachFilesTokens.fromPalette(palette),
    dropCard: palette.surface,
    dropText: palette.onSurfaceMuted,
    dropTextTarget: palette.accent,
    dropShadow: palette.shadow.withValues(alpha: 0.23),
  );

  /// The colour dimming the screen behind the sheet, at full strength; the
  /// policy's dim opacity scales it.
  final Color scrim;

  /// The sheet's fill.
  final Color background;

  /// The grabber pill at the sheet's top edge.
  final Color grabber;

  /// The header that fades in once the sheet is pinned at the top.
  final Color header;

  /// The icon of the shown tab in the tab bar.
  final Color tabSelected;

  /// The label of the shown tab.
  final Color tabSelectedLabel;

  /// The icon and label of a tab not shown.
  final Color tabUnselected;

  /// The mark behind the shown tab, at its full strength.
  final Color tabIndicator;

  /// The wash over a tab held down.
  final Color tabPressed;

  /// The file browser and its file rows.
  final AttachFilesTokens files;

  /// The fill of a card files are dropped on.
  final Color dropCard;

  /// The two lines of such a card.
  final Color dropText;

  /// The two lines while the pointer is over the card.
  final Color dropTextTarget;

  /// The card's shadow, at its strength.
  final Color dropShadow;

  /// A copy with the named fields replaced.
  AttachTokens copyWith({
    Color? scrim,
    Color? background,
    Color? grabber,
    Color? header,
    Color? tabSelected,
    Color? tabSelectedLabel,
    Color? tabUnselected,
    Color? tabIndicator,
    Color? tabPressed,
    AttachFilesTokens? files,
    Color? dropCard,
    Color? dropText,
    Color? dropTextTarget,
    Color? dropShadow,
  }) => AttachTokens(
    scrim: scrim ?? this.scrim,
    background: background ?? this.background,
    grabber: grabber ?? this.grabber,
    header: header ?? this.header,
    tabSelected: tabSelected ?? this.tabSelected,
    tabSelectedLabel: tabSelectedLabel ?? this.tabSelectedLabel,
    tabUnselected: tabUnselected ?? this.tabUnselected,
    tabIndicator: tabIndicator ?? this.tabIndicator,
    tabPressed: tabPressed ?? this.tabPressed,
    files: files ?? this.files,
    dropCard: dropCard ?? this.dropCard,
    dropText: dropText ?? this.dropText,
    dropTextTarget: dropTextTarget ?? this.dropTextTarget,
    dropShadow: dropShadow ?? this.dropShadow,
  );

  /// Interpolates every field between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static AttachTokens lerp(AttachTokens a, AttachTokens b, double t) =>
      AttachTokens(
        scrim: Color.lerp(a.scrim, b.scrim, t)!,
        background: Color.lerp(a.background, b.background, t)!,
        grabber: Color.lerp(a.grabber, b.grabber, t)!,
        header: Color.lerp(a.header, b.header, t)!,
        tabSelected: Color.lerp(a.tabSelected, b.tabSelected, t)!,
        tabSelectedLabel: Color.lerp(
          a.tabSelectedLabel,
          b.tabSelectedLabel,
          t,
        )!,
        tabUnselected: Color.lerp(a.tabUnselected, b.tabUnselected, t)!,
        tabIndicator: Color.lerp(a.tabIndicator, b.tabIndicator, t)!,
        tabPressed: Color.lerp(a.tabPressed, b.tabPressed, t)!,
        files: AttachFilesTokens.lerp(a.files, b.files, t),
        dropCard: Color.lerp(a.dropCard, b.dropCard, t)!,
        dropText: Color.lerp(a.dropText, b.dropText, t)!,
        dropTextTarget: Color.lerp(a.dropTextTarget, b.dropTextTarget, t)!,
        dropShadow: Color.lerp(a.dropShadow, b.dropShadow, t)!,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttachTokens &&
          scrim == other.scrim &&
          background == other.background &&
          grabber == other.grabber &&
          header == other.header &&
          tabSelected == other.tabSelected &&
          tabSelectedLabel == other.tabSelectedLabel &&
          tabUnselected == other.tabUnselected &&
          tabIndicator == other.tabIndicator &&
          tabPressed == other.tabPressed &&
          files == other.files &&
          dropCard == other.dropCard &&
          dropText == other.dropText &&
          dropTextTarget == other.dropTextTarget &&
          dropShadow == other.dropShadow;

  @override
  int get hashCode => Object.hash(
    scrim,
    background,
    grabber,
    header,
    tabSelected,
    tabSelectedLabel,
    tabUnselected,
    tabIndicator,
    tabPressed,
    files,
    dropCard,
    dropText,
    dropTextTarget,
    dropShadow,
  );

  @override
  String toString() => 'AttachTokens(background: $background)';
}
