import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart'
    show MediaCoverFade, MediaCoverFadeScope;

/// What the cell of a photo or a video that goes once it is opened draws over
/// its picture. Its viewer takes that along: the picture leaves its cell with
/// all of it, loses it on the way, and has it again as it lands, so that the
/// cell can take over unseen.
///
/// Each part is laid out in a box as large as the cell. `MediaPictureRest` has
/// the media's own; the pill with the time is the host's.
@immutable
final class ViewOncePictureRow {
  /// A cell of [size] with the given parts; one left null is not drawn.
  const ViewOncePictureRow({
    required this.size,
    this.veil,
    this.control,
    this.corner,
    this.time,
  });

  /// How large the cell is.
  final Size size;

  /// The cover over the picture. It is drawn out to the flying picture, and
  /// may fade itself ([MediaCoverFade]): it is as large as the screen on the
  /// way, so a layer to fade it costs much.
  final Widget? veil;

  /// What stands in the middle, and stays there.
  final Widget? control;

  /// The mark at the top left corner, and stays with it.
  final Widget? corner;

  /// The time at the bottom right corner, and stays with it.
  final Widget? time;
}

/// The parts of [row] over a flying picture as opaque as it is near its cell.
/// It fills the picture inside the box that fits it.
class ViewOncePictureCover extends StatefulWidget {
  /// The cover of a picture [away] of the way from its cell, 0 to 1.
  const ViewOncePictureCover({
    required this.row,
    required this.away,
    super.key,
  });

  /// What the cell draws.
  final ViewOncePictureRow row;

  /// How far the picture is.
  final Animation<double> away;

  @override
  State<ViewOncePictureCover> createState() => _ViewOncePictureCoverState();
}

class _ViewOncePictureCoverState extends State<ViewOncePictureCover> {
  late MediaCoverFade _fade = MediaCoverFade(ReverseAnimation(widget.away));

  @override
  void didUpdateWidget(ViewOncePictureCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.away == widget.away) return;
    _fade = MediaCoverFade(ReverseAnimation(widget.away));
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: widget.away,
        // Nothing in it moves while none of it shows.
        builder: (context, child) =>
            TickerMode(enabled: widget.away.value < 1, child: child!),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.row.veil case final veil?)
              _Riding(
                away: widget.away,
                cell: widget.row.size,
                alignment: null,
                fade: _fade,
                child: MediaCoverFadeScope(fade: _fade, child: veil),
              ),
            for (final (alignment, part) in [
              (Alignment.center, widget.row.control),
              (Alignment.topLeft, widget.row.corner),
              (Alignment.bottomRight, widget.row.time),
            ])
              if (part != null)
                _Riding(
                  away: widget.away,
                  cell: widget.row.size,
                  alignment: alignment,
                  child: part,
                ),
          ],
        ),
      ),
    ),
  );
}

/// [child], laid out as large as the [cell], over what the nearest box that
/// fits the picture shows of it: drawn out to all of that, or as large as goes
/// in at its [alignment].
class _Riding extends SingleChildRenderObjectWidget {
  const _Riding({
    required this.away,
    required this.cell,
    required this.alignment,
    required Widget super.child,
    this.fade,
  });

  final Animation<double> away;
  final Size cell;
  final Alignment? alignment;

  /// The fade the child may have taken over.
  final MediaCoverFade? fade;

  @override
  _RenderRiding createRenderObject(BuildContext context) =>
      _RenderRiding(away, cell, alignment, fade);

  @override
  void updateRenderObject(BuildContext context, _RenderRiding renderObject) =>
      renderObject
        ..away = away
        ..cell = cell
        ..alignment = alignment
        ..fade = fade;
}

class _RenderRiding extends RenderProxyBox {
  _RenderRiding(this._away, this._cell, this._alignment, this._fade);

  final LayerHandle<OpacityLayer> _opacity = LayerHandle();
  final LayerHandle<TransformLayer> _transform = LayerHandle();

  Animation<double> _away;
  set away(Animation<double> value) {
    if (value == _away) return;
    if (attached) _away.removeListener(markNeedsPaint);
    _away = value;
    if (attached) _away.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  Size _cell;
  set cell(Size value) {
    if (value == _cell) return;
    _cell = value;
    markNeedsLayout();
  }

  Alignment? _alignment;
  set alignment(Alignment? value) {
    if (value == _alignment) return;
    _alignment = value;
    markNeedsPaint();
  }

  MediaCoverFade? _fade;
  set fade(MediaCoverFade? value) {
    if (value == _fade) return;
    _fade = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _away.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _away.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _opacity.layer = null;
    _transform.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    child?.layout(BoxConstraints.tight(_cell));
    size = constraints.biggest;
  }

  /// What of the picture shows, in this box's coordinates. The box that fits
  /// it has this frame's size by the time anything is painted.
  Rect get _shown {
    for (var box = parent; box != null; box = box.parent) {
      if (box is! RenderFittedBox) continue;
      final here = Matrix4.tryInvert(getTransformTo(box));
      if (here == null) break;
      return MatrixUtils.transformRect(here, Offset.zero & box.size);
    }
    return Offset.zero & size;
  }

  Matrix4 get _placed {
    final shown = _shown;
    var wide = shown.width / _cell.width;
    var tall = shown.height / _cell.height;
    var at = shown.topLeft;
    if (_alignment case final alignment?) {
      wide = tall = wide < tall ? wide : tall;
      at = alignment.inscribe(_cell * wide, shown).topLeft;
    }
    return Matrix4.translationValues(at.dx, at.dy, 0)
      ..scaleByDouble(wide, tall, 1, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_placed);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final alpha = ((1 - _away.value.clamp(0.0, 1.0)) * 255).round();
    if (alpha == 0 || _cell.isEmpty || size.isEmpty) {
      _opacity.layer = null;
      _transform.layer = null;
      return;
    }
    if (_fade?.isTaken ?? false) {
      _opacity.layer = null;
      _place(context, offset);
      return;
    }
    _opacity.layer = context.pushOpacity(
      offset,
      alpha,
      _place,
      oldLayer: _opacity.layer,
    );
  }

  void _place(PaintingContext context, Offset offset) =>
      _transform.layer = context.pushTransform(
        true,
        offset,
        _placed,
        super.paint,
        oldLayer: _transform.layer,
      );
}
