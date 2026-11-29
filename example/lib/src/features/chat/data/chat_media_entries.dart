import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:chat_ui/chat_ui.dart' show ChatMediaEntry;

/// What the chat's media lists read from the demo's messages: each media
/// item of a user message, with its sender, date, caption and protection.
abstract final class ChatMediaEntries {
  /// The entries of [message]; none for a system message.
  static List<ChatMediaEntry> of(IChatMessage message) => switch (message) {
    UserChatMessage(:final media) when media.isNotEmpty => [
      for (final item in media)
        ChatMediaEntry(
          messageId: message.id,
          item: item,
          sender: message.sender,
          date: message.createdAt,
          caption: switch (message.text) {
            final text? when text.isNotEmpty => text,
            _ => null,
          },
          messageProtected: message.isProtected,
        ),
    ],
    _ => const [],
  };
}
