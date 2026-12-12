import 'package:content_model/content_model.dart';
import 'package:content_model/src/testing/fake_gate.dart';

/// An in-memory [SyncSource] for tests: a small server with one user's
/// update log, its live feed and its chat list.
///
/// [append] writes updates to the log (one cursor step each) and, unless
/// told otherwise, delivers them on the live feed as one batch; [deliver]
/// sends any batch as is (late, twice, out of order), and [resubscribe]
/// plays a feed coming back after a drop. The difference answers from the
/// log: a slice past [sliceLimit] updates, too long from before [horizon]
/// or past [tooLongPast] updates (or the request's own limit). Every
/// request is recorded before it waits, so a test sees one in flight. Requests wait at [gate], and fail with
/// [SyncUnreachable] while [unreachable], or with [failure] when set.
final class FakeSyncSource implements SyncSource {
  /// An empty log at cursor 0, dated [date] (by default the start of 2026,
  /// UTC).
  FakeSyncSource({DateTime? date}) : date = date ?? DateTime.utc(2026);

  /// The server's clock: the date of the next update appended, and of the
  /// present state.
  DateTime date;

  /// Holds every request until released, so a test can race them.
  final FakeGate gate = FakeGate();

  /// Whether every request fails with [SyncUnreachable].
  bool unreachable = false;

  /// When non-null, every request fails with it (the server refusing).
  Exception? failure;

  /// How many updates one difference lists before it answers a slice.
  int sliceLimit = 100;

  /// The oldest cursor the log still answers from; a difference from
  /// before it is too long (the log was purged up to it).
  int horizon = 0;

  /// When non-null, a difference with more updates than this is too long
  /// (a count cutoff).
  int? tooLongPast;

  /// The state of every [difference] asked, oldest first.
  final List<SyncState> differenceRequests = [];

  /// The count cutoff of every [difference] asked (null when none), in the
  /// order of [differenceRequests].
  final List<int?> differenceLimits = [];

  /// How many times [state] was asked.
  int stateRequests = 0;

  /// The `after` token of every [chats] page asked (null for the first),
  /// oldest first.
  final List<PageToken?> chatPageRequests = [];

  /// The ids of every [chatsById] asked, oldest first.
  final List<Set<CachedChatId>> chatsByIdRequests = [];

  /// How many times [filters] was asked.
  int filtersRequests = 0;

  /// The user's chat filters [filters] answers. Setting them writes no
  /// log: append a [SyncUpdate.filters] for that.
  ChatFilters userFilters = ChatFilters.empty;

  final List<({SyncUpdate update, int pts, DateTime date})> _$log = [];
  final Map<CachedChatId, ChatSummary> _$chats = {};
  final List<_Listener> _$listeners = [];

  /// The cursor of the newest update in the log.
  int get pts => _$log.isEmpty ? horizon : _$log.last.pts;

  /// The server's present state.
  SyncState get current => SyncState(pts: pts, date: date);

  /// How many live feeds are running.
  int get listenerCount => _$listeners.length;

  /// Writes [updates] to the log, one cursor step each, and answers the
  /// batch they make; delivers it on the live feed unless [live] is false
  /// (the feed lost it).
  UpdateBatch append(List<SyncUpdate> updates, {bool live = true}) {
    final from = pts;
    for (final (i, update) in updates.indexed) {
      _$log.add((update: update, pts: from + i + 1, date: date));
    }
    final batch = UpdateBatch(
      updates,
      pts: from + updates.length,
      ptsCount: updates.length,
      date: date,
    );
    if (live) deliver(batch);
    return batch;
  }

  /// Sends [batch] on every live feed as it is, whatever the log holds.
  void deliver(UpdateBatch batch) {
    for (final listener in List.of(_$listeners)) {
      if (!listener.stopped) listener.onBatch(batch);
    }
  }

  /// Tells every live feed it is back after a drop.
  void resubscribe() {
    for (final listener in List.of(_$listeners)) {
      if (!listener.stopped) listener.onResubscribed();
    }
  }

  /// Purges the log up to [pts]: a difference from before it is too long.
  void purge(int pts) {
    horizon = pts;
    _$log.removeWhere((entry) => entry.pts <= pts);
  }

  /// Puts [summary] in the user's chat list, replacing the chat's earlier
  /// one. The log is not written: append a [SyncUpdate.chatSummary] for
  /// that.
  void putChat(ChatSummary summary) => _$chats[summary.chat] = summary;

  /// Takes [chat] out of the user's chat list.
  void removeChat(CachedChatId chat) => _$chats.remove(chat);

  @override
  Future<SyncState> state() async {
    stateRequests++;
    await _request();
    return current;
  }

  @override
  Future<Difference> difference(SyncState from, {int? limit}) async {
    differenceRequests.add(from);
    differenceLimits.add(limit);
    await _request();
    if (from.pts > pts) {
      throw StateError('Cursor ${from.pts} is ahead of the log ($pts)');
    }
    if (from.pts < horizon) return Difference.tooLong(current);
    final pending = [
      for (final entry in _$log)
        if (entry.pts > from.pts) entry,
    ];
    if (pending.isEmpty) return Difference.empty(current);
    for (final cutoff in [tooLongPast, limit]) {
      if (cutoff != null && pending.length > cutoff) {
        return Difference.tooLong(current);
      }
    }
    if (pending.length > sliceLimit) {
      final part = pending.take(sliceLimit).toList();
      return Difference.slice([
        for (final entry in part) entry.update,
      ], SyncState(pts: part.last.pts, date: part.last.date));
    }
    return Difference.complete([
      for (final entry in pending) entry.update,
    ], current);
  }

  @override
  Future<ChatListPage> chats({required int limit, PageToken? after}) async {
    chatPageRequests.add(after);
    await _request();
    if (limit < 1) throw ArgumentError.value(limit, 'limit', 'is below 1');
    final all = [..._$chats.values]..sort(ChatSummary.compare);
    final start = switch (after) {
      final token? => int.parse(token.value),
      null => 0,
    };
    final end = start + limit;
    return ChatListPage(
      all.sublist(start.clamp(0, all.length), end.clamp(0, all.length)),
      next: end < all.length ? PageToken('$end') : null,
    );
  }

  @override
  Future<List<ChatSummary>> chatsById(Iterable<CachedChatId> ids) async {
    chatsByIdRequests.add(ids.toSet());
    await _request();
    return [for (final id in ids.toSet()) ?_$chats[id]];
  }

  @override
  Future<ChatFilters> filters() async {
    filtersRequests++;
    await _request();
    return userFilters;
  }

  @override
  void Function() listen({
    required void Function(UpdateBatch batch) onBatch,
    required void Function() onResubscribed,
  }) {
    final listener = _Listener(onBatch, onResubscribed);
    _$listeners.add(listener);
    return () {
      listener.stopped = true;
      _$listeners.remove(listener);
    };
  }

  Future<void> _request() async {
    await gate.turn();
    if (unreachable) throw const SyncUnreachable('fake: unreachable');
    if (failure case final failure?) throw failure;
  }
}

final class _Listener {
  _Listener(this.onBatch, this.onResubscribed);

  final void Function(UpdateBatch batch) onBatch;
  final void Function() onResubscribed;
  bool stopped = false;
}
