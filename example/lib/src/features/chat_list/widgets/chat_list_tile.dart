import 'package:chat_scroll_view_example/src/common/models/chat_kind.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/demo_chat_rights.dart';
import 'package:chat_ui/chat_ui.dart' show ChatAvatar;
import 'package:content_model/content_model.dart' as model show ChatKind;
import 'package:content_model/content_model.dart' show ChatSummary;
import 'package:flutter/material.dart';

/// One chat in the chat list: avatar, title, the last message and its time,
/// and the unread count when account sync has the chat's [summary].
class ChatListTile extends StatelessWidget {
  /// A row for [entry] that calls [onTap], showing [summary] over the
  /// entry's own preview and time when given.
  const ChatListTile({
    required this.entry,
    required this.onTap,
    this.summary,
    super.key,
  });

  /// The chat the row stands for.
  final ChatListEntry entry;

  /// The chat as account sync has it: its newest message, when it was
  /// sent, and the server's unread count. Null shows the entry as it is.
  final ChatSummary? summary;

  /// Opens the chat.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = summary?.topMessage;
    final preview = switch (top) {
      final top? when top.outgoing => 'You: ${top.preview.text.plain}',
      final top? => top.preview.text.plain,
      null => entry.preview,
    };
    // The shipped history's newest has no server date: the entry's time.
    final time = switch (top) {
      final top? when top.sender.isNotEmpty => _timeOf(top.date.toLocal()),
      _ => entry.time,
    };
    final unread = summary?.unreadCount ?? 0;
    return ListTile(
      onTap: onTap,
      leading: entry.kind == ChatKind.savedMessages
          // The saved chat's bookmark, as the synced list draws it, at
          // this tile's size.
          ? ChatAvatar(
              chat: entry.id,
              title: entry.title,
              size: 40,
              saved: true,
              savedIconSize: ChatAvatar.rowSavedIconSize * 40 / 52,
            )
          : CircleAvatar(
              backgroundColor: entry.color,
              child: Text(
                entry.title.characters.first,
                style: const TextStyle(color: Colors.white),
              ),
            ),
      title: Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(time, style: theme.textTheme.bodySmall),
          if (unread > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Badge(
                key: ValueKey<String>('chat-list-unread-${entry.id}'),
                label: Text('$unread'),
                backgroundColor: theme.colorScheme.primary,
                textColor: theme.colorScheme.onPrimary,
              ),
            ),
        ],
      ),
    );
  }

  static String _timeOf(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';
}

/// What the chat list shows of one chat.
@immutable
final class ChatListEntry {
  /// A chat titled [title] whose last message is [preview], sent at [time].
  /// Its [rights] are those of its [kind] unless named.
  const ChatListEntry({
    required this.id,
    required this.title,
    required this.preview,
    required this.time,
    required this.color,
    this.kind = ChatKind.standard,
    DemoChatRights? rights,
  }) : _rights = rights;

  /// The entry of a chat the server listed that the demo has none of (a
  /// backend's chat): its id, title and kind from [summary], an avatar fill
  /// picked by its id.
  factory ChatListEntry.ofSummary(ChatSummary summary) => ChatListEntry(
    id: summary.chat.value,
    title: summary.title,
    preview: '',
    time: '',
    color: _fills[summary.chat.value.hashCode % _fills.length],
    kind: switch (summary.kind) {
      model.ChatKind.direct => ChatKind.privateChat,
      model.ChatKind.group => ChatKind.group,
      model.ChatKind.channel => ChatKind.channel,
    },
  );

  static const List<Color> _fills = [
    Color(0xFF5E9E8A),
    Color(0xFF8A6AA6),
    Color(0xFF5A8FD6),
    Color(0xFFA66A6A),
    Color(0xFF6A9EA6),
    Color(0xFFA6866A),
  ];

  /// The chat's id, on its diagnostics events.
  final String id;

  /// The chat's name.
  final String title;

  /// The last message, one line.
  final String preview;

  /// When the last message was sent, as the list shows it.
  final String time;

  /// The avatar's fill.
  final Color color;

  /// The class of the conversation the row opens.
  final ChatKind kind;

  /// What the user may do in the chat.
  DemoChatRights get rights => _rights ?? DemoChatRights.forKind(kind);
  final DemoChatRights? _rights;
}
