import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatFilterWrite,
        ChatFilterWrite$Delete,
        ChatFilterWrite$Order,
        ChatFilterWrite$Pin,
        ChatFilterWrite$PinnedOrder,
        ChatFilterWrite$Save;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFolder, ChatKind, ChatSummary, RichText;

/// The account's commands on the backend, as the signed-in user's RPCs
/// (`example/supabase/README.md`):
///
/// | Command | RPC |
/// | --- | --- |
/// | read mark | `read_history(p_chat_id, p_max_id)` |
/// | mark unread | `update_chat_settings(p_chat_id, { marked_unread })` |
/// | mute | `update_chat_settings(p_chat_id, { muted_until })` (Unix seconds, null unmuted) |
/// | archive | `update_chat_settings(p_chat_id, { folder })` (1 archive, 0 main) |
/// | pin chat | `pin_chat(p_chat_id, p_pinned)` |
/// | delete chat | `delete_chat(p_chat_id, p_how)` (`for_me`, `for_everyone`, `leave`) |
/// | pinned order | `reorder_pinned_chats(p_folder, p_chat_ids)` (the folder's pinned chats in order) |
/// | filter saved | `save_chat_filter(p_filter)` (the whole filter) |
/// | filter deleted | `delete_chat_filter(p_id)` |
/// | filters' order | `reorder_chat_filters(p_ids)` |
/// | pin in a filter | `pin_in_filter(p_filter, p_chat_id, p_pinned)` |
/// | a filter's pinned order | `reorder_filter_pinned(p_filter, p_chat_ids)` |
/// | contact | `add_contact(p_user_id)`, `remove_contact(p_user_id)`, by the direct chat's other user |
/// | draft | `save_draft(p_chat_id, { text })` (null clears it), without its formatting: the backend's drafts are plain text |
///
/// A refusal carries the backend's slug. A message's delete is the chat
/// source's, not the account's.
final class AccountCommands$Supabase implements AccountCommands {
  /// The commands [_client] sends.
  const AccountCommands$Supabase(this._client);

  final BackendClient _client;

  @override
  Future<AccountCommandOutcome>? chatState(ChatId chatId, ChatAction action) {
    // A folder's order is put under the folder's id, not a chat's.
    if (action case ChatAction$PinnedOrder(:final folder, :final chats)) {
      final ids = BackendRequestAdapter.chatIdsOf(chats.map(CachedChatId.new));
      if (ids.length != chats.length) return null;
      return _outcomeOf(_client.reorderPinnedChats(folder.value, ids));
    }
    final chat = _idOf(chatId);
    if (chat == null) return null;
    final call = switch (action) {
      ChatAction$ReadMark(:final upTo) => _client.readHistory(
        chat,
        maxId: upTo,
      ),
      ChatAction$MarkUnread(:final unread) => _client.updateChatSettings(
        chat,
        BackendRequestAdapter.markedUnreadOf(unread: unread),
      ),
      ChatAction$Mute(:final mute) => _client.updateChatSettings(
        chat,
        BackendRequestAdapter.muteOf(mute),
      ),
      ChatAction$Archive(:final archived) => _client.updateChatSettings(
        chat,
        BackendRequestAdapter.folderOf(
          archived ? ChatFolder.archive : ChatFolder.main,
        ),
      ),
      ChatAction$PinChat(:final pinned) => _client.pinChat(
        chat,
        pinned: pinned,
      ),
      ChatAction$DeleteChat(:final how) => _client.deleteChat(
        chat,
        how: BackendRequestAdapter.deletionOf(how),
      ),
      _ => null,
    };
    return call == null ? null : _outcomeOf(call);
  }

  /// A chat of another source is passed over in a saved filter, and refused
  /// where it is the one pinned.
  @override
  Future<AccountCommandOutcome> filter(ChatFilterWrite write) async =>
      switch (write) {
        ChatFilterWrite$Save(:final filter) => await _outcomeOf(
          _client.saveChatFilter(BackendRequestAdapter.filterOf(filter)),
        ),
        ChatFilterWrite$Delete(:final id) => await _outcomeOf(
          _client.deleteChatFilter(id.value),
        ),
        ChatFilterWrite$Order(:final ids) => await _outcomeOf(
          _client.reorderChatFilters([for (final id in ids) id.value]),
        ),
        ChatFilterWrite$Pin(:final id, :final chat, :final pinned) =>
          switch (ChatId.ofAccount(chat).backendId) {
            final chatId? => await _outcomeOf(
              _client.pinInFilter(id.value, chatId, pinned: pinned),
            ),
            null => _unknownChat,
          },
        ChatFilterWrite$PinnedOrder(:final id, :final chats) =>
          await _outcomeOf(
            _client.reorderFilterPinned(
              id.value,
              BackendRequestAdapter.chatIdsOf(chats),
            ),
          ),
      };

  @override
  Future<AccountCommandOutcome> contact(
    ChatSummary chat, {
    required bool contact,
  }) async => switch ((chat.kind, chat.peer)) {
    (ChatKind.direct, final peer?) => await _outcomeOf(
      _client.setContact(peer.value, contact: contact),
    ),
    _ => const AccountCommandOutcome.refused(AccountCommandOutcome.notDirect),
  };

  @override
  Future<AccountCommandOutcome> draft(ChatId chatId, RichText? text) async =>
      switch (_idOf(chatId)) {
        final chat? => await _outcomeOf(
          _client.saveDraft(chat, switch (text?.plain) {
            final plain? when plain.trim().isNotEmpty => plain,
            _ => null,
          }),
        ),
        null => _unknownChat,
      };

  // The backend counts no reactions.
  @override
  Future<AccountCommandOutcome> reactionsSeen(ChatId chatId) async =>
      const AccountCommandOutcome.done();

  static const AccountCommandOutcome _unknownChat =
      AccountCommandOutcome.refused(AccountCommandOutcome.unknownChat);

  // The app names every chat by its cache key.
  static int? _idOf(ChatId chat) => chat.backendId;

  static Future<AccountCommandOutcome> _outcomeOf(Future<void> call) async {
    try {
      await call;
      return const AccountCommandOutcome.done();
    } on BackendFailure catch (failure) {
      return switch (failure) {
        BackendFailure$Unreachable() =>
          const AccountCommandOutcome.unreachable(),
        BackendFailure$Refused(:final slug) => AccountCommandOutcome.refused(
          slug,
        ),
      };
    }
  }
}
