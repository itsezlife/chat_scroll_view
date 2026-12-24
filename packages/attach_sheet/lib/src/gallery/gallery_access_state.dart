import 'dart:async';
import 'dart:math' as math;

import 'package:attach_sheet/src/sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The state a library picker shows in place of its grid ([status]), drawn as
/// a [GalleryAccessState]: the one look and the one behaviour of these states
/// on the Gallery page and on the Files page's gallery level.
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

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context);
    final android = grid == LibraryGridPolicy.$Android;
    return switch (status) {
      LibraryPickerDenied(:final ask, :final onCamera) =>
        GalleryAccessState.denied(
          key: const ValueKey('attach-gallery-denied-access'),
          title: strings.libraryDeniedTitle,
          text: strings.libraryNoAccess,
          access: android
              ? strings.libraryAllowAccess
              : strings.libraryOpenSettings,
          onAccess: ask,
          camera: strings.libraryCamera,
          onCamera: onCamera,
          cameraTile: !android,
          controller: controller,
        ),
      LibraryPickerRestricted() => GalleryAccessState.message(
        key: const ValueKey('attach-gallery-restricted-access'),
        text: strings.libraryRestricted,
        controller: controller,
      ),
      LibraryPickerNotAllowed() => GalleryAccessState.message(
        key: const ValueKey('attach-gallery-not-allowed'),
        text: strings.mediaNotAllowed,
        controller: controller,
      ),
      LibraryPickerEmpty() => GalleryAccessState.empty(
        key: const ValueKey('attach-gallery-empty'),
        text: strings.libraryEmpty,
        camera: strings.libraryCamera,
        onCamera: onCapture,
        controller: controller,
      ),
    };
  }
}

/// A library grid's place while there is no grid: access denied (a title, a
/// line of text, the access button and the camera button), a [text] alone
/// (access restricted by the system, media the host does not allow), or an
/// album that holds nothing (the text, under the camera tile).
///
/// The content stands at the page's top, where the sheet at rest shows it,
/// never centred in the page's full height (the sheet lays the page out at
/// its full height and only moves it). The empty album's text stands
/// centred in the part the sheet at rest shows, above the bar.
///
/// It scrolls on [controller] (the grid's) with the bar's height as its
/// bottom room, so a drag on it moves the sheet as a drag on the grid does
/// (raise, pull down, close), and content taller than the sheet shows
/// scrolls up clear of the bar. A burst of taps on its buttons is one tap.
@internal
class GalleryAccessState extends StatefulWidget {
  /// The denied state: [title] over [text], the access button [access]
  /// calling [onAccess] and, with [onCamera], the [camera] button. With a
  /// [cameraTile] the camera stands as a tile at the top-start corner
  /// instead of a button.
  const GalleryAccessState.denied({
    required String this.title,
    required this.text,
    required String this.access,
    required Future<void> Function() this.onAccess,
    required this.camera,
    this.onCamera,
    this.cameraTile = false,
    this.controller,
    super.key,
  }) : centred = false;

  /// A state nothing can be done about here: [text] alone.
  const GalleryAccessState.message({
    required this.text,
    this.controller,
    super.key,
  }) : title = null,
       access = null,
       onAccess = null,
       camera = '',
       onCamera = null,
       cameraTile = false,
       centred = false;

  /// The empty album: [text] centred in what the sheet at rest shows and,
  /// with [onCamera], the [camera] tile at the top-start corner, where the
  /// grid's camera cell stands.
  const GalleryAccessState.empty({
    required this.text,
    required this.camera,
    this.onCamera,
    this.controller,
    super.key,
  }) : title = null,
       access = null,
       onAccess = null,
       cameraTile = true,
       centred = true;

  /// The title; null where [text] stands alone.
  final String? title;

  /// The line under the title, or the state's only words.
  final String text;

  /// The access button's label; null without the button.
  final String? access;

  /// Asks for access (the system prompt, or the settings).
  final Future<void> Function()? onAccess;

  /// The camera button's label.
  final String camera;

  /// Opens the camera; null without the camera button.
  final VoidCallback? onCamera;

  /// Whether the camera stands as a tile at the top-start corner.
  final bool cameraTile;

  /// The page's scroll controller.
  final ScrollController? controller;

  /// Whether the text stands centred in the part of the page the sheet at
  /// rest shows (the empty album), rather than at its top.
  final bool centred;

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
  State<GalleryAccessState> createState() => _GalleryAccessStateState();
}

class _GalleryAccessStateState extends State<GalleryAccessState> {
  // The camera tile's height with the room under it.
  static const double _tileExtent = GalleryAccessState.tileSize + 24;

  // A request in flight: further taps on the buttons do nothing until it is
  // answered.
  bool _asking = false;

  // Runs for a while after a tap taken: the settings and the camera come up
  // some time after the tap that opens them, and a request for them is
  // answered before they do.
  Timer? _$guard;

  bool _accept() {
    if (_asking || _$guard != null) return false;
    _$guard = Timer(ChromeTapTiming.repeatGuard, () => _$guard = null);
    return true;
  }

  Future<void> _ask() async {
    final ask = widget.onAccess;
    if (ask == null || !_accept()) return;
    _asking = true;
    try {
      await ask();
    } finally {
      _asking = false;
    }
  }

  void _openCamera() {
    if (_accept()) widget.onCamera?.call();
  }

  @override
  void dispose() {
    _$guard?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    final title = widget.title;
    final access = widget.access;
    final camera = widget.onCamera;
    final buttons = <Widget>[
      if (access != null)
        ChromePillButton(
          key: const ValueKey('attach-gallery-allow-access'),
          onPressed: () => unawaited(_ask()),
          padding: GalleryAccessState.buttonPadding,
          height: GalleryAccessState.buttonHeight,
          fill: palette.accent,
          child: Text(
            access,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: base.copyWith(
              color: palette.onAccent,
              fontSize: GalleryAccessState.textSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      if (camera != null && !widget.cameraTile)
        ChromePillButton(
          key: const ValueKey('attach-gallery-open-camera'),
          onPressed: _openCamera,
          padding: GalleryAccessState.buttonPadding,
          height: GalleryAccessState.buttonHeight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChromeIcon(
                ChromeIconId.camera,
                size: GalleryAccessState.cameraIconSize,
                color: palette.accent,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  widget.camera,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: base.copyWith(
                    color: palette.accent,
                    fontSize: GalleryAccessState.textSize,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Text(
              title,
              key: const ValueKey('attach-gallery-access-title'),
              textAlign: TextAlign.center,
              style: base.copyWith(
                color: palette.onSurface,
                fontSize: GalleryAccessState.titleSize,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: GalleryAccessState.textWidth,
          ),
          child: Text(
            widget.text,
            key: const ValueKey('attach-gallery-access-text'),
            textAlign: TextAlign.center,
            style: base.copyWith(
              color: palette.onSurfaceMuted,
              fontSize: title == null
                  ? GalleryAccessState.textSize + 2
                  : GalleryAccessState.textSize,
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
    );
    final bottom = MediaQuery.paddingOf(context).bottom;
    final padding =
        GalleryAccessState.padding + EdgeInsets.only(bottom: bottom);
    // The sheet lays the page out at its top's height and moves it down to
    // rest: at rest the page shows that much less of its height.
    final hidden = switch (AttachSheetController.maybeOf(context)) {
      final sheet? => math.max<double>(
        0,
        sheet.topOf(expanded: false) - sheet.topOf(expanded: true),
      ),
      null => 0.0,
    };
    final tile = camera != null && widget.cameraTile
        ? Align(
            alignment: AlignmentDirectional.topStart,
            child: Padding(
              padding: const EdgeInsets.only(
                bottom: _tileExtent - GalleryAccessState.tileSize,
              ),
              child: Semantics(
                button: true,
                label: widget.camera,
                excludeSemantics: true,
                child: ChromeInk(
                  key: const ValueKey('attach-gallery-camera-tile'),
                  color: ChromeButtonInks.pressOf(palette),
                  hoverColor: ChromeButtonInks.hoverOf(palette),
                  borderRadius: BorderRadius.circular(8),
                  onTap: _openCamera,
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
                          widget.camera,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: base.copyWith(
                            color: palette.onSurface,
                            fontSize: GalleryAccessState.textSize,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          )
        : null;
    return ColoredBox(
      color: ChromeThemeScope.attachOf(context).background,
      child: LayoutBuilder(
        builder: (context, viewport) => SingleChildScrollView(
          key: const ValueKey('attach-gallery-access'),
          controller: widget.controller,
          // Scrolls (and so moves the sheet) whether or not it overflows.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: padding,
          child: widget.centred
              // The text centred in what the sheet at rest shows above the
              // bar, below the tile; lower down when it is taller.
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ?tile,
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: math.max(
                          0,
                          viewport.maxHeight -
                              hidden -
                              padding.vertical -
                              (tile == null ? 0 : _tileExtent),
                        ),
                      ),
                      child: Center(child: content),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ?tile,
                    Center(child: content),
                  ],
                ),
        ),
      ),
    );
  }
}
