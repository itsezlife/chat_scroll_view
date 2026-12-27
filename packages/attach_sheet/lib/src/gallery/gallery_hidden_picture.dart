import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/panel/attach_spoiler_clock.dart';
import 'package:attach_sheet/src/policy/attach_gallery_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';

/// The veil over the picture of an item that goes hidden, and nothing over one
/// that does not.
///
/// It fades as the item is hidden and shown again, never as it scrolls in. It
/// takes no touch.
class GalleryHiddenPicture extends StatefulWidget {
  /// The veil of the item [id] of [selection], over [picture].
  const GalleryHiddenPicture({
    required this.id,
    required this.selection,
    required this.style,
    required this.picture,
    this.isBare = false,
    super.key,
  });

  /// The item.
  final AttachItemId id;

  /// Tells whether it is hidden.
  final AttachSelection selection;

  /// How it looks and moves.
  final GalleryHiddenStyle style;

  /// The item's picture as it is drawn under the veil: the same entry of the
  /// cache.
  final Widget picture;

  /// Whether the veil is away though the item is hidden: its viewer opens. It
  /// goes as [GalleryHiddenStyle.openDelay] says and is back at once.
  final bool isBare;

  @override
  State<GalleryHiddenPicture> createState() => _GalleryHiddenPictureState();
}

class _GalleryHiddenPictureState extends State<GalleryHiddenPicture>
    with SingleTickerProviderStateMixin {
  late bool _isHidden = _readHidden();
  late final AnimationController _shown = AnimationController(
    vsync: this,
    value: _isVeiled ? 1 : 0,
  )..addStatusListener(_settled);
  late CurvedAnimation _opacity = _curved();

  bool get _isVeiled => _isHidden && !widget.isBare;

  bool _readHidden() => widget.selection.items.any(
    (item) => item.id == widget.id && item.spoiler,
  );

  CurvedAnimation _curved() => CurvedAnimation(
    parent: _shown,
    curve: widget.style.curve.flipped,
    reverseCurve: widget.style.curve,
  );

  @override
  void initState() {
    super.initState();
    widget.selection.changes.addListener(_selectionChanged);
  }

  @override
  void didUpdateWidget(GalleryHiddenPicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style.curve != widget.style.curve) {
      _opacity.dispose();
      _opacity = _curved();
    }
    if (oldWidget.selection != widget.selection) {
      oldWidget.selection.changes.removeListener(_selectionChanged);
      widget.selection.changes.addListener(_selectionChanged);
    }
    if (oldWidget.id != widget.id || oldWidget.selection != widget.selection) {
      _isHidden = _readHidden();
      _shown.value = _isVeiled ? 1 : 0;
    } else if (oldWidget.isBare != widget.isBare) {
      if (widget.isBare && widget.style.openDelay > Duration.zero) {
        _fade();
      } else {
        _shown.value = _isVeiled ? 1 : 0;
      }
    }
  }

  @override
  void dispose() {
    widget.selection.changes.removeListener(_selectionChanged);
    _opacity.dispose();
    _shown.dispose();
    super.dispose();
  }

  void _selectionChanged() {
    final isHidden = _readHidden();
    if (isHidden == _isHidden) return;
    setState(() => _isHidden = isHidden);
    _fade();
  }

  void _fade() {
    final duration = ChromeMotionScope.of(
      context,
    ).speed.scale(widget.style.toggle);
    if (duration == Duration.zero) {
      _shown.value = _isVeiled ? 1 : 0;
      return;
    }
    _shown.duration = duration;
    _isVeiled ? _shown.forward() : _shown.reverse();
  }

  // Gone for good, unless the item is hidden still.
  void _settled(AnimationStatus status) {
    if (status.isDismissed && !_isHidden && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_isHidden && _shown.isDismissed) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: IgnorePointer(
        child: ClipRect(
          child: MediaSpoilerVeil(
            key: ValueKey('attach-gallery-hidden-${widget.id}'),
            clock: AttachSpoilerClock(AssetCacheProvider.of(context).clock),
            seed: widget.id.hashCode,
            look: widget.style.look,
            quality: widget.style.quality,
            opacity: _opacity,
            child: widget.picture,
          ),
        ),
      ),
    );
  }
}
