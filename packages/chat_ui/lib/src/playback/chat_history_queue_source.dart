import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/src/media_viewer/chat_message_archive.dart';
import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:chat_ui/src/playback/chat_playback_history.dart';
import 'package:chat_ui/src/playback/chat_playback_op.dart';
import 'package:chat_ui/src/playback/playback_source_listeners.dart';
import 'package:content_model/content_model.dart'
    show ChatDiagnostics, ChatEventCategory, ChatEventLevel, SyncChatChanges;
import 'package:mpx_player/mpx_player.dart';

/// The items of a chat's history that play in one slot, as a queue's source:
/// its voices and round videos, or its music, oldest first.
///
/// It belongs to the queue, not to the chat's screen. It opens the history
/// when the queue starts to listen, or asks for a page, and closes it with the
/// queue; opened again it goes on.
///
/// Pages are read outward from an item, a chunk of ids at a time, through the
/// chat's [ChatMessageArchive]; at hand are the rows the data source holds
/// beside it without a gap. A chat where what plays is rare is read far for a
/// page: a host whose server can search it answers with that, through a
/// [PlaybackQueueSource] of its own.
///
/// | What happens to the chat | What the queue is told |
/// | --- | --- |
/// | a message comes, or is edited | its items, put |
/// | its content is opened | its items, put as listened to |
/// | it is deleted, or an edit takes an item out | the item, removed |
/// | the user's own message is confirmed at another place | its items, put |
///
/// A message still being sent is in no page.
final class ChatHistoryQueueSource extends PlaybackSourceListeners {
  /// The items that play in the slot of [start], which the queue starts at.
  ///
  /// [shown] is what the screen has, for a queue that goes no further than the
  /// rows that are here (`PlaybackReach.atHand`): the history opened for it
  /// starts with none. It may be disposed at any time.
  ///
  /// Throws an [ArgumentError] when [start] is nothing the shared player
  /// plays ([ChatPlaybackEntry.toItem]).
  ChatHistoryQueueSource({
    required ChatPlaybackEntry start,
    required ChatPlaybackHistoryOpener open,
    required ChatPlaybackEntriesOf entriesOf,
    ChatDataSource? shown,
  }) : _opener = open,
       _entriesOf = entriesOf,
       _shown = shown,
       _start = switch (start.toItem()) {
         final item? => item,
         null => throw ArgumentError.value(start, 'start', 'does not play'),
       } {
    _known[start.messageId] = (row: null, items: [_start], indexes: const [0]);
    _places[_start.key] = (message: start.messageId, index: 0);
  }

  // The data source's chunk: 64 ids from a multiple of 64. A read of one costs
  // one fetch.
  static const int _chunkBits = 6;

  final ChatPlaybackHistoryOpener _opener;
  final ChatPlaybackEntriesOf _entriesOf;
  final PlaybackItem _start;
  ChatDataSource? _shown;

  ChatPlaybackHistory? _history;
  late ChatMessageArchive _archive;
  void Function()? _stopFollowing;
  int _holds = 0;

  /// The newest id heard of; the data source may learn of it later.
  int? _newest;

  /// The items of each message read that has any, and the row they were read
  /// from.
  final Map<int, _Read> _known = {};

  /// Where each item ever read was last.
  final Map<PlaybackItemKey, _Place> _places = {};

  /// The messages to read again, and those that are gone for certain.
  final Set<int> _dirty = {};
  final Set<int> _gone = {};
  bool _isReading = false;

  // --- The history, while someone needs it ---

  @override
  void onHeard() => _hold();

  @override
  void onUnheard() => _letGo();

  ChatPlaybackHistory _hold() {
    _holds++;
    if (_history case final history?) return history;
    final history = _history = _opener();
    final source = history.source;
    _archive = ChatMessageArchive.of(source);
    _newest = source.newestKnownId;
    source
      ..addMutationListener(_onMutation)
      ..addDataListener(_onData)
      ..addBoundaryListener(_onBoundary);
    _stopFollowing = history.follow?.call(_onChanges);
    return history;
  }

  void _letGo() {
    if (--_holds > 0) return;
    final history = _history!;
    _history = null;
    _stopFollowing?.call();
    _stopFollowing = null;
    _dirty.clear();
    _gone.clear();
    history.source
      ..removeMutationListener(_onMutation)
      ..removeDataListener(_onData)
      ..removeBoundaryListener(_onBoundary);
    history.onClose();
  }

  int? _newestOf(ChatDataSource source) =>
      switch ((source.newestKnownId, _newest)) {
        (final known?, final heard?) => math.max(known, heard),
        (final known, final heard) => known ?? heard,
      };

  // --- Its pages ---

  @override
  Future<PlaybackPage> page(PlaybackPageRequest request) async {
    final wasHeard = isHeard;
    final source = _hold().source;
    try {
      final from = request.from;
      if (from != null && !_places.containsKey(from)) {
        return const PlaybackPage([], isEnd: false);
      }
      final walk = _Walk(request, _places);
      if (request.onlyAtHand) return _atHand(_rowsBeside(walk, source), walk);
      while (true) {
        final range = _chunkBeside(walk, source);
        if (range == null) return walk.page(isEnd: _isWhole(source, walk));
        final (first, last) = range;
        final messages = await _archive.messagesBetween(first, last);
        final read = {
          for (final message in messages)
            message.id: _read(message.id, message, source),
        };
        _take(read, tellsNew: false);
        for (final id
            in walk.isNewer ? read.keys : read.keys.toList().reversed) {
          if (walk.takes(read[id]!.items)) return walk.page(isEnd: false);
        }
        walk.at = walk.isNewer ? last + 1 : first - 1;
        // Frames go on between the chunks, and nobody may want the rest.
        await Future<void>.delayed(Duration.zero);
        if (wasHeard && !isHeard) return walk.page(isEnd: false);
      }
    } finally {
      _letGo();
    }
  }

  /// The ids to read next: what is left of a chunk, or null past the chat.
  (int, int)? _chunkBeside(_Walk walk, ChatDataSource source) {
    final oldest = _archive.oldestKnownId ?? source.oldestKnownId;
    final newest = _newestOf(source);
    if (oldest == null || newest == null) return null;
    final at = walk.at ??= walk.isNewer ? oldest : newest;
    final chunk = at >> _chunkBits;
    return walk.isNewer
        ? at > newest
              ? null
              : (
                  math.max(at, oldest),
                  math.min(((chunk + 1) << _chunkBits) - 1, newest),
                )
        : at < oldest
        ? null
        : (math.max(chunk << _chunkBits, oldest), math.min(at, newest));
  }

  /// Whether the chat has nothing past the ids the source knows.
  bool _isWhole(ChatDataSource source, _Walk walk) =>
      walk.isNewer ? source.reachedNewest : source.reachedOldest;

  /// The rows that are here: those on the screen the queue was started from,
  /// while they last.
  ChatDataSource _rowsBeside(_Walk walk, ChatDataSource source) {
    final shown = _shown;
    if (shown == null || shown.isDisposed) {
      _shown = null;
      return source;
    }
    final at = walk.at;
    return at == null || shown.getMessage(at) == null ? source : shown;
  }

  PlaybackPage _atHand(ChatDataSource source, _Walk walk) {
    final oldest = source.oldestKnownId;
    final newest = _newestOf(source);
    if (oldest == null || newest == null) {
      return walk.page(isEnd: _isWhole(source, walk));
    }
    var id = walk.at ?? (walk.isNewer ? oldest : newest);
    while (id >= oldest && id <= newest) {
      switch (source.getMessage(id)) {
        case final message?:
          final read = _read(id, message, source);
          _take({id: read}, tellsNew: false);
          if (walk.takes(read.items)) return walk.page(isEnd: false);
        case null when !source.isConfirmedAbsent(id):
          return walk.page(isEnd: false);
        case null:
          break;
      }
      id += walk.isNewer ? 1 : -1;
    }
    return walk.page(isEnd: _isWhole(source, walk));
  }

  @override
  int compare(PlaybackItem a, PlaybackItem b) =>
      _placeOf(a).compareTo(_placeOf(b));

  _Place _placeOf(PlaybackItem item) =>
      _places[item.key] ??
      (message: ChatPlaybackEntry.of(item)!.messageId, index: 0);

  // --- What its messages have ---

  /// What the row at [id] has. A message still being sent moves and keeps the
  /// id it came with, so its own is not asked.
  _Read _read(int id, IChatMessage message, ChatDataSource source) {
    final isSending = source.identityOf?.call(message) != null;
    final items = <PlaybackItem>[];
    final indexes = <int>[];
    for (final (index, entry) in _entriesOf(message).indexed) {
      final item = entry.copyWith(messageId: id).toItem();
      if (item == null || !_isOfSlot(item)) continue;
      final isKnown = _places.containsKey(item.key);
      if (isSending && !isKnown) continue;
      items.add(item);
      indexes.add(index);
    }
    return (row: message, items: items, indexes: indexes);
  }

  bool _isOfSlot(PlaybackItem item) =>
      PlaybackSlotKind.of(item.kind) == PlaybackSlotKind.of(_start.kind);

  /// Takes what was [read] of messages by id, and tells what that changed.
  /// Items not known before are told of only when [tellsNew].
  void _take(Map<int, _Read> read, {required bool tellsNew}) {
    final before = <PlaybackItemKey, PlaybackItem>{};
    void forget(int message) {
      for (final item
          in _known.remove(message)?.items ?? const <PlaybackItem>[]) {
        before[item.key] = item;
      }
    }

    read.forEach((message, now) {
      forget(message);
      for (final item in now.items) {
        final place = _places[item.key];
        if (place != null && place.message != message) forget(place.message);
      }
    });
    final changes = <PlaybackSourceChange>[];
    read.forEach((message, now) {
      if (now.items.isEmpty) return;
      _known[message] = now;
      for (final (at, item) in now.items.indexed) {
        _places[item.key] = (message: message, index: now.indexes[at]);
        final was = before.remove(item.key);
        final isChanged =
            was == null ||
            ChatPlaybackEntry.of(was) != ChatPlaybackEntry.of(item);
        if (isChanged && (was != null || tellsNew)) {
          changes.add(PlaybackSourceChange.put(item));
        }
      }
    });
    for (final key in before.keys) {
      changes.add(PlaybackSourceChange.removed(key));
    }
    changes.forEach(tell);
  }

  // --- What happens to it ---

  void _onMutation(ChatMutation mutation) {
    switch (mutation) {
      case InsertMutation(:final messageId) || UpdateMutation(:final messageId):
        _dirty.add(messageId);
      case InsertBatchMutation(:final ids) || UpdateBatchMutation(:final ids):
        _dirty.addAll(ids);
      case RemoveBatchMutation(:final ids):
        _dirty.addAll(ids);
        _gone.addAll(ids);
      case RebaseTailMutation(
        :final insertedIds,
        :final moved,
        :final removedIds,
      ):
        _dirty
          ..addAll(insertedIds)
          ..addAll(moved.keys)
          ..addAll(moved.values)
          ..addAll(removedIds);
    }
    _readSoon();
  }

  // A fetch wrote rows: those known may have changed, or be gone.
  void _onData() {
    final source = _history!.source;
    for (final MapEntry(key: id, value: known) in _known.entries) {
      final row = source.getMessage(id);
      if (row == null
          ? source.isConfirmedAbsent(id)
          : !identical(row, known.row)) {
        _dirty.add(id);
      }
    }
    _readSoon();
  }

  void _onBoundary() {
    final history = _history!;
    final newest = history.source.newestKnownId;
    final heard = _newest;
    if (newest == null || (heard != null && newest <= heard)) return;
    _newest = newest;
    // The account's changes name what came; without them it is what lies past
    // the newest message there was.
    if (history.follow != null || heard == null) return;
    for (var id = heard + 1; id <= newest; id++) {
      _dirty.add(id);
    }
    _readSoon();
  }

  void _onChanges(SyncChatChanges changes) {
    _dirty
      ..addAll(changes.upserted)
      ..addAll(changes.deleted);
    _gone
      ..addAll(changes.deleted)
      ..removeAll(changes.upserted);
    for (final id in [?changes.newestId, ...changes.upserted]) {
      if (_newest == null || id > _newest!) _newest = id;
    }
    _take({
      for (final id in changes.opened.keys)
        if (_known[id] case final known?) id: _opened(known),
    }, tellsNew: false);
    _readSoon();
  }

  static _Read _opened(_Read read) => (
    row: read.row,
    items: [
      for (final item in read.items)
        ChatPlaybackEntry.of(item)!.copyWith(isOpened: true).toItem()!,
    ],
    indexes: read.indexes,
  );

  // An insert is told before its row is written, so the rows are read after
  // it.
  void _readSoon() {
    if (_isReading || _dirty.isEmpty) return;
    _isReading = true;
    scheduleMicrotask(() async {
      try {
        while (_dirty.isNotEmpty) {
          await _readAgain();
        }
      } finally {
        _isReading = false;
      }
    });
  }

  Future<void> _readAgain() async {
    final source = _history!.source;
    final ids = _dirty.toList()..sort();
    final gone = {..._gone};
    _dirty.clear();
    _gone.clear();
    final read = <int, _Read>{};
    final away = <int, List<int>>{};
    for (final id in ids) {
      if (source.getMessage(id) case final message? when !gone.contains(id)) {
        read[id] = _read(id, message, source);
      } else if (gone.contains(id) || source.isConfirmedAbsent(id)) {
        read[id] = (row: null, items: const [], indexes: const []);
      } else {
        (away[id >> _chunkBits] ??= []).add(id);
      }
    }
    if (away.isEmpty) return _take(read, tellsNew: true);
    _hold();
    try {
      for (final ids in away.values) {
        for (final message in await _archive.messagesBetween(
          ids.first,
          ids.last,
        )) {
          if (!ids.contains(message.id)) continue;
          read[message.id] = _read(message.id, message, source);
        }
      }
    } on Exception catch (error, stackTrace) {
      // What could not be read is told with the next page that has it.
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.media,
        ChatPlaybackOp.changesUnread,
        fields: () => {'messages': away.values.expand((ids) => ids).length},
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      _take(read, tellsNew: true);
      _letGo();
    }
  }
}

/// Where an item is in the chat: its message, then its place among what that
/// has to play.
typedef _Place = ({int message, int index});

extension on _Place {
  int compareTo(_Place other) => message == other.message
      ? index.compareTo(other.index)
      : message.compareTo(other.message);
}

/// What a message has to play, with the place of each item in it, and the row it
/// was read from.
typedef _Read = ({
  IChatMessage? row,
  List<PlaybackItem> items,
  List<int> indexes,
});

/// One question's way from an item to an end of the chat.
final class _Walk {
  _Walk(this._request, this._places) : at = _places[_request.from]?.message;

  final PlaybackPageRequest _request;
  final Map<PlaybackItemKey, _Place> _places;

  /// The id to go on from; null for the end the way starts at.
  int? at;

  /// What was found, the nearest first.
  final List<PlaybackItem> _items = [];

  bool get isNewer => _request.towards == PlaybackEnd.newest;

  /// Takes those of one message that lie on the way; whether that is enough.
  bool takes(List<PlaybackItem> items) {
    final from = _places[_request.from];
    for (final item in isNewer ? items : items.reversed) {
      if (_items.length == _request.limit) return true;
      final side = from == null ? null : _places[item.key]!.compareTo(from);
      if (side == null || (isNewer ? side > 0 : side < 0)) _items.add(item);
    }
    return _items.length == _request.limit;
  }

  PlaybackPage page({required bool isEnd}) =>
      PlaybackPage(isNewer ? _items : _items.reversed.toList(), isEnd: isEnd);
}
