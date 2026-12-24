import 'dart:async';

import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// A notice over the library grid about what it leaves out ([banner]): the
/// words and one button. It scrolls with the grid, on the Gallery page and on
/// the Files page's gallery level alike.
///
/// The button of a limited access opens the chrome's menu at itself: another
/// choice of items, or the settings.
@internal
class GalleryBanner extends StatefulWidget {
  /// Draws [banner].
  const GalleryBanner({required this.banner, super.key});

  /// What the picker says, with what acting on it takes.
  final LibraryPickerBanner banner;

  /// The least height.
  static const double least = 64;

  /// The words' size.
  static const double textSize = 15;

  /// The button's words' size.
  static const double buttonSize = 14;

  /// The room the button's words get at either side.
  static const double buttonPadding = 14;

  @override
  State<GalleryBanner> createState() => _GalleryBannerState();
}

class _GalleryBannerState extends State<GalleryBanner> {
  // One menu at a time; the requests themselves are guarded by the picker.
  final RequestGuard _menu = RequestGuard(window: ChromeTapTiming.repeatGuard);

  @override
  void dispose() {
    _menu.dispose();
    super.dispose();
  }

  Future<void> _manage(
    BuildContext button,
    LibraryPickerBanner$Limited banner,
  ) {
    final strings = ChromeStringsScope.attachOf(button);
    final box = button.findRenderObject()! as RenderBox;
    return AttachMenu.show(
      button,
      anchor: box.localToGlobal(Offset.zero) & box.size,
      entries: [
        AttachMenuEntry(
          id: 'library-select-more',
          label: strings.librarySelectMore,
          onSelected: (_) => banner.selectMore(),
        ),
        AttachMenuEntry(
          id: 'library-change-settings',
          label: strings.libraryChangeSettings,
          onSelected: (_) => banner.openSettings(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context);
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final (id, text, action) = switch (widget.banner) {
      LibraryPickerBanner$Limited() => (
        'limited',
        strings.libraryLimited,
        strings.libraryManage,
      ),
      LibraryPickerBanner$Partial() => (
        'partial',
        strings.libraryPartial,
        strings.libraryManage,
      ),
      LibraryPickerBanner$CameraDenied() => (
        'camera',
        strings.libraryCameraDenied,
        strings.libraryOpenSettings,
      ),
    };
    return ConstrainedBox(
      key: ValueKey('attach-gallery-banner-$id'),
      constraints: const BoxConstraints(minHeight: GalleryBanner.least),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: base.copyWith(
                  color: palette.onSurface,
                  fontSize: GalleryBanner.textSize,
                ),
              ),
            ),
            const SizedBox(width: 12),
            // The context of the button: its menu hangs from it.
            Builder(
              builder: (button) => ChromePillButton(
                key: ValueKey('attach-gallery-banner-$id-action'),
                padding: GalleryBanner.buttonPadding,
                fill: palette.accent,
                onPressed: () => unawaited(switch (widget.banner) {
                  final LibraryPickerBanner$Limited banner => _menu.run(
                    () => _manage(button, banner),
                  ),
                  LibraryPickerBanner$Partial(:final selectMore) =>
                    selectMore(),
                  LibraryPickerBanner$CameraDenied(:final openSettings) =>
                    openSettings(),
                }),
                child: Text(
                  action,
                  maxLines: 1,
                  style: base.copyWith(
                    color: palette.onAccent,
                    fontSize: GalleryBanner.buttonSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
