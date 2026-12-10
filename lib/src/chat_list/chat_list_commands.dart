import 'package:chat_scroll_view/src/chat_list/chat_list_actions.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_data_source.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_local_changes.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatDeletion, ChatFolder, ChatMute, ChatSummary;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:meta/meta.dart';

/// What a [ChatListCommands] call did.
@immutable
sealed class ChatListCommandResult {
  const ChatListCommandResult._();

  /// Done: shown at once, on its way to the server.
  const factory ChatListCommandResult.done() = ChatListCommandResult$Done;

  /// Refused: pinning would pass the folder's [limit] of pinned chats.
  /// Nothing changed.
  const factory ChatListCommandResult.pinLimit(int limit) =
      ChatListCommandResult$PinLimit;
}

/// See [ChatListCommandResult.done].
final class ChatListCommandResult$Done extends ChatListCommandResult {
  /// See [ChatListCommandResult.done].
  const ChatListCommandResult$Done() : super._();

  @override
  bool operator ==(Object other) => other is ChatListCommandResult$Done;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'ChatListCommandResult.done';
}

/// See [ChatListCommandResult.pinLimit].
final class ChatListCommandResult$PinLimit extends ChatListCommandResult {
  /// See [ChatListCommandResult.pinLimit].
  const ChatListCommandResult$PinLimit(this.limit) : super._();

  /// The folder's most pinned chats.
  final int limit;

  @override
  bool operator ==(Object other) =>
      other is ChatListCommandResult$PinLimit && other.limit == limit;

  @override
  int get hashCode => limit;

  @override
  String toString() => 'ChatListCommandResult.pinLimit($limit)';
}

/// A chat taken out of the list by [ChatListCommands.deleteChat], waiting
/// for the caller's undo window: [commit] sends the delete, [undo] brings
/// the chat back. The first of them wins; a later call does nothing.
final class ChatListDeletion {
  /// A deletion that [onCommit]s or [onUndo]es once.
  ChatListDeletion({
    required this.chat,
    required this.how,
    required void Function() onCommit,
    required void Function() onUndo,
  }) : _onCommit = onCommit,
       _onUndo = onUndo;

  /// The chat.
  final CachedChatId chat;

  /// What goes.
  final ChatDeletion how;

  final void Function() _onCommit;
  final void Function() _onUndo;
  bool _$done = false;

  /// Whether [commit] or [undo] ran.
  bool get isDone => _$done;

  /// Sends the delete.
  void commit() {
    if (_$done) return;
    _$done = true;
    _onCommit();
  }

  /// Brings the chat back; nothing was sent.
  void undo() {
    if (_$done) return;
    _$done = true;
    _onUndo();
  }
}

/// The chat list's commands: what the user does to whole chats (from the
/// selection's header, or a chat preview's menu). The host implements
/// them over its backend; the chat list's data source and controller never
/// write the account (ADR 055, "Commands"): a change comes back through
/// the account's log.
///
/// Every command applies at once (the list shows it before the server has
/// it) and is called with the controller's `selected` chats or one chat.
///
/// | Command | Shown at once | Refused |
/// | --- | --- | --- |
/// | [markRead] | nothing unread, not marked unread | — |
/// | [markUnread] | marked unread | — |
/// | [setPinned] | pinned on top, or unpinned | [ChatListCommandResult.pinLimit] when pinning passes the folder's limit (nothing pinned) |
/// | [setMuted] | muted, or not | — |
/// | [setArchived] | in the archive, or back in the main list | — |
/// | [deleteChat] | gone from the list; [ChatListDeletion.undo] brings it back | — |
/// | [reorderPinned] | the folder's pinned chats in the order given | — |
abstract interface class ChatListCommands {
  /// Marks [chats] read.
  ChatListCommandResult markRead(Iterable<CachedChatId> chats);

  /// Marks [chats] unread.
  ChatListCommandResult markUnread(Iterable<CachedChatId> chats);

  /// Pins [chats] (all or none) or unpins them.
  ChatListCommandResult setPinned(
    Iterable<CachedChatId> chats, {
    required bool pinned,
  });

  /// Sets [chats]' notifications to [mute].
  ChatListCommandResult setMuted(Iterable<CachedChatId> chats, ChatMute mute);

  /// Moves [chats] to the archive, or back.
  ChatListCommandResult setArchived(
    Iterable<CachedChatId> chats, {
    required bool archived,
  });

  /// Takes [chat] out of the list as [how] says; the caller commits it
  /// after its undo window, or undoes it.
  ChatListDeletion deleteChat(CachedChatId chat, ChatDeletion how);

  /// Takes [chat]'s manual unread mark off, without reading anything: the
  /// chat was opened.
  void clearUnreadMark(CachedChatId chat);

  /// Puts the pinned chats of [chats]' folder in the order of [chats] (a
  /// pinned chat moved by hand).
  ChatListCommandResult reorderPinned(List<CachedChatId> chats);
}

/// One change of a chat the server is told of by an
/// [OptimisticChatListCommands]' writer.
@immutable
sealed class ChatListWrite {
  const ChatListWrite._();

  /// Read up to the message [upTo] (the top one).
  const factory ChatListWrite.readUpTo(int upTo) = ChatListWrite$ReadUpTo;

  /// The manual unread mark set ([marked]) or taken off.
  const factory ChatListWrite.unreadMark({required bool marked}) =
      ChatListWrite$UnreadMark;

  /// Pinned or unpinned.
  const factory ChatListWrite.pinned({required bool pinned}) =
      ChatListWrite$Pinned;

  /// Notifications as [mute] sets them.
  const factory ChatListWrite.mute(ChatMute mute) = ChatListWrite$Mute;

  /// In the archive or not.
  const factory ChatListWrite.archived({required bool archived}) =
      ChatListWrite$Archived;

  /// Deleted as [how] says.
  const factory ChatListWrite.delete(ChatDeletion how) = ChatListWrite$Delete;

  /// The local change's slot the server's answer settles.
  ChatListLocalSlot get slot;
}

/// See [ChatListWrite.readUpTo].
final class ChatListWrite$ReadUpTo extends ChatListWrite {
  /// See [ChatListWrite.readUpTo].
  const ChatListWrite$ReadUpTo(this.upTo) : super._();

  /// The message read up to.
  final int upTo;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.read;

  @override
  bool operator ==(Object other) =>
      other is ChatListWrite$ReadUpTo && other.upTo == upTo;

  @override
  int get hashCode => Object.hash(ChatListWrite$ReadUpTo, upTo);

  @override
  String toString() => 'ChatListWrite.readUpTo($upTo)';
}

/// See [ChatListWrite.unreadMark].
final class ChatListWrite$UnreadMark extends ChatListWrite {
  /// See [ChatListWrite.unreadMark].
  const ChatListWrite$UnreadMark({required this.marked}) : super._();

  /// Whether the mark is set.
  final bool marked;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.read;

  @override
  bool operator ==(Object other) =>
      other is ChatListWrite$UnreadMark && other.marked == marked;

  @override
  int get hashCode => Object.hash(ChatListWrite$UnreadMark, marked);

  @override
  String toString() => 'ChatListWrite.unreadMark($marked)';
}

/// See [ChatListWrite.pinned].
final class ChatListWrite$Pinned extends ChatListWrite {
  /// See [ChatListWrite.pinned].
  const ChatListWrite$Pinned({required this.pinned}) : super._();

  /// Whether the chat is pinned.
  final bool pinned;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.pin;

  @override
  bool operator ==(Object other) =>
      other is ChatListWrite$Pinned && other.pinned == pinned;

  @override
  int get hashCode => Object.hash(ChatListWrite$Pinned, pinned);

  @override
  String toString() => 'ChatListWrite.pinned($pinned)';
}

/// See [ChatListWrite.mute].
final class ChatListWrite$Mute extends ChatListWrite {
  /// See [ChatListWrite.mute].
  const ChatListWrite$Mute(this.mute) : super._();

  /// The notifications.
  final ChatMute mute;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.mute;

  @override
  bool operator ==(Object other) =>
      other is ChatListWrite$Mute && other.mute == mute;

  @override
  int get hashCode => Object.hash(ChatListWrite$Mute, mute);

  @override
  String toString() => 'ChatListWrite.mute($mute)';
}

/// See [ChatListWrite.archived].
final class ChatListWrite$Archived extends ChatListWrite {
  /// See [ChatListWrite.archived].
  const ChatListWrite$Archived({required this.archived}) : super._();

  /// Whether the chat is in the archive.
  final bool archived;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.folder;

  @override
  bool operator ==(Object other) =>
      other is ChatListWrite$Archived && other.archived == archived;

  @override
  int get hashCode => Object.hash(ChatListWrite$Archived, archived);

  @override
  String toString() => 'ChatListWrite.archived($archived)';
}

/// See [ChatListWrite.delete].
final class ChatListWrite$Delete extends ChatListWrite {
  /// See [ChatListWrite.delete].
  const ChatListWrite$Delete(this.how) : super._();

  /// What goes.
  final ChatDeletion how;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.presence;

  @override
  bool operator ==(Object other) =>
      other is ChatListWrite$Delete && other.how == how;

  @override
  int get hashCode => Object.hash(ChatListWrite$Delete, how);

  @override
  String toString() => 'ChatListWrite.delete(${how.name})';
}

/// [ChatListCommands] over a host's writer: each command checks the
/// account's rules ([policy]), puts its change on [local] (shown over the
/// server's list at once) and hands one [ChatListWrite] per chat that
/// changes to [write], the host's way to the server (an action log that
/// keeps it across a lost connection and a restart). The host settles each
/// write's change on [local] (`ChatListLocalChanges.settle`, by
/// [ChatListWrite.slot]) when its server answers.
///
/// The summaries are [data]'s (the list as shown, local changes included).
/// A chat [data] does not hold is skipped. A command that changes nothing
/// for a chat (pinning a pinned one, reading a read one) writes nothing for
/// it.
///
/// | Command | Writes per chat |
/// | --- | --- |
/// | [markRead] | [ChatListWrite.readUpTo] its top message when it has unread ones; [ChatListWrite.unreadMark] off when it is marked |
/// | [markUnread] | [ChatListWrite.unreadMark] on |
/// | [setPinned] | [ChatListWrite.pinned], none at all past the pin limit |
/// | [setMuted] | [ChatListWrite.mute] |
/// | [setArchived] | [ChatListWrite.archived] (never for the saved chat) |
/// | [deleteChat] | [ChatListWrite.delete] on commit; nothing on undo |
/// | [clearUnreadMark] | [ChatListWrite.unreadMark] off when it is marked |
///
/// [reorderPinned] is the folder's, not a chat's: it puts the order on
/// [local] (`ChatListLocalChanges.putPinnedOrder`) and hands it to
/// [writePinnedOrder]; an order the list shows already, or one naming a
/// chat that is not pinned in the folder, writes nothing.
class OptimisticChatListCommands implements ChatListCommands {
  /// Commands over [data] and [local], writing through [write] and
  /// [writePinnedOrder].
  OptimisticChatListCommands({
    required this.data,
    required this.local,
    required this.write,
    required this.writePinnedOrder,
    this.policy = const ChatListActionPolicy(),
  });

  /// The host's way to the server for a folder's pinned order: the folder
  /// and its pinned chats in order. The host settles it on [local]
  /// (`ChatListLocalChanges.settlePinnedOrder`) when its server answers.
  final void Function(ChatFolder folder, List<CachedChatId> order)
  writePinnedOrder;

  /// The list as shown.
  final ChatListDataSource data;

  /// The changes shown before the server has them.
  final ChatListLocalChanges local;

  /// The host's way to the server.
  final void Function(CachedChatId chat, ChatListWrite write) write;

  /// The account's rules.
  final ChatListActionPolicy policy;

  List<ChatSummary> _summariesOf(Iterable<CachedChatId> chats) => [
    for (final chat in {...chats}) ?data.chatOf(chat),
  ];

  @override
  ChatListCommandResult markRead(Iterable<CachedChatId> chats) {
    for (final summary in _summariesOf(chats)) {
      if (summary.unreadCount == 0 && !summary.markedUnread) continue;
      local.put(summary.chat, const ChatListLocalChange.read());
      if (summary.unreadCount > 0) {
        if (summary.topMessage case final top?) {
          write(summary.chat, ChatListWrite.readUpTo(top.id));
        }
      }
      if (summary.markedUnread) {
        write(summary.chat, const ChatListWrite.unreadMark(marked: false));
      }
    }
    return const ChatListCommandResult.done();
  }

  @override
  ChatListCommandResult markUnread(Iterable<CachedChatId> chats) {
    for (final summary in _summariesOf(chats)) {
      if (summary.markedUnread) continue;
      local.put(summary.chat, const ChatListLocalChange.markedUnread());
      write(summary.chat, const ChatListWrite.unreadMark(marked: true));
    }
    return const ChatListCommandResult.done();
  }

  @override
  void clearUnreadMark(CachedChatId chat) {
    final summary = data.chatOf(chat);
    if (summary == null || !summary.markedUnread) return;
    local.put(chat, const ChatListLocalChange.read());
    write(chat, const ChatListWrite.unreadMark(marked: false));
  }

  @override
  ChatListCommandResult setPinned(
    Iterable<CachedChatId> chats, {
    required bool pinned,
  }) {
    final changing = [
      for (final summary in _summariesOf(chats))
        if ((summary.pinnedRank != null) != pinned) summary,
    ];
    if (pinned) {
      final adding = <ChatFolder, int>{};
      for (final summary in changing) {
        adding[summary.folder] = (adding[summary.folder] ?? 0) + 1;
      }
      for (final MapEntry(key: folder, value: count) in adding.entries) {
        final already = data
            .chatsIn(folder)
            .where((chat) => chat.pinnedRank != null)
            .length;
        if (!policy.canPin(folder, pinned: already, adding: count)) {
          return ChatListCommandResult.pinLimit(policy.pinLimitOf(folder));
        }
      }
    }
    for (final summary in changing) {
      local.put(summary.chat, ChatListLocalChange.pinned(pinned: pinned));
      write(summary.chat, ChatListWrite.pinned(pinned: pinned));
    }
    return const ChatListCommandResult.done();
  }

  @override
  ChatListCommandResult setMuted(Iterable<CachedChatId> chats, ChatMute mute) {
    final muted = mute.mutedAt(DateTime.now());
    for (final summary in _summariesOf(chats)) {
      if (summary.muted == muted && !muted) continue;
      local.put(summary.chat, ChatListLocalChange.muted(muted: muted));
      write(summary.chat, ChatListWrite.mute(mute));
    }
    return const ChatListCommandResult.done();
  }

  @override
  ChatListCommandResult setArchived(
    Iterable<CachedChatId> chats, {
    required bool archived,
  }) {
    final folder = archived ? ChatFolder.archive : ChatFolder.main;
    for (final summary in _summariesOf(chats)) {
      if (summary.folder == folder || archived && policy.isSaved(summary)) {
        continue;
      }
      local.put(summary.chat, ChatListLocalChange.folder(folder));
      write(summary.chat, ChatListWrite.archived(archived: archived));
    }
    return const ChatListCommandResult.done();
  }

  @override
  ChatListCommandResult reorderPinned(List<CachedChatId> chats) {
    final first = chats.isEmpty ? null : data.chatOf(chats.first);
    if (first == null) return const ChatListCommandResult.done();
    final pinned = [
      for (final chat in data.chatsIn(first.folder))
        if (chat.pinnedRank != null) chat.chat,
    ];
    final order = [
      ...{...chats},
    ];
    final known = {...pinned};
    if (order.any((chat) => !known.contains(chat))) {
      return const ChatListCommandResult.done();
    }
    final shown = [
      for (final chat in pinned)
        if (order.contains(chat)) chat,
    ];
    if (listEquals(shown, order)) return const ChatListCommandResult.done();
    local.putPinnedOrder(first.folder, order);
    writePinnedOrder(first.folder, order);
    return const ChatListCommandResult.done();
  }

  @override
  ChatListDeletion deleteChat(CachedChatId chat, ChatDeletion how) {
    local.put(chat, const ChatListLocalChange.removed());
    return ChatListDeletion(
      chat: chat,
      how: how,
      onCommit: () => write(chat, ChatListWrite.delete(how)),
      onUndo: () => local.withdraw(chat, ChatListLocalSlot.presence),
    );
  }
}
