import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_settings_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_sync_dto.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';

/// The domain as the backend's requests name it: `BackendAdapter` the other
/// way.
abstract final class BackendRequestAdapter {
  /// The backend's id of [chat], which must be a chat of the backend's.
  static int chatIdOf(CachedChatId chat) =>
      ChatId.ofAccount(chat).backendId ??
      (throw ArgumentError.value(chat, 'chat', 'is not a backend chat'));

  /// The backend's ids of [chats], in order; another source's chat is passed
  /// over.
  static List<int> chatIdsOf(Iterable<CachedChatId> chats) => [
    for (final chat in chats) ?ChatId.ofAccount(chat).backendId,
  ];

  /// A chat filter; another source's chat in it is passed over.
  static BackendChatFilterDto filterOf(ChatFilter filter) =>
      BackendChatFilterDto(
        id: filter.id.value,
        title: filter.title,
        includeKinds: [
          for (final (kind, dto) in _kinds)
            if (filter.kinds.contains(kind)) dto,
        ],
        excludeMuted: filter.excludeMuted,
        excludeRead: filter.excludeRead,
        excludeArchived: filter.excludeArchived,
        always: chatIdsOf(filter.always),
        never: chatIdsOf(filter.never),
        pinned: chatIdsOf(filter.pinned),
      );

  static const List<(ChatFilterKinds, BackendChatFilterKind)> _kinds = [
    (ChatFilterKinds.contacts, BackendChatFilterKind.contacts),
    (ChatFilterKinds.nonContacts, BackendChatFilterKind.nonContacts),
    (ChatFilterKinds.groups, BackendChatFilterKind.groups),
    (ChatFilterKinds.channels, BackendChatFilterKind.channels),
    (ChatFilterKinds.bots, BackendChatFilterKind.bots),
  ];

  /// A chat's mark unread.
  static BackendChatSettingsDto markedUnreadOf({required bool unread}) =>
      BackendChatSettingsDto.markedUnread(markedUnread: unread);

  /// A chat's mute.
  static BackendChatSettingsDto muteOf(ChatMute mute) =>
      BackendChatSettingsDto.mutedUntil(mutedUntil: mutedUntilOf(mute));

  /// A chat's folder.
  static BackendChatSettingsDto folderOf(ChatFolder folder) =>
      BackendChatSettingsDto.folder(folder: folder.value);

  /// A mute's end in Unix seconds; null for none.
  static int? mutedUntilOf(ChatMute mute) => switch (mute.until) {
    final until? => until.millisecondsSinceEpoch ~/ 1000,
    null => null,
  };

  /// How a chat is deleted.
  static String deletionOf(ChatDeletion how) => switch (how) {
    ChatDeletion.forMe => 'for_me',
    ChatDeletion.forEveryone => 'for_everyone',
    ChatDeletion.leave => 'leave',
  };

  /// A kind of chat, as the notification settings name it.
  static String notifyKindOf(ChatKind kind) => switch (kind) {
    ChatKind.direct => 'direct',
    ChatKind.group => 'group',
    ChatKind.channel => 'channel',
  };
}
