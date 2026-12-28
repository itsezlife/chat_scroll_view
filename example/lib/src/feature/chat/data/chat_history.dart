import 'dart:async';
import 'dart:developer' as dev;
import 'dart:math' as math;

import 'package:chat_outbox/chat_outbox.dart'
    show OutboxNumbering, OutboxNumbering$Local, OutboxNumbering$Server;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_open_window.dart';
import 'package:chat_scroll_view_example/src/common/model/placed_rows.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:chat_ui/chat_ui.dart' show ChatMessageArchive;
import 'package:content_model/content_model.dart';

/// A message source whose server keeps the chat's read mark itself.
abstract interface class ChatReadMarkSource {
  /// Whether the server does: the chat opens at [openingReadMark], and what
  /// is read in it is sent back.
  bool get keepsReadMark;

  /// The read mark the chat opens at; null where there is none, and for a
  /// chat that must not wait for it.
  Future<int?> openingReadMark();
}

/// One chat's history, from the device's copy first and its server behind:
/// the one source of the app's chats, whichever server the account is on.
///
/// ## Opening
///
/// [open] answers once the chat's known span is. A server that does not
/// answer within the deadline, or cannot be reached, leaves a chat read
/// before to open from the cache's last span ([openedFromCache]); what it
/// says later is applied then. The rows the chat opens at are the device's
/// own ([openWindow]).
///
/// ## Staying current
///
/// Every span is served from the cache where the cache has it whole, and
/// refreshed behind ([CachedChatHistory]). Account sync writes each change
/// of the chat to the cache and tells the chat; a catch-up does the same for
/// a log too long to list.
///
/// ## Who numbers the rows
///
/// | [OutboxNumbering] | The messages sent into the chat |
/// | --- | --- |
/// | server | the history's own, at the server's ids |
/// | local | the outbox's to place, at ids of the device's own: the history serves the shared messages before them and gives back the rows placed ([PlacedRows]) |
///
/// Under local numbering the ids past the last shared message mean one thing
/// to the server and another to the chat. The cache keeps only the shared
/// ones for the chat, account sync's rows past them are not shown, and the
/// chat's own end is not moved by them. Nobody else changes the shared part,
/// so a chat read before opens from the cache without asking first.
final class ChatHistory extends ChatDataSource
    with PlacedRows, CachedChatHistory
    implements ChatMessageArchive, ChatOpenWindowSource, ChatReadMarkSource {
  /// The history of [chat] on [_remote], not opened: its span is not known
  /// and no cache serves it ([open]).
  ChatHistory(
    this._remote, {
    required this.chat,
    required OutboxNumbering numbering,
  }) : _$shared = switch (numbering) {
         OutboxNumbering$Local() => _$SharedRows(),
         OutboxNumbering$Server() => null,
       };

  /// Opens the history of [chat] on [remote], served from [cache] first and
  /// kept current by [sync] and by each run of [catchUp]. [numbering] says
  /// whose the ids of the messages sent into it are.
  ///
  /// The server's refusal within [deadline], or a server not reached with
  /// nothing cached, fails it.
  static Future<ChatHistory> open(
    ChatHistoryRemote remote, {
    required CachedChatId chat,
    required OutboxNumbering numbering,
    MessageCache? cache,
    SyncEngine? sync,
    MessageCatchUp? catchUp,
    Duration deadline = ChatOpenWindow.deadline,
  }) async {
    final history = ChatHistory(remote, chat: chat, numbering: numbering);
    try {
      await history._open(cache, sync, catchUp, deadline);
    } on Object {
      history.dispose();
      rethrow;
    }
    return history;
  }

  static const String _log = 'chat_history';

  // The engine's chunk: 64 ids from a multiple of 64.
  static const int _chunkSize = 64;

  final ChatHistoryRemote _remote;

  /// The chat, by its key in the message cache.
  final CachedChatId chat;

  // The cache as the chat may read it under local numbering; null under the
  // server's, where the whole of it is the chat's.
  final _$SharedRows? _$shared;

  /// Whether the chat opened from the device's copy ([open]): what it shows
  /// may be older than the server until its end is read again.
  bool get openedFromCache => _$openedFromCache;
  bool _$openedFromCache = false;

  Future<void> _open(
    MessageCache? cache,
    SyncEngine? sync,
    MessageCatchUp? catchUp,
    Duration deadline,
  ) async {
    final shared = _$shared;
    if (cache != null) {
      useMessageCache(
        shared == null ? cache : (shared..rows = cache),
        chat: chat,
        codec: const ChatMessageCacheCodec(),
      );
      // Under local numbering the outbox places what sync brings.
      if (sync != null && shared == null) followSync(sync);
      if (catchUp != null) followCatchUp(catchUp);
    }
    if (shared != null && await restoreBoundsFromCache()) {
      _$openedFromCache = true;
      unawaited(_seedLate(_remote.ends(chat)));
      return;
    }
    final ends = _remote.ends(chat);
    try {
      if (cache != null &&
          !await _answersWithin(ends, deadline) &&
          await restoreBoundsFromCache()) {
        dev.log('Server slow; $chat opens from the cache', name: _log);
        _$openedFromCache = true;
        unawaited(_seedLate(ends));
        return;
      }
      _seedEnds(await ends);
    } on ChatHistoryUnreachable catch (error) {
      if (!await restoreBoundsFromCache()) rethrow;
      dev.log(
        'Server not reached; $chat opens from the cache',
        name: _log,
        error: error,
      );
      _$openedFromCache = true;
    }
  }

  // Whether [future] completes, with a value or an error, within [deadline].
  static Future<bool> _answersWithin(
    Future<Object?> future,
    Duration deadline,
  ) => future
      .then((_) => true, onError: (Object _) => true)
      .timeout(deadline, onTimeout: () => false);

  void _seedEnds(ChatHistoryEnds ends) {
    _$shared?.last = ends.newestId ?? _$SharedRows.none;
    switch (ends) {
      case ChatHistoryEnds(:final newestId?, :final oldestId?):
        seedBoundaries(
          oldestKnownId: oldestId,
          newestKnownId: newestId,
          reachedOldest: true,
          reachedNewest: true,
        );
      case ChatHistoryEnds(:final newestId?):
        seedBoundaries(newestKnownId: newestId, reachedNewest: true);
      case ChatHistoryEnds():
        seedBoundaries(reachedOldest: true, reachedNewest: true);
    }
  }

  // The chat's ends, answered after it opened from the cache: a newer end is
  // the chat's, and every span shown is fetched again, so each is answered
  // from the cache and refreshed. A failure is logged: account sync brings
  // what came meanwhile.
  Future<void> _seedLate(Future<ChatHistoryEnds> ends) async {
    final int? newest;
    try {
      newest = (await ends).newestId;
    } on Object catch (error, stackTrace) {
      dev.log(
        'The end of $chat was not read after it opened from the cache',
        name: _log,
        error: error,
        stackTrace: stackTrace,
      );
      return;
    }
    if (isDisposed) return;
    if (_$shared case final shared?) {
      // Every span read from here on refreshes itself; only a build that ships
      // a longer history moves the end, unless rows were placed past it.
      if (newest == null || newest <= shared.last || _placesRows) return;
      shared.last = newest;
      seedBoundaries(newestKnownId: newest, reachedNewest: true);
      return;
    }
    invalidate();
    if (newest != null && newest > (newestKnownId ?? 0)) {
      seedBoundaries(newestKnownId: newest, reachedNewest: true);
    }
  }

  // Whether the chat goes on past the shared messages: the outbox's rows.
  bool get _placesRows => switch (_$shared) {
    final shared? => (newestKnownId ?? _$SharedRows.none) > shared.last,
    null => false,
  };

  // --- Reads ------------------------------------------------------------------

  @override
  Future<List<IChatMessage>> fetchFromServer({
    required int fromId,
    required int toId,
  }) async {
    final endThen = newestKnownId;
    final range = await _remote.span(chat, fromId: fromId, toId: toId);
    if (!isDisposed) {
      switch (_$shared) {
        case final shared?:
          _seedSharedRange(range, shared);
        case null:
          _seedRange(range, endThen: endThen);
      }
    }
    return range.messages;
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async {
    final rows = await super.fetchRange(fromId: fromId, toId: toId);
    return _$shared == null ? rows : _withPlaced(rows, fromId, toId);
  }

  // [rows] with those the outbox placed over them, and without the ones
  // leaving the chat.
  List<IChatMessage> _withPlaced(
    List<IChatMessage> rows,
    int fromId,
    int toId, {
    bool preferHeld = false,
  }) {
    final placed = placedRows(fromId, toId);
    final removed = pendingRemovalIds;
    final byId = {for (final row in rows) row.id: row, ...placed};
    if (preferHeld) {
      for (var id = fromId; id <= toId; id++) {
        if (getMessage(id) case final held?) byId[id] = held;
      }
    }
    return [
      for (final id in byId.keys.toList()..sort())
        if (!removed.contains(id)) byId[id]!,
    ];
  }

  /// The rows the chat opens at, from the device: the cache's, or none.
  ///
  /// Under local numbering a window the cache does not have is read from the
  /// server too: what it shares ships with the app, and is on the device.
  @override
  Future<List<IChatMessage>> openWindow(int fromId, int toId) async {
    if (_$shared == null) return cachedMessages(fromId, toId);
    final from = math.max(fromId, 0);
    final cached = await cachedSpan(from, toId);
    if (cached != null) return _withPlaced(cached, from, toId);
    // Whole chunks, as the viewport asks for them right after: it finds them
    // in the cache.
    return [
      for (final row in await fetchRange(
        fromId: from ~/ _chunkSize * _chunkSize,
        toId: (toId ~/ _chunkSize + 1) * _chunkSize - 1,
      ))
        if (row.id >= from && row.id <= toId) row,
    ];
  }

  /// The messages of `[fromId, toId]` as the chat holds them now, for a scan
  /// of it: a row the engine holds (edited, sent) first, then the cache's
  /// where it has the span whole, else the server's, kept for the next scan.
  @override
  Future<List<IChatMessage>> messagesBetween(int fromId, int toId) async {
    final rows =
        await cachedSpan(fromId, toId) ??
        await askSpan(
          fromId,
          toId,
          () async => (await _remote.span(
            chat,
            fromId: fromId,
            toId: toId,
            scan: true,
          )).messages,
        );
    return _withPlaced(rows, fromId, toId, preferHeld: true);
  }

  // Seeds the chat's ends from a loaded [range]: an end inside the range is
  // the server's own, one outside is at least as far as what was loaded. A
  // message that came since the range was asked for, the end then [endThen],
  // is not in it and stays the end.
  void _seedRange(ChatHistorySpan range, {required int? endThen}) {
    final ids = range.messages.map((message) => message.id);
    final arrived = switch (newestKnownId) {
      final end? when end > (endThen ?? -1) => end,
      _ => null,
    };
    seedBoundaries(
      oldestKnownId: range.hasOlder
          ? [
              ...ids,
              ?oldestKnownId,
            ].fold<int?>(null, (least, id) => math.min(least ?? id, id))
          : range.oldestId ??
                switch (arrived) {
                  _? => oldestKnownId,
                  null => null,
                },
      newestKnownId: range.hasNewer
          ? [
              ...ids,
              ?newestKnownId,
            ].fold<int?>(null, (most, id) => math.max(most ?? id, id))
          : [
              ?range.newestId,
              ?arrived,
            ].fold<int?>(null, (most, id) => math.max(most ?? id, id)),
      reachedOldest: range.hasOlder ? null : true,
      reachedNewest: range.hasNewer ? null : true,
    );
  }

  // The ends were known as the chat opened. A range only draws them in, to
  // where the server's messages are (the cache's span was of a longer
  // history), and leaves the end to the rows placed past them. It never moves
  // them out: a message deleted here is still the server's until the delete
  // lands.
  void _seedSharedRange(ChatHistorySpan range, _$SharedRows shared) {
    if (_placesRows) return;
    final (oldest, newest) = (range.oldestId, range.newestId);
    if (oldest == null || newest == null) {
      shared.last = _$SharedRows.none;
      seedBoundaries(
        oldestKnownId: null,
        newestKnownId: null,
        reachedOldest: true,
        reachedNewest: true,
      );
      return;
    }
    if (newest < shared.last) shared.last = newest;
    if ((oldestKnownId, newestKnownId) case (
      final knownOldest?,
      final knownNewest?,
    )) {
      final from = math.max(oldest, knownOldest);
      final to = math.min(newest, knownNewest);
      if (from <= to) seedBoundaries(oldestKnownId: from, newestKnownId: to);
    }
  }

  // --- The host's rows ----------------------------------------------------------

  @override
  void insertMessage(
    IChatMessage message, {
    Object? reason,
    bool followSelf = true,
  }) {
    _endShared([message]);
    super.insertMessage(message, reason: reason, followSelf: followSelf);
  }

  @override
  void insertMessages(
    Iterable<IChatMessage> messages, {
    Object? reason,
    bool followSelf = true,
  }) {
    final rows = messages.toList(growable: false);
    _endShared(rows);
    super.insertMessages(rows, reason: reason, followSelf: followSelf);
  }

  @override
  void rebaseTail({
    required List<Object> order,
    List<IChatMessage> insert = const [],
  }) {
    _endShared(insert);
    super.rebaseTail(order: order, insert: insert);
  }

  // A row placed past the chat's end is the device's, whatever the server had
  // at its id: the last shared message may have been deleted since.
  void _endShared(List<IChatMessage> rows) {
    final shared = _$shared;
    if (shared == null) return;
    final end = newestKnownId ?? _$SharedRows.none;
    for (final row in rows) {
      if (row.id > end && row.id <= shared.last) shared.last = row.id - 1;
    }
  }

  // --- Staying current ------------------------------------------------------------

  /// A history too long to list may go on far past the rows the chat has
  /// loaded, which are all that is read again: under the server's numbering
  /// its end is asked for too, or what came past them would never show.
  @override
  void applyUpdates(SyncChatChanges changes) {
    super.applyUpdates(changes);
    if (changes.tooLong && _$shared == null && !isDisposed) {
      unawaited(_followEnd());
    }
  }

  // Moves the chat's end out to the server's. A failure is logged: the next
  // return asks again.
  Future<void> _followEnd() async {
    try {
      final ChatHistoryEnds(:newestId) = await _remote.ends(chat);
      if (isDisposed || newestId == null || !reachedNewest) return;
      if (newestId > (newestKnownId ?? -1)) {
        seedBoundaries(newestKnownId: newestId);
      }
    } on Object catch (error, stackTrace) {
      dev.log(
        'The end of $chat was not read again',
        name: _log,
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// Under local numbering only the shared messages of [outcome] are the
  /// chat's; the outbox has the rest.
  @override
  void applyCatchUp(CatchUpOutcome outcome) => super.applyCatchUp(switch ((
    _$shared,
    outcome,
  )) {
    (final shared?, CatchUpOutcome$Applied(:final upserted, :final deleted)) =>
      CatchUpOutcome.applied(
        upserted: {
          for (final id in upserted)
            if (id <= shared.last) id,
        },
        deleted: {
          for (final id in deleted)
            if (id <= shared.last) id,
        },
      ),
    _ => outcome,
  });

  // --- The read mark ----------------------------------------------------------------

  @override
  bool get keepsReadMark => _remote.keepsReadMarks;

  /// Null for a chat opened from the device's copy: offline it opens at its
  /// saved reading position, without an unread separator, and with a slow
  /// server it does not wait for the mark either; the end read again reports
  /// what came while away. Null too when the server cannot be asked.
  @override
  Future<int?> openingReadMark() async {
    if (!keepsReadMark || openedFromCache) return null;
    try {
      return await _remote.readMark(chat);
    } on Object catch (error, stackTrace) {
      dev.log(
        'Read mark unreachable; opening without one',
        name: _log,
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }
}

/// The cache of a chat whose sent messages the device numbers, as its history
/// may use it: the messages up to [last], which are the server's under the
/// same ids. The rows past it are account sync's, under ids that are not the
/// chat's: they are neither read nor written here, and a span of them alone
/// is whole and empty.
final class _$SharedRows implements MessageCache {
  /// No shared message.
  static const int none = -1;

  /// The cache itself.
  late MessageCache rows;

  /// The last shared message; [none] before the chat's end is known.
  int last = none;

  @override
  Future<CachedSpan> read(CachedChatId chat, int fromId, int toId) async =>
      fromId > last
      ? const CachedSpan([], complete: true)
      : await rows.read(chat, fromId, math.min(toId, last));

  @override
  Future<void> write(
    CachedChatId chat,
    int fromId,
    int toId,
    List<CachedMessage> messages,
  ) async {
    if (fromId > last) return;
    await rows.write(chat, fromId, math.min(toId, last), _shared(messages));
  }

  @override
  Future<void> put(CachedChatId chat, List<CachedMessage> messages) async {
    final shared = _shared(messages);
    if (shared.isNotEmpty) await rows.put(chat, shared);
  }

  List<CachedMessage> _shared(List<CachedMessage> messages) => [
    for (final message in messages)
      if (message.id <= last) message,
  ];

  @override
  Future<void> delete(CachedChatId chat, Iterable<int> ids) async {
    final shared = [
      for (final id in ids)
        if (id <= last) id,
    ];
    if (shared.isNotEmpty) await rows.delete(chat, shared);
  }

  @override
  Future<CachedChatBounds?> readBounds(CachedChatId chat) async {
    final bounds = await rows.readBounds(chat);
    if (bounds != null) last = bounds.newestId ?? none;
    return bounds;
  }

  // The chat's end past the shared messages is the outbox's to restore.
  @override
  Future<void> writeBounds(CachedChatId chat, CachedChatBounds bounds) {
    final CachedChatBounds(:oldestId, :newestId, :reachedOldest) = bounds;
    return rows.writeBounds(chat, switch ((oldestId, newestId)) {
      (final oldest?, _) when oldest > last => const CachedChatBounds(
        reachedOldest: true,
        reachedNewest: true,
      ),
      (_, final newest?) when newest > last => CachedChatBounds(
        oldestId: oldestId,
        newestId: last,
        reachedOldest: reachedOldest,
        reachedNewest: true,
      ),
      _ => bounds,
    });
  }

  @override
  Future<String?> readCursor(CachedChatId chat) => rows.readCursor(chat);

  @override
  Future<void> writeCursor(CachedChatId chat, String cursor) =>
      rows.writeCursor(chat, cursor);

  @override
  Future<List<CachedChatId>> readChats() => rows.readChats();

  @override
  Future<void> clearChat(CachedChatId chat) => rows.clearChat(chat);

  @override
  Future<void> clear() => rows.clear();
}
