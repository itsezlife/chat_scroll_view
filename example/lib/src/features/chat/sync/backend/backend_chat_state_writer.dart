import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/chat_state_writer.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_reactions_adapter.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:content_model/content_model.dart' show ChatDeletion;

/// The backend's side of the chat list's commands and of reactions, as the signed-in user's
/// RPCs:
///
/// | Action | RPC |
/// | --- | --- |
/// | read mark | `read_history(p_chat_id, p_max_id)` |
/// | mark unread | `update_chat_settings(p_chat_id, { marked_unread })` |
/// | mute | `update_chat_settings(p_chat_id, { muted_until })` (Unix seconds, null unmuted) |
/// | archive | `update_chat_settings(p_chat_id, { folder })` (1 archive, 0 main) |
/// | pin chat | `pin_chat(p_chat_id, p_pinned)` |
/// | delete chat | `delete_chat(p_chat_id, p_how)` (`for_me`, `for_everyone`, `leave`) |
/// | pinned order | `reorder_pinned_chats(p_folder, p_chat_ids)` (the folder's pinned chats in order) |
/// | reactions | `set_message_reactions(p_chat_id, p_reactions, p_message_id or p_client_message_id)` (the whole set) |
/// | read reactions | `read_reactions(p_chat_id, p_message_ids)` |
/// | read all reactions | `read_all_reactions(p_chat_id)` |
///
/// A call that does not reach the server is unreachable (the action stays
/// pending); a refusal is rejected with the backend's slug, a reaction's
/// read by `BackendReactionsAdapter.denialOf`. A message's
/// delete is the chat source's, not this writer's.
final class BackendChatStateWriter implements ChatStateWriter {
  /// A writer calling [transport].
  const BackendChatStateWriter(this.transport);

  /// The signed-in user's calls.
  final BackendTransport transport;

  @override
  Future<ChatActionAnswer>? write(String chatId, ChatAction action) {
    // A folder's order is put under the folder's id, not a chat's.
    if (action case ChatAction$PinnedOrder(:final folder, :final chats)) {
      final ids = [for (final chat in chats) ?int.tryParse(chat)];
      if (ids.length != chats.length) return null;
      return _call('reorder_pinned_chats', {
        'p_folder': folder.value,
        'p_chat_ids': ids,
      });
    }
    final chat = int.tryParse(chatId);
    if (chat == null) return null;
    final call = switch (action) {
      ChatAction$ReadMark(:final upTo) => (
        'read_history',
        {'p_chat_id': chat, 'p_max_id': upTo},
      ),
      ChatAction$MarkUnread(:final unread) => (
        'update_chat_settings',
        {
          'p_chat_id': chat,
          'p_settings': {'marked_unread': unread},
        },
      ),
      ChatAction$Mute(:final mute) => (
        'update_chat_settings',
        {
          'p_chat_id': chat,
          'p_settings': {'muted_until': ChatSettingsJson.mutedUntilOf(mute)},
        },
      ),
      ChatAction$Archive(:final archived) => (
        'update_chat_settings',
        {
          'p_chat_id': chat,
          'p_settings': {'folder': archived ? 1 : 0},
        },
      ),
      ChatAction$PinChat(:final pinned) => (
        'pin_chat',
        {'p_chat_id': chat, 'p_pinned': pinned},
      ),
      ChatAction$DeleteChat(:final how) => (
        'delete_chat',
        {'p_chat_id': chat, 'p_how': howOf(how)},
      ),
      ChatAction$Reactions(:final message, :final reactions) => (
        'set_message_reactions',
        {
          'p_chat_id': chat,
          'p_reactions': [
            for (final reaction in reactions)
              BackendReactionsAdapter.textOf(reaction),
          ],
          ...switch (message) {
            EditTarget$Sent(:final serverMessageId) => {
              'p_message_id': serverMessageId,
            },
            EditTarget$Outgoing(:final clientMessageId) => {
              'p_client_message_id': clientMessageId,
            },
          },
        },
      ),
      ChatAction$ReadReactions(:final messages) => (
        'read_reactions',
        {'p_chat_id': chat, 'p_message_ids': messages.toList()..sort()},
      ),
      ChatAction$ReadAllReactions() => (
        'read_all_reactions',
        {'p_chat_id': chat},
      ),
      _ => null,
    };
    if (call == null) return null;
    return _call(call.$1, call.$2);
  }

  /// The `p_how` of [how].
  static String howOf(ChatDeletion how) => switch (how) {
    ChatDeletion.forMe => 'for_me',
    ChatDeletion.forEveryone => 'for_everyone',
    ChatDeletion.leave => 'leave',
  };

  Future<ChatActionAnswer> _call(
    String function,
    Map<String, Object?> params,
  ) async {
    try {
      await transport.rpc(function, params);
      return const ChatActionAnswer.applied();
    } on BackendUnreachable {
      return const ChatActionAnswer.unreachable();
    } on BackendRefused catch (refusal) {
      return ChatActionAnswer.rejected(refusal.slug);
    }
  }
}
