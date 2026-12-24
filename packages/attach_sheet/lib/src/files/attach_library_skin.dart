import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The chrome's colours and type as the media set's library grid takes them:
/// one look for the Gallery page, its viewer and the **file browser**'s
/// gallery level.
abstract final class AttachLibrarySkin {
  /// Over a picture, whatever the theme: the marks and the check's ring in
  /// white on a dimming of their own.
  static const Color _overPicture = Color(0xFFFFFFFF);

  /// The grid's tokens on [background].
  static LibraryGridTokens tokensOf(
    BuildContext context, {
    required Color background,
  }) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return LibraryGridTokens(
      background: background,
      cellPlaceholder: palette.surfaceSelected,
      checkFill: palette.accent,
      checkRing: _overPicture,
      checkIdleFill: const Color(0x33000000),
      checkNumber: base.copyWith(
        color: palette.onAccent,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      badgeForeground: _overPicture,
      badgeFill: const Color(0x66000000),
      shade: const Color(0x99000000),
      cameraSlotBackground: palette.surfaceDim,
      text: base.copyWith(color: palette.onSurface, fontSize: 15),
      buttonText: base.copyWith(color: palette.onAccent, fontSize: 15),
      title: base.copyWith(
        color: palette.onSurface,
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
      secondaryText: base.copyWith(color: palette.onSurfaceMuted, fontSize: 13),
      accent: palette.accent,
      bannerFill: palette.surfaceDim,
      menuFill: palette.surfaceRaised,
      pressed: ChromeButtonInks.pressOf(palette),
    );
  }
}
