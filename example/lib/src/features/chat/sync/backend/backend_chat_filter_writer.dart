import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatFilterWrite,
        ChatFilterWrite$Delete,
        ChatFilterWrite$Order,
        ChatFilterWrite$Pin,
        ChatFilterWrite$PinnedOrder,
        ChatFilterWrite$Save;
import 'package:chat_scroll_view_example/src/features/chat/data/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:chat_scroll_view_example/src/features/chat_list/data/chat_filter_writer.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFilter, ChatFilterKinds;

/// The backend's side of the user's chat filters, as the signed-in user's
/// RPCs (`example/supabase/README.md`, "Chat filters and contacts"):
///
/// | Write | RPC |
/// | --- | --- |
/// | save | `save_chat_filter(p_filter)` (the whole filter) |
/// | delete | `delete_chat_filter(p_id)` |
/// | order | `reorder_chat_filters(p_ids)` |
/// | pin | `pin_in_filter(p_filter, p_chat_id, p_pinned)` |
/// | pinned order | `reorder_filter_pinned(p_filter, p_chat_ids)` |
///
/// A chat of another source than the backend's is passed over (a save) or
/// makes the write not applied (a pin). The answer comes back through the
/// account's log as a `filters` update.
final class BackendChatFilterWriter implements ChatFilterWriter {
  /// A writer calling [transport].
  const BackendChatFilterWriter(this.transport);

  /// The signed-in user's calls.
  final BackendTransport transport;

  @override
  Future<bool> write(ChatFilterWrite write) {
    final call = switch (write) {
      ChatFilterWrite$Save(:final filter) => (
        'save_chat_filter',
        <String, Object?>{'p_filter': filterJson(filter)},
      ),
      ChatFilterWrite$Delete(:final id) => (
        'delete_chat_filter',
        <String, Object?>{'p_id': id.value},
      ),
      ChatFilterWrite$Order(:final ids) => (
        'reorder_chat_filters',
        <String, Object?>{
          'p_ids': [for (final id in ids) id.value],
        },
      ),
      ChatFilterWrite$Pin(:final id, :final chat, :final pinned) =>
        switch (BackendChatDataSource.chatIdOfCache(chat)) {
          final chatId? => (
            'pin_in_filter',
            <String, Object?>{
              'p_filter': id.value,
              'p_chat_id': chatId,
              'p_pinned': pinned,
            },
          ),
          null => null,
        },
      ChatFilterWrite$PinnedOrder(:final id, :final chats) => (
        'reorder_filter_pinned',
        <String, Object?>{'p_filter': id.value, 'p_chat_ids': _ids(chats)},
      ),
    };
    if (call == null) return Future.value(false);
    return _call(call.$1, call.$2);
  }

  /// The `p_filter` of [filter]: its wire shape.
  static Map<String, Object?> filterJson(ChatFilter filter) => {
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
    for (final chat in chats) ?BackendChatDataSource.chatIdOfCache(chat),
  ];

  Future<bool> _call(String function, Map<String, Object?> params) async {
    try {
      await transport.rpc(function, params);
      return true;
    } on BackendUnreachable {
      return false;
    } on BackendRefused {
      return false;
    }
  }
}
