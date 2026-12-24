import 'dart:async';

import 'package:attach_sheet/src/limits/attach_state_view.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// Draws the picture of a state the library picker shows in place of its grid
/// (no access, an empty album, a library that could not be read), over the
/// state's words; an answer of null is the stock glyph. It fills the square it
/// is given.
typedef GalleryStatePicture =
    Widget? Function(BuildContext context, LibraryPickerStatus status);

/// The state a library picker shows in place of its grid ([status]): the one
/// look and the one behaviour of these states on the Gallery page and on the
/// Files page's gallery level.
///
/// It scrolls on [controller], the one the grid of that place would.
@internal
class GalleryStatusView extends StatelessWidget {
  /// Draws [status] in the platform form of [grid].
  const GalleryStatusView({
    required this.status,
    required this.grid,
    required this.controller,
    this.onCapture,
    this.picture,
    super.key,
  });

  /// What the picker says.
  final LibraryPickerStatus status;

  /// The grid's platform form; where the access button leads and where the
  /// camera stands follow it.
  final LibraryGridPolicy grid;

  /// The scroll controller of the place, sharing the sheet's drag.
  final ScrollController controller;

  /// Opens the place's own camera, from the tile of an empty album; null
  /// where the grid has no camera cell.
  final VoidCallback? onCapture;

  /// The host's pictures; null for the stock glyphs.
  final GalleryStatePicture? picture;

  Widget _picture(BuildContext context) =>
      picture?.call(context, status) ??
      Center(
        child: ChromeIcon(
          switch (status) {
            LibraryPickerDenied() ||
            LibraryPickerRestricted() ||
            LibraryPickerNotAllowed() => ChromeIconId.lock,
            LibraryPickerEmpty() ||
            LibraryPickerFailed() ||
            LibraryPickerLoading() ||
            LibraryPickerUndetermined() => ChromeIconId.image,
          },
          size: AttachStateView.pictureExtent / 2,
          color: ChromeThemeScope.paletteOf(context).onSurfaceMuted,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context);
    return switch (status) {
      LibraryPickerUndetermined() || LibraryPickerLoading() => AttachStateView(
        key: const ValueKey('attach-gallery-loading'),
        controller: controller,
        content: const ChromeSpinner(),
      ),
      LibraryPickerDenied(:final ask, :final onCamera) => GalleryAccessState(
        title: strings.libraryDeniedTitle,
        text: strings.libraryNoAccess,
        action: (
          grid.repeatsPrompt
              ? strings.libraryAllowAccess
              : strings.libraryOpenSettings,
          () => unawaited(ask()),
        ),
        camera: onCamera,
        cameraTile: !grid.repeatsPrompt,
        centred: false,
        picture: _picture(context),
        controller: controller,
      ),
      LibraryPickerRestricted() => GalleryAccessState(
        text: strings.libraryRestricted,
        centred: false,
        picture: _picture(context),
        controller: controller,
      ),
      LibraryPickerNotAllowed() => GalleryAccessState(
        text: strings.mediaNotAllowed,
        centred: false,
        picture: _picture(context),
        controller: controller,
      ),
      LibraryPickerEmpty(:final banners) => GalleryAccessState(
        text: strings.libraryEmpty,
        camera: onCapture,
        cameraTile: true,
        leading: banners,
        picture: _picture(context),
        controller: controller,
      ),
      LibraryPickerFailed(:final retry) => GalleryAccessState(
        text: strings.libraryFailed,
        action: (strings.libraryRetry, () => unawaited(retry())),
        picture: _picture(context),
        controller: controller,
      ),
    };
  }
}

/// A library grid's place while there is no grid: a picture, a title, a line
/// of text, a button and a way to the camera, each where the state has one.
///
/// What it asks for on a tap is guarded where it is asked (the picker's
/// requests, the page's camera), so a burst of taps is one.
@internal
class GalleryAccessState extends StatelessWidget {
  /// The state of [text].
  const GalleryAccessState({
    required this.text,
    this.title,
    this.action,
    this.camera,
    this.cameraTile = false,
    this.centred = true,
    this.picture,
    this.leading,
    this.controller,
    super.key,
  });

  /// The title; null where [text] stands alone.
  final String? title;

  /// The line under the title, or the state's only words.
  final String text;

  /// The button and what it does; null without one.
  final (String, VoidCallback)? action;

  /// Opens the camera; null without a way to it.
  final VoidCallback? camera;

  /// Whether the camera stands as a tile at the top-start corner, where the
  /// grid's camera cell does, rather than as a button.
  final bool cameraTile;

  /// Whether the content stands in the middle of what the sheet at rest
  /// shows, rather than at its top.
  final bool centred;

  /// The picture over the words.
  final Widget? picture;

  /// The banners over the state.
  final Widget? leading;

  /// The page's scroll controller.
  final ScrollController? controller;

  /// The room around the content: the page's gutters, and below the
  /// sheet's top (its grabber).
  static const EdgeInsets padding = EdgeInsets.fromLTRB(24, 36, 24, 24);

  /// The title's size.
  static const double titleSize = 20;

  /// The text's size.
  static const double textSize = 14;

  /// How wide the text runs at most.
  static const double textWidth = 260;

  /// The buttons' height; their corners are half of it.
  static const double buttonHeight = 44;

  /// The room the buttons' labels get at either side; the buttons share
  /// the widest one's width.
  static const double buttonPadding = 40;

  /// The size of the camera tile.
  static const double tileSize = 120;

  /// The camera's icon size, on the tile and on the button.
  static const double cameraIconSize = 24;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final buttons = <Widget>[
      if (action case (final label, final onTap))
        ChromePillButton(
          key: const ValueKey('attach-gallery-allow-access'),
          onPressed: onTap,
          padding: buttonPadding,
          height: buttonHeight,
          fill: palette.accent,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: base.copyWith(
              color: palette.onAccent,
              fontSize: textSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      if (camera case final open? when !cameraTile)
        ChromePillButton(
          key: const ValueKey('attach-gallery-open-camera'),
          onPressed: open,
          padding: buttonPadding,
          height: buttonHeight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChromeIcon(
                ChromeIconId.camera,
                size: cameraIconSize,
                color: palette.accent,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  ChromeStringsScope.attachOf(context).libraryCamera,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: base.copyWith(
                    color: palette.accent,
                    fontSize: textSize,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
    return AttachStateView(
      key: const ValueKey('attach-gallery-access'),
      controller: controller,
      centred: centred,
      padding: padding,
      leading: leading,
      picture: switch (picture) {
        final picture? => KeyedSubtree(
          key: const ValueKey('attach-gallery-access-picture'),
          child: picture,
        ),
        null => null,
      },
      tile: switch (camera) {
        final open? when cameraTile => _CameraTile(onTap: open),
        _ => null,
      },
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title case final title?)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                title,
                key: const ValueKey('attach-gallery-access-title'),
                textAlign: TextAlign.center,
                style: base.copyWith(
                  color: palette.onSurface,
                  fontSize: titleSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: textWidth),
            child: Text(
              text,
              key: const ValueKey('attach-gallery-access-text'),
              textAlign: TextAlign.center,
              style: base.copyWith(
                color: palette.onSurfaceMuted,
                fontSize: switch (title) {
                  null => textSize + 2,
                  _ => textSize,
                },
                height: 1.35,
              ),
            ),
          ),
          if (buttons.isNotEmpty) ...[
            const SizedBox(height: 14),
            // The buttons share the widest one's width.
            IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, button) in buttons.indexed) ...[
                    if (i > 0) const SizedBox(height: 8),
                    button,
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CameraTile extends StatelessWidget {
  const _CameraTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final label = ChromeStringsScope.attachOf(context).libraryCamera;
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: ChromeInk(
        key: const ValueKey('attach-gallery-camera-tile'),
        color: ChromeButtonInks.pressOf(palette),
        hoverColor: ChromeButtonInks.hoverOf(palette),
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: GalleryAccessState.tileSize,
          height: GalleryAccessState.tileSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.surfaceDim,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChromeIcon(
                ChromeIconId.camera,
                size: GalleryAccessState.cameraIconSize,
                color: palette.onSurface,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ChromeTypography.of(context).copyWith(
                  color: palette.onSurface,
                  fontSize: GalleryAccessState.textSize,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
