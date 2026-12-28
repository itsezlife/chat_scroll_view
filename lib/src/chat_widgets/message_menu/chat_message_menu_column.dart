import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_slots.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_layout.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Default floating column: optional reaction strip above the action card.
///
/// The column takes the width of its widest piece: the strip with the room it
/// keeps before it, or the action card (as wide as its widest row) with the
/// strip's overhangs beside it. Without a strip it is the card alone.
class ChatMessageMenuColumn extends StatelessWidget {
  /// Creates the default chrome column.
  const ChatMessageMenuColumn({
    required this.slots,
    this.below,
    this.belowGap = 8,
    super.key,
  });

  /// Default pieces and the data they were built from.
  final ChatMessageMenuSlots slots;

  /// A piece under the action card, as wide as it.
  final Widget? below;

  /// The room between the action card and [below].
  final double belowGap;

  @override
  Widget build(BuildContext context) {
    final layout = slots.stripLayout;
    final card = switch (below) {
      final below? => IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            slots.actionList,
            SizedBox(height: belowGap),
            below,
          ],
        ),
      ),
      null => slots.actionList,
    };
    if (slots.reactions.isEmpty) return card;
    return IntrinsicWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (layout.fillsMenu)
            slots.reactionStrip
          else
            _AtEnd(leadRoom: layout.leadRoom, child: slots.reactionStrip),
          SizedBox(height: layout.gap),
          _UnderStrip(layout: layout, child: card),
        ],
      ),
    );
  }
}

/// Puts a strip at the menu's end. It asks for [leadRoom] before it, and goes
/// without where there is none.
class _AtEnd extends SingleChildRenderObjectWidget {
  const _AtEnd({required this.leadRoom, required super.child});

  final double leadRoom;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAtEnd(leadRoom);

  @override
  void updateRenderObject(BuildContext context, _RenderAtEnd renderObject) {
    renderObject.leadRoom = leadRoom;
  }
}

class _RenderAtEnd extends RenderShiftedBox {
  _RenderAtEnd(this._leadRoom) : super(null);

  double _leadRoom;
  set leadRoom(double value) {
    if (value == _leadRoom) return;
    _leadRoom = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      super.computeMinIntrinsicWidth(height) + _leadRoom;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      super.computeMaxIntrinsicWidth(height) + _leadRoom;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final size = child?.getDryLayout(constraints.loosen()) ?? Size.zero;
    return constraints.constrain(Size(size.width + _leadRoom, size.height));
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(
      Size(child.size.width + _leadRoom, child.size.height),
    );
    (child.parentData! as BoxParentData).offset = Offset(
      math.max(0, size.width - child.size.width),
      0,
    );
  }
}

/// Puts the action card in the strip's overhangs, further in where the layout
/// says so. How far is the first card's: one whose width changes later (a
/// page of it opens) keeps its place while it has the room.
class _UnderStrip extends SingleChildRenderObjectWidget {
  const _UnderStrip({required this.layout, required super.child});

  final ChatMessageMenuStripLayout layout;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderUnderStrip(layout);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderUnderStrip renderObject,
  ) {
    renderObject.stripLayout = layout;
  }
}

class _RenderUnderStrip extends RenderShiftedBox {
  _RenderUnderStrip(this._layout) : super(null);

  ChatMessageMenuStripLayout _layout;
  set stripLayout(ChatMessageMenuStripLayout value) {
    if (identical(value, _layout)) return;
    _layout = value;
    markNeedsLayout();
  }

  double? _shift;

  BoxConstraints _inside(BoxConstraints constraints) =>
      constraints.deflate(_layout.cardInsets).loosen();

  @override
  double computeMinIntrinsicWidth(double height) =>
      super.computeMinIntrinsicWidth(height) + _layout.cardInsets.horizontal;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      super.computeMaxIntrinsicWidth(height) + _layout.cardInsets.horizontal;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _layout.cardInsets.inflateSize(
      child?.getDryLayout(_inside(constraints)) ?? Size.zero,
    ),
  );

  @override
  void performLayout() {
    final insets = _layout.cardInsets;
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(insets.inflateSize(Size.zero));
      return;
    }
    child.layout(_inside(constraints), parentUsesSize: true);
    size = constraints.constrain(insets.inflateSize(child.size));
    final shift = _shift ??= _layout.cardShift(
      card: child.size.width,
      menu: size.width,
    );
    final room = size.width - insets.horizontal - child.size.width;
    (child.parentData! as BoxParentData).offset = Offset(
      insets.left + math.max(0, math.min(shift, room)),
      insets.top,
    );
  }
}
