import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The Gallery page while the device library cannot be read: denied (a
/// title, a line of text, the access button and the camera button) or
/// restricted by the system (the host's text alone).
///
/// The content stands at the page's top, where the sheet at rest shows it,
/// never centred in the page's full height (the sheet lays the page out at
/// its full height and only moves it). It scrolls on [controller] (the
/// page's) with the bar's height as its bottom room, so a drag on it moves
/// the sheet as a drag on the grid does (raise, pull down, close), and
/// content taller than the sheet shows scrolls up clear of the bar.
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
  });

  /// The restricted state: [text] alone.
  const GalleryAccessState.restricted({
    required this.text,
    this.controller,
    super.key,
  }) : title = null,
       access = null,
       onAccess = null,
       camera = '',
       onCamera = null,
       cameraTile = false;

  /// The title; null in the restricted state.
  final String? title;

  /// The line under the title, or the restricted state's text.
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

  @override
  State<GalleryAccessState> createState() => _GalleryAccessStateState();
}

class _GalleryAccessStateState extends State<GalleryAccessState> {
  // A request in flight: further taps on the access button do nothing
  // until it is answered.
  bool _asking = false;

  Future<void> _ask() async {
    final ask = widget.onAccess;
    if (ask == null || _asking) return;
    _asking = true;
    try {
      await ask();
    } finally {
      _asking = false;
    }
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
          onPressed: camera,
          padding: GalleryAccessState.buttonPadding,
          height: GalleryAccessState.buttonHeight,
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
    return ColoredBox(
      color: ChromeThemeScope.attachOf(context).background,
      child: SingleChildScrollView(
        key: const ValueKey('attach-gallery-access'),
        controller: widget.controller,
        // Scrolls (and so moves the sheet) whether or not it overflows.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: GalleryAccessState.padding + EdgeInsets.only(bottom: bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (camera != null && widget.cameraTile)
              Align(
                alignment: AlignmentDirectional.topStart,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Semantics(
                    button: true,
                    label: widget.camera,
                    excludeSemantics: true,
                    child: ChromeInk(
                      key: const ValueKey('attach-gallery-camera-tile'),
                      color: ChromeButtonInks.pressOf(palette),
                      hoverColor: ChromeButtonInks.hoverOf(palette),
                      borderRadius: BorderRadius.circular(8),
                      onTap: camera,
                      child: Container(
                        width: GalleryAccessState.tileSize,
                        height: GalleryAccessState.tileSize,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.surfaceDim,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          widget.camera,
                          style: base.copyWith(
                            color: palette.onSurface,
                            fontSize: GalleryAccessState.textSize,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Center(child: content),
          ],
        ),
      ),
    );
  }
}
