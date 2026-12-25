import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The default menu column with the contains-emoji entry under the action
/// card, 8 px apart.
///
/// As wide as the column: the entry wraps its text to the card's width and
/// does not widen the menu.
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
  Widget build(BuildContext context) => IntrinsicWidth(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChatMessageMenuColumn(slots: slots),
        const SizedBox(height: 8),
        MessageMenuNoIntrinsicWidth(
          child: Padding(
            padding: const EdgeInsets.only(
              left: ChatMessageMenuReactions.startOverhang,
              right: ChatMessageMenuReactions.endOverhang,
            ),
            child: button,
          ),
        ),
      ],
    ),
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
