import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ReactionMessageKind;
import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A message's [body] with its reaction [chips] under it, at the platform's
/// distance for the kind of [message].
///
/// The row is at least as wide as the body, so a mirrored one starts at the
/// text's edge and a desktop's fills a wide text. The body stays mounted
/// while chips come and go; chips without a height take no room.
class ReactionsBelow extends StatelessWidget {
  /// [chips] under [body].
  const ReactionsBelow({
    required this.message,
    required this.body,
    this.chips,
    super.key,
  });

  /// What the message is.
  final ReactionMessageKind message;

  /// The message without its reactions.
  final Widget body;

  /// The row (`ReactionChips`); null for a message that never had any.
  final Widget? chips;

  @override
  Widget build(BuildContext context) => _Below(
    gap: ReactionChipsGeometry.policyOf(context).gapAbove(message),
    textDirection: Directionality.of(context),
    children: [body, ?chips],
  );
}

class _Below extends MultiChildRenderObjectWidget {
  const _Below({
    required this.gap,
    required this.textDirection,
    required super.children,
  });

  final double gap;
  final TextDirection textDirection;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBelow(gap: gap, textDirection: textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderBelow renderObject) =>
      renderObject
        ..gap = gap
        ..textDirection = textDirection;
}

class _BelowParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderBelow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BelowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BelowParentData> {
  _RenderBelow({required double gap, required TextDirection textDirection})
    : _gap = gap,
      _textDirection = textDirection;

  double _gap;
  set gap(double value) {
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BelowParentData) {
      child.parentData = _BelowParentData();
    }
  }

  RenderBox get _body => firstChild!;

  RenderBox? get _chips => childAfter(_body);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _body.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _body.getMaxIntrinsicWidth(height);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  (Size, Size, Size) _measure(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) layout,
  ) {
    final loose = constraints.loosen();
    final body = layout(_body, loose);
    final chips = switch (_chips) {
      final chips? => layout(
        chips,
        BoxConstraints(
          minWidth: math.min(body.width, loose.maxWidth),
          maxWidth: loose.maxWidth,
        ),
      ),
      null => Size.zero,
    };
    return (
      body,
      chips,
      constraints.constrain(
        chips.height == 0
            ? body
            : Size(
                math.max(body.width, chips.width),
                body.height + _gap + chips.height,
              ),
      ),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _measure(
    constraints,
    (child, constraints) => child.getDryLayout(constraints),
  ).$3;

  @override
  void performLayout() {
    final (body, chips, own) = _measure(constraints, (child, constraints) {
      child.layout(constraints, parentUsesSize: true);
      return child.size;
    });
    size = own;
    double startOf(Size child) => switch (_textDirection) {
      TextDirection.ltr => 0,
      TextDirection.rtl => own.width - child.width,
    };
    (_body.parentData! as _BelowParentData).offset = Offset(startOf(body), 0);
    if (_chips case final row?) {
      (row.parentData! as _BelowParentData).offset = Offset(
        startOf(chips),
        // A chip that leaves an emptied row stays where it was.
        body.height + _gap,
      );
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
