import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/gallery/gallery_hidden_picture.dart';
import 'package:attach_sheet/src/policy/attach_gallery_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The veil over the picture of a grid cell whose item goes hidden, in the
/// cell's decoration: it shows the cell's own picture blurred, scaled as the
/// cell scales it.
///
/// | A tap on a hidden cell | [GalleryHiddenStyle.openDelay] |
/// | --- | --- |
/// | the veil fades, then the viewer opens | as long as the fade |
/// | the viewer opens at once from the bare picture | zero |
///
/// The veil comes back once the viewer has left the item
/// ([GalleryHiddenStyle.returnDelay]).
class GalleryHiddenCell extends StatefulWidget {
  /// The veil of the item [id] of [selection].
  const GalleryHiddenCell({
    required this.id,
    required this.selection,
    required this.opened,
    required this.style,
    super.key,
  });

  /// The cell's item.
  final AttachItemId id;

  /// Tells whether it is hidden.
  final AttachSelection selection;

  /// The hidden item whose viewer opens or is open: set by the cell tapped,
  /// cleared by the owner as the viewer has closed. One at a time.
  final ValueNotifier<AttachItemId?> opened;

  /// How it looks and moves.
  final GalleryHiddenStyle style;

  @override
  State<GalleryHiddenCell> createState() => _GalleryHiddenCellState();
}

class _GalleryHiddenCellState extends State<GalleryHiddenCell> {
  // From the tap until the viewer is asked for.
  Timer? _opening;

  @override
  void didUpdateWidget(GalleryHiddenCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) _giveUp();
  }

  @override
  void dispose() {
    _giveUp();
    super.dispose();
  }

  // The cell goes before its viewer opened.
  void _giveUp() {
    final opening = _opening;
    if (opening == null) return;
    opening.cancel();
    _opening = null;
    // The other cells listen, and the tree is locked while this one goes.
    final opened = widget.opened;
    scheduleMicrotask(() => opened.value = null);
  }

  Duration _spoken(Duration duration) =>
      ChromeMotionScope.of(context).speed.scale(duration);

  void _open() {
    if (widget.opened.value != null) return;
    widget.opened.value = widget.id;
    final delay = _spoken(widget.style.openDelay);
    if (delay == Duration.zero) return _show();
    _opening = Timer(delay, _show);
  }

  void _show() {
    _opening = null;
    _cellOf(context)?.onOpen();
  }

  static LibraryGridCell? _cellOf(BuildContext context) =>
      context.findAncestorWidgetOfExactType<LibraryGridCell>();

  @override
  Widget build(BuildContext context) {
    final cell = _cellOf(context);
    final asset = cell?.asset;
    if (cell == null || asset == null) return const SizedBox.expand();
    final policy = cell.policy;
    final style = widget.style;
    final back = _spoken(style.returnDelay + style.returnFade);
    return Stack(
      fit: StackFit.expand,
      children: [
        // Not beside the viewer's picture on its way back into the cell.
        ViewerOriginOverlay(
          index: cell.originIndex,
          duration: back,
          curve: Interval(
            back == Duration.zero
                ? 0
                : style.returnDelay.inMicroseconds /
                      (style.returnDelay + style.returnFade).inMicroseconds,
            1,
            curve: style.curve,
          ),
          child: AnimatedScale(
            scale: cell.order == null ? 1 : policy.selectedImageScale,
            duration: policy.selectionDuration,
            curve: policy.selectionCurve,
            child: ValueListenableBuilder(
              valueListenable: widget.opened,
              builder: (context, opened, picture) => GalleryHiddenPicture(
                id: widget.id,
                selection: widget.selection,
                style: style,
                isBare: opened == widget.id,
                picture: picture!,
              ),
              child: AssetView(
                content:
                    cell.edited?.key ??
                    PickerCaptureKeys.thumbnailKeyOf(
                      asset,
                      cell.thumbnailPixels,
                    ),
                preset: AssetPresets.square(
                  extent: cell.extent,
                  devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                  profile: const AssetProfile(fit: AssetFit.cover),
                ),
              ),
            ),
          ),
        ),
        // Else the tap is the picture's under it, which opens at once.
        if (!cell.tapSelects)
          ListenableBuilder(
            listenable: ListenableBridge(widget.selection.changes),
            builder: (context, tap) => IgnorePointer(
              ignoring: !widget.selection.items.any(
                (item) => item.id == widget.id && item.spoiler,
              ),
              child: tap,
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _open,
            ),
          ),
      ],
    );
  }
}
