import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageSurfacePart, ChatMessageSurfaceParts;
import 'package:flutter/painting.dart';
import 'package:message_media/src/layout/media_layout.dart';

/// The outline of a message as it stands in its row, for what shows it apart
/// from the chat (`ChatMessageSurfaceBounds.shape`).
abstract final class MediaBubbleOutline {
  /// [bubble]; or, where the media of [layout] has none
  /// (`MediaLayout.bubbleOpacity`), the round videos and the time over them.
  /// The media is [inset] in from the box.
  static ShapeBorder of(
    MediaLayout layout, {
    required ShapeBorder bubble,
    required double inset,
  }) {
    if (layout.bubbleOpacity > 0) return bubble;
    final from = Offset(inset, inset);
    return ChatMessageSurfaceParts([
      for (final block in layout.blocks)
        if (block case MediaBlock$Round(:final circle, :final button)) ...[
          ChatMessageSurfacePart(
            rect: circle.shift(from),
            shape: const CircleBorder(),
          ),
          if (button case final button?)
            ChatMessageSurfacePart(
              rect: button.shift(from),
              shape: const CircleBorder(),
            ),
        ],
      if (layout.timePill case final pill?)
        ChatMessageSurfacePart(
          rect: pill.shift(from),
          shape: const StadiumBorder(),
        ),
    ]);
  }
}
