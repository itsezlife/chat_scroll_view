import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatFilterWrite,
        ChatFilterWrite$Delete,
        ChatFilterWrite$Order,
        ChatFilterWrite$Pin,
        ChatFilterWrite$PinnedOrder,
        ChatFilterWrite$Save;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:content_model/content_model.dart'
    show
        CachedChatId,
        ChatDeletion,
        ChatFilter,
        ChatFilterKinds,
        ChatKind,
        ChatMute,
        ChatSummary,
        RichText;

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
  /// Commands calling [transport].
  const AccountCommands$Supabase(this._transport);

  final BackendTransport _transport;

  @override
  Future<AccountCommandOutcome>? chatState(String chatId, ChatAction action) {
    // A folder's order is put under the folder's id, not a chat's.
    if (action case ChatAction$PinnedOrder(:final folder, :final chats)) {
      final ids = [for (final chat in chats) ?_idOf(chat)];
      if (ids.length != chats.length) return null;
      return _call('reorder_pinned_chats', {
        'p_folder': folder.value,
        'p_chat_ids': ids,
      });
    }
    final chat = _idOf(chatId);
    if (chat == null) return null;
    Future<AccountCommandOutcome> settings(Map<String, Object?> settings) =>
        _call('update_chat_settings', {
          'p_chat_id': chat,
          'p_settings': settings,
        });
    return switch (action) {
      ChatAction$ReadMark(:final upTo) => _call('read_history', {
        'p_chat_id': chat,
        'p_max_id': upTo,
      }),
      ChatAction$MarkUnread(:final unread) => settings({
        'marked_unread': unread,
      }),
      ChatAction$Mute(:final mute) => settings({
        'muted_until': _mutedUntilOf(mute),
      }),
      ChatAction$Archive(:final archived) => settings({
        'folder': archived ? 1 : 0,
      }),
      ChatAction$PinChat(:final pinned) => _call('pin_chat', {
        'p_chat_id': chat,
        'p_pinned': pinned,
      }),
      ChatAction$DeleteChat(:final how) => _call('delete_chat', {
        'p_chat_id': chat,
        'p_how': _howOf(how),
      }),
      _ => null,
    };
  }

  /// A chat of another source is passed over in a saved filter, and refused
  /// where it is the one pinned.
  @override
  Future<AccountCommandOutcome> filter(ChatFilterWrite write) async =>
      switch (write) {
        ChatFilterWrite$Save(:final filter) => await _call('save_chat_filter', {
          'p_filter': _filterJson(filter),
        }),
        ChatFilterWrite$Delete(:final id) => await _call('delete_chat_filter', {
          'p_id': id.value,
        }),
        ChatFilterWrite$Order(:final ids) => await _call(
          'reorder_chat_filters',
          {
            'p_ids': [for (final id in ids) id.value],
          },
        ),
        ChatFilterWrite$Pin(:final id, :final chat, :final pinned) =>
          switch (_idOf(chat)) {
            final chatId? => await _call('pin_in_filter', {
              'p_filter': id.value,
              'p_chat_id': chatId,
              'p_pinned': pinned,
            }),
            null => _unknownChat,
          },
        ChatFilterWrite$PinnedOrder(:final id, :final chats) => await _call(
          'reorder_filter_pinned',
          {'p_filter': id.value, 'p_chat_ids': _ids(chats)},
        ),
      };

  @override
  Future<AccountCommandOutcome> contact(
    ChatSummary chat, {
    required bool contact,
  }) async => switch ((chat.kind, chat.peer)) {
    (ChatKind.direct, final peer?) => await _call(
      contact ? 'add_contact' : 'remove_contact',
      {'p_user_id': peer.value},
    ),
    _ => const AccountCommandOutcome.refused(AccountCommandOutcome.notDirect),
  };

  @override
  Future<AccountCommandOutcome> draft(String chatId, RichText? text) async =>
      switch (_idOf(chatId)) {
        final chat? => await _call('save_draft', {
          'p_chat_id': chat,
          'p_draft': switch (text) {
            final text? when text.plain.trim().isNotEmpty => {
              'text': text.plain,
            },
            _ => null,
          },
        }),
        null => _unknownChat,
      };

  static const AccountCommandOutcome _unknownChat =
      AccountCommandOutcome.refused(AccountCommandOutcome.unknownChat);

  // The app names every chat by its cache key (`backend.<id>`).
  static int? _idOf(String chat) =>
      BackendChatDataSource.chatIdOfCache(CachedChatId(chat));

  static int? _mutedUntilOf(ChatMute mute) => switch (mute.until) {
    final until? => until.millisecondsSinceEpoch ~/ 1000,
    null => null,
  };

  static String _howOf(ChatDeletion how) => switch (how) {
    ChatDeletion.forMe => 'for_me',
    ChatDeletion.forEveryone => 'for_everyone',
    ChatDeletion.leave => 'leave',
  };

  // The `p_filter` of [filter]: its wire shape.
  static Map<String, Object?> _filterJson(ChatFilter filter) => {
    'id': filter.id.value,
    'title': filter.title,
    'include_kinds': [
      for (final (kind, name) in _kindNames)
        if (filter.kinds.contains(kind)) name,
    ],
    'exclude_muted': filter.excludeMuted,
    'exclude_read': filter.excludeRead,
    'exclude_archived': filter.excludeArchived,
    'always': _ids(filter.always),
    'never': _ids(filter.never),
    'pinned': _ids(filter.pinned),
  };

  static const List<(ChatFilterKinds, String)> _kindNames = [
    (ChatFilterKinds.contacts, 'contacts'),
    (ChatFilterKinds.nonContacts, 'non_contacts'),
    (ChatFilterKinds.groups, 'groups'),
    (ChatFilterKinds.channels, 'channels'),
    (ChatFilterKinds.bots, 'bots'),
  ];

  static List<int> _ids(Iterable<CachedChatId> chats) => [
    for (final chat in chats) ?_idOf(chat),
  ];

  Future<AccountCommandOutcome> _call(
    String function,
    Map<String, Object?> params,
  ) async {
    try {
      await _transport.rpc(function, params);
      return const AccountCommandOutcome.done();
    } on BackendUnreachable {
      return const AccountCommandOutcome.unreachable();
    } on BackendRefused catch (refusal) {
      return AccountCommandOutcome.refused(refusal.slug);
    }
  }
}
