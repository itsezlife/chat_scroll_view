import 'package:content_model/content_model.dart'
    show ChatFilter, ChatFilterId, ChatFilters, ChatFolder, ChatSummary;
import 'package:meta/meta.dart';

/// What one chat list shows: a folder (the main list or the archive) or one
/// of the user's chat filters (a folder tab in the UI).
///
/// A chat is in one [ChatFolder] but in many filters at once, so a filter
/// is not a folder number: it is its own variant.
@immutable
sealed class ChatListScope {
  const ChatListScope._();

  /// The chats filed in [folder], in their order.
  const factory ChatListScope.folder(ChatFolder folder) = ChatListScope$Folder;

  /// The chats the filter [id] includes, in its own order
  /// ([ChatFilter.select]).
  const factory ChatListScope.filter(ChatFilterId id) = ChatListScope$Filter;

  /// The main list ("All chats").
  static const ChatListScope main = ChatListScope$Folder(ChatFolder.main);

  /// The archive.
  static const ChatListScope archive = ChatListScope$Folder(ChatFolder.archive);

  /// The chats of [chats] (every chat, in [ChatSummary.order]) this scope
  /// shows, in its order. A filter's chats carry the filter's own pinned
  /// ranks in place of the main list's ([ChatSummary.pinnedRank] is the
  /// place among its pins, null for the others), so a row, a pin form and
  /// a lift read the scope's pins as they read a folder's. A filter
  /// [filters] does not hold shows nothing.
  List<ChatSummary> select(List<ChatSummary> chats, ChatFilters filters);
}

/// See [ChatListScope.folder].
final class ChatListScope$Folder extends ChatListScope {
  /// See [ChatListScope.folder].
  const ChatListScope$Folder(this.folder) : super._();

  /// The folder.
  final ChatFolder folder;

  @override
  List<ChatSummary> select(List<ChatSummary> chats, ChatFilters filters) => [
    for (final chat in chats)
      if (chat.folder == folder) chat,
  ];

  @override
  bool operator ==(Object other) =>
      other is ChatListScope$Folder && other.folder == folder;

  @override
  int get hashCode => Object.hash(ChatListScope$Folder, folder);

  @override
  String toString() => 'ChatListScope.folder(${folder.value})';
}

/// See [ChatListScope.filter].
final class ChatListScope$Filter extends ChatListScope {
  /// See [ChatListScope.filter].
  const ChatListScope$Filter(this.id) : super._();

  /// The filter's id.
  final ChatFilterId id;

  @override
  List<ChatSummary> select(List<ChatSummary> chats, ChatFilters filters) {
    final filter = filters.byId(id);
    if (filter == null) return const [];
    final rank = {for (final (i, chat) in filter.pinned.indexed) chat: i};
    return [
      for (final chat in filter.select(chats))
        if (chat.pinnedRank == rank[chat.chat])
          chat
        else
          chat.copyWith(pinnedRank: () => rank[chat.chat]),
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is ChatListScope$Filter && other.id == id;

  @override
  int get hashCode => Object.hash(ChatListScope$Filter, id);

  @override
  String toString() => 'ChatListScope.filter(${id.value})';
}

/// How many chats a scope's tab counts: unread **chats**, not messages.
///
/// A chat is unread when it has unread messages, an unread mention, or the
/// user's own unread mark.
///
/// | Scope | Counts the unread chats |
/// | --- | --- |
/// | the main list ("All chats") | filed in the main list (archived ones left out), a muted one only with an unread mention or when [countMuted] |
/// | the archive | filed in the archive, muted or not |
/// | a filter | it includes, muted or not (a filter that leaves muted chats out has kept only those with a mention) |
///
/// Pure: the strip's counters and a host's own read the same rule.
@immutable
final class ChatFilterCounter {
  /// A counter; [countMuted] counts muted chats on "All chats" too (the
  /// user's setting, off by default).
  const ChatFilterCounter({this.countMuted = false});

  /// Whether "All chats" counts its muted chats.
  final bool countMuted;

  /// Whether [chat] is unread.
  static bool isUnread(ChatSummary chat) =>
      chat.unreadCount > 0 || chat.unreadMentions > 0 || chat.markedUnread;

  /// The unread chats [scope] counts among [chats] (every chat), with the
  /// user's [filters].
  int count(
    ChatListScope scope,
    Iterable<ChatSummary> chats, {
    ChatFilters filters = ChatFilters.empty,
  }) {
    switch (scope) {
      case ChatListScope$Folder(folder: ChatFolder.main):
        return chats
            .where(
              (chat) =>
                  chat.folder == ChatFolder.main &&
                  isUnread(chat) &&
                  (!chat.muted || countMuted || chat.unreadMentions > 0),
            )
            .length;
      case ChatListScope$Folder(:final folder):
        return chats
            .where((chat) => chat.folder == folder && isUnread(chat))
            .length;
      case ChatListScope$Filter(:final id):
        final filter = filters.byId(id);
        if (filter == null) return 0;
        return chats
            .where((chat) => isUnread(chat) && filter.includes(chat))
            .length;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ChatFilterCounter && other.countMuted == countMuted;

  @override
  int get hashCode => countMuted.hashCode;

  @override
  String toString() => 'ChatFilterCounter(countMuted: $countMuted)';
}
