import 'dart:collection';
import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/backend/feed/account_feed.dart';
import 'package:collection/collection.dart' show IterableExtension;
import 'package:content_model/content_model.dart';

/// Account sync ([SyncSource]) over a server that keeps no update log
/// ([AccountFeed]).
///
/// The cursor is this object's own: it counts the changes it hands on, so it
/// says what the device has heard and nothing of the server. A change the
/// connection lost has no number, and no gap shows; that the connection was
/// down is all there is to know, and then the device starts over from the
/// account as it is now.
///
/// ## The difference
///
/// | The connection since the device's cursor | [difference] |
/// | --- | --- |
/// | up all along, nothing pushed after the cursor | empty |
/// | up all along, changes pushed after it | those changes, from the last [_keeps] kept here: the device asked while they were on their way to it, or failed to store them |
/// | was down, or never up; a run of the app that is over; more changes than are kept, or than the limit | too long |
///
/// Too long costs no request itself. The device then asks the first page of
/// its chats and the filters, reads the open chat again, and refreshes every
/// other chat as it is shown.
///
/// ## The chats past the first page
///
/// A device that starts over replaces the chats of the first page and keeps
/// the others as it had them, the ones the user has left among them. So the
/// first page read after a too long brings the rest with it: the chats the
/// device lists ([_listed]) that are not on the page are asked for by id, and
/// what the server says of them follows as a change, those it does not name as
/// removed. The page fails when they cannot be read, and the device starts
/// over again.
///
/// Changes pushed while they are read wait for them, or an older summary would
/// replace what a newer change made.
///
/// ## The first connection
///
/// Up only after something was asked of the server, it counts as a return: what
/// happened between the answer and the connection was told to nobody.
final class SyncSource$Feed implements SyncSource {
  /// The account of [_feed], on a device whose chat list has the chats
  /// [_listed] answers (`SyncStore.readChats`).
  SyncSource$Feed(
    this._feed, {
    required Future<Iterable<CachedChatId>> Function() listed,
    DateTime Function() now = DateTime.now,
  }) : _listed = listed,
       _now = now;

  /// How many changes are kept for a device that asks for them again: far
  /// more than one round trip or a retry leaves behind.
  static const int _keeps = 256;

  /// How many chats one request names at most.
  static const int _chatsPerRequest = 100;

  final AccountFeed _feed;
  final Future<Iterable<CachedChatId>> Function() _listed;
  final DateTime Function() _now;

  final List<_Listener> _$listeners = [];
  void Function()? _$unfollow;

  int _$pts = 0;

  /// The last changes handed on, oldest first.
  final Queue<UpdateBatch> _$kept = Queue();

  /// The oldest cursor every change after which is in [_$kept]; null while
  /// something may have been missed.
  int? _$since;

  bool _$up = false;
  bool _$asked = false;

  /// Whether the chats past the first page are still to be read again.
  bool _$restOwed = false;

  /// The changes that wait for those chats; null while none are read.
  List<SyncUpdate>? _$waiting;

  SyncState get _state => SyncState(pts: _$pts, date: _now().toUtc());

  // --- The log there is none of -----------------------------------------------

  /// The place the device starts from. No request: a server that cannot be
  /// reached fails the page that is asked for next.
  @override
  Future<SyncState> state() async {
    _$asked = true;
    if (_$since == null) _startHere();
    return _state;
  }

  @override
  Future<Difference> difference(SyncState from, {int? limit}) async {
    _$asked = true;
    if (_$since case final since? when from.pts >= since && from.pts <= _$pts) {
      final after = [
        for (final batch in _$kept)
          if (batch.pts > from.pts) batch,
      ];
      if (after.isEmpty) return Difference.empty(from);
      final updates = [for (final batch in after) ...batch.updates];
      if (updates.length <= (limit ?? updates.length)) {
        return Difference.complete(updates, after.last.state);
      }
    }
    // Past every cursor given out before, another run's too: a change still on
    // its way to the device is then one it has, and what is read next has it.
    _$pts = math.max(_$pts, from.pts) + 1;
    _startHere();
    _$restOwed = true;
    return Difference.tooLong(_state);
  }

  // Whatever is handed on from here is kept, unless it cannot be known that
  // nothing is missed.
  void _startHere() {
    _$kept.clear();
    _$since = _$up ? _$pts : null;
  }

  // --- The live feed ------------------------------------------------------------

  @override
  void Function() listen({
    required void Function(UpdateBatch batch) onBatch,
    required void Function() onResubscribed,
  }) {
    final listener = _Listener(onBatch, onResubscribed);
    _$listeners.add(listener);
    _$unfollow ??= _feed.follow(onEvent: _heard, onLink: _onLink);
    return () {
      if (!_$listeners.remove(listener) || _$listeners.isNotEmpty) return;
      _$unfollow?.call();
      _$unfollow = null;
      _onLink(up: false);
    };
  }

  void _onLink({required bool up}) {
    if (_$up == up) return;
    _$up = up;
    _$since = null;
    if (!up || !_$asked) return;
    for (final listener in [..._$listeners]) {
      listener.onResubscribed();
    }
  }

  void _heard(SyncUpdate event) {
    if (_$waiting case final waiting?) {
      waiting.add(event);
    } else {
      _handOn([event]);
    }
  }

  void _handOn(List<SyncUpdate> updates) {
    final batch = UpdateBatch(
      updates,
      pts: ++_$pts,
      ptsCount: 1,
      date: _now().toUtc(),
    );
    if (_$since != null) {
      _$kept.add(batch);
      if (_$kept.length > _keeps) _$since = _$kept.removeFirst().pts;
    }
    for (final listener in [..._$listeners]) {
      listener.onBatch(batch);
    }
  }

  // --- The account as it is now ---------------------------------------------------

  @override
  Future<ChatListPage> chats({required int limit, PageToken? after}) async {
    _$asked = true;
    if (after != null || !_$restOwed) {
      return _feed.chats(limit: limit, after: after);
    }
    _$restOwed = false;
    final waiting = _$waiting = [];
    try {
      final page = await _feed.chats(limit: limit);
      final rest = await _restOf(page);
      if (rest.isNotEmpty) _handOn(rest);
      return page;
    } on Object {
      _$restOwed = true;
      rethrow;
    } finally {
      _$waiting = null;
      for (final event in waiting) {
        _handOn([event]);
      }
    }
  }

  // What became of the chats the device lists that are not on [page].
  Future<List<SyncUpdate>> _restOf(ChatListPage page) async {
    final rest = {...await _listed()}
      ..removeAll([for (final summary in page.chats) summary.chat]);
    final found = [
      // The last page is the whole list: a chat not on it is gone.
      if (page.next != null)
        for (final ids in rest.slices(_chatsPerRequest))
          ...await _feed.chatsById(ids),
    ];
    final gone = rest.difference({for (final summary in found) summary.chat});
    return [
      for (final summary in found) SyncUpdate.chatSummary(summary),
      for (final chat in gone) SyncUpdate.chatRemoved(chat),
    ];
  }

  @override
  Future<List<ChatSummary>> chatsById(Iterable<CachedChatId> ids) =>
      _feed.chatsById(ids);

  @override
  Future<ChatFilters> filters() => _feed.filters();
}

final class _Listener {
  const _Listener(this.onBatch, this.onResubscribed);

  final void Function(UpdateBatch batch) onBatch;
  final void Function() onResubscribed;
}
