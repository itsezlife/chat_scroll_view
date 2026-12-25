import 'package:content_model/content_model.dart'
    show CachedChatId, ChatKind, ChatMute, ChatSummary;
import 'package:flutter/foundation.dart' show VoidCallback, immutable;

/// What a command of the chat list came to, for the page to show on its own
/// surface.
@immutable
sealed class ChatListOutcome {
  const ChatListOutcome._();

  /// Nothing to say: the rows show it, or there was nothing to do.
  const factory ChatListOutcome.quiet() = ChatListOutcome$Quiet;

  /// Done, and [notice] says so; [undo] when it can be taken back.
  const factory ChatListOutcome.done(
    ChatListNotice notice, {
    ChatListUndo? undo,
  }) = ChatListOutcome$Done;

  /// Refused for [refusal]; nothing changed. Nothing has told the user yet:
  /// the page shows it.
  const factory ChatListOutcome.refused(ChatListRefusal refusal) =
      ChatListOutcome$Refused;

  /// Not done yet: how long to mute [chats] is asked first
  /// (`ChatListActions.mute` takes the answer).
  const factory ChatListOutcome.asksMute(Set<CachedChatId> chats) =
      ChatListOutcome$AsksMute;

  /// Not done yet: the delete of [chats] is asked first
  /// (`ChatListActions.delete` takes the answer).
  const factory ChatListOutcome.asksDelete(List<ChatSummary> chats) =
      ChatListOutcome$AsksDelete;
}

/// See [ChatListOutcome.quiet].
final class ChatListOutcome$Quiet extends ChatListOutcome {
  /// See [ChatListOutcome.quiet].
  const ChatListOutcome$Quiet() : super._();
}

/// See [ChatListOutcome.done].
final class ChatListOutcome$Done extends ChatListOutcome {
  /// See [ChatListOutcome.done].
  const ChatListOutcome$Done(this.notice, {this.undo}) : super._();

  /// What was done.
  final ChatListNotice notice;

  /// Its way back; null for none.
  final ChatListUndo? undo;
}

/// See [ChatListOutcome.refused].
final class ChatListOutcome$Refused extends ChatListOutcome {
  /// See [ChatListOutcome.refused].
  const ChatListOutcome$Refused(this.refusal) : super._();

  /// Why.
  final ChatListRefusal refusal;
}

/// See [ChatListOutcome.asksMute].
final class ChatListOutcome$AsksMute extends ChatListOutcome {
  /// See [ChatListOutcome.asksMute].
  const ChatListOutcome$AsksMute(this.chats) : super._();

  /// The chats to mute.
  final Set<CachedChatId> chats;
}

/// See [ChatListOutcome.asksDelete].
final class ChatListOutcome$AsksDelete extends ChatListOutcome {
  /// See [ChatListOutcome.asksDelete].
  const ChatListOutcome$AsksDelete(this.chats) : super._();

  /// The chats to delete; at least one.
  final List<ChatSummary> chats;
}

/// Why a command of the chat list is refused.
enum ChatListRefusal {
  /// The list pins no more chats.
  pinLimit,

  /// The account has no room for another folder.
  folderLimit,

  /// The folder names no more chats.
  folderChatLimit,

  /// The server did not take the change to the folders: it is undone.
  foldersNotChanged,
}

/// The way back from a command.
@immutable
final class ChatListUndo {
  /// [onUndo] takes the command back; [onCommit] makes it final once the
  /// offer has gone, null when nothing waits for that.
  const ChatListUndo({required this.onUndo, this.onCommit});

  /// Takes the command back.
  final VoidCallback onUndo;

  /// Makes it final.
  final VoidCallback? onCommit;
}

/// What a done command of the chat list tells the user, without its words.
@immutable
sealed class ChatListNotice {
  const ChatListNotice._();

  /// [count] chats were pinned, or unpinned.
  const factory ChatListNotice.pinned(int count, {required bool pinned}) =
      ChatListNotice$Pinned;

  /// Chats were muted as [mute] says, or unmuted.
  const factory ChatListNotice.muted(ChatMute mute) = ChatListNotice$Muted;

  /// [count] chats went to the archive, or came back.
  const factory ChatListNotice.archived(int count, {required bool archived}) =
      ChatListNotice$Archived;

  /// [count] chats went to the archive, the first on this device: how the
  /// archive row hides is told in place of the Undo.
  const factory ChatListNotice.firstArchived(int count) =
      ChatListNotice$FirstArchived;

  /// The archive row was hidden, or pinned back.
  const factory ChatListNotice.archiveRow({required bool hidden}) =
      ChatListNotice$ArchiveRow;

  /// [count] chats went into the folder [title].
  const factory ChatListNotice.addedToFolder(int count, String title) =
      ChatListNotice$AddedToFolder;

  /// Chats of these [kinds] were deleted or left, one per chat.
  const factory ChatListNotice.deleted(List<ChatKind> kinds) =
      ChatListNotice$Deleted;
}

/// See [ChatListNotice.pinned].
final class ChatListNotice$Pinned extends ChatListNotice {
  /// See [ChatListNotice.pinned].
  const ChatListNotice$Pinned(this.count, {required this.pinned}) : super._();

  /// How many chats.
  final int count;

  /// Pinned, not unpinned.
  final bool pinned;
}

/// See [ChatListNotice.muted].
final class ChatListNotice$Muted extends ChatListNotice {
  /// See [ChatListNotice.muted].
  const ChatListNotice$Muted(this.mute) : super._();

  /// For how long, or off.
  final ChatMute mute;
}

/// See [ChatListNotice.archived].
final class ChatListNotice$Archived extends ChatListNotice {
  /// See [ChatListNotice.archived].
  const ChatListNotice$Archived(this.count, {required this.archived})
    : super._();

  /// How many chats.
  final int count;

  /// Archived, not unarchived.
  final bool archived;
}

/// See [ChatListNotice.firstArchived].
final class ChatListNotice$FirstArchived extends ChatListNotice {
  /// See [ChatListNotice.firstArchived].
  const ChatListNotice$FirstArchived(this.count) : super._();

  /// How many chats.
  final int count;
}

/// See [ChatListNotice.archiveRow].
final class ChatListNotice$ArchiveRow extends ChatListNotice {
  /// See [ChatListNotice.archiveRow].
  const ChatListNotice$ArchiveRow({required this.hidden}) : super._();

  /// Hidden, not pinned back.
  final bool hidden;
}

/// See [ChatListNotice.addedToFolder].
final class ChatListNotice$AddedToFolder extends ChatListNotice {
  /// See [ChatListNotice.addedToFolder].
  const ChatListNotice$AddedToFolder(this.count, this.title) : super._();

  /// How many chats.
  final int count;

  /// The folder's name.
  final String title;
}

/// See [ChatListNotice.deleted].
final class ChatListNotice$Deleted extends ChatListNotice {
  /// See [ChatListNotice.deleted].
  const ChatListNotice$Deleted(this.kinds) : super._();

  /// The kind of each chat.
  final List<ChatKind> kinds;
}
