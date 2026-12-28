import 'package:chat_ui/src/reactions/reaction_chip_frame.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Paints one [ReactionChipFrame]: the pill, then [picture], [count] and
/// [people] where the frame has them, each with its own alpha, all scaled
/// about the chip's middle.
///
/// It decides no place itself. It takes its constraints whole: the row gives
/// a chip the frame's width. The chip is hit on the whole of it whatever its
/// scale is.
class ReactionChipBody extends MultiChildRenderObjectWidget {
  /// The parts of [frame]. [people] are in the frame's order.
  ReactionChipBody({
    required this.frame,
    required this.color,
    required this.textDirection,
    required Widget? picture,
    required Widget? count,
    required List<Widget> people,
    this.countMargin = 0,
    super.key,
  }) : assert(
         people.length == frame.people.length,
         'a widget for each of the frame\'s people',
       ),
       _hasPicture = picture != null,
       _hasCount = count != null,
       super(children: [?picture, ?count, ...people]);

  /// What is painted where.
  final ReactionChipFrame frame;

  /// The pill's colour.
  final Color color;

  /// Right to left the frame is mirrored.
  final TextDirection textDirection;

  /// How far before its slot the count's own box starts.
  final double countMargin;

  final bool _hasPicture;
  final bool _hasCount;

  List<_Part> get _parts => [
    if (_hasPicture) _Part(frame.picture, alpha: frame.alpha),
    // As wide as it is: a count that rolls grows past its slot.
    if (_hasCount)
      _Part(
        frame.count.translate(-countMargin, 0) &
            Size(double.infinity, frame.height),
        alpha: frame.alpha,
      ),
    for (final person in frame.people)
      _Part(
        person.rect,
        alpha: person.alpha,
        scale: person.scale,
        cuts: person.cuts,
      ),
  ];

  @override
  RenderReactionChipBody createRenderObject(BuildContext context) =>
      RenderReactionChipBody._(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderReactionChipBody renderObject,
  ) => renderObject._update(this);
}

final class _Part {
  const _Part(
    this.rect, {
    required this.alpha,
    this.scale = 1,
    this.cuts = const [],
  });

  final Rect rect;
  final double alpha;
  final double scale;
  final List<ReactionPersonCut> cuts;

  bool get fades => alpha > 0 && alpha < 1;
}

class _PartParentData extends ContainerBoxParentData<RenderBox> {}

/// See [ReactionChipBody].
class RenderReactionChipBody extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PartParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PartParentData> {
  RenderReactionChipBody._(ReactionChipBody body)
    : _frame = body.frame,
      _color = body.color,
      _textDirection = body.textDirection,
      _parts = body._parts;

  ReactionChipFrame _frame;
  Color _color;
  TextDirection _textDirection;
  List<_Part> _parts;

  /// The frame painted.
  ReactionChipFrame get frame => _frame;

  /// The pill's colour, before the frame's alpha.
  Color get color => _color;

  void _update(ReactionChipBody body) {
    final parts = body._parts;
    final faded = alwaysNeedsCompositing;
    final moved =
        parts.length != _parts.length ||
        body.textDirection != _textDirection ||
        parts.indexed.any((part) => part.$2.rect != _parts[part.$1].rect);
    _frame = body.frame;
    _color = body.color;
    _textDirection = body.textDirection;
    _parts = parts;
    if (moved) markNeedsLayout();
    if (faded != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  // A part that fades is on a layer, so the scale and the cuts around it have
  // to be layers too.
  @override
  bool get alwaysNeedsCompositing => _parts.any((part) => part.fades);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PartParentData) {
      child.parentData = _PartParentData();
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  double _mirrored(double left, double width) => switch (_textDirection) {
    TextDirection.ltr => left,
    TextDirection.rtl => size.width - left - width,
  };

  @override
  void performLayout() {
    size = constraints.biggest;
    var child = firstChild;
    for (final _Part(:rect) in _parts) {
      child!.layout(
        rect.width.isFinite
            ? BoxConstraints.tight(rect.size)
            : BoxConstraints.tightFor(height: rect.height),
        parentUsesSize: true,
      );
      (child.parentData! as _PartParentData).offset = Offset(
        _mirrored(rect.left, child.size.width),
        rect.top,
      );
      child = childAfter(child);
    }
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_frame.alpha <= 0) return;
    if (_frame.scale == 1) return _paintParts(context, offset);
    context.pushTransform(
      needsCompositing,
      offset,
      _scaledAbout(size.center(Offset.zero), _frame.scale),
      _paintParts,
    );
  }

  void _paintParts(PaintingContext context, Offset offset) {
    final pill = _frame.pillIn(size.width);
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          _mirrored(pill.left, pill.width),
          pill.top,
          pill.width,
          pill.height,
        ).shift(offset),
        Radius.circular(_frame.radius),
      ),
      Paint()..color = _color.withValues(alpha: _color.a * _frame.alpha),
    );
    var child = firstChild;
    for (final part in _parts) {
      _paintPart(context, offset, part, child!);
      child = childAfter(child);
    }
  }

  void _paintPart(
    PaintingContext context,
    Offset offset,
    _Part part,
    RenderBox child,
  ) {
    if (part.alpha <= 0 || part.scale <= 0) return;
    final at = (child.parentData! as _PartParentData).offset;

    void picture(PaintingContext context, Offset offset) =>
        context.paintChild(child, offset + at);

    void faded(PaintingContext context, Offset offset) => part.fades
        ? context.pushOpacity(offset, (part.alpha * 255).round(), picture)
        : picture(context, offset);

    void scaled(PaintingContext context, Offset offset) => part.scale == 1
        ? faded(context, offset)
        : context.pushTransform(
            needsCompositing,
            offset,
            _scaledAbout(at + child.size.center(Offset.zero), part.scale),
            faded,
          );

    if (part.cuts.isEmpty) return scaled(context, offset);
    final bounds = at & child.size;
    // One cut from what the others left, as they may be over each other.
    final left = part.cuts.fold(
      Path()..addRect(bounds),
      (left, cut) => Path.combine(
        PathOperation.difference,
        left,
        Path()..addOval(
          Rect.fromCircle(
            center: Offset(_mirrored(cut.center.dx, 0), cut.center.dy),
            radius: cut.radius,
          ),
        ),
      ),
    );
    context.pushClipPath(needsCompositing, offset, bounds, left, scaled);
  }

  static Matrix4 _scaledAbout(Offset center, double scale) =>
      Matrix4.translationValues(center.dx, center.dy, 0)
        ..scaleByDouble(scale, scale, 1, 1)
        ..translateByDouble(-center.dx, -center.dy, 0, 1);
}
