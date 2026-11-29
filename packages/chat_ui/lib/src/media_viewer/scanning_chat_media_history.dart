import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/src/media_viewer/chat_media_history.dart';
import 'package:chat_ui/src/media_viewer/chat_message_archive.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:listen/listen.dart' as listen;

/// A [ChatMediaHistory] that scans the chat's own history: a chat whose
/// messages the client holds, or can fetch, by id.
///
/// On the first question it reads the whole history through the chat's
/// [ChatMessageArchive] and keeps an index of each message's entries; after
/// that it answers from the index, and keeps it current through the data
/// source's mutations (an insert, an edit, a removal, a move of the
/// provisional tail). A message the source learns of without a mutation (a
/// page fetched past the newest known id) is not in it: a host whose
/// history grows that way answers with a server search instead.
///
/// One per chat, created and disposed with the chat's per-chat set
/// (ADR 029).
final class ScanningChatMediaHistory
    with listen.ChangeNotifier
    implements ChatMediaHistory {
  /// The media history of [source], whose messages [entriesOf] reads;
  /// [archive] reads the history ([ChatMessageArchive.of] by default).
  ScanningChatMediaHistory({
    required ChatDataSource source,
    required ChatMediaEntriesOf entriesOf,
    ChatMessageArchive? archive,
  }) : _source = source,
       _entriesOf = entriesOf,
       _archive = archive ?? ChatMessageArchive.of(source) {
    source.addMutationListener(_onMutation);
  }

  // How many ids one read of the archive covers while the index is built.
  static const int _batch = 256;

  final ChatDataSource _source;
  final ChatMediaEntriesOf _entriesOf;

  /// The data source the history reads.
  ChatDataSource get source => _source;
  final ChatMessageArchive _archive;

  // The entries of each message that has any, by message id.
  final SplayTreeMap<int, List<ChatMediaEntry>> _byMessage = SplayTreeMap();
  // Each list, flat and in order; dropped on every change and made again on
  // the next question.
  final Map<ChatMediaFilter, List<ChatMediaEntry>> _lists = {};
  // Which message holds each item, to hold item ids unique in the chat.
  final Map<MediaItemId, int> _messageOf = {};

  Future<void>? _built;
  bool _isBuilt = false;
  // Messages a mutation named, read again once the mutation has written
  // them (an insert is told before it is stored) and the index is built.
  final Set<int> _dirty = {};
  bool _flushScheduled = false;
  bool _disposed = false;

  // --- Questions ------------------------------------------------------------

  @override
  Future<ChatMediaSlice?> around(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int before = 48,
    int after = 48,
  }) async {
    await _ready();
    final list = _listOf(filter);
    final at = _positionOf(list, messageId, item);
    if (at == null) return null;
    return _slice(list, at - before, at + after + 1);
  }

  @override
  Future<ChatMediaSlice?> before(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int limit = 48,
  }) async {
    await _ready();
    final list = _listOf(filter);
    final at = _positionOf(list, messageId, item);
    if (at == null) return null;
    return _slice(list, at - limit, at);
  }

  @override
  Future<ChatMediaSlice?> after(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int limit = 48,
  }) async {
    await _ready();
    final list = _listOf(filter);
    final at = _positionOf(list, messageId, item);
    if (at == null) return null;
    return _slice(list, at + 1, at + 1 + limit);
  }

  /// Stops following the data source.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _source.removeMutationListener(_onMutation);
    super.dispose();
  }

  static ChatMediaSlice _slice(List<ChatMediaEntry> list, int from, int to) {
    final start = math.max(0, from);
    final end = math.min(list.length, math.max(start, to));
    return ChatMediaSlice(
      entries: List.unmodifiable(list.sublist(start, end)),
      skippedBefore: start,
      skippedAfter: list.length - end,
    );
  }

  List<ChatMediaEntry> _listOf(ChatMediaFilter filter) => _lists[filter] ??= [
    for (final entries in _byMessage.values)
      for (final entry in entries)
        if (filter.admits(entry.item.kind)) entry,
  ];

  // The place of the entry [item] of [messageId] in [list]: the first entry
  // of the message by a binary search on message ids, then its items.
  static int? _positionOf(
    List<ChatMediaEntry> list,
    int messageId,
    MediaItemId item,
  ) {
    var low = 0;
    var high = list.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (list[mid].messageId < messageId) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    for (var i = low; i < list.length && list[i].messageId == messageId; i++) {
      if (list[i].id == item) return i;
    }
    return null;
  }

  // --- Index ----------------------------------------------------------------

  Future<void> _ready() => _built ??= _build();

  Future<void> _build() async {
    final oldest = _archive.oldestKnownId;
    final newest = _archive.newestKnownId;
    if (oldest != null && newest != null) {
      for (var from = oldest; from <= newest; from += _batch) {
        final to = math.min(newest, from + _batch - 1);
        final messages = await _archive.messagesBetween(from, to);
        if (_disposed) return;
        for (final message in messages) {
          _put(message.id, _entriesIn(message));
        }
      }
    }
    _isBuilt = true;
    // What a mutation changed while the history was read is read again.
    _flush();
  }

  // The entries of [message] the lists hold: none for a provisional row,
  // and no link preview's media or kind the viewer does not show.
  List<ChatMediaEntry> _entriesIn(IChatMessage message) {
    if (_source.identityOf?.call(message) != null) return const [];
    return [
      for (final entry in _entriesOf(message))
        if (entry.id is! MediaItemId$LinkPreview &&
            ChatMediaFilter.of(entry.item.kind) != null)
          entry,
    ];
  }

  // Sets the entries of [messageId]; whether they changed.
  bool _put(int messageId, List<ChatMediaEntry> entries) {
    final old = _byMessage[messageId];
    if (listEquals(old, entries) || (old == null && entries.isEmpty)) {
      return false;
    }
    for (final entry in old ?? const <ChatMediaEntry>[]) {
      _messageOf.remove(entry.id);
    }
    if (entries.isEmpty) {
      _byMessage.remove(messageId);
    } else {
      for (final entry in entries) {
        final other = _messageOf[entry.id];
        assert(
          other == null || other == messageId,
          'The item ${entry.id} is in the messages $other and $messageId: '
          'media item ids must be unique in the chat.',
        );
        _messageOf[entry.id] = messageId;
      }
      _byMessage[messageId] = List.unmodifiable(entries);
    }
    _lists.clear();
    return true;
  }

  void _onMutation(ChatMutation mutation) {
    _dirty.addAll(switch (mutation) {
      InsertMutation(:final messageId) ||
      UpdateMutation(:final messageId) => [messageId],
      InsertBatchMutation(:final ids) ||
      UpdateBatchMutation(:final ids) ||
      RemoveBatchMutation(:final ids) => ids,
      RebaseTailMutation(:final insertedIds, :final moved, :final removedIds) =>
        [...insertedIds, ...moved.keys, ...moved.values, ...removedIds],
    });
    if (_flushScheduled) return;
    _flushScheduled = true;
    scheduleMicrotask(_flush);
  }

  // Reads each message a mutation named as the source holds it now: gone
  // (removed, or not stored) or provisional, its entries leave the lists.
  void _flush() {
    _flushScheduled = false;
    if (_disposed || !_isBuilt) return;
    var changed = false;
    for (final id in _dirty) {
      final message = _source.getMessage(id);
      changed |= _put(id, message == null ? const [] : _entriesIn(message));
    }
    _dirty.clear();
    if (changed) notifyListeners();
  }
}
