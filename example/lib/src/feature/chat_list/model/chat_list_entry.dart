import 'package:chat_scroll_view_example/src/common/model/chat_kind.dart';
import 'package:content_model/content_model.dart' as model show ChatKind;
import 'package:content_model/content_model.dart' show ChatSummary;
import 'package:meta/meta.dart';

/// What a row of the chat list opens.
@immutable
final class ChatListEntry {
  /// The chat [id], titled [title].
  const ChatListEntry({
    required this.id,
    required this.title,
    this.kind = ChatKind.standard,
  });

  /// The chat of [summary]; [saved] says it is the user's own saved chat,
  /// which a summary lists as a direct one.
  factory ChatListEntry.ofSummary(ChatSummary summary, {required bool saved}) =>
      ChatListEntry(
        id: summary.chat.value,
        title: summary.title,
        kind: switch (summary.kind) {
          _ when saved => ChatKind.savedMessages,
          model.ChatKind.direct => ChatKind.privateChat,
          model.ChatKind.group => ChatKind.group,
          model.ChatKind.channel => ChatKind.channel,
        },
      );

  /// The chat's id, on its diagnostics events.
  final String id;

  /// The chat's name.
  final String title;

  /// The class of the conversation the row opens.
  final ChatKind kind;
}
