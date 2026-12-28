import 'package:chat_ui/src/view_once/view_once_controller.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The bubble of a view-once item in its row: it leaves its place empty while
/// the item is on its surface, and shows [child] again once the surface has
/// gone. The row of a spent one is a `SpentMediaRow`'s by then.
///
/// Only [part] of the bubble is on the surface. What else it holds, the
/// sender's name or a caption, goes along with it on its way and fades: the
/// bubble leaves and lands in one piece.
class ViewOnceRow extends StatelessWidget {
  /// The row [child] of [itemId], which [once] may have open.
  const ViewOnceRow({
    required this.once,
    required this.itemId,
    required this.child,
    this.part,
    super.key,
  });

  /// Plays the item.
  final ViewOnceController once;

  /// The row's item.
  final MediaItemId itemId;

  /// The bubble, or the round video's circle.
  final Widget child;

  /// The shape that is on the surface, in [child]'s coordinates, asked as it is painted:
  /// the rectangle of the surface's `ViewOnceAnchor`. Without it nothing of
  /// [child] shows meanwhile.
  final ValueGetter<RRect?>? part;

  bool _isAway(ViewOnceState state) =>
      state.request?.entry.item.id == itemId && state is! ViewOnceState$Closed;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: once,
    builder: (context, state, child) {
      final isAway = _isAway(state);
      return IgnorePointer(
        ignoring: isAway,
        child: ExcludeSemantics(
          excluding: isAway,
          child: _Rest(
            away: isAway ? once.away : null,
            part: part,
            child: child!,
          ),
        ),
      );
    },
    child: child,
  );
}

/// [child] without its [part], as far on its way and as faint as the item is
/// [away]; all of it in its place while [away] is null.
class _Rest extends SingleChildRenderObjectWidget {
  const _Rest({
    required this.away,
    required this.part,
    required Widget super.child,
  });

  final ValueListenable<ViewOnceAway>? away;
  final ValueGetter<RRect?>? part;

  @override
  _RenderRest createRenderObject(BuildContext context) =>
      _RenderRest(away, part);

  @override
  void updateRenderObject(BuildContext context, _RenderRest renderObject) =>
      renderObject
        ..away = away
        ..part = part;
}

class _RenderRest extends RenderProxyBox {
  _RenderRest(this._away, this._part);

  final LayerHandle<OpacityLayer> _opacity = LayerHandle();
  final LayerHandle<ClipPathLayer> _clip = LayerHandle();

  ValueListenable<ViewOnceAway>? _away;
  set away(ValueListenable<ViewOnceAway>? value) {
    if (value == _away) return;
    if (attached) _away?.removeListener(markNeedsPaint);
    _away = value;
    if (attached) _away?.addListener(markNeedsPaint);
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  ValueGetter<RRect?>? _part;
  set part(ValueGetter<RRect?>? value) {
    if (value == _part) return;
    _part = value;
    if (_away != null) markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _away != null;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _away?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _away?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _opacity.layer = null;
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final away = _away;
    if (away == null) return super.paint(context, offset);
    final part = _part?.call();
    final ViewOnceAway(:share, :shift) = away.value;
    final alpha = ((1 - share) * 255).round();
    if (part == null || alpha == 0) return;
    // Wide enough for the bubble's shadow.
    final bounds = (Offset.zero & size).inflate(64);
    _opacity.layer = context.pushOpacity(
      offset + shift,
      alpha,
      (context, offset) => _clip.layer = context.pushClipPath(
        true,
        offset,
        bounds,
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(bounds)
          // The part covers its own edge: no seam shows between the two.
          ..addRRect(part.deflate(1)),
        super.paint,
        oldLayer: _clip.layer,
      ),
      oldLayer: _opacity.layer,
    );
  }
}
