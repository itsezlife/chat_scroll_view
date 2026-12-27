import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/sync/chat_filter.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/sync_state.dart';
import 'package:content_model/src/sync/sync_update.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// One write of account sync, after the store committed it: what the chat
/// list and any other follower of the whole account hear.
@immutable
final class SyncCommit {
  /// The write that brought the device to [state]: the [updates] applied,
  /// in log order, the [chats] whose summary was stored (changed, added,
  /// fetched or paged in), the [removedChats] and the user's chat
  /// [filters] when they were written. Copied and unmodifiable.
  SyncCommit({
    required this.state,
    List<SyncUpdate> updates = const [],
    List<ChatSummary> chats = const [],
    Set<CachedChatId> removedChats = const {},
    this.filters,
  }) : updates = List.unmodifiable(updates),
       chats = List.unmodifiable(chats),
       removedChats = Set.unmodifiable(removedChats);

  /// The device's state after the write.
  final SyncState state;

  /// The updates applied, oldest first.
  final List<SyncUpdate> updates;

  /// The summaries stored, each the chat's whole summary now.
  final List<ChatSummary> chats;

  /// The chats taken out of the list.
  final Set<CachedChatId> removedChats;

  /// The user's chat filters as stored now, all of them; null when the
  /// write left them as they were.
  final ChatFilters? filters;

  @override
  bool operator ==(Object other) =>
      other is SyncCommit &&
      other.state == state &&
      ValueEquality.lists(other.updates, updates) &&
      ValueEquality.lists(other.chats, chats) &&
      other.removedChats.length == removedChats.length &&
      other.removedChats.containsAll(removedChats) &&
      other.filters == filters;

  @override
  int get hashCode => Object.hash(
    state,
    Object.hashAll(updates),
    Object.hashAll(chats),
    Object.hashAllUnordered(removedChats),
    filters,
  );

  @override
  String toString() =>
      'SyncCommit(to ${state.pts}: ${updates.length} updates, '
      '${chats.length} chats, ${removedChats.length} removed)';
}

/// What one committed write changed in one chat: what an open chat hears
/// to bring what it shows up to date.
@immutable
final class SyncChatChanges {
  /// The changes of [chat]: messages [upserted] (new or edited) and
  /// [deleted], those whose reactions changed ([reacted]) or whose
  /// content was [opened], the [newestId] that arrived, the read marks moved,
  /// and whether the chat's history is [tooLong] to list (rows kept, stale
  /// until shown again). Copied and unmodifiable.
  SyncChatChanges(
    this.chat, {
    Set<int> upserted = const {},
    Set<int> deleted = const {},
    Set<int> reacted = const {},
    Map<int, DateTime?> opened = const {},
    this.newestId,
    this.readInboxMaxId,
    this.stillUnread,
    this.readOutboxMaxId,
    this.tooLong = false,
    this.removed = false,
  }) : upserted = Set.unmodifiable(upserted),
       deleted = Set.unmodifiable(deleted),
       reacted = Set.unmodifiable(reacted),
       opened = Map.unmodifiable(opened);

  /// The chat.
  final CachedChatId chat;

  /// The messages stored, new or edited.
  final Set<int> upserted;

  /// The messages deleted.
  final Set<int> deleted;

  /// The messages whose reactions alone changed: not an edit, and never
  /// among [upserted] (a row stored brings its reactions) or [deleted]. The
  /// message cache may not hold one.
  final Set<int> reacted;

  /// The messages whose content was opened, here or on another device: like
  /// [reacted], not an edit and never among [upserted] or [deleted]; one id
  /// may be in both. Each has when, by the server's clock, or null when it did
  /// not say. A row's dot and a playing queue follow it.
  final Map<int, DateTime?> opened;

  /// The newest message that arrived, or null when none did.
  final int? newestId;

  /// The user's read mark, when it moved (on some device).
  final int? readInboxMaxId;

  /// The server's unread count with [readInboxMaxId].
  final int? stillUnread;

  /// The others' read mark of the user's messages, when it moved.
  final int? readOutboxMaxId;

  /// Whether the account log could not list the chat's changes: every row
  /// is kept and stale until shown again.
  final bool tooLong;

  /// Whether the user is no longer in the chat.
  final bool removed;

  @override
  bool operator ==(Object other) =>
      other is SyncChatChanges &&
      other.chat == chat &&
      _sameSet(other.upserted, upserted) &&
      _sameSet(other.deleted, deleted) &&
      _sameSet(other.reacted, reacted) &&
      ValueEquality.maps(other.opened, opened) &&
      other.newestId == newestId &&
      other.readInboxMaxId == readInboxMaxId &&
      other.stillUnread == stillUnread &&
      other.readOutboxMaxId == readOutboxMaxId &&
      other.tooLong == tooLong &&
      other.removed == removed;

  @override
  int get hashCode => Object.hash(
    chat,
    Object.hashAllUnordered(upserted),
    Object.hashAllUnordered(deleted),
    Object.hashAllUnordered(reacted),
    Object.hashAllUnordered(opened.keys),
    newestId,
    readInboxMaxId,
    stillUnread,
    readOutboxMaxId,
    tooLong,
    removed,
  );

  static bool _sameSet(Set<int> a, Set<int> b) =>
      a.length == b.length && a.containsAll(b);

  @override
  String toString() =>
      'SyncChatChanges($chat: ${upserted.length} stored, '
      '${deleted.length} deleted, ${reacted.length} reacted, '
      '${opened.length} opened'
      '${tooLong ? ', too long' : ''}'
      '${removed ? ', removed' : ''})';
}

/// A message the user sent, as the server stored it, carrying the sending
/// device's id of it: the outbox confirms its row instead of a duplicate
/// arriving.
@immutable
final class SyncEcho {
  /// The [message] stored in [chat] for the send [clientMessageId].
  const SyncEcho(
    this.chat, {
    required this.clientMessageId,
    required this.message,
  });

  /// The chat.
  final CachedChatId chat;

  /// The sending device's id of the message.
  final String clientMessageId;

  /// The message as the server stored it.
  final CachedMessage message;

  @override
  bool operator ==(Object other) =>
      other is SyncEcho &&
      other.chat == chat &&
      other.clientMessageId == clientMessageId &&
      other.message == message;

  @override
  int get hashCode => Object.hash(chat, clientMessageId, message);

  @override
  String toString() => 'SyncEcho($chat, ${message.id})';
}
