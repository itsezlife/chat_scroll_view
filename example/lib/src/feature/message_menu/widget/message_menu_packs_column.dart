import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The default menu column with the contains-emoji entry under the action
/// card, 8 px apart.
///
/// As wide as the card: the entry wraps its text to it and does not widen the
/// menu.
class MessageMenuPacksColumn extends StatelessWidget {
  /// The column of [slots] with [button] under it.
  const MessageMenuPacksColumn({
    required this.slots,
    required this.button,
    super.key,
  });

  /// The menu's default parts.
  final ChatMessageMenuSlots slots;

  /// The contains-emoji entry.
  final Widget button;

  @override
  Widget build(BuildContext context) => ChatMessageMenuColumn(
    slots: slots,
    below: MessageMenuNoIntrinsicWidth(child: button),
  );
}

/// Reports no intrinsic width, so [child] takes the width the others set.
class MessageMenuNoIntrinsicWidth extends SingleChildRenderObjectWidget {
  /// [child], without an intrinsic width.
  const MessageMenuNoIntrinsicWidth({required super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNoIntrinsicWidth();
}

class _RenderNoIntrinsicWidth extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;
}
