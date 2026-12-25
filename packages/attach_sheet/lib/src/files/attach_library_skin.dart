import 'package:attach_sheet/src/policy/attach_gallery_style.dart';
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

  /// The grid's tokens on [background], in the platform's [style].
  static LibraryGridTokens tokensOf(
    BuildContext context, {
    required Color background,
    required AttachGalleryStyle style,
    TextStyle? title,
  }) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return LibraryGridTokens(
      background: background,
      cellPlaceholder: switch (style.placeholder) {
        final tint? => Color.alphaBlend(tint, background),
        null => palette.surfaceSelected,
      },
      checkFill: palette.accent,
      checkRing: _overPicture,
      // Round a picked check, what lies behind the cells.
      checkOutline: background,
      checkIdleFill: style.checkIdleFill,
      // Its size and weight are the check style's.
      checkNumber: base.copyWith(color: palette.onAccent),
      badgeForeground: _overPicture,
      badgeFill: const Color(0x66000000),
      cameraSlotBackground: palette.surfaceDim,
      text: base.copyWith(color: palette.onSurface, fontSize: 15),
      buttonText: base.copyWith(color: palette.onAccent, fontSize: 15),
      title:
          title ??
          base.copyWith(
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
