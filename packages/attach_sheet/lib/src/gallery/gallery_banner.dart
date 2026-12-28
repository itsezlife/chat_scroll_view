import 'dart:async';

import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/policy/attach_gallery_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// A notice over the library grid about what it leaves out ([banner]): the
/// words and one button. It scrolls with the grid, on the Gallery page and on
/// the Files page's gallery level alike.
///
/// The button of a limited access opens the chrome's menu at itself: another
/// choice of items, or the settings. A denied camera is, where the [style]
/// has a row for it, one button from side to side.
@internal
class GalleryBanner extends StatefulWidget {
  /// Draws [banner].
  const GalleryBanner({required this.banner, required this.style, super.key});

  // Under the button, so the taps after the one that opened it are not on
  // its rows.
  static const ChromeMenuLook _menuLook = ChromeMenuLook.classic(
    placement: ChromeMenuPlacement(offset: 4),
  );

  /// What the picker says, with what acting on it takes.
  final LibraryPickerBanner banner;

  /// The platform's measures.
  final AttachGalleryStyle style;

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
      look: GalleryBanner._menuLook,
      entries: [
        AttachMenuEntry(
          id: 'library-select-more',
          icon: ChromeIconId.image,
          label: strings.librarySelectMore,
          onSelected: (_) => banner.selectMore(),
        ),
        AttachMenuEntry(
          id: 'library-change-settings',
          icon: ChromeIconId.settings,
          label: strings.libraryChangeSettings,
          onSelected: (_) => banner.openSettings(),
        ),
      ],
    );
  }

  // What the button asks for, once in a burst of taps: the picker guards its
  // own requests.
  void _act(BuildContext button) => unawaited(switch (widget.banner) {
    final LibraryPickerBanner$Limited banner => _menu.run(
      () => _manage(button, banner),
    ),
    LibraryPickerBanner$Partial(:final selectMore) => selectMore(),
    LibraryPickerBanner$CameraDenied(:final ask) => ask(),
  });

  @override
  Widget build(BuildContext context) =>
      switch ((widget.banner, widget.style.cameraDeniedRow)) {
        (LibraryPickerBanner$CameraDenied(), final row?) => _cameraRow(
          context,
          row,
        ),
        _ => _words(context, widget.style.banner),
      };

  // The camera denied, as one button: a tap asks for the camera again.
  Widget _cameraRow(BuildContext context, AttachCameraRowStyle row) {
    final palette = ChromeThemeScope.paletteOf(context);
    return Padding(
      key: const ValueKey('attach-gallery-banner-camera'),
      padding: EdgeInsets.fromLTRB(row.side, 0, row.side, row.bottom),
      child: Builder(
        builder: (button) => ChromePillButton(
          key: const ValueKey('attach-gallery-banner-camera-action'),
          height: row.height,
          padding: row.padding,
          fill: palette.accent,
          scale: row.scale,
          onPressed: () => _act(button),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChromeIcon(
                ChromeIconId.camera,
                size: row.iconSize,
                color: palette.onAccent,
              ),
              SizedBox(width: row.iconGap),
              Flexible(
                child: Text(
                  ChromeStringsScope.attachOf(context).libraryCamera,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ChromeTypography.of(context).copyWith(
                    color: palette.onAccent,
                    fontSize: row.textSize,
                    fontWeight: row.textWeight,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _words(BuildContext context, AttachBannerStyle style) {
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
      LibraryPickerBanner$CameraDenied(:final step) => (
        'camera',
        strings.libraryCameraDenied,
        switch (step) {
          LibraryAccessStep.prompt => strings.libraryAllowAccess,
          LibraryAccessStep.settings ||
          LibraryAccessStep.none => strings.libraryOpenSettings,
        },
      ),
    };
    return ConstrainedBox(
      key: ValueKey('attach-gallery-banner-$id'),
      constraints: BoxConstraints(minHeight: style.minHeight),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          style.start,
          style.vertical,
          style.end,
          style.vertical,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: base.copyWith(
                  color: palette.onSurface,
                  fontSize: style.textSize,
                ),
              ),
            ),
            SizedBox(width: style.gap),
            // The context of the button: its menu hangs from it.
            Builder(
              builder: (button) => ChromePillButton(
                key: ValueKey('attach-gallery-banner-$id-action'),
                height: style.buttonHeight,
                padding: style.buttonPadding,
                fill: palette.accent,
                onPressed: () => _act(button),
                child: Text(
                  style.upperCase ? action.toUpperCase() : action,
                  semanticsLabel: action,
                  maxLines: 1,
                  style: base.copyWith(
                    color: palette.onAccent,
                    fontSize: style.buttonTextSize,
                    fontWeight: style.buttonWeight,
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
