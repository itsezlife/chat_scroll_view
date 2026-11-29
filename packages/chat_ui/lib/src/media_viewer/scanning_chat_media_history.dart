import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/src/media_viewer/chat_media_history.dart';
import 'package:chat_ui/src/media_viewer/chat_message_archive.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart'
    show
        ChangeNotifier,
        ErrorDescription,
        FlutterError,
        FlutterErrorDetails,
        listEquals;

/// A [ChatMediaHistory] that scans the chat's own history: a chat whose
/// messages the client holds, or can fetch, by id.
///
/// It keeps an index of each message's entries, built a chunk of ids at a
/// time (the engine's chunk of 64) and kept: a chunk is read once through
/// the chat's [ChatMessageArchive]. A question never waits for the whole
/// chat. It reads the chunk of the entry asked about and the two beside it
/// when it has not yet, and answers from the run of read chunks around the
/// entry; a count lies past a chunk not read yet is left out
/// ([ChatMediaSlice.counted]). Then it reads the rest in the background,
/// outward from that entry, one chunk per turn of the event loop, and tells
/// its listeners as entries turn up and once the whole chat is read, when
/// the counts are known.
///
/// Mutations of the data source (an insert, an edit, a removal, a move of
/// the provisional tail) keep the index current. A message the source learns
/// of without a mutation (a page fetched past the newest known id) is not
/// in it: a host whose history grows that way answers with a server search
/// instead.
///
/// One per chat, created and disposed with the chat's per-chat set
/// (ADR 029).
final class ScanningChatMediaHistory
    with ChangeNotifier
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

  // The engine's chunk: 64 ids from a multiple of 64. The archive of a
  // source that only fetches reads whole ones, so a read of one costs one
  // fetch.
  static const int _chunkBits = 6;
  static const int _chunkSize = 1 << _chunkBits;

  final ChatDataSource _source;
  final ChatMediaEntriesOf _entriesOf;

  /// The data source the history reads.
  ChatDataSource get source => _source;
  final ChatMessageArchive _archive;

  // The entries of each message that has any, by message id; only messages
  // of chunks read.
  final SplayTreeMap<int, List<ChatMediaEntry>> _byMessage = SplayTreeMap();
  // Which message holds each item, to hold item ids unique in the chat.
  final Map<MediaItemId, int> _messageOf = {};
  // The chunks read, and those being read (one read per chunk at a time).
  final Set<int> _indexed = {};
  final Map<int, Future<bool>> _$reading = {};
  // Each list over the run of read chunks it was made for; dropped on every
  // change of the index.
  final Map<ChatMediaFilter, _Run> _$runs = {};

  // Messages a mutation named, read again once the mutation has written
  // them (an insert is told before it is stored).
  final Set<int> _dirty = {};
  bool _flushScheduled = false;
  bool _disposed = false;

  // The background read: the chunk it spreads from, whether it runs, and
  // who waits for its end.
  int? _focus;
  bool _$walking = false;
  bool _walked = false;
  Completer<void>? _$indexed;
  bool _notifyScheduled = false;

  // --- Questions ------------------------------------------------------------

  @override
  Future<ChatMediaSlice?> around(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int before = 48,
    int after = 48,
  }) async {
    final chunk = messageId >> _chunkBits;
    await _readNear(chunk, older: true, newer: true);
    if (_disposed) return null;
    _walkFrom(chunk);
    final run = _runOf(chunk, filter);
    final at = run?.positionOf(messageId, item);
    if (run == null || at == null) return null;
    return run.slice(at - before, at + after + 1);
  }

  @override
  Future<ChatMediaSlice?> before(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int limit = 48,
  }) async {
    final chunk = messageId >> _chunkBits;
    await _readNear(chunk, older: true, newer: false);
    if (_disposed) return null;
    final run = _runOf(chunk, filter);
    final at = run?.positionOf(messageId, item);
    if (run == null || at == null) return null;
    return run.slice(at - limit, at);
  }

  @override
  Future<ChatMediaSlice?> after(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int limit = 48,
  }) async {
    final chunk = messageId >> _chunkBits;
    await _readNear(chunk, older: false, newer: true);
    if (_disposed) return null;
    final run = _runOf(chunk, filter);
    final at = run?.positionOf(messageId, item);
    if (run == null || at == null) return null;
    return run.slice(at + 1, at + 1 + limit);
  }

  /// Reads every chunk of the chat not read yet, in the background as a
  /// question would start it; completes once the whole chat is indexed and
  /// the counts are known.
  Future<void> whenIndexed() {
    final done = _$indexed ??= Completer<void>();
    _walkFrom(_focus ?? _newestChunk ?? 0);
    return done.future;
  }

  /// Stops following the data source, and the background read.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _source.removeMutationListener(_onMutation);
    if (_$indexed case final done? when !done.isCompleted) done.complete();
    super.dispose();
  }

  // --- Index ----------------------------------------------------------------

  int? get _oldestChunk => switch (_archive.oldestKnownId) {
    final id? => id >> _chunkBits,
    null => null,
  };

  int? get _newestChunk => switch (_archive.newestKnownId) {
    final id? => id >> _chunkBits,
    null => null,
  };

  bool _inChat(int chunk) => switch ((_oldestChunk, _newestChunk)) {
    (final oldest?, final newest?) => chunk >= oldest && chunk <= newest,
    _ => false,
  };

  // The chunk of an entry asked about, and the ones beside it on the sides
  // asked: what a question reads before it answers.
  Future<void> _readNear(
    int chunk, {
    required bool older,
    required bool newer,
  }) async {
    final chunks = [
      if (older) chunk - 1,
      chunk,
      if (newer) chunk + 1,
    ].where(_inChat);
    await Future.wait([for (final chunk in chunks) _read(chunk)]);
  }

  // Reads [chunk] once; whether the lists changed.
  Future<bool> _read(int chunk) {
    if (_indexed.contains(chunk)) return Future.value(false);
    // A block body: `remove` answers the read itself, and a future handed
    // back to `whenComplete` is waited for, so the read would wait on
    // itself.
    return _$reading[chunk] ??= _readChunk(chunk).whenComplete(() {
      _$reading.remove(chunk);
    });
  }

  Future<bool> _readChunk(int chunk) async {
    final oldest = _archive.oldestKnownId;
    final newest = _archive.newestKnownId;
    if (oldest == null || newest == null) return false;
    final from = math.max(oldest, chunk << _chunkBits);
    final to = math.min(newest, (chunk << _chunkBits) + _chunkSize - 1);
    final messages = to < from
        ? const <IChatMessage>[]
        : await _archive.messagesBetween(from, to);
    if (_disposed) return false;
    var changed = false;
    for (final message in messages) {
      changed |= _put(message.id, _entriesIn(message));
    }
    _indexed.add(chunk);
    _$runs.clear();
    // What a mutation named while the chunk was read is read again, from
    // the source as it holds it now.
    for (final id in [..._dirty]) {
      if (id >> _chunkBits != chunk) continue;
      _dirty.remove(id);
      changed |= _putHeld(id);
    }
    return changed;
  }

  // Reads the chunks not read yet, outward from [chunk] (the entry last
  // asked about), one per turn of the event loop so frames go on between.
  void _walkFrom(int chunk) {
    _focus = chunk;
    if (_$walking || _disposed) return;
    _$walking = true;
    unawaited(_walk());
  }

  Future<void> _walk() async {
    var read = false;
    Object? failure;
    StackTrace? failureStack;
    try {
      while (!_disposed) {
        final next = _nextUnread();
        if (next == null) break;
        read = true;
        if (await _read(next)) _notifySoon();
        await Future<void>.delayed(Duration.zero);
      }
    } on Object catch (error, stackTrace) {
      // A chunk that cannot be read stops the background read: the counts
      // stay unknown, and the next question starts it again.
      failure = error;
      failureStack = stackTrace;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'chat_ui',
          context: ErrorDescription('while indexing the chat media history'),
        ),
      );
    } finally {
      _$walking = false;
    }
    if (_disposed) return;
    if (_$indexed case final done?) {
      _$indexed = null;
      if (failure case final error?) {
        done.completeError(error, failureStack);
      } else {
        done.complete();
      }
    }
    if (failure != null) return;
    _walked = true;
    // The counts are known now.
    if (read) notifyListeners();
  }

  // The chunk not read yet nearest to the focus, the older side first on a
  // tie; null once every chunk of the chat is read.
  int? _nextUnread() {
    final oldest = _oldestChunk;
    final newest = _newestChunk;
    final focus = _focus;
    if (oldest == null || newest == null || focus == null) return null;
    final start = focus.clamp(oldest, newest);
    for (var step = 0; ; step++) {
      final down = start - step;
      final up = start + step;
      if (down < oldest && up > newest) return null;
      if (down >= oldest && !_indexed.contains(down)) return down;
      if (up <= newest && !_indexed.contains(up)) return up;
    }
  }

  // The run of read chunks around [chunk], as [filter]'s list; null when
  // [chunk] is not read.
  _Run? _runOf(int chunk, ChatMediaFilter filter) {
    if (!_indexed.contains(chunk)) return null;
    final oldest = _oldestChunk;
    final newest = _newestChunk;
    if (oldest == null || newest == null) return null;
    if (_$runs[filter] case final run? when run.contains(chunk)) return run;
    var low = chunk;
    while (low > oldest && _indexed.contains(low - 1)) {
      low--;
    }
    var high = chunk;
    while (high < newest && _indexed.contains(high + 1)) {
      high++;
    }
    final from = low << _chunkBits;
    final to = (high << _chunkBits) + _chunkSize - 1;
    final entries = <ChatMediaEntry>[];
    for (final MapEntry(key: id, value: messageEntries) in _byMessage.entries) {
      if (id < from) continue;
      if (id > to) break;
      for (final entry in messageEntries) {
        if (filter.admits(entry.item.kind)) entries.add(entry);
      }
    }
    return _$runs[filter] = _Run(
      low: low,
      high: high,
      entries: entries,
      startsTheChat: low == oldest,
      endsTheChat: high == newest,
    );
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

  // Sets the entries of [messageId] from the source as it holds it now:
  // gone (removed, or not stored) or provisional, they leave the lists.
  bool _putHeld(int messageId) =>
      _put(messageId, switch (_source.getMessage(messageId)) {
        final message? => _entriesIn(message),
        null => const [],
      });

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
    _$runs.clear();
    return true;
  }

  // One notification for the chunks a turn of the background read found
  // entries in.
  void _notifySoon() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    scheduleMicrotask(() {
      _notifyScheduled = false;
      if (!_disposed) notifyListeners();
    });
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

  // Reads each message a mutation named as the source holds it now. A
  // message of a chunk not read is left to that chunk's read, which reads
  // it as it is then; one of a chunk being read waits for that read.
  void _flush() {
    _flushScheduled = false;
    if (_disposed) return;
    var changed = false;
    var unread = false;
    for (final id in [..._dirty]) {
      final chunk = id >> _chunkBits;
      if (_indexed.contains(chunk)) {
        _dirty.remove(id);
        changed |= _putHeld(id);
      } else if (!_$reading.containsKey(chunk)) {
        _dirty.remove(id);
        unread = true;
      }
    }
    if (changed) notifyListeners();
    // A chunk the chat grew into after the background read ended: read it
    // too, so the counts stay known.
    if (unread && _walked) _walkFrom(_focus ?? _newestChunk ?? 0);
  }
}

// One list over a run of read chunks: its entries in order, and whether it
// reaches each end of the chat (only then is a count on that side known).
final class _Run {
  _Run({
    required this.low,
    required this.high,
    required this.entries,
    required this.startsTheChat,
    required this.endsTheChat,
  });

  final int low;
  final int high;
  final List<ChatMediaEntry> entries;
  final bool startsTheChat;
  final bool endsTheChat;

  bool contains(int chunk) => chunk >= low && chunk <= high;

  // The place of the entry [item] of [messageId]: the first entry of the
  // message by a binary search on message ids, then its items.
  int? positionOf(int messageId, MediaItemId item) {
    var lowAt = 0;
    var highAt = entries.length;
    while (lowAt < highAt) {
      final mid = (lowAt + highAt) >> 1;
      if (entries[mid].messageId < messageId) {
        lowAt = mid + 1;
      } else {
        highAt = mid;
      }
    }
    for (
      var i = lowAt;
      i < entries.length && entries[i].messageId == messageId;
      i++
    ) {
      if (entries[i].id == item) return i;
    }
    return null;
  }

  ChatMediaSlice slice(int from, int to) {
    final start = math.max(0, from);
    final end = math.min(entries.length, math.max(start, to));
    return ChatMediaSlice(
      entries: List.unmodifiable(entries.sublist(start, end)),
      skippedBefore: startsTheChat ? start : null,
      skippedAfter: endsTheChat ? entries.length - end : null,
    );
  }
}
