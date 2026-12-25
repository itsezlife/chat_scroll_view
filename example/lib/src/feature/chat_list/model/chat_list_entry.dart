import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart' show ChatKind, ChatSummary;
import 'package:meta/meta.dart';

/// What a row of the chat list opens.
@immutable
final class ChatListEntry {
  /// The chat [id], titled [title].
  const ChatListEntry({
    required this.id,
    required this.title,
    this.kind = ChatDeliveryKind.standard,
  });

  /// The chat of [summary]; [saved] says it is the user's own saved chat,
  /// which a summary lists as a direct one.
  factory ChatListEntry.ofSummary(ChatSummary summary, {required bool saved}) =>
      ChatListEntry(
        id: ChatId.ofAccount(summary.chat),
        title: summary.title,
        kind: switch (summary.kind) {
          _ when saved => ChatDeliveryKind.savedMessages,
          ChatKind.direct => ChatDeliveryKind.privateChat,
          ChatKind.group => ChatDeliveryKind.group,
          ChatKind.channel => ChatDeliveryKind.channel,
        },
      );

  /// The chat's id, on its diagnostics events.
  final ChatId id;

  /// The chat's name.
  final String title;

  /// The class of the conversation the row opens.
  final ChatDeliveryKind kind;
}
