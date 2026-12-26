import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_scroll/chat_data_source.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_mutations.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_chunk.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_common.dart';
import 'package:chat_scroll_view/src/message_cache/cached_chat_history_op.dart';
import 'package:content_model/content_model.dart';

/// A [ChatDataSource] whose history is served from the device's
/// [MessageCache] first: a chat already read opens and scrolls without a
/// connection, and after a restart, and the server freshens it behind.
///
/// The source implements [fetchFromServer] (its own server read) instead of
/// [fetchRange], and turns the cache on with [useMessageCache]. Without a
/// cache every fetch goes to the server, as before.
///
/// ## Fetching
///
/// | The cache holds the span | [fetchRange] |
/// | --- | --- |
/// | whole ([CachedSpan.complete]) and every row decodes | answers from the cache at once, then refreshes the span from the server behind |
/// | not whole, or a row does not decode, or the cache cannot be read | asks the server; its answer is written to the cache and the span becomes complete; a server failure fails the fetch |
///
/// A refresh that finds the server's span different from what was served
/// writes it to the cache and marks the span's loaded chunks stale
/// ([ChatDataSource.invalidateRange]). Their refetch is answered from the
/// cache, now fresh, with no second refresh. So an edit the server made
/// shows, and an id the server no longer has is a delete: its row goes
/// absent as with any fetch, and the cache keeps it as a tombstone. A
/// refresh that fails (offline) is reported ([CachedChatHistoryOp
/// .refreshFailed]) and changes nothing: the next fetch of the span, the
/// next [ChatDataSource.invalidate] (an open, a reconnect, a catch-up)
/// refreshes it again.
///
/// ## What the cache holds
///
/// Only messages the server has. A provisional row (one
/// [ChatDataSource.identityOf] names, the outbox's) and a held row are never
/// written, from a fetch or otherwise.
/// Nor is the chat's own row that shows a change the server has not
/// confirmed ([showsUnconfirmed], a pending edit): the cache keeps the
/// server's version of it. Besides the server's answers the
/// cache follows the chat's own changes: a confirmed message inserted or
/// updated through the source's mutations, or a confirmed one the tail move
/// inserts, is written; a confirmed message removed is a tombstone. A
/// message the source upserts silently (a live message from a realtime
/// feed) is written when the source passes it to [rememberMessages].
///
/// The chat's known span is kept as it changes, so a launch without a
/// connection seeds it again ([restoreBoundsFromCache]).
///
/// ## Failure
///
/// The cache is never the reason a fetch fails: a read or write that fails
/// is reported ([CachedChatHistoryOp.cacheFailed]) and the source goes on
/// without it.
mixin CachedChatHistory on ChatDataSource {
  _ChatCache? _$cache;

  /// Spans a refresh that found a change marked stale: their refetch is
  /// answered from the cache, fresh, and needs no refresh of its own.
  final Set<(int, int)> _$freshSpans = {};

  /// Whether a row shows a change of the user's the server has not
  /// confirmed yet (a pending edit): such a row is not written, so the
  /// cache keeps the version the server holds, which a refused or
  /// cancelled change goes back to. Once the server confirms the change
  /// the host hands the row to [rememberMessages]. Null for none.
  ///
  /// Not [ChatDataSource.holdRow], which is the provisional tail's and is
  /// ignored for a confirmed row.
  bool Function(IChatMessage message)? showsUnconfirmed;

  /// Rows a catch-up just changed in the cache: a span served from it that
  /// holds one is fresh, and needs no refresh of its own.
  final Set<int> _$caughtUp = {};

  /// For each read in flight, the rows that changed in the cache since it
  /// began: its answer was made before them, and they win over it.
  final List<Set<int>> _$reads = [];

  /// The refreshes in flight, by span.
  final Map<(int, int), Future<void>> _$refreshing = {};

  bool _$boundsSaving = false;
  bool _$boundsDirty = false;

  /// The server's messages of `[fromId, toId]`, with the contract of
  /// [fetchRange] (full chunks, sparse, ids missing are absent). Called for
  /// a span the cache cannot answer and to refresh one it answered.
  Future<List<IChatMessage>> fetchFromServer({
    required int fromId,
    required int toId,
  });

  /// Serves this chat ([chat]) from [cache] from here on, through [codec]
  /// (the host's message encoding; its decoder throws a [FormatException]
  /// for a body it cannot read, which sends that span to the server).
  /// Called once, before the source serves its first fetch.
  void useMessageCache(
    MessageCache cache, {
    required CachedChatId chat,
    required Codec<IChatMessage, CachedMessage> codec,
  }) {
    assert(_$cache == null, 'useMessageCache called twice');
    _$cache = _ChatCache(cache, chat, codec);
    addMutationListener(_onMutation);
    addBoundaryListener(_onBoundaries);
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async {
    final cache = _$cache;
    if (cache == null) return fetchFromServer(fromId: fromId, toId: toId);
    return _reading((changed) => _fetch(cache, fromId, toId, changed));
  }

  Future<List<IChatMessage>> _fetch(
    _ChatCache cache,
    int fromId,
    int toId,
    Set<int> changed,
  ) async {
    var served = await _readComplete(cache, fromId, toId);
    // Read before a change that is in the cache now.
    while (served != null && _anyWithin(changed, fromId, toId)) {
      changed.clear();
      served = await _readComplete(cache, fromId, toId);
    }
    if (served case (:final rows, :final messages)) {
      _report(
        ChatEventLevel.debug,
        CachedChatHistoryOp.servedFromCache,
        cache,
        fields: {'fromId': fromId, 'toId': toId, 'count': rows.length},
      );
      if (!_takeFresh(fromId, toId) && !_takeCaughtUp(fromId, toId)) {
        unawaited(_refresh(cache, fromId, toId, rows));
      }
      return messages;
    }
    final messages = await _withChanged(
      cache,
      fromId,
      toId,
      await fetchFromServer(fromId: fromId, toId: toId),
      changed,
    );
    unawaited(_write(cache, fromId, toId, messages));
    return messages;
  }

  /// Runs [read] with the set of the rows that change in the cache while it
  /// runs.
  Future<T> _reading<T>(Future<T> Function(Set<int> changed) read) async {
    final changed = <int>{};
    _$reads.add(changed);
    try {
      return await read(changed);
    } finally {
      _$reads.removeWhere((other) => identical(other, changed));
    }
  }

  /// Tells the reads in flight that the rows [ids] changed in the cache.
  void _changedInCache(Iterable<int> ids) {
    for (final changed in _$reads) {
      changed.addAll(ids);
    }
  }

  static bool _anyWithin(Set<int> ids, int fromId, int toId) =>
      ids.any((id) => id >= fromId && id <= toId);

  /// The server's [answer] for the span with the rows [changed] since it was
  /// asked as the cache has them: a message that arrived meanwhile is not in
  /// the answer, and a span written without it would say it was deleted.
  Future<List<IChatMessage>> _withChanged(
    _ChatCache cache,
    int fromId,
    int toId,
    List<IChatMessage> answer,
    Set<int> changed,
  ) async {
    final newer = {
      for (final id in changed)
        if (id >= fromId && id <= toId) id,
    };
    if (newer.isEmpty) return answer;
    changed.removeAll(newer);
    final held = await cachedMessages(fromId, toId);
    return [
      for (final message in answer)
        if (!newer.contains(message.id)) message,
      for (final message in held)
        if (newer.contains(message.id)) message,
    ]..sort((a, b) => a.id.compareTo(b.id));
  }

  /// Writes [messages] to the cache: messages the source upserted silently
  /// (a live message, an accepted send) that its mutations do not carry.
  /// Provisional and held rows are left out, and so is a row that shows a
  /// change the server has not confirmed ([showsUnconfirmed]). No-op
  /// without a cache.
  void rememberMessages(Iterable<IChatMessage> messages) {
    final cache = _$cache;
    if (cache == null) return;
    // One by one: a row that does not encode leaves only itself out.
    final rows = [
      for (final message in messages)
        if (!(showsUnconfirmed?.call(message) ?? false))
          if (_confirmedRows(cache, [message]) case [final row]) row,
    ];
    if (rows.isEmpty) return;
    unawaited(
      _guard(
        cache,
        'put',
        () => cache.store.put(cache.chat, rows),
      ).whenComplete(() => _changedInCache([for (final row in rows) row.id])),
    );
  }

  /// Seeds the chat's known span from the cache, as last kept: for a launch
  /// that cannot reach the server. Whether there was one; false without a
  /// cache, or when it cannot be read.
  Future<bool> restoreBoundsFromCache() async {
    final cache = _$cache;
    if (cache == null) return false;
    final bounds = await _guard(
      cache,
      'readBounds',
      () => cache.store.readBounds(cache.chat),
    );
    if (bounds == null || isDisposed) return false;
    seedBoundaries(
      oldestKnownId: bounds.oldestId,
      newestKnownId: bounds.newestId,
      reachedOldest: bounds.reachedOldest,
      reachedNewest: bounds.reachedNewest,
    );
    return true;
  }

  /// The messages the cache holds of `[fromId, toId]`, whole or not: the
  /// rows a chat opens at, read as the device's own. Empty without a cache
  /// or when it cannot be read; rows that do not decode are left out.
  Future<List<IChatMessage>> cachedMessages(int fromId, int toId) async {
    final cache = _$cache;
    if (cache == null) return const [];
    final span = await _guard(
      cache,
      'read',
      () => cache.store.read(cache.chat, fromId, toId),
    );
    if (span == null) return const [];
    return [for (final row in span.messages) ?_decode(cache, row)];
  }

  /// The messages of `[fromId, toId]` when the cache holds the span whole
  /// ([CachedSpan.complete]) and every row decodes, else null: for a read of
  /// the chat beside the viewport's (a search, a media list), which asks the
  /// server itself otherwise and hands the answer to [rememberSpan]. No
  /// refresh follows. Null without a cache or when it cannot be read.
  Future<List<IChatMessage>?> cachedSpan(int fromId, int toId) async =>
      switch (_$cache) {
        final cache? => (await _readComplete(cache, fromId, toId))?.messages,
        null => null,
      };

  /// Writes [messages], the server's whole answer for `[fromId, toId]`, to
  /// the cache as a fetch of the span would: the span becomes complete.
  /// No-op without a cache.
  void rememberSpan(int fromId, int toId, List<IChatMessage> messages) {
    if (_$cache case final cache?) {
      unawaited(_write(cache, fromId, toId, messages));
    }
  }

  /// Brings what the chat shows up to date with one catch-up of its chat
  /// ([MessageCatchUp]), whose changes are in the cache already. Called by
  /// [followCatchUp]; a host that runs catch-ups its own way calls it.
  ///
  /// | [outcome] | The loaded window |
  /// | --- | --- |
  /// | applied | the loaded chunks holding a changed row are refetched, from the cache and with no refresh; an id newer than the newest known, at the chat's end, moves it there |
  /// | too far | every loaded chunk is refetched ([ChatDataSource.invalidate]): served from the cache, rows kept, and refreshed from the server as it is shown |
  /// | up to date, unreachable, failed | untouched |
  ///
  /// No-op without a cache or once disposed.
  void applyCatchUp(CatchUpOutcome outcome) {
    if (_$cache == null || isDisposed) return;
    switch (outcome) {
      case CatchUpOutcome$Applied(:final upserted, :final deleted):
        _applyChanged(
          upserted: upserted,
          deleted: deleted,
          newest: switch (upserted) {
            final ids when ids.isEmpty => null,
            final ids => ids.reduce(math.max),
          },
        );
      case CatchUpOutcome$TooFar():
        _startOver();
      case CatchUpOutcome$UpToDate() ||
          CatchUpOutcome$Unreachable() ||
          CatchUpOutcome$Failed():
        break;
    }
  }

  /// Hears every outcome of [catchUp] for this chat ([applyCatchUp]) until
  /// [dispose]. Called once, after [useMessageCache]; no-op without a cache.
  void followCatchUp(MessageCatchUp catchUp) {
    final cache = _$cache;
    if (cache == null) return;
    _$unfollowCatchUp?.call();
    _$unfollowCatchUp = catchUp.follow(cache.chat, applyCatchUp);
  }

  void Function()? _$unfollowCatchUp;

  /// Brings what the chat shows up to date with one committed write of
  /// account sync ([SyncEngine.followChat]): the live form of
  /// [applyCatchUp]. The engine wrote the rows to the cache before the chat
  /// hears of them, so nothing here asks the server.
  ///
  /// | [changes] | The loaded window |
  /// | --- | --- |
  /// | [SyncChatChanges.newestId] past the newest known, the chat's end known | the newest known id moves to it: the viewport follows at the tail and keeps its anchor otherwise, so a reader scrolled up does not jump; a loaded chunk it falls in is refetched from the cache |
  /// | [SyncChatChanges.upserted], [SyncChatChanges.deleted] | each loaded row among them is refetched, from the cache and with no refresh; a deleted one is removed |
  /// | [SyncChatChanges.reacted] | each loaded row among them is refetched the same way: its message brings its reactions |
  /// | [SyncChatChanges.tooLong] | every loaded chunk is refetched ([ChatDataSource.invalidate]): served from the cache, rows kept, refreshed from the server as it is shown |
  /// | read marks only, [SyncChatChanges.removed] | untouched: the read marks are the unread boundary's and the outbox's, and a chat the user left is the host's to close |
  ///
  /// A loaded row the outbox still holds (provisional, or held) is not
  /// refetched: the outbox confirms its echo and moves the row itself
  /// ([ChatDataSource.rebaseTail]).
  ///
  /// No-op without a cache, for another chat's changes, or once disposed.
  void applyUpdates(SyncChatChanges changes) {
    final cache = _$cache;
    if (cache == null || isDisposed || changes.chat != cache.chat) return;
    if (changes.tooLong) {
      _startOver();
      return;
    }
    _applyChanged(
      upserted: changes.upserted.union(changes.reacted),
      deleted: changes.deleted,
      newest: changes.newestId,
    );
  }

  /// Hears each committed change of this chat from [engine]
  /// ([applyUpdates]) until [dispose]; a second call replaces the first.
  /// Called after [useMessageCache]; no-op without a cache.
  void followSync(SyncEngine engine) {
    final cache = _$cache;
    if (cache == null) return;
    _$unfollowSync?.call();
    _$unfollowSync = engine.followChat(cache.chat, applyUpdates);
  }

  void Function()? _$unfollowSync;

  // Takes the loaded rows among [ids] out of the chat: deleted on the server,
  // and from the cache. A refetch leaves a row it is not answered in place.
  void _removeLoaded(Iterable<int> ids) {
    final gone = [
      for (final id in ids)
        if (getMessage(id) case final message?
            when identityOf?.call(message) == null && !isHeld(id))
          id,
    ];
    if (gone.isEmpty) return;
    final (oldest, newest) = (oldestKnownId, newestKnownId);
    removeMessages(gone, reason: 'server');
    // A removal draws the chat's ends in to its loaded rows; an end that was
    // not removed is still the server's, loaded or not.
    if (oldest != null && !gone.contains(oldest) && oldest != oldestKnownId) {
      seedBoundaries(oldestKnownId: oldest);
    }
    if (newest != null && !gone.contains(newest) && newest != newestKnownId) {
      seedBoundaries(newestKnownId: newest);
    }
  }

  // Every loaded span is refetched and refreshed: what was fresh before the
  // account changed in ways nobody listed is not any more.
  void _startOver() {
    _$freshSpans.clear();
    _$caughtUp.clear();
    invalidate();
  }

  // The rows [upserted] and [deleted] changed in the cache already; the
  // newest that arrived is [newest]. Moves the chat's end to [newest] when
  // the end is known (an end not known is reached by fetching, which
  // finds the new rows anyway), refetches each loaded row they touch and the
  // loaded chunk a new one falls in, and removes the deleted ones.
  void _applyChanged({
    required Set<int> upserted,
    required Set<int> deleted,
    required int? newest,
  }) {
    _changedInCache(upserted.union(deleted));
    if (newest != null && reachedNewest && newest > (newestKnownId ?? -1)) {
      final known = newestKnownId ?? -1;
      final arrived = {
        for (final id in upserted)
          if (id > known) id,
      };
      // An empty chat has no start either.
      seedBoundaries(
        oldestKnownId: oldestKnownId ?? arrived.fold<int>(newest, math.min),
        newestKnownId: newest,
      );
      // The chunk the end was in is loaded, the places past it marked empty:
      // it is refetched, or the new rows would never show.
      for (final id in arrived) {
        if (chunkAt(ChatScrollChunk.chunkOf(id)) == null) continue;
        _$caughtUp.add(id);
        invalidateRange(id, id);
      }
    }
    _removeLoaded(deleted);
    for (final id in upserted) {
      // Only a row the window holds is refetched; the cache holds the
      // server's version already, so that refetch needs no refresh.
      final message = getMessage(id);
      if (message == null) continue;
      if (identityOf?.call(message) != null || isHeld(id)) continue;
      _$caughtUp.add(id);
      invalidateRange(id, id);
    }
  }

  @override
  void dispose() {
    _$unfollowCatchUp?.call();
    _$unfollowCatchUp = null;
    _$unfollowSync?.call();
    _$unfollowSync = null;
    if (_$cache != null) {
      removeMutationListener(_onMutation);
      removeBoundaryListener(_onBoundaries);
    }
    super.dispose();
  }

  // --- Fetch --------------------------------------------------------------

  /// The cache's rows of the span and their messages when it holds the span
  /// whole and every row decodes; null otherwise.
  Future<({List<CachedMessage> rows, List<IChatMessage> messages})?>
  _readComplete(_ChatCache cache, int fromId, int toId) async {
    final span = await _guard(
      cache,
      'read',
      () => cache.store.read(cache.chat, fromId, toId),
    );
    if (span == null || !span.complete) return null;
    final messages = <IChatMessage>[];
    for (final row in span.messages) {
      final message = _decode(cache, row);
      if (message == null) return null;
      messages.add(message);
    }
    return (rows: span.messages, messages: messages);
  }

  /// Whether the span lies in one a refresh just marked stale: its answer
  /// from the cache is fresh. The mark is consumed. A wider span (the
  /// viewport widened its request) is refreshed as usual.
  bool _takeFresh(int fromId, int toId) {
    for (final span in _$freshSpans) {
      if (span.$1 <= fromId && toId <= span.$2) {
        _$freshSpans.remove(span);
        return true;
      }
    }
    return false;
  }

  /// Whether the span holds rows a catch-up just changed; they are
  /// consumed.
  bool _takeCaughtUp(int fromId, int toId) {
    final held = [
      for (final id in _$caughtUp)
        if (id >= fromId && id <= toId) id,
    ];
    _$caughtUp.removeAll(held);
    return held.isNotEmpty;
  }

  Future<void> _refresh(
    _ChatCache cache,
    int fromId,
    int toId,
    List<CachedMessage> served,
  ) => _$refreshing[(fromId, toId)] ??= _reading((changed) async {
    try {
      final List<IChatMessage> fresh;
      try {
        fresh = await fetchFromServer(fromId: fromId, toId: toId);
      } on Object catch (error, stackTrace) {
        _report(
          ChatEventLevel.info,
          CachedChatHistoryOp.refreshFailed,
          cache,
          fields: {'fromId': fromId, 'toId': toId},
          error: error,
          stackTrace: stackTrace,
        );
        return;
      }
      if (isDisposed) return;
      final rows = _confirmedRows(
        cache,
        await _withChanged(cache, fromId, toId, fresh, changed),
      );
      if (rows == null || isDisposed) return;
      final differs = !_sameRows(rows, served);
      _report(
        ChatEventLevel.debug,
        CachedChatHistoryOp.refreshed,
        cache,
        fields: {'fromId': fromId, 'toId': toId, 'changed': differs},
      );
      if (!differs) return;
      final written = await _guard(cache, 'write', () async {
        await cache.store.write(cache.chat, fromId, toId, rows);
        return true;
      });
      if (written == null || isDisposed) return;
      final kept = {for (final row in rows) row.id};
      _removeLoaded([
        for (final row in served)
          if (!kept.contains(row.id)) row.id,
      ]);
      // A row that changed while the span was written may be lost under it:
      // the span is refreshed once more.
      if (!_anyWithin(changed, fromId, toId)) _$freshSpans.add((fromId, toId));
      invalidateRange(fromId, toId);
    } finally {
      unawaited(_$refreshing.remove((fromId, toId)));
    }
  });

  Future<void> _write(
    _ChatCache cache,
    int fromId,
    int toId,
    List<IChatMessage> messages,
  ) async {
    // A span with a row that does not encode is not written: written
    // without it, the row would read as deleted.
    final rows = _confirmedRows(cache, messages);
    if (rows == null) return;
    await _guard(
      cache,
      'write',
      () => cache.store.write(cache.chat, fromId, toId, rows),
    );
  }

  // --- The chat's own changes -----------------------------------------------

  void _onMutation(ChatMutation mutation) {
    final cache = _$cache;
    if (cache == null) return;
    switch (mutation) {
      // Emitted before the rows are written: read them once they are.
      case InsertMutation(:final messageId) || UpdateMutation(:final messageId):
        scheduleMicrotask(() => _rememberIds([messageId]));
      case InsertBatchMutation(:final ids) || UpdateBatchMutation(:final ids):
        scheduleMicrotask(() => _rememberIds(ids));
      case RebaseTailMutation(:final insertedIds):
        _rememberIds(insertedIds);
      case RemoveBatchMutation(:final ids):
        final confirmed = [
          for (final id in ids)
            if (getStagedRemovalMessage(id) case final message?
                when identityOf?.call(message) == null)
              id,
        ];
        if (confirmed.isEmpty) return;
        unawaited(
          _guard(
            cache,
            'delete',
            () => cache.store.delete(cache.chat, confirmed),
          ),
        );
    }
  }

  void _rememberIds(Iterable<int> ids) {
    if (isDisposed) return;
    rememberMessages([for (final id in ids) ?getMessage(id)]);
  }

  void _onBoundaries() {
    final cache = _$cache;
    if (cache == null) return;
    _$boundsDirty = true;
    if (_$boundsSaving) return;
    _$boundsSaving = true;
    // One write per burst of boundary changes, of the latest.
    scheduleMicrotask(() async {
      try {
        while (_$boundsDirty && !isDisposed) {
          _$boundsDirty = false;
          final bounds = CachedChatBounds(
            oldestId: oldestKnownId,
            newestId: newestKnownId,
            reachedOldest: reachedOldest,
            reachedNewest: reachedNewest,
          );
          await _guard(
            cache,
            'writeBounds',
            () => cache.store.writeBounds(cache.chat, bounds),
          );
        }
      } finally {
        _$boundsSaving = false;
      }
    });
  }

  // --- Rows -----------------------------------------------------------------

  /// The cache rows of [messages] the server has (provisional and held rows
  /// left out), or null when one does not encode (reported).
  List<CachedMessage>? _confirmedRows(
    _ChatCache cache,
    Iterable<IChatMessage> messages,
  ) {
    final rows = <int, CachedMessage>{};
    for (final message in messages) {
      if (identityOf?.call(message) != null || isHeld(message.id)) continue;
      try {
        rows[message.id] = cache.codec.encode(message);
      } on Object catch (error, stackTrace) {
        _report(
          ChatEventLevel.warning,
          CachedChatHistoryOp.cacheFailed,
          cache,
          fields: {'stage': 'encode', 'messageId': message.id},
          error: error,
          stackTrace: stackTrace,
        );
        return null;
      }
    }
    return rows.values.toList(growable: false);
  }

  IChatMessage? _decode(_ChatCache cache, CachedMessage row) {
    try {
      return cache.codec.decode(row);
    } on FormatException catch (error, stackTrace) {
      _report(
        ChatEventLevel.warning,
        CachedChatHistoryOp.cacheFailed,
        cache,
        fields: {'stage': 'decode', 'messageId': row.id},
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  static bool _sameRows(List<CachedMessage> a, List<CachedMessage> b) {
    if (a.length != b.length) return false;
    final byId = {for (final row in b) row.id: row};
    return a.every((row) => byId[row.id] == row);
  }

  /// [action]'s result, or null when it failed: the failure is reported as
  /// [stage] and the caller goes on without the cache.
  Future<T?> _guard<T>(
    _ChatCache cache,
    String stage,
    Future<T> Function() action,
  ) async {
    try {
      return await action();
    } on Object catch (error, stackTrace) {
      _report(
        ChatEventLevel.warning,
        CachedChatHistoryOp.cacheFailed,
        cache,
        fields: {'stage': stage},
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  void _report(
    ChatEventLevel level,
    CachedChatHistoryOp op,
    _ChatCache cache, {
    required Map<String, Object> fields,
    Object? error,
    StackTrace? stackTrace,
  }) => ChatDiagnostics.current.emit(
    level,
    ChatEventCategory.navigation,
    op,
    correlation: ChatCorrelation(chatId: cache.chat),
    error: error,
    stackTrace: stackTrace,
    fields: () => fields,
  );
}

/// The cache, the chat's key in it, and the host's codec.
final class _ChatCache {
  const _ChatCache(this.store, this.chat, this.codec);

  final MessageCache store;
  final CachedChatId chat;
  final Codec<IChatMessage, CachedMessage> codec;
}
