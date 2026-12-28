import 'dart:async';

import 'package:attach_sheet/src/limits/attach_state_view.dart';
import 'package:attach_sheet/src/policy/attach_gallery_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_library/mpx_library.dart' show LibraryAccess;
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
  /// Draws [status] in the platform form of [grid], by [style]'s measures.
  const GalleryStatusView({
    required this.status,
    required this.grid,
    required this.style,
    required this.controller,
    this.onCapture,
    this.picture,
    this.topInset = 0,
    super.key,
  });

  /// What the picker says.
  final LibraryPickerStatus status;

  /// The grid's platform form; where the access button leads and where the
  /// camera stands follow it.
  final LibraryGridPolicy grid;

  /// The platform's measures.
  final AttachGalleryStyle style;

  /// The scroll controller of the place, sharing the sheet's drag.
  final ScrollController controller;

  /// Opens the place's own camera, from the tile of an empty album; null
  /// where the grid has no camera cell.
  final VoidCallback? onCapture;

  /// What a header floating over the state covers at its top: a banner
  /// starts under it.
  final double topInset;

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
          size: style.state.pictureExtent / 2,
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
        style: style.state,
        picture: _picture(context),
        controller: controller,
      ),
      LibraryPickerRestricted(:final ask) => GalleryAccessState(
        text: strings.libraryRestricted,
        action: switch (grid.accessStep(LibraryAccess.restricted)) {
          LibraryAccessStep.settings => (
            strings.libraryOpenSettings,
            () => unawaited(ask()),
          ),
          LibraryAccessStep.prompt || LibraryAccessStep.none => null,
        },
        style: style.state,
        picture: _picture(context),
        controller: controller,
      ),
      LibraryPickerNotAllowed() => GalleryAccessState(
        text: strings.mediaNotAllowed,
        style: style.state,
        picture: _picture(context),
        controller: controller,
      ),
      LibraryPickerEmpty(:final banners) => GalleryAccessState(
        text: strings.libraryEmpty,
        camera: onCapture,
        cameraTile: true,
        style: style.state,
        leading: switch (banners) {
          final banners? => Padding(
            padding: EdgeInsets.only(top: topInset),
            child: banners,
          ),
          null => null,
        },
        picture: _picture(context),
        controller: controller,
      ),
      LibraryPickerFailed(:final retry) => GalleryAccessState(
        text: strings.libraryFailed,
        action: (strings.libraryRetry, () => unawaited(retry())),
        style: style.state,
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
    required this.style,
    this.title,
    this.action,
    this.camera,
    this.cameraTile = false,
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

  /// The platform's measures.
  final AttachGalleryStateStyle style;

  /// The picture over the words.
  final Widget? picture;

  /// The banners over the state.
  final Widget? leading;

  /// The page's scroll controller.
  final ScrollController? controller;

  /// The room over the content: clear of the grabber.
  static const double top = 36;

  /// The room under the content.
  static const double bottom = 24;

  /// The size of the camera tile.
  static const double tileSize = 120;

  /// The camera tile's label's size.
  static const double tileTextSize = 14;

  /// The camera's icon size, on the tile and on the button.
  static const double cameraIconSize = 24;

  Widget _width(Widget buttons) => switch (style.buttonWidth) {
    final width? => SizedBox(width: width, child: buttons),
    null => IntrinsicWidth(child: buttons),
  };

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final buttons = <Widget>[
      if (action case (final label, final onTap))
        ChromePillButton(
          key: const ValueKey('attach-gallery-allow-access'),
          onPressed: onTap,
          padding: style.buttonPadding,
          height: style.buttonHeight,
          scale: style.scale,
          fill: palette.accent,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: base.copyWith(
              color: palette.onAccent,
              fontSize: style.buttonTextSize,
              fontWeight: style.buttonWeight,
            ),
          ),
        ),
      if (camera case final open? when !cameraTile)
        ChromePillButton(
          key: const ValueKey('attach-gallery-open-camera'),
          onPressed: open,
          padding: style.buttonPadding,
          height: style.cameraHeight,
          scale: style.scale,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChromeIcon(
                ChromeIconId.camera,
                size: cameraIconSize,
                color: palette.accent,
              ),
              SizedBox(width: style.cameraIconGap),
              Flexible(
                child: Text(
                  ChromeStringsScope.attachOf(context).libraryCamera,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: base.copyWith(
                    color: palette.accent,
                    fontSize: style.cameraTextSize,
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
      pictureExtent: style.pictureExtentFor(MediaQuery.sizeOf(context)),
      pictureGap: style.pictureGap,
      extent: style.extent,
      padding: EdgeInsets.fromLTRB(style.side, top, style.side, bottom),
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
              padding: EdgeInsets.only(bottom: style.titleGap),
              child: Text(
                title,
                key: const ValueKey('attach-gallery-access-title'),
                textAlign: TextAlign.center,
                style: base.copyWith(
                  color: palette.onSurface,
                  fontSize: style.titleSize,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: style.textWidth),
            child: Text(
              text,
              key: const ValueKey('attach-gallery-access-text'),
              textAlign: TextAlign.center,
              style: base.copyWith(
                color: palette.onSurfaceMuted,
                fontSize: switch (title) {
                  null => style.textSize + 2,
                  _ => style.textSize,
                },
                height: style.textHeight,
              ),
            ),
          ),
          if (buttons.isNotEmpty) ...[
            SizedBox(height: style.buttonsGap),
            // The buttons share one width: the style's, or the widest one's.
            _width(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, button) in buttons.indexed) ...[
                    if (i > 0) SizedBox(height: style.buttonGap),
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
                  fontSize: GalleryAccessState.tileTextSize,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
