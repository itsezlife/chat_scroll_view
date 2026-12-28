import 'dart:math' as math;

import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:chat_ui/src/playback/chat_playback_list.dart';
import 'package:chat_ui/src/playback/playback_source_listeners.dart';
import 'package:mpx_player/mpx_player.dart';

/// The items of a host's [ChatPlaybackList] that play in one slot, as a
/// queue's source, in the list's own order.
///
/// It listens to the list while the queue listens to it, and has the list load
/// more when the queue asks past what is loaded. It does not own the list.
final class ChatListQueueSource extends PlaybackSourceListeners {
  /// The items of [list] that play in [slot].
  ChatListQueueSource(this.list, {required this.slot});

  /// The list.
  final ChatPlaybackList list;

  /// The slot its items play in.
  final PlaybackSlotKind slot;

  List<PlaybackItem> _items = [];

  /// The order of every item there ever was; one that is gone keeps its place
  /// beside the one before it.
  Map<PlaybackItemKey, int> _ranks = {};

  /// The ends more is being loaded at.
  final List<PlaybackEnd> _$loading = [];

  @override
  void onHeard() {
    // What happened before is no news.
    _look(tells: false);
    list.addListener(_look);
  }

  @override
  void onUnheard() => list.removeListener(_look);

  @override
  Future<PlaybackPage> page(PlaybackPageRequest request) async {
    final PlaybackPageRequest(:from, :towards, :limit) = request;
    final isNewer = towards == PlaybackEnd.newest;
    while (true) {
      _look();
      final rank = _ranks[from];
      if (from != null && rank == null) {
        return const PlaybackPage([], isEnd: false);
      }
      final beyond = [
        for (final item in _items)
          if (rank == null ||
              (isNewer ? _ranks[item.key]! > rank : _ranks[item.key]! < rank))
            item,
      ];
      final hasMore = list.hasMore(towards);
      if (beyond.isNotEmpty || !hasMore || request.onlyAtHand) {
        final past = math.max(0, beyond.length - limit);
        return PlaybackPage(
          isNewer
              ? beyond.sublist(0, beyond.length - past)
              : beyond.sublist(past),
          isEnd: past == 0 && !hasMore,
        );
      }
      final before = list.entries.length;
      _$loading.add(towards);
      try {
        await list.loadMore(towards);
        _look();
      } finally {
        _$loading.remove(towards);
      }
      // It says there is more and brings none: the queue asks again later.
      if (list.entries.length == before && list.hasMore(towards)) {
        return const PlaybackPage([], isEnd: false);
      }
    }
  }

  @override
  int compare(PlaybackItem a, PlaybackItem b) {
    if (!_ranks.containsKey(a.key) || !_ranks.containsKey(b.key)) _look();
    return (_ranks[a.key] ?? -1).compareTo(_ranks[b.key] ?? -1);
  }

  /// Takes the list as it is now and tells what changed since the last look.
  void _look({bool tells = true}) {
    final before = {for (final item in _items) item.key: item};
    final items = [
      for (final entry in list.entries)
        if (entry.toItem() case final item?
            when PlaybackSlotKind.of(item.kind) == slot)
          if (before[item.key] case final was?
              when ChatPlaybackEntry.of(was) == entry)
            was
          else
            item,
    ];
    final oldest = items.indexWhere((item) => before.containsKey(item.key));
    final newest = items.lastIndexWhere((item) => before.containsKey(item.key));
    final changes = <PlaybackSourceChange>[];
    for (final (at, item) in items.indexed) {
      final was = before.remove(item.key);
      if (identical(was, item)) continue;
      // What was loaded for the queue is in the page it waits for.
      final isAwaited =
          was == null &&
          ((at > newest && _$loading.contains(PlaybackEnd.newest)) ||
              (at < oldest && _$loading.contains(PlaybackEnd.oldest)));
      if (!isAwaited) changes.add(PlaybackSourceChange.put(item));
    }
    for (final key in before.keys) {
      changes.add(PlaybackSourceChange.removed(key));
    }
    _items = items;
    _rank();
    if (tells) changes.forEach(tell);
  }

  void _rank() {
    final here = {for (final item in _items) item.key};
    // Those gone, by the one they stood behind; null for the first ones, which
    // stay before the first that is left.
    final gone = <PlaybackItemKey?, List<PlaybackItemKey>>{};
    PlaybackItemKey? before;
    PlaybackItemKey? first;
    for (final key in _ranks.keys) {
      if (here.contains(key)) {
        before = key;
        first ??= key;
      } else {
        (gone[before] ??= []).add(key);
      }
    }
    final order = <PlaybackItemKey>[
      if (first == null) ...?gone[null],
      for (final key in here) ...[
        if (key == first) ...?gone[null],
        key,
        ...?gone[key],
      ],
    ];
    _ranks = {for (final (rank, key) in order.indexed) key: rank};
  }
}
