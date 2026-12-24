part of 'reaction_chips.dart';

/// The chips' lines by [ReactionChipLayout], then the chips that leave,
/// each where it was, and the time. The row says where the last line ends,
/// for a time the bubble packs.
class _ChipRow extends MultiChildRenderObjectWidget {
  const _ChipRow({
    required this.forms,
    required this.leaving,
    required this.change,
    required this.progress,
    required this.resizes,
    required this.padding,
    required this.policy,
    required this.countWidth,
    required this.inBubble,
    required this.textDirection,
    required super.children,
  });

  final List<ReactionChipForm> forms;
  final int leaving;
  final int change;
  final Animation<double> progress;
  final bool resizes;
  final EdgeInsetsDirectional padding;
  final ReactionChipPolicy policy;
  final double Function(String text) countWidth;
  final bool inBubble;
  final TextDirection textDirection;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderChipRow(this);

  @override
  void updateRenderObject(BuildContext context, _RenderChipRow renderObject) =>
      renderObject.row = this;
}

class _ChipRowParentData extends ContainerBoxParentData<RenderBox> {
  /// Where the child is drawn, from the row's start edge; null before its
  /// first layout.
  Rect? drawn;

  /// Where it was when the change came; null for a child new in it.
  Rect? from;
}

class _RenderChipRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ChipRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ChipRowParentData>
    implements ChatMessageLastLine {
  _RenderChipRow(this._row);

  _ChipRow _row;
  set row(_ChipRow value) {
    final old = _row;
    _row = value;
    if (old.progress != value.progress && attached) {
      old.progress.removeListener(markNeedsLayout);
      value.progress.addListener(markNeedsLayout);
    }
    if (old.forms != value.forms ||
        old.leaving != value.leaving ||
        old.change != value.change ||
        old.resizes != value.resizes ||
        old.padding != value.padding ||
        old.policy != value.policy ||
        old.countWidth != value.countWidth ||
        old.inBubble != value.inBubble ||
        old.textDirection != value.textDirection) {
      markNeedsLayout();
    }
  }

  /// The change the children's `from` belong to.
  int? _seen;
  Size? _drawnSize;
  Size? _fromSize;

  @override
  double? lastLineEnd;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _row.progress.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _row.progress.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ChipRowParentData) {
      child.parentData = _ChipRowParentData();
    }
  }

  int get _chipCount => _row.forms.length + _row.leaving;

  // The child after the last chip, if any.
  RenderBox? get _time => childCount > _chipCount ? lastChild : null;

  EdgeInsets get _padding => _row.padding.resolve(_row.textDirection);

  BoxConstraints _inner(BoxConstraints constraints) =>
      constraints.deflate(_padding);

  ReactionChipLayout _layoutIn(BoxConstraints inner, Size time) =>
      ReactionChipLayout.of(
        _row.forms,
        policy: _row.policy,
        maxWidth: inner.maxWidth,
        minWidth: inner.minWidth,
        countWidth: _row.countWidth,
        time: time,
        textDirection: _row.textDirection,
        inBubble: _row.inBubble,
      );

  // The row's size at the end of the change.
  Size _targetOf(ReactionChipLayout layout) =>
      layout.chips.isEmpty ? Size.zero : _padding.inflateSize(layout.size);

  // The row's size now. One that had no chips grows in height alone.
  Size _sizeNow(Size target) => switch (_fromSize) {
    final from? when _row.resizes => Size.lerp(
      Size(from.width == 0 ? target.width : from.width, from.height),
      Size(target.width == 0 ? from.width : target.width, target.height),
      _row.progress.value,
    )!,
    _ => target,
  };

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = _inner(constraints);
    final layout = _layoutIn(
      inner,
      _time?.getDryLayout(inner.loosen()) ?? Size.zero,
    );
    return constraints.constrain(_sizeNow(_targetOf(layout)));
  }

  @override
  void performLayout() {
    final progress = _row.progress.value;
    if (_seen != _row.change) {
      // A row made by the change itself comes from nothing.
      _fromSize = _seen == null && progress >= 1
          ? null
          : _drawnSize ?? Size.zero;
      _seen = _row.change;
      for (var child = firstChild; child != null; child = childAfter(child)) {
        final data = child.parentData! as _ChipRowParentData;
        data.from = data.drawn;
      }
    }

    final padding = _padding;
    final inner = _inner(constraints);
    final time = _time;
    time?.layout(inner.loosen(), parentUsesSize: true);
    final layout = _layoutIn(inner, time?.size ?? Size.zero);
    final target = _targetOf(layout);
    size = constraints.constrain(_sizeNow(target));
    _drawnSize = size;

    // Places count from the row's start edge, which holds still while a
    // mirrored row changes its width.
    final mirrored = _row.textDirection == TextDirection.rtl;
    Rect fromStart(Rect rect) {
      final placed = rect.shift(padding.topLeft);
      return mirrored
          ? Rect.fromLTWH(
              target.width - placed.right,
              placed.top,
              placed.width,
              placed.height,
            )
          : placed;
    }

    void place(RenderBox child, Rect? to, {required bool isTime}) {
      final data = child.parentData! as _ChipRowParentData;
      final rect = switch ((data.from, to)) {
        (final from?, final to?) => Rect.lerp(from, to, progress)!,
        (final rect?, null) || (null, final rect?) => rect,
        (null, null) => Rect.zero,
      };
      data.drawn = rect;
      // A time has its own size; a chip takes its place's.
      final width = isTime ? child.size.width : rect.width;
      if (!isTime) child.layout(BoxConstraints.tight(rect.size));
      data.offset = Offset(
        mirrored ? size.width - rect.left - width : rect.left,
        rect.top,
      );
    }

    var child = firstChild;
    for (var index = 0; index < _chipCount; index++) {
      final to = index < layout.chips.length
          ? fromStart(layout.chips[index].rect)
          : null;
      place(child!, to, isTime: false);
      child = childAfter(child);
    }
    if (time != null) {
      place(
        time,
        fromStart((layout.time ?? Offset.zero) & time.size),
        isTime: true,
      );
    }
    lastLineEnd = layout.chips.isEmpty
        ? null
        : padding.left + layout.lastLineEnd;
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle();

  @override
  void paint(PaintingContext context, Offset offset) {
    // On the way to a new size the row shows no more than it has room for.
    if (_row.resizes && _row.progress.value < 1) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        defaultPaint,
        oldLayer: _clip.layer,
      );
      return;
    }
    _clip.layer = null;
    defaultPaint(context, offset);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
