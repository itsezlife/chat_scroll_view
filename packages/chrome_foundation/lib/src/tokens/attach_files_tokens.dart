import 'dart:ui' show Color;

import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:meta/meta.dart';

/// Colours of the attach sheet's **file browser** and its file rows: cards
/// of rows, the discs of the **file roots** and the tiles of the **file
/// badges**.
@immutable
final class AttachFilesTokens {
  /// A token group with every colour given.
  const AttachFilesTokens({
    required this.background,
    required this.card,
    required this.divider,
    required this.sectionHeader,
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.button,
    required this.field,
    required this.storageDisc,
    required this.removableDisc,
    required this.galleryDisc,
    required this.folderDisc,
    required this.badgeBlue,
    required this.badgeGreen,
    required this.badgeRed,
    required this.badgeYellow,
    required this.onColor,
  });

  /// The group derived from [palette]: cards of the selected surface on the
  /// sheet's raised one, names in the text colour, section headers in the
  /// accent. The discs and the badges tell kinds apart, so they keep their
  /// hues on every palette, under a white glyph.
  factory AttachFilesTokens.fromPalette(ChromePalette palette) =>
      AttachFilesTokens(
        background: palette.surfaceRaised,
        card: palette.surfaceSelected,
        divider: palette.separator,
        sectionHeader: palette.accent,
        name: palette.onSurface,
        subtitle: palette.onSurfaceMuted,
        icon: palette.onSurface,
        button: palette.surfaceSelected,
        field: palette.surfaceSelected,
        storageDisc: const Color(0xFF60C255),
        removableDisc: const Color(0xFF459DF5),
        galleryDisc: const Color(0xFFF2C04B),
        folderDisc: const Color(0xFF5DAFEB),
        badgeBlue: const Color(0xFF519FE0),
        badgeGreen: const Color(0xFF5FB860),
        badgeRed: const Color(0xFFE56A5E),
        badgeYellow: const Color(0xFFE9AB3F),
        onColor: const Color(0xFFFFFFFF),
      );

  /// Behind the cards.
  final Color background;

  /// A card of rows.
  final Color card;

  /// The line between two rows.
  final Color divider;

  /// The header of the recent files.
  final Color sectionHeader;

  /// A row's name, and the browser's title.
  final Color name;

  /// The line under a name, a hint, and a state without a file.
  final Color subtitle;

  /// The glyphs of the header and of the search field.
  final Color icon;

  /// Behind a header button, where the platform's header fills them.
  final Color button;

  /// Behind the search field, where it stands on its own.
  final Color field;

  /// The disc of the device's storage.
  final Color storageDisc;

  /// The disc of a card or a drive.
  final Color removableDisc;

  /// The disc of the gallery.
  final Color galleryDisc;

  /// The disc of a folder, and of any other root.
  final Color folderDisc;

  /// The tile of texts and documents.
  final Color badgeBlue;

  /// The tile of tables.
  final Color badgeGreen;

  /// The tile of presentations and fixed pages.
  final Color badgeRed;

  /// The tile of archives, audio and video.
  final Color badgeYellow;

  /// The glyph on a disc and the extension on a tile.
  final Color onColor;

  /// A copy with the named fields replaced.
  AttachFilesTokens copyWith({
    Color? background,
    Color? card,
    Color? divider,
    Color? sectionHeader,
    Color? name,
    Color? subtitle,
    Color? icon,
    Color? button,
    Color? field,
    Color? storageDisc,
    Color? removableDisc,
    Color? galleryDisc,
    Color? folderDisc,
    Color? badgeBlue,
    Color? badgeGreen,
    Color? badgeRed,
    Color? badgeYellow,
    Color? onColor,
  }) => AttachFilesTokens(
    background: background ?? this.background,
    card: card ?? this.card,
    divider: divider ?? this.divider,
    sectionHeader: sectionHeader ?? this.sectionHeader,
    name: name ?? this.name,
    subtitle: subtitle ?? this.subtitle,
    icon: icon ?? this.icon,
    button: button ?? this.button,
    field: field ?? this.field,
    storageDisc: storageDisc ?? this.storageDisc,
    removableDisc: removableDisc ?? this.removableDisc,
    galleryDisc: galleryDisc ?? this.galleryDisc,
    folderDisc: folderDisc ?? this.folderDisc,
    badgeBlue: badgeBlue ?? this.badgeBlue,
    badgeGreen: badgeGreen ?? this.badgeGreen,
    badgeRed: badgeRed ?? this.badgeRed,
    badgeYellow: badgeYellow ?? this.badgeYellow,
    onColor: onColor ?? this.onColor,
  );

  /// Interpolates every field between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static AttachFilesTokens lerp(
    AttachFilesTokens a,
    AttachFilesTokens b,
    double t,
  ) => AttachFilesTokens(
    background: Color.lerp(a.background, b.background, t)!,
    card: Color.lerp(a.card, b.card, t)!,
    divider: Color.lerp(a.divider, b.divider, t)!,
    sectionHeader: Color.lerp(a.sectionHeader, b.sectionHeader, t)!,
    name: Color.lerp(a.name, b.name, t)!,
    subtitle: Color.lerp(a.subtitle, b.subtitle, t)!,
    icon: Color.lerp(a.icon, b.icon, t)!,
    button: Color.lerp(a.button, b.button, t)!,
    field: Color.lerp(a.field, b.field, t)!,
    storageDisc: Color.lerp(a.storageDisc, b.storageDisc, t)!,
    removableDisc: Color.lerp(a.removableDisc, b.removableDisc, t)!,
    galleryDisc: Color.lerp(a.galleryDisc, b.galleryDisc, t)!,
    folderDisc: Color.lerp(a.folderDisc, b.folderDisc, t)!,
    badgeBlue: Color.lerp(a.badgeBlue, b.badgeBlue, t)!,
    badgeGreen: Color.lerp(a.badgeGreen, b.badgeGreen, t)!,
    badgeRed: Color.lerp(a.badgeRed, b.badgeRed, t)!,
    badgeYellow: Color.lerp(a.badgeYellow, b.badgeYellow, t)!,
    onColor: Color.lerp(a.onColor, b.onColor, t)!,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttachFilesTokens &&
          background == other.background &&
          card == other.card &&
          divider == other.divider &&
          sectionHeader == other.sectionHeader &&
          name == other.name &&
          subtitle == other.subtitle &&
          icon == other.icon &&
          button == other.button &&
          field == other.field &&
          storageDisc == other.storageDisc &&
          removableDisc == other.removableDisc &&
          galleryDisc == other.galleryDisc &&
          folderDisc == other.folderDisc &&
          badgeBlue == other.badgeBlue &&
          badgeGreen == other.badgeGreen &&
          badgeRed == other.badgeRed &&
          badgeYellow == other.badgeYellow &&
          onColor == other.onColor;

  @override
  int get hashCode => Object.hash(
    background,
    card,
    divider,
    sectionHeader,
    name,
    subtitle,
    icon,
    button,
    field,
    storageDisc,
    removableDisc,
    galleryDisc,
    folderDisc,
    badgeBlue,
    badgeGreen,
    badgeRed,
    badgeYellow,
    onColor,
  );

  @override
  String toString() => 'AttachFilesTokens(card: $card)';
}
