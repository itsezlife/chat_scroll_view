import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/reactions/message_reactions.dart';
import 'package:content_model/src/sync/chat_filter.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/sync_state.dart';
import 'package:meta/meta.dart';

/// One write of account sync, resolved: what to store of the messages and
/// the chat list, and the [state] it brings the device to.
///
/// A store writes it in one transaction, so the state never moves without
/// the changes it vouches for. The write never contradicts itself: the
/// constructor rejects a message both put and deleted, reactions or an
/// opened flag of a message put or deleted, a chat both upserted and removed, and a chat or
/// message named twice.
@immutable
final class SyncApplication {
  /// Brings the device to [state]: [puts] stored and [deletes] tombstoned
  /// in each chat's message cache, the [reactions] of messages it holds
  /// replaced, those of [opened] marked as opened, [chats] upserted in the
  /// chat list,
  /// [removedChats] dropped from it with everything cached of them, and the
  /// user's chat [filters] replaced as a whole (null: kept). The
  /// collections are copied and then unmodifiable.
  ///
  /// Throws an [ArgumentError] when a message id is both put and deleted in
  /// a chat, or put twice; when [reactions] or [opened] name a message put or deleted;
  /// when a chat is both upserted and removed, or upserted twice; or when a
  /// chat removed has messages put or deleted, reactions or opened ids.
  SyncApplication({
    required this.state,
    Map<CachedChatId, List<CachedMessage>> puts = const {},
    Map<CachedChatId, Set<int>> deletes = const {},
    Map<CachedChatId, Map<int, MessageReactions?>> reactions = const {},
    Map<CachedChatId, Map<int, DateTime?>> opened = const {},
    List<ChatSummary> chats = const [],
    Set<CachedChatId> removedChats = const {},
    this.filters,
  }) : puts = Map.unmodifiable({
         for (final MapEntry(:key, :value) in puts.entries)
           if (value.isNotEmpty) key: List<CachedMessage>.unmodifiable(value),
       }),
       deletes = Map.unmodifiable({
         for (final MapEntry(:key, :value) in deletes.entries)
           if (value.isNotEmpty) key: Set<int>.unmodifiable(value),
       }),
       reactions = Map.unmodifiable({
         for (final MapEntry(:key, :value) in reactions.entries)
           if (value.isNotEmpty)
             key: Map<int, MessageReactions?>.unmodifiable(value),
       }),
       opened = Map.unmodifiable({
         for (final MapEntry(:key, :value) in opened.entries)
           if (value.isNotEmpty) key: Map<int, DateTime?>.unmodifiable(value),
       }),
       chats = List.unmodifiable(chats),
       removedChats = Set.unmodifiable(removedChats) {
    for (final MapEntry(key: chat, value: messages) in this.puts.entries) {
      final ids = <int>{};
      for (final message in messages) {
        if (!ids.add(message.id)) {
          throw ArgumentError('Message ${message.id} of $chat is put twice');
        }
        if (this.deletes[chat]?.contains(message.id) ?? false) {
          throw ArgumentError(
            'Message ${message.id} of $chat is both put and deleted',
          );
        }
      }
      if (this.reactions[chat]?.keys.any(ids.contains) ?? false) {
        throw ArgumentError(
          'Reactions of a message of $chat that is put: its row carries them',
        );
      }
      if (this.opened[chat]?.keys.any(ids.contains) ?? false) {
        throw ArgumentError(
          'An opened message of $chat that is put: its row carries the flag',
        );
      }
    }
    for (final MapEntry(key: chat, value: ids) in this.deletes.entries) {
      if (this.reactions[chat]?.keys.any(ids.contains) ?? false) {
        throw ArgumentError('Reactions of a message of $chat that is deleted');
      }
      if (this.opened[chat]?.keys.any(ids.contains) ?? false) {
        throw ArgumentError('An opened message of $chat that is deleted');
      }
    }
    final upserted = <CachedChatId>{};
    for (final summary in this.chats) {
      if (!upserted.add(summary.chat)) {
        throw ArgumentError('Chat ${summary.chat} is upserted twice');
      }
    }
    for (final chat in this.removedChats) {
      if (upserted.contains(chat)) {
        throw ArgumentError('Chat $chat is both upserted and removed');
      }
      if (this.puts.containsKey(chat) ||
          this.deletes.containsKey(chat) ||
          this.reactions.containsKey(chat) ||
          this.opened.containsKey(chat)) {
        throw ArgumentError('Chat $chat is removed but has messages written');
      }
    }
  }

  /// The state the write brings the device to.
  final SyncState state;

  /// Messages stored, per chat (a new or edited message; its earlier copy
  /// or tombstone is replaced).
  final Map<CachedChatId, List<CachedMessage>> puts;

  /// Messages tombstoned, per chat.
  final Map<CachedChatId, Set<int>> deletes;

  /// The reactions of messages held already, per chat and message id: each
  /// replaces the whole picture of the row the message cache holds, null
  /// clearing it, and leaves the rest of the row as it is. A message the
  /// cache does not hold, or holds as a tombstone, is left alone: its row
  /// brings its reactions when it is fetched.
  final Map<CachedChatId, Map<int, MessageReactions?>> reactions;

  /// The messages held already whose content was opened, per chat: each
  /// row's flag is set, with when, and the rest of the row left as it is; the
  /// first opening counts. A message the
  /// cache does not hold, or holds as a tombstone, is skipped.
  final Map<CachedChatId, Map<int, DateTime?>> opened;

  /// Chat summaries stored, each replacing the chat's earlier one.
  final List<ChatSummary> chats;

  /// Chats dropped: their summaries and everything the message cache holds
  /// of them.
  final Set<CachedChatId> removedChats;

  /// The user's chat filters, all of them, in order; null when the write
  /// leaves them as they are.
  final ChatFilters? filters;

  @override
  String toString() =>
      'SyncApplication(to ${state.pts}: '
      '${puts.values.fold(0, (n, list) => n + list.length)} put, '
      '${deletes.values.fold(0, (n, set) => n + set.length)} deleted, '
      '${reactions.values.fold(0, (n, map) => n + map.length)} reacted, '
      '${opened.values.fold(0, (n, map) => n + map.length)} opened, '
      '${chats.length} chats, ${removedChats.length} removed'
      '${filters == null ? '' : ', ${filters!.length} filters'})';
}

/// The device side of account sync: the **account cache**. Its sync state,
/// its chat list, the user's chat filters and its message cache
/// ([messages]) are one disposable group over one storage, written together
/// and dropped together.
///
/// ## One transaction
///
/// [apply] writes the messages, their reactions and opened flags, the chat
/// list and the state in one transaction: a failed apply changes nothing. A storage without
/// transactions writes the changes first and the state last, so an apply cut
/// short replays from the older state and writes the same changes again,
/// which changes nothing.
///
/// ## Disposable
///
/// Everything here is the server's, so it may be dropped at any time
/// ([reset]) and filled again from the server. The user's unsent work (the
/// outbox's journals) is never in it.
///
/// ## Failure
///
/// A future fails when the storage cannot be reached or written.
abstract interface class SyncStore {
  /// The message cache of the same storage. Its writes outside [apply] (a
  /// chat page fetched, a live message of an open chat) do not move the
  /// state; [reset] drops it too.
  MessageCache get messages;

  /// The state last applied, or null when there is none (never synced, or
  /// [reset] since).
  Future<SyncState?> readState();

  /// The chat list kept, in [ChatSummary.order].
  Future<List<ChatSummary>> readChats();

  /// The user's chat filters kept, in order; empty when there are none, or
  /// none were stored yet.
  Future<ChatFilters> readFilters();

  /// Writes [application] in one transaction (see the class doc).
  Future<void> apply(SyncApplication application);

  /// Marks the messages [ids] of [chat] as opened, without reading their
  /// rows: a play on this device, ahead of the update that will say the
  /// same. The state does not move. One that is not held, or is a tombstone,
  /// is skipped.
  ///
  /// Marked by id in the storage, never as a row read and put back: a write
  /// of account sync in between would be undone.
  Future<void> markOpened(CachedChatId chat, Set<int> ids, {DateTime? at});

  /// Drops the state, the chat list, the filters and the messages together.
  Future<void> reset();
}
