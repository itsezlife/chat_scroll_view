import 'dart:async';

import 'package:content_model/src/connection/connection_monitor.dart';
import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/data/message_catch_up.dart';
import 'package:content_model/src/diagnostics/chat_diagnostics.dart';
import 'package:content_model/src/diagnostics/chat_event.dart';
import 'package:content_model/src/reactions/message_reactions.dart';
import 'package:content_model/src/sync/chat_filter.dart';
import 'package:content_model/src/sync/chat_list_patch.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/difference.dart';
import 'package:content_model/src/sync/sync_commit.dart';
import 'package:content_model/src/sync/sync_phase.dart';
import 'package:content_model/src/sync/sync_policy.dart';
import 'package:content_model/src/sync/sync_source.dart';
import 'package:content_model/src/sync/sync_state.dart';
import 'package:content_model/src/sync/sync_store.dart';
import 'package:content_model/src/sync/sync_update.dart';
import 'package:content_model/src/sync/update_batch.dart';
import 'package:listen/listen.dart';

/// The operations of the `navigation` diagnostics events a [SyncEngine]
/// emits. Cursors, counts and trigger names only, never user content.
enum SyncOp implements DiagnosticOp {
  /// A live batch was applied: `pts`, `count` (updates). Debug.
  applied,

  /// A live batch already applied was dropped: `pts`. Trace.
  duplicate,

  /// A live batch past a gap was held: `local`, `pts`. Debug.
  gapHeld,

  /// The missing batches came and every held one was applied: `pts`.
  /// Debug.
  gapFilled,

  /// A difference was asked: `from`, `trigger`, `limit` when the launch
  /// cutoff applies. Info.
  difference,

  /// A difference answered a slice: `pts`, `count`. Debug.
  slice,

  /// A difference answered too long: `from`, `pts`. Warning.
  tooLong,

  /// The chat list's first page was reloaded after too long, or on a start
  /// with no state: `pts`, `chats`, `trigger`. Info.
  reset,

  /// The server was not reached: `trigger`. Info.
  unreachable,

  /// A difference, a store write or an answer failed: `trigger`,
  /// `retryMs`. Warning, with the error.
  failed,

  /// Summaries of chats the list did not have were fetched by id:
  /// `asked`, `got`; `outcome` (`unreachable`, `failed`) when they were not.
  /// Debug, info or warning.
  chatsFetched,

  /// Chats began their own catch-up (the chat-box tier): `chats`,
  /// `trigger`. Info.
  chatBoxes,

  /// A follower threw while hearing a commit; the engine went on. Warning,
  /// with the error.
  followerFailed,
}

/// Keeps the device's account cache (the chat list, the cached messages,
/// the read state) equal to the server's, from the account's update log.
///
/// ## The apply rule
///
/// Each live batch is placed against the device's cursor
/// ([UpdateBatch.placeAfter]): one that fits is written and heard at once,
/// a duplicate is dropped, and one past a gap is held for the policy's gap
/// wait. When the missing batches arrive in time, every held one that now
/// fits is applied in order; when the wait ends, the engine asks for the
/// difference.
///
/// ## The difference
///
/// One at a time. Live batches that arrive while it runs wait and are
/// placed against the new cursor after it; triggers that arrive while it
/// runs are folded into one more difference after it. A slice is applied
/// and asked again from its state. Too long reloads the chat list's first
/// page, keeps every row, tells each open chat its history is too long
/// and runs every cached chat's own catch-up (the chat-box tier,
/// [MessageCatchUp]) beside the engine. With no stored state (first launch,
/// or after the account cache was dropped) the engine takes the server's
/// state and the chat list's first page; there is nothing to diff.
///
/// ## State × trigger
///
/// | Phase | Trigger | Effect |
/// | --- | --- | --- |
/// | idle | batch fits | apply, commit, dispatch |
/// | idle, holding, paused | duplicate | drop |
/// | idle | batch past a gap | hold; holding; the gap wait starts |
/// | holding | the missing batch arrives | apply every held one that fits; idle; the wait stops |
/// | holding | the gap wait ends | catchingUp(gap) |
/// | before launch | [launched], state stored | catchingUp(launch), the first difference with the launch cutoff |
/// | before launch | [launched], no state | catchingUp(launch): state and the first page; idle |
/// | paused | foreground | catchingUp(foreground) |
/// | idle, holding, not paused | foreground | nothing (the pause wait, if running, stops) |
/// | idle, holding | background | [SyncPolicy.pauseAfter] later: paused (never on desktop and web) |
/// | idle, holding, paused | [reconnected] | catchingUp(reconnect), then back to paused when paused |
/// | idle, holding, paused | [pushed] past the cursor | catchingUp(push) |
/// | any | [pushed] at or before the cursor | nothing |
/// | catchingUp | any trigger | folded into one more difference after this one |
/// | catchingUp | empty, complete | commit; place the held batches; idle, holding or paused |
/// | catchingUp | slice | commit; ask again from its state |
/// | catchingUp | too long | the reset path; idle |
/// | catchingUp | unreachable | keep the cursor; idle (held batches wait for the next trigger) |
/// | catchingUp | refusal, malformed answer, store failure | keep the cursor; failed |
/// | idle, holding | a store failure on a batch | keep the cursor; failed |
/// | failed | any trigger, any batch | held: folded into the retry |
/// | failed | the retry wait ends | catchingUp(the failed trigger); the wait doubles on each failure up to [SyncPolicy.retryCap] |
/// | any | [followChat] of a chat whose own catch-up is owed | that chat's catch-up |
///
/// ## Writes and followers
///
/// Every write goes through [SyncStore.apply] with the state it brings the
/// device to, in one transaction, so the cursor never moves without the
/// changes it vouches for. Only then do followers hear it: the whole
/// account ([followCommits], the chat list), one chat ([followChat], an
/// open chat) and the user's own sends ([followEchoes], the outbox). A chat
/// an update names that the list does not have (or whose counters cannot be
/// derived) is asked of the server by id after the write and stored then.
///
/// ## Updating
///
/// While it catches up (and while chats catch up on their own) the engine
/// holds a catch-up of [connection], so the header reads Updating.
///
/// The engine is the account cache's only writer: every summary it stores
/// it has computed itself, from the summaries it loaded and the updates
/// after them.
final class SyncEngine
    with ChangeNotifier
    implements ValueListenable<SyncPhase> {
  /// An engine that keeps [store] equal to [source] under [policy],
  /// reporting its catch-ups to [connection] and catching chats up on their
  /// own with [chatBoxes] when the account log cannot list their changes.
  ///
  /// Starts at [launched].
  SyncEngine({
    required SyncSource source,
    required SyncStore store,
    SyncPolicy policy = SyncPolicy.mobile,
    ConnectionMonitor? connection,
    MessageCatchUp? chatBoxes,
  }) : _source = source,
       _store = store,
       _policy = policy,
       _connection = connection,
       _chatBoxes = chatBoxes;

  final SyncSource _source;
  final SyncStore _store;
  final SyncPolicy _policy;
  final ConnectionMonitor? _connection;
  final MessageCatchUp? _chatBoxes;

  SyncPhase _$phase = SyncPhase.idle;
  bool _$launched = false;
  bool _$disposed = false;
  bool _$loaded = false;
  SyncState? _$state;
  Map<CachedChatId, ChatSummary> _$chats = const {};
  final List<UpdateBatch> _$held = [];

  Future<void> _$queue = Future<void>.value();
  bool _$syncQueued = false;
  bool _$again = false;
  SyncTrigger? _$againTrigger;
  int? _$launchLimit;

  bool _$background = false;
  bool _$paused = false;
  Timer? _$gapTimer;
  Timer? _$pauseTimer;
  Timer? _$retryTimer;
  Duration? _$backoff;

  void Function()? _$stopFeed;
  ConnectionCatchUp? _$catchUp;

  final List<void Function(SyncCommit)> _$commitFollowers = [];
  final Map<CachedChatId, List<void Function(SyncChatChanges)>>
  _$chatFollowers = {};
  final List<void Function(List<SyncEcho>)> _$echoFollowers = [];
  final Set<CachedChatId> _$owedChatBoxes = {};
  final Set<CachedChatId> _$runningChatBoxes = {};

  @override
  SyncPhase get value => _$phase;

  /// The device's place in the update log, or null before it has one.
  SyncState? get state => _$state;

  // --- Triggers -------------------------------------------------------------

  /// Starts: loads the stored state and chat list, starts the live feed and
  /// asks what changed since the stored state (or, with none, takes the
  /// server's state and the first page). The first difference carries the
  /// launch cutoff, [SyncPolicy.launchLimitOnWifi] when [onWifi], else
  /// [SyncPolicy.launchLimit].
  ///
  /// Throws a [StateError] when called twice.
  void launched({bool onWifi = false}) {
    if (_$disposed) return;
    if (_$launched) throw StateError('The sync engine was already launched');
    _$launched = true;
    _$launchLimit = onWifi ? _policy.launchLimitOnWifi : _policy.launchLimit;
    _$stopFeed = _source.listen(
      onBatch: (batch) => _enqueue(() => _receive(batch)),
      onResubscribed: reconnected,
    );
    _request(SyncTrigger.launch);
  }

  /// The app came to the foreground ([foreground] true) or left it.
  ///
  /// Leaving starts the policy's pause wait; coming back before it ends
  /// changes nothing, and coming back after it asks what changed.
  void foregroundChanged({required bool foreground}) {
    if (_$disposed) return;
    if (foreground) {
      _$background = false;
      _$pauseTimer?.cancel();
      _$pauseTimer = null;
      if (!_$paused) return;
      _$paused = false;
      _settleIfQuiet();
      _request(SyncTrigger.foreground);
      return;
    }
    if (_$background) return;
    _$background = true;
    if (_policy.pauseAfter case final after?) {
      _$pauseTimer = Timer(after, _pause);
    }
  }

  /// The live feed is back after a drop: anything in between may be lost.
  /// The feed's own resubscribe calls this; a host calls it for a link it
  /// knows came back.
  void reconnected() => _request(SyncTrigger.reconnect);

  /// A push said the account moved, to cursor [pts] when it says. A push at
  /// or before the device's cursor changes nothing.
  void pushed({int? pts}) {
    if ((pts, _$state) case (
      final pts?,
      SyncState(pts: final local),
    ) when pts <= local) {
      return;
    }
    _request(SyncTrigger.push);
  }

  // --- Followers ------------------------------------------------------------

  /// Calls [listener] with each committed write of the account; the
  /// returned function stops it.
  void Function() followCommits(void Function(SyncCommit commit) listener) =>
      _follow(_$commitFollowers, listener);

  /// Calls [listener] with each committed change of [chat] (the chat is
  /// open); the returned function stops it.
  ///
  /// When the chat's own catch-up is owed (the account log could not list
  /// its changes and its catch-up has not run through), it runs now.
  void Function() followChat(
    CachedChatId chat,
    void Function(SyncChatChanges changes) listener,
  ) {
    final listeners = _$chatFollowers.putIfAbsent(chat, () => []);
    listeners.add(listener);
    if (_$launched && _$owedChatBoxes.contains(chat)) {
      _runChatBoxes([chat], SyncTrigger.chatOpened);
    }
    return () {
      listeners.remove(listener);
      if (listeners.isEmpty && identical(_$chatFollowers[chat], listeners)) {
        _$chatFollowers.remove(chat);
      }
    };
  }

  /// Calls [listener] with the echoes of the user's own sends in each
  /// committed write; the returned function stops it.
  void Function() followEchoes(void Function(List<SyncEcho> echoes) listener) =>
      _follow(_$echoFollowers, listener);

  // --- This device ------------------------------------------------------------

  /// The user opened the messages [ids] of [chat] on this device [at] a time
  /// (the server's clock as the device knows it): marks them
  /// in the account cache and tells the chat's followers, before the update
  /// that will say the same comes back through the log. The chat's summary
  /// follows in its turn among the engine's writes, when its last message had
  /// something that goes once opened.
  ///
  /// Does not wait for a difference that runs, and does not tell the server:
  /// that is the content opened report's. The future fails when the store
  /// could not be written; nothing is told then.
  Future<void> openedHere(
    CachedChatId chat,
    Set<int> ids, {
    DateTime? at,
  }) async {
    if (_$disposed || ids.isEmpty) return;
    await _store.markOpened(chat, ids, at: at);
    if (_$disposed) return;
    _tellChat(SyncChatChanges(chat, opened: {for (final id in ids) id: at}));
    _enqueue(() async {
      final state = _$state;
      if (state == null) return;
      final patch = ChatListPatch(_$chats)
        ..apply(SyncUpdate.contentOpened(chat, ids.toList(), at: at));
      final changed = patch.upserted.toList();
      if (changed.isEmpty) return;
      await _storeChats(state, changed);
      if (!_$disposed) _tellCommit(SyncCommit(state: state, chats: changed));
    });
  }

  // --- The chat list's pages -------------------------------------------------

  /// Stores the summaries of [chats] the list does not have yet (a page the
  /// chat list fetched) and answers them. A chat it has is kept as the log
  /// keeps it: the page's copy may be older. Before the engine has a state
  /// nothing is stored, and the answer is empty.
  Future<List<ChatSummary>> addChats(List<ChatSummary> chats) {
    final added = Completer<List<ChatSummary>>();
    _enqueue(() async {
      try {
        final state = _$state;
        final fresh = [
          for (final summary in chats)
            if (!_$chats.containsKey(summary.chat)) summary,
        ];
        if (state == null || fresh.isEmpty) {
          added.complete(const []);
          return;
        }
        await _storeChats(
          state,
          {for (final summary in fresh) summary.chat: summary}.values.toList(),
        );
        added.complete(fresh);
      } on Object catch (error, stackTrace) {
        added.completeError(error, stackTrace);
      }
    });
    return added.future;
  }

  // --- The work queue ---------------------------------------------------------

  // Every write runs here, one after another: a batch received while a
  // difference runs waits behind it and is placed against the new cursor.
  void _enqueue(Future<void> Function() task) {
    _$queue = _$queue.then((_) async {
      if (_$disposed) return;
      try {
        await task();
      } on Object catch (error, stackTrace) {
        _fail(error, stackTrace, SyncTrigger.gap);
      }
    });
  }

  void _request(SyncTrigger trigger) {
    if (_$disposed || !_$launched) return;
    switch (_$phase) {
      case SyncPhase$CatchingUp():
        _$again = true;
        _$againTrigger ??= trigger;
        return;
      case SyncPhase$Failed():
        // The retry wait is running; the trigger is folded into it.
        return;
      case SyncPhase$Idle() || SyncPhase$Holding() || SyncPhase$Paused():
        if (_$syncQueued) return;
        _$syncQueued = true;
        _enqueue(() => _sync(trigger));
    }
  }

  // --- Catching up ------------------------------------------------------------

  Future<void> _sync(SyncTrigger trigger) async {
    _$syncQueued = false;
    _$gapTimer?.cancel();
    _$gapTimer = null;
    _$retryTimer?.cancel();
    _$retryTimer = null;
    _setPhase(SyncPhase.catchingUp(trigger));
    var current = trigger;
    var reached = true;
    try {
      while (!_$disposed) {
        _$again = false;
        _$againTrigger = null;
        if (!_$loaded) await _load();
        if (_$state == null) {
          await _start(current);
        } else {
          await _difference(current);
        }
        if (!_$again) break;
        current = _$againTrigger ?? current;
      }
      _$backoff = null;
    } on SyncUnreachable {
      reached = false;
      _report(ChatEventLevel.info, SyncOp.unreachable, {
        'trigger': current.name,
      });
    } on Object catch (error, stackTrace) {
      _fail(error, stackTrace, current);
      return;
    }
    try {
      await _release();
    } on Object catch (error, stackTrace) {
      _fail(error, stackTrace, current);
      return;
    }
    _settle(gapWait: reached);
  }

  Future<void> _load() async {
    final state = await _store.readState();
    final chats = await _store.readChats();
    _$state = state;
    _$chats = {for (final summary in chats) summary.chat: summary};
    _$loaded = true;
  }

  Future<void> _start(SyncTrigger trigger) async {
    final state = await _source.state();
    final (page, filters) = await _pageAndFilters();
    _$launchLimit = null;
    await _storeChats(state, page.chats, filters: filters);
    _report(ChatEventLevel.info, SyncOp.reset, {
      'pts': state.pts,
      'chats': page.chats.length,
      'trigger': trigger.name,
    });
  }

  Future<void> _difference(SyncTrigger trigger) async {
    var from = _$state!;
    while (!_$disposed) {
      final limit = _$launchLimit;
      _report(ChatEventLevel.info, SyncOp.difference, {
        'from': from.pts,
        'trigger': trigger.name,
        'limit': ?limit,
      });
      final answer = await _source.difference(from, limit: limit);
      _$launchLimit = null;
      if (answer.state.pts < from.pts) {
        throw StateError(
          'The difference from ${from.pts} answered ${answer.state.pts}',
        );
      }
      switch (answer) {
        case Difference$Empty(:final state):
          if (state != _$state) await _write(const [], state);
          return;
        case Difference$Complete(:final updates, :final state):
          await _write(updates, state);
          return;
        case Difference$Slice(:final updates, :final state):
          if (state.pts == from.pts) {
            throw StateError('A slice from ${from.pts} did not move');
          }
          _report(ChatEventLevel.debug, SyncOp.slice, {
            'pts': state.pts,
            'count': updates.length,
          });
          await _write(updates, state);
          from = state;
        case Difference$TooLong(:final state):
          await _reset(from, state);
          return;
      }
    }
  }

  // Too long: the first page replaces the summaries it names, every row is
  // kept, open chats hear their history is stale, and every cached chat
  // catches up on its own beside the engine.
  Future<void> _reset(SyncState from, SyncState state) async {
    _report(ChatEventLevel.warning, SyncOp.tooLong, {
      'from': from.pts,
      'pts': state.pts,
    });
    // A filters update may be among the changes the log could not list:
    // the filters are asked again, beside the first page.
    final (page, filters) = await _pageAndFilters();
    await _storeChats(state, page.chats, filters: filters);
    _report(ChatEventLevel.info, SyncOp.reset, {
      'pts': state.pts,
      'chats': page.chats.length,
      'trigger': SyncTrigger.tooLong.name,
    });
    final cached = await _store.messages.readChats();
    _$owedChatBoxes.addAll(cached);
    for (final chat in [..._$chatFollowers.keys]) {
      _tellChat(SyncChatChanges(chat, tooLong: true));
    }
    _runChatBoxes(cached, SyncTrigger.tooLong);
  }

  // The chat list's first page and the filters, asked together so neither
  // waits for the other. Not a record's `wait`: that wraps a failure in a
  // `ParallelWaitError`, and the unreachable server must reach the caller
  // as it is. The filters' failure is held until the page is in, so it is
  // never unhandled.
  Future<(ChatListPage, ChatFilters)> _pageAndFilters() async {
    final filters = _source.filters()..ignore();
    final page = await _source.chats(limit: _policy.chatPageSize);
    return (page, await filters);
  }

  // --- Live batches ---------------------------------------------------------

  Future<void> _receive(UpdateBatch batch) async {
    final state = switch (_$phase) {
      SyncPhase$Failed() => null,
      _ => _$state,
    };
    if (state == null) {
      // No cursor yet, or a retry is due: the batch waits for it.
      _hold(batch);
      return;
    }
    switch (batch.placeAfter(state.pts)) {
      case BatchPlace.duplicate:
        _report(ChatEventLevel.trace, SyncOp.duplicate, {'pts': batch.pts});
      case BatchPlace.gap:
        _hold(batch);
        _report(ChatEventLevel.debug, SyncOp.gapHeld, {
          'local': state.pts,
          'pts': batch.pts,
        });
        _settleIfQuiet();
      case BatchPlace.fits:
        await _write(batch.updates, batch.state);
        _report(ChatEventLevel.debug, SyncOp.applied, {
          'pts': batch.pts,
          'count': batch.updates.length,
        });
        final wasHolding = _$held.isNotEmpty;
        await _release();
        if (wasHolding && _$held.isEmpty) {
          _report(ChatEventLevel.debug, SyncOp.gapFilled, {
            'pts': _$state!.pts,
          });
        }
        _settleIfQuiet();
    }
  }

  void _hold(UpdateBatch batch) {
    if (!_$held.contains(batch)) _$held.add(batch);
  }

  // Applies every held batch that fits, in cursor order, and drops those
  // already applied; a batch past a gap stays.
  Future<void> _release() async {
    var progressed = true;
    while (progressed && !_$disposed) {
      progressed = false;
      final local = _$state?.pts;
      if (local == null) return;
      _$held.removeWhere(
        (batch) => batch.placeAfter(local) == BatchPlace.duplicate,
      );
      for (final batch in _$held) {
        if (batch.placeAfter(local) != BatchPlace.fits) continue;
        _$held.remove(batch);
        await _write(batch.updates, batch.state);
        progressed = true;
        break;
      }
    }
  }

  // --- Writing ----------------------------------------------------------------

  // Resolves [updates] into one store write that brings the device to
  // [state], writes it, and only then tells the followers.
  Future<void> _write(List<SyncUpdate> updates, SyncState state) async {
    final patch = ChatListPatch(_$chats);
    final puts = <CachedChatId, Map<int, CachedMessage>>{};
    final deletes = <CachedChatId, Set<int>>{};
    final reactions = <CachedChatId, Map<int, MessageReactions?>>{};
    final opened = <CachedChatId, Map<int, DateTime?>>{};
    final removed = <CachedChatId>{};
    final tooLong = <CachedChatId>{};
    ChatFilters? filters;
    for (final update in updates) {
      patch.apply(update);
      switch (update) {
        case SyncUpdate$NewMessage(:final chat, :final message) ||
            SyncUpdate$EditMessage(:final chat, :final message):
          removed.remove(chat);
          deletes[chat]?.remove(message.id);
          reactions[chat]?.remove(message.id);
          opened[chat]?.remove(message.id);
          puts.putIfAbsent(chat, () => {})[message.id] = message;
        case SyncUpdate$DeleteMessages(:final chat, :final ids):
          removed.remove(chat);
          if (puts[chat] case final rows?) ids.forEach(rows.remove);
          if (reactions[chat] case final rows?) ids.forEach(rows.remove);
          if (opened[chat] case final rows?) ids.forEach(rows.remove);
          deletes.putIfAbsent(chat, () => {}).addAll(ids);
        case SyncUpdate$MessageReactions(
          :final chat,
          :final message,
          reactions: final next,
        ):
          // A row of this write takes them; one gone in this write does not
          // come back for them; any other is the store's to change.
          if (puts[chat]?[message] case final row?) {
            puts[chat]![message] = row.withReactions(next);
          } else if (!removed.contains(chat) &&
              !(deletes[chat]?.contains(message) ?? false)) {
            reactions.putIfAbsent(chat, () => {})[message] = next;
          }
        case SyncUpdate$ContentOpened(:final chat, :final ids, :final at):
          // As with reactions: a row of this write takes the flag.
          for (final id in ids) {
            if (puts[chat]?[id] case final row?) {
              puts[chat]![id] = row.withContentOpened(at: at);
            } else if (!removed.contains(chat) &&
                !(deletes[chat]?.contains(id) ?? false)) {
              opened.putIfAbsent(chat, () => {}).putIfAbsent(id, () => at);
            }
          }
        case SyncUpdate$ChatRemoved(:final chat):
          opened.remove(chat);
          puts.remove(chat);
          deletes.remove(chat);
          reactions.remove(chat);
          removed.add(chat);
        case SyncUpdate$ChatSummary(:final summary):
          removed.remove(summary.chat);
        case SyncUpdate$ChatTooLong(:final chat):
          tooLong.add(chat);
        case SyncUpdate$ReadInbox() ||
            SyncUpdate$ReadOutbox() ||
            SyncUpdate$PinnedOrder() ||
            SyncUpdate$Draft() ||
            SyncUpdate$NotifySettings() ||
            SyncUpdate$Unknown():
          break;
        case SyncUpdate$Filters(filters: final next):
          filters = next;
      }
    }
    final upserted = patch.upserted.toList();
    await _store.apply(
      SyncApplication(
        state: state,
        puts: {
          for (final MapEntry(:key, :value) in puts.entries)
            key: value.values.toList(),
        },
        deletes: deletes,
        reactions: reactions,
        opened: opened,
        chats: upserted,
        removedChats: removed,
        filters: filters,
      ),
    );
    if (_$disposed) return;
    _$state = state;
    _$chats = {...patch.chats};
    if (updates.isNotEmpty || upserted.isNotEmpty || removed.isNotEmpty) {
      _tellCommit(
        SyncCommit(
          state: state,
          updates: updates,
          chats: upserted,
          removedChats: removed,
          filters: filters,
        ),
      );
    }
    _tellChats(updates);
    _tellEchoes(updates);
    if (tooLong.isNotEmpty) {
      _$owedChatBoxes.addAll(tooLong);
      _runChatBoxes(tooLong, SyncTrigger.tooLong);
    }
    await _fetch(patch.toFetch);
  }

  Future<void> _storeChats(
    SyncState state,
    List<ChatSummary> chats, {
    ChatFilters? filters,
  }) async {
    await _store.apply(
      SyncApplication(state: state, chats: chats, filters: filters),
    );
    if (_$disposed) return;
    _$state = state;
    _$chats = {..._$chats, for (final summary in chats) summary.chat: summary};
    _tellCommit(SyncCommit(state: state, chats: chats, filters: filters));
  }

  // Asks the server for the chats an update named that the list does not
  // have (or could not derive). Not reaching it leaves them out until an
  // update names them again; the rows are stored either way.
  Future<void> _fetch(Set<CachedChatId> chats) async {
    if (chats.isEmpty || _$disposed) return;
    final List<ChatSummary> fetched;
    try {
      fetched = await _source.chatsById(chats);
    } on SyncUnreachable {
      _report(ChatEventLevel.info, SyncOp.chatsFetched, {
        'asked': chats.length,
        'outcome': 'unreachable',
      });
      return;
    } on Object catch (error, stackTrace) {
      _report(
        ChatEventLevel.warning,
        SyncOp.chatsFetched,
        {'asked': chats.length, 'outcome': 'failed'},
        error: error,
        stackTrace: stackTrace,
      );
      return;
    }
    _report(ChatEventLevel.debug, SyncOp.chatsFetched, {
      'asked': chats.length,
      'got': fetched.length,
    });
    if (fetched.isEmpty) return;
    await _storeChats(_$state!, fetched);
  }

  // --- Chat boxes ---------------------------------------------------------------

  void _runChatBoxes(Iterable<CachedChatId> chats, SyncTrigger trigger) {
    final catchUp = _chatBoxes;
    if (catchUp == null || _$disposed) return;
    final todo = [
      for (final chat in chats)
        if (_$runningChatBoxes.add(chat)) chat,
    ];
    if (todo.isEmpty) return;
    _report(ChatEventLevel.info, SyncOp.chatBoxes, {
      'chats': todo.length,
      'trigger': trigger.name,
    });
    final updating = _connection?.beginCatchUp();
    unawaited(
      catchUp
          .run(todo)
          .then((outcomes) {
            for (final MapEntry(key: chat, value: outcome)
                in outcomes.entries) {
              _$runningChatBoxes.remove(chat);
              switch (outcome) {
                case CatchUpOutcome$Unreachable() || CatchUpOutcome$Failed():
                  break;
                case CatchUpOutcome$Applied() ||
                    CatchUpOutcome$UpToDate() ||
                    CatchUpOutcome$TooFar():
                  _$owedChatBoxes.remove(chat);
              }
            }
          })
          .whenComplete(() => updating?.end()),
    );
  }

  // --- Telling followers --------------------------------------------------------

  void _tellCommit(SyncCommit commit) {
    for (final listener in List.of(_$commitFollowers)) {
      _guard(() => listener(commit));
    }
  }

  void _tellChats(List<SyncUpdate> updates) {
    if (_$chatFollowers.isEmpty) return;
    final changes = <CachedChatId, _ChatChanges>{};
    _ChatChanges of(CachedChatId chat) =>
        changes.putIfAbsent(chat, _ChatChanges.new);
    for (final update in updates) {
      switch (update) {
        case SyncUpdate$NewMessage(:final chat, :final message):
          of(chat)
            ..upsert(message.id)
            ..arrived(message.id);
        case SyncUpdate$EditMessage(:final chat, :final message):
          of(chat).upsert(message.id);
        case SyncUpdate$DeleteMessages(:final chat, :final ids):
          ids.forEach(of(chat).delete);
        case SyncUpdate$MessageReactions(:final chat, :final message):
          of(chat).react(message);
        case SyncUpdate$ContentOpened(:final chat, :final ids, :final at):
          for (final id in ids) {
            of(chat).open(id, at);
          }
        case SyncUpdate$ReadInbox(
          :final chat,
          :final maxId,
          :final stillUnread,
        ):
          of(chat)
            ..readInboxMaxId = maxId
            ..stillUnread = stillUnread;
        case SyncUpdate$ReadOutbox(:final chat, :final maxId):
          of(chat).readOutboxMaxId = maxId;
        case SyncUpdate$ChatTooLong(:final chat):
          of(chat).tooLong = true;
        case SyncUpdate$ChatRemoved(:final chat):
          of(chat).removed = true;
        case SyncUpdate$ChatSummary() ||
            SyncUpdate$PinnedOrder() ||
            SyncUpdate$Draft() ||
            SyncUpdate$Filters() ||
            SyncUpdate$NotifySettings() ||
            SyncUpdate$Unknown():
          break;
      }
    }
    for (final MapEntry(key: chat, value: change) in changes.entries) {
      if (_$chatFollowers.containsKey(chat)) _tellChat(change.build(chat));
    }
  }

  void _tellChat(SyncChatChanges changes) {
    for (final listener in List.of(
      _$chatFollowers[changes.chat] ?? const <void Function(SyncChatChanges)>[],
    )) {
      _guard(() => listener(changes));
    }
  }

  void _tellEchoes(List<SyncUpdate> updates) {
    if (_$echoFollowers.isEmpty) return;
    final echoes = [
      for (final update in updates)
        if (update case SyncUpdate$NewMessage(
          :final chat,
          :final message,
          outgoing: true,
          clientMessageId: final id?,
        ))
          SyncEcho(chat, clientMessageId: id, message: message),
    ];
    if (echoes.isEmpty) return;
    for (final listener in List.of(_$echoFollowers)) {
      _guard(() => listener(echoes));
    }
  }

  void _guard(void Function() call) {
    try {
      call();
    } on Object catch (error, stackTrace) {
      _report(
        ChatEventLevel.warning,
        SyncOp.followerFailed,
        const {},
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  void Function() _follow<T>(List<T> listeners, T listener) {
    listeners.add(listener);
    return () => listeners.remove(listener);
  }

  // --- Phases -------------------------------------------------------------------

  void _pause() {
    _$pauseTimer = null;
    if (_$disposed) return;
    _$paused = true;
    _settleIfQuiet();
  }

  // Settles the phase unless a difference runs or a retry is due: those
  // settle on their own when they end.
  void _settleIfQuiet() {
    switch (_$phase) {
      case SyncPhase$CatchingUp() || SyncPhase$Failed():
        return;
      case SyncPhase$Idle() || SyncPhase$Holding() || SyncPhase$Paused():
        _settle();
    }
  }

  // The phase once nothing runs: paused in the background, holding while a
  // batch past a gap waits (the gap wait runs unless [gapWait] is false,
  // after the server was not reached), idle otherwise.
  void _settle({bool gapWait = true}) {
    if (_$disposed) return;
    final holding = _$held.isNotEmpty && !_$paused && gapWait;
    if (holding) {
      _$gapTimer ??= Timer(_policy.gapWait, () {
        _$gapTimer = null;
        _request(SyncTrigger.gap);
      });
    } else {
      _$gapTimer?.cancel();
      _$gapTimer = null;
    }
    _setPhase(switch ((_$paused, holding)) {
      (true, _) => SyncPhase.paused,
      (false, true) => SyncPhase.holding(gapAfter: _$state?.pts ?? 0),
      (false, false) => SyncPhase.idle,
    });
  }

  void _fail(Object error, StackTrace stackTrace, SyncTrigger trigger) {
    if (_$disposed) return;
    final previous = _$backoff;
    final backoff = switch (previous) {
      null => _policy.retryAfter,
      final previous when previous * 2 > _policy.retryCap => _policy.retryCap,
      final previous => previous * 2,
    };
    _$backoff = backoff;
    _$gapTimer?.cancel();
    _$gapTimer = null;
    _$retryTimer?.cancel();
    _$retryTimer = Timer(backoff, () {
      _$retryTimer = null;
      if (_$disposed || _$syncQueued) return;
      _$syncQueued = true;
      _enqueue(() => _sync(trigger));
    });
    _report(
      ChatEventLevel.warning,
      SyncOp.failed,
      {'trigger': trigger.name, 'retryMs': backoff.inMilliseconds},
      error: error,
      stackTrace: stackTrace,
    );
    _setPhase(SyncPhase.failed(error));
  }

  void _setPhase(SyncPhase next) {
    if (_$disposed || next == _$phase) return;
    final previous = _$phase;
    _$phase = next;
    switch ((previous, next)) {
      case (SyncPhase$CatchingUp(), SyncPhase$CatchingUp()):
        break;
      case (_, SyncPhase$CatchingUp()):
        _$catchUp = _connection?.beginCatchUp();
      case (SyncPhase$CatchingUp(), _):
        _$catchUp?.end();
        _$catchUp = null;
      case _:
        break;
    }
    notifyListeners();
  }

  static void _report(
    ChatEventLevel level,
    SyncOp op,
    Map<String, Object> fields, {
    Object? error,
    StackTrace? stackTrace,
  }) => ChatDiagnostics.current.emit(
    level,
    ChatEventCategory.navigation,
    op,
    fields: () => fields,
    error: error,
    stackTrace: stackTrace,
  );

  /// Stops the live feed and every timer, ends the catch-up shown and drops
  /// the followers. A write in flight finishes; nothing is heard after.
  /// Idempotent.
  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$stopFeed?.call();
    _$stopFeed = null;
    _$gapTimer?.cancel();
    _$pauseTimer?.cancel();
    _$retryTimer?.cancel();
    _$catchUp?.end();
    _$catchUp = null;
    _$commitFollowers.clear();
    _$chatFollowers.clear();
    _$echoFollowers.clear();
    super.dispose();
  }
}

// One chat's changes in one write, gathered in log order.
final class _ChatChanges {
  final Set<int> _upserted = {};
  final Set<int> _deleted = {};
  final Set<int> _reacted = {};
  final Map<int, DateTime?> _opened = {};
  int? _newestId;
  int? readInboxMaxId;
  int? stillUnread;
  int? readOutboxMaxId;
  bool tooLong = false;
  bool removed = false;

  void upsert(int id) {
    _deleted.remove(id);
    _reacted.remove(id);
    _opened.remove(id);
    _upserted.add(id);
  }

  void delete(int id) {
    _upserted.remove(id);
    _reacted.remove(id);
    _opened.remove(id);
    _deleted.add(id);
  }

  void react(int id) {
    if (_upserted.contains(id) || _deleted.contains(id)) return;
    _reacted.add(id);
  }

  void open(int id, DateTime? at) {
    if (_upserted.contains(id) || _deleted.contains(id)) return;
    _opened.putIfAbsent(id, () => at);
  }

  void arrived(int id) {
    if (_newestId case final newest? when newest >= id) return;
    _newestId = id;
  }

  SyncChatChanges build(CachedChatId chat) => SyncChatChanges(
    chat,
    upserted: _upserted,
    deleted: _deleted,
    reacted: _reacted,
    opened: _opened,
    newestId: _newestId,
    readInboxMaxId: readInboxMaxId,
    stillUnread: stillUnread,
    readOutboxMaxId: readOutboxMaxId,
    tooLong: tooLong,
    removed: removed,
  );
}
