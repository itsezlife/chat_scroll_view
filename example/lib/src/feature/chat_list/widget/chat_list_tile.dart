import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_ui/chat_ui.dart' show ChatAvatar;
import 'package:content_model/content_model.dart' show ChatKind, ChatSummary;
import 'package:flutter/material.dart';

/// One chat of a list without account sync: its avatar and title.
class ChatListTile extends StatelessWidget {
  /// A row for [entry] that calls [onTap].
  const ChatListTile({required this.entry, required this.onTap, super.key});

  /// The chat the row stands for.
  final ChatListEntry entry;

  /// Opens the chat.
  final VoidCallback onTap;

  /// The avatar's diameter: the list tile's leading size.
  static const double avatarSize = 40;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    // The chat's avatar as every surface draws it: the saved chat's
    // bookmark by the app's one answer, at this tile's size.
    leading: ChatAvatar(
      chat: entry.id,
      title: entry.title,
      size: avatarSize,
      // The list row's 52 avatar scaled to this one.
      textSize: 18 * avatarSize / 52,
      savedIconSize: ChatAvatar.rowSavedIconSize * avatarSize / 52,
    ),
    title: Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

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
