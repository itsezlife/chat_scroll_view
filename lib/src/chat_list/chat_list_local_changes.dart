import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFolder, ChatSummary;
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:meta/meta.dart';

/// Which part of a chat's summary a [ChatListLocalChange] sets: one change
/// of each per chat, the newest winning.
enum ChatListLocalSlot {
  /// Read or marked unread.
  read,

  /// Pinned or not.
  pin,

  /// Muted or not.
  mute,

  /// The folder.
  folder,

  /// Gone from the list.
  presence,
}

/// One change the user made to a chat of the list that the server has not
/// confirmed yet, shown over the server's summary.
@immutable
sealed class ChatListLocalChange {
  const ChatListLocalChange._();

  /// Read: nothing unread, no mention, not marked unread.
  const factory ChatListLocalChange.read() = ChatListLocalChange$Read;

  /// Marked unread by hand.
  const factory ChatListLocalChange.markedUnread() =
      ChatListLocalChange$MarkedUnread;

  /// Pinned on top of the pinned chats, or unpinned.
  const factory ChatListLocalChange.pinned({required bool pinned}) =
      ChatListLocalChange$Pinned;

  /// Muted, or not.
  const factory ChatListLocalChange.muted({required bool muted}) =
      ChatListLocalChange$Muted;

  /// In [folder].
  const factory ChatListLocalChange.folder(ChatFolder folder) =
      ChatListLocalChange$Folder;

  /// Gone from the list (deleted, left).
  const factory ChatListLocalChange.removed() = ChatListLocalChange$Removed;

  /// The part of the summary it sets.
  ChatListLocalSlot get slot;

  /// Whether [summary] (the server's; null for none) shows it already.
  bool agrees(ChatSummary? summary);
}

/// See [ChatListLocalChange.read].
final class ChatListLocalChange$Read extends ChatListLocalChange {
  /// See [ChatListLocalChange.read].
  const ChatListLocalChange$Read() : super._();

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.read;

  @override
  bool agrees(ChatSummary? summary) =>
      summary != null && summary.unreadCount == 0 && !summary.markedUnread;

  @override
  bool operator ==(Object other) => other is ChatListLocalChange$Read;

  @override
  int get hashCode => (ChatListLocalChange$Read).hashCode;

  @override
  String toString() => 'ChatListLocalChange.read';
}

/// See [ChatListLocalChange.markedUnread].
final class ChatListLocalChange$MarkedUnread extends ChatListLocalChange {
  /// See [ChatListLocalChange.markedUnread].
  const ChatListLocalChange$MarkedUnread() : super._();

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.read;

  @override
  bool agrees(ChatSummary? summary) => summary?.markedUnread ?? false;

  @override
  bool operator ==(Object other) => other is ChatListLocalChange$MarkedUnread;

  @override
  int get hashCode => (ChatListLocalChange$MarkedUnread).hashCode;

  @override
  String toString() => 'ChatListLocalChange.markedUnread';
}

/// See [ChatListLocalChange.pinned].
final class ChatListLocalChange$Pinned extends ChatListLocalChange {
  /// See [ChatListLocalChange.pinned].
  const ChatListLocalChange$Pinned({required this.pinned}) : super._();

  /// Whether the chat is pinned.
  final bool pinned;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.pin;

  @override
  bool agrees(ChatSummary? summary) =>
      summary != null && (summary.pinnedRank != null) == pinned;

  @override
  bool operator ==(Object other) =>
      other is ChatListLocalChange$Pinned && other.pinned == pinned;

  @override
  int get hashCode => Object.hash(ChatListLocalChange$Pinned, pinned);

  @override
  String toString() => 'ChatListLocalChange.pinned($pinned)';
}

/// See [ChatListLocalChange.muted].
final class ChatListLocalChange$Muted extends ChatListLocalChange {
  /// See [ChatListLocalChange.muted].
  const ChatListLocalChange$Muted({required this.muted}) : super._();

  /// Whether the chat is muted.
  final bool muted;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.mute;

  @override
  bool agrees(ChatSummary? summary) => summary?.muted == muted;

  @override
  bool operator ==(Object other) =>
      other is ChatListLocalChange$Muted && other.muted == muted;

  @override
  int get hashCode => Object.hash(ChatListLocalChange$Muted, muted);

  @override
  String toString() => 'ChatListLocalChange.muted($muted)';
}

/// See [ChatListLocalChange.folder].
final class ChatListLocalChange$Folder extends ChatListLocalChange {
  /// See [ChatListLocalChange.folder].
  const ChatListLocalChange$Folder(this.folder) : super._();

  /// The folder.
  final ChatFolder folder;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.folder;

  @override
  bool agrees(ChatSummary? summary) => summary?.folder == folder;

  @override
  bool operator ==(Object other) =>
      other is ChatListLocalChange$Folder && other.folder == folder;

  @override
  int get hashCode => Object.hash(ChatListLocalChange$Folder, folder);

  @override
  String toString() => 'ChatListLocalChange.folder($folder)';
}

/// See [ChatListLocalChange.removed].
final class ChatListLocalChange$Removed extends ChatListLocalChange {
  /// See [ChatListLocalChange.removed].
  const ChatListLocalChange$Removed() : super._();

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.presence;

  @override
  bool agrees(ChatSummary? summary) => summary == null;

  @override
  bool operator ==(Object other) => other is ChatListLocalChange$Removed;

  @override
  int get hashCode => (ChatListLocalChange$Removed).hashCode;

  @override
  String toString() => 'ChatListLocalChange.removed';
}

/// The user's changes to the chat list that the server has not confirmed,
/// shown over the server's summaries at once (the optimistic patch). The
/// chat list's counterpart of a chat's pending deletes hiding their rows.
///
/// The host [put]s a change when the user makes it and [settle]s it when
/// the server answers; a `SyncChatListDataSource` given these changes
/// shows [apply] of the server's list.
///
/// | Trigger | Change |
/// | --- | --- |
/// | [put] | shown over the server's summary from now on; a change of the same chat and [ChatListLocalSlot] before it is replaced |
/// | [settle], applied, the server's summary agrees already | gone: the server's summary shows it |
/// | [settle], applied, not yet | kept until the server's summary of the chat next changes (the log bringing the change, or a newer one from elsewhere) |
/// | [settle], not applied (refused, dropped) | gone: the server's summary shows again |
/// | [withdraw] | gone at once (an undo before anything was sent) |
///
/// A pinned chat goes on top of the server's pinned ones, the newest pin
/// first. Notifies its listeners on every change of what [apply] answers.
final class ChatListLocalChanges extends ChangeNotifier {
  final Map<(CachedChatId, ChatListLocalSlot), _Entry> _$entries = {};
  Map<CachedChatId, ChatSummary> _$server = const {};
  int _$sequence = 0;

  /// Whether no change is pending.
  bool get isEmpty => _$entries.isEmpty;

  /// The pending change of [chat] in [slot], or null.
  ChatListLocalChange? changeOf(CachedChatId chat, ChatListLocalSlot slot) =>
      _$entries[(chat, slot)]?.change;

  /// Shows [change] of [chat] from now on.
  void put(CachedChatId chat, ChatListLocalChange change) {
    _$entries[(chat, change.slot)] = _Entry(change, _$sequence++);
    notifyListeners();
  }

  /// The server answered [chat]'s change in [slot]: [applied], or refused
  /// (or dropped). See the class table.
  void settle(
    CachedChatId chat,
    ChatListLocalSlot slot, {
    required bool applied,
  }) {
    final key = (chat, slot);
    final entry = _$entries[key];
    if (entry == null) return;
    if (!applied || entry.change.agrees(_$server[chat])) {
      _$entries.remove(key);
      notifyListeners();
      return;
    }
    entry.settledOver = _$server[chat] ?? _absent;
  }

  /// Takes [chat]'s change in [slot] back at once.
  void withdraw(CachedChatId chat, ChatListLocalSlot slot) {
    if (_$entries.remove((chat, slot)) != null) notifyListeners();
  }

  /// [server]'s chats with the pending changes over them, in the server's
  /// order before the caller sorts them. Remembers [server] for [settle],
  /// and lets go of the settled changes the server's summaries moved past.
  List<ChatSummary> apply(Iterable<ChatSummary> server) {
    final byChat = {for (final summary in server) summary.chat: summary};
    _$server = byChat;
    _$entries.removeWhere((key, entry) {
      final settled = entry.settledOver;
      if (settled == null) return false;
      final now = byChat[key.$1];
      return entry.change.agrees(now) || settled != (now ?? _absent);
    });
    var topRank = 0;
    for (final summary in byChat.values) {
      if (summary.pinnedRank case final rank? when rank < topRank) {
        topRank = rank;
      }
    }
    final pins = [
      for (final MapEntry(:key, :value) in _$entries.entries)
        if ((key.$2, value.change) case (
          ChatListLocalSlot.pin,
          ChatListLocalChange$Pinned(pinned: true),
        ))
          (key.$1, value.sequence),
      // Oldest first: each later pin takes a lower rank, so the newest is on
      // top.
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    final rankOf = {
      for (final (index, (chat, _)) in pins.indexed) chat: topRank - 1 - index,
    };
    return [for (final summary in byChat.values) ?_changed(summary, rankOf)];
  }

  ChatSummary? _changed(ChatSummary summary, Map<CachedChatId, int> rankOf) {
    var result = summary;
    for (final slot in ChatListLocalSlot.values) {
      final change = _$entries[(summary.chat, slot)]?.change;
      switch (change) {
        case null:
          break;
        case ChatListLocalChange$Removed():
          return null;
        case ChatListLocalChange$Read():
          final top = result.topMessage?.id ?? 0;
          result = result.copyWith(
            unreadCount: 0,
            unreadMentions: 0,
            unreadReactions: 0,
            markedUnread: false,
            readInboxMaxId: top > result.readInboxMaxId
                ? top
                : result.readInboxMaxId,
          );
        case ChatListLocalChange$MarkedUnread():
          result = result.copyWith(markedUnread: true);
        case ChatListLocalChange$Pinned(:final pinned):
          result = result.copyWith(
            pinnedRank: () => pinned ? rankOf[summary.chat] : null,
          );
        case ChatListLocalChange$Muted(:final muted):
          result = result.copyWith(muted: muted);
        case ChatListLocalChange$Folder(:final folder):
          result = result.copyWith(folder: folder);
      }
    }
    return result;
  }

  // The server's "no summary" a settled removal was seen over.
  static final ChatSummary _absent = ChatSummary(
    chat: const CachedChatId(''),
    title: '',
  );
}

final class _Entry {
  _Entry(this.change, this.sequence);

  final ChatListLocalChange change;
  final int sequence;

  /// The server's summary when the change was applied, or null while it
  /// is not settled.
  ChatSummary? settledOver;
}
