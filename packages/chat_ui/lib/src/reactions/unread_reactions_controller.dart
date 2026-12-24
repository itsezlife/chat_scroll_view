import 'dart:async';
import 'dart:math' as math;

import 'package:chat_ui/src/reactions/reaction_flight.dart';
import 'package:chat_ui/src/reactions/unread_reactions_policy.dart';
import 'package:chat_ui/src/reactions/unread_reactions_state.dart';
import 'package:content_model/content_model.dart';
import 'package:control/control.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show Rect;
import 'package:flutter/scheduler.dart';

/// The reads of a chat's reactions still on their way to the server:
/// [messages] one by one, or [all] of them.
///
/// The same two facts an action log answers, as a type of this package: it
/// does not depend on the log's, and the host hands them over.
typedef UnreadReactionReads = ({Set<int> messages, bool all});

/// What an [UnreadReactionsController] asks of the chat's screen. Messages
/// go by their server ids.
abstract interface class UnreadReactionsHost {
  /// The part of the chat its messages show in, on the screen; null before
  /// its layout.
  Rect? get clip;

  /// Whether the chat is on its way to a message or its rows are changing:
  /// what passes by is not seen.
  bool get isMoving;

  /// The reads the server has not confirmed.
  UnreadReactionReads get pending;

  /// Calls [told] with each message of the chat whose reactions the server
  /// tells anew, whether the chat holds the message or not; null for none
  /// left. Answers what stops it.
  void Function() followReactions(
    void Function(int message, MessageReactions? reactions) told,
  );

  /// Tells the server the reactions of [messages] were seen.
  void read(Set<int> messages);

  /// Tells the server every reaction of the chat was seen.
  void readAll();

  /// Brings [message] into view; completes once the chat is there, or gave
  /// up.
  Future<void> goTo(int message);

  /// Scrolls the chat [by] logical pixels towards its newest message;
  /// completes once it is there.
  Future<void> scrollDown(double by);
}

/// A message's chips row, as an [UnreadReactionsController] sees it.
final class UnreadReactionsRow {
  /// The row [id] of the chat, whose message is [message] on the server.
  UnreadReactionsRow({
    required this.message,
    required this.id,
    required this.reactions,
    required this.policy,
    required this.place,
  });

  /// The message's server id.
  final int message;

  /// The message's id in the chat, by which the flight finds its chips.
  final int id;

  /// What the message shows.
  MessageReactions reactions;

  /// The platform's rules.
  UnreadReactionsPolicy policy;

  /// Where the row is on the screen; null while it is not laid out.
  final Rect? Function() place;

  /// Whether the row was looked at while out of view: its reactions waited
  /// for it.
  bool _waited = false;
}

/// The **unread reactions** of one chat: how many messages have one, the way
/// to the next, and reading them by sight.
///
/// | What happens | What it does |
/// | --- | --- |
/// | a chips row with an unread reactor is in view while the chat is read and does not move | one [UnreadReactionsHost.read] a frame, with every such message; the effect of [UnreadReactionsPolicy.effectsOf] plays in place, in a group with the reactors' pictures |
/// | the row leaves and comes back, or is built again | nothing more; a reactor that is new is read as the first was |
/// | [next] | asks the server for the oldest message with one, and goes there, down to its chips; dropped while it is on its way |
/// | [next], the server knows of none | [readAll]: the count was behind |
/// | [readAll] | one [UnreadReactionsHost.readAll]; the count is 0 at once |
/// | a reaction comes while [readAll] is on its way | read as any other: the server may have taken that call before it |
/// | the server's count changes | shown, less what was read here and the count does not know of |
///
/// A read is taken off the server's count until the server told the message's
/// reactions as seen ([UnreadReactionsHost.followReactions]) and its next
/// count, which has the read. A count that falls for another message changes
/// nothing about it.
///
/// Some reads are never told: one refused, one of a message read on another
/// device too, one in a catch-up that lists no messages. Nothing says so when
/// it happens, so those alone go by time, [confirmedFor] after the answer, and
/// the count ends as the server's.
final class UnreadReactionsController
    extends StateController<UnreadReactionsState>
    with DroppableControllerHandler {
  /// The unread reactions of [chat], [server] its count of messages with
  /// one. Rows are read while [reading], and played on [flight].
  UnreadReactionsController({
    required this.chat,
    required this.kind,
    required ValueListenable<int?> server,
    required ValueListenable<bool> reading,
    required UnreadReactionsSource source,
    required UnreadReactionsHost host,
    required ReactionFlight flight,
  }) : _server = server,
       _reading = reading,
       _source = source,
       _host = host,
       _flight = flight,
       super(
         initialState: UnreadReactionsState.initial(
           data: UnreadReactionsStateEntity(count: server.value ?? 0),
           message: 'Unread reactions of chat $chat',
         ),
       ) {
    _$counted = server.value ?? 0;
    server.addListener(_onServer);
    reading.addListener(_onReading);
    _$unfollow = host.followReactions(_onReactions);
    restored();
  }

  /// How long after its answer a read is still taken off a count that never
  /// showed it.
  static const Duration confirmedFor = Duration(seconds: 3);

  /// The room left under a chips row [next] scrolled on to.
  static const double margin = 16;

  /// The longest [next] waits for the answer of a read on its way before it
  /// asks: with no network there is none.
  static const Duration settlingFor = Duration(seconds: 1);

  /// The chat.
  final CachedChatId chat;

  /// Its kind.
  final ChatKind kind;

  final ValueListenable<int?> _server;
  final ValueListenable<bool> _reading;
  final UnreadReactionsSource _source;
  final UnreadReactionsHost _host;
  final ReactionFlight _flight;

  final Set<UnreadReactionsRow> _$rows = {};

  /// The reactors seen here, by message.
  final Map<int, Set<_ReactorKey>> _$seen = {};

  /// The messages read that the server's count still holds, and whether the
  /// server told their reactions as seen: its next count has those.
  final Map<int, bool> _$read = {};

  /// The server's count as [readAll] was called; null once its own shows it.
  int? _$allRead;
  int _$counted = 0;
  bool _$settlesCount = false;
  late final void Function() _$unfollow;

  bool _$watching = false;
  Timer? _$letGo;
  Completer<void>? _$settling;
  final Set<Timer> _$effects = {};

  // --- The count -------------------------------------------------------------

  int get _count =>
      _$allRead == null ? math.max(0, _$counted - _$read.length) : 0;

  void _show(String why) {
    final count = _count;
    if (count == state.data.count) return;
    final data = UnreadReactionsStateEntity(count: count);
    final message = '$count unread reactions in chat $chat: $why';
    setState(
      state.map(
        idle: (_) => UnreadReactionsState.idle(data: data, message: message),
        processing: (_) =>
            UnreadReactionsState.processing(data: data, message: message),
        failed: (_) => UnreadReactionsState.idle(data: data, message: message),
      ),
    );
  }

  // The log tells a message's reactions before the count that follows from
  // them, or both at once with the listeners in any order: what a count
  // answers is settled once both were heard.
  void _onServer() {
    _$counted = _server.value ?? 0;
    if (_$counted == 0) _$read.clear();
    _letGoAll();
    if (_$read.isEmpty) return _show('the server counts ${_$counted}');
    if (_$settlesCount) return;
    _$settlesCount = true;
    scheduleMicrotask(() {
      _$settlesCount = false;
      if (isDisposed) return;
      _$read.removeWhere((_, told) => told);
      _show('the server counts ${_$counted}');
    });
  }

  void _onReactions(int message, MessageReactions? reactions) {
    if (!_$read.containsKey(message)) return;
    final seen = _$seen[message];
    _$read[message] = !(reactions?.recent ?? const <Reactor>[]).any(
      (reactor) => reactor.unread && (seen?.contains(_keyOf(reactor)) ?? true),
    );
  }

  // Read all is over once the server's count shows it, or fell under what it
  // was then and the call was answered: what it counts now came later.
  void _letGoAll() {
    if (_$allRead case final from?
        when _$counted == 0 || (_$counted < from && !_host.pending.all)) {
      _$allRead = null;
    }
  }

  // Reads with an answer and no count that shows it.
  void _letGoAnswered() {
    final (:messages, :all) = _host.pending;
    if (!all) _$allRead = null;
    _$read.removeWhere((message, _) => !messages.contains(message));
  }

  /// The host's log settled a read, or let one go: the reads the server took
  /// stay off its count until the count has them.
  void settled() {
    if (isDisposed) return;
    _$settling?.complete();
    _$settling = null;
    if (_$counted == 0) _letGoAnswered();
    _letGoAll();
    _show('a read was answered');
    if (_$read.isEmpty && _$allRead == null) return;
    // The time runs from the last answer: an earlier read's would let this
    // one go before the server's count has it.
    _$letGo?.cancel();
    _$letGo = Timer(confirmedFor, () {
      _$letGo = null;
      _letGoAnswered();
      _show('the reads are confirmed');
    });
  }

  /// The host's log read back the reads of an earlier run.
  void restored() {
    if (isDisposed) return;
    final (:messages, :all) = _host.pending;
    messages.forEach(_take);
    if (all) _$allRead ??= _$counted;
    _show('reads on their way');
  }

  void _take(int message) => _$read[message] = false;

  // --- Reading by sight ------------------------------------------------------

  /// Takes [row] as one to watch.
  void attach(UnreadReactionsRow row) {
    _$rows.add(row);
    _watch();
  }

  /// [row] shows other reactions than before.
  void changed(UnreadReactionsRow row) {
    row._waited = false;
    _watch();
  }

  /// Lets [row] go.
  void detach(UnreadReactionsRow row) => _$rows.remove(row);

  void _onReading() {
    if (!_reading.value) return;
    _watch();
    if (_$watching) SchedulerBinding.instance.scheduleFrame();
  }

  List<Reactor> _newsOf(UnreadReactionsRow row) {
    if (!row.reactions.hasUnread) return const [];
    final seen = _$seen[row.message];
    return [
      for (final reactor in row.reactions.recent)
        if (reactor.unread && !(seen?.contains(_keyOf(reactor)) ?? false))
          reactor,
    ];
  }

  // Looks after each frame while a row has something new: whatever brings a
  // row into view draws one.
  void _watch() {
    if (_$watching || isDisposed || !_reading.value) return;
    if (!_$rows.any((row) => _newsOf(row).isNotEmpty)) return;
    _$watching = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _$watching = false;
      if (isDisposed || !_reading.value) return;
      _look();
      _watch();
    }, debugLabel: 'UnreadReactionsController.look');
  }

  void _look() {
    final clip = _host.clip;
    if (clip == null || _host.isMoving) return;
    final pending = _host.pending.messages;
    final read = <int>{};
    for (final row in [..._$rows]) {
      final news = _newsOf(row);
      if (news.isEmpty) continue;
      final place = row.place();
      if (place == null || !row.policy.sees(place, clip)) {
        row._waited = true;
        continue;
      }
      final first = !_$seen.containsKey(row.message);
      _see(row.message, news);
      // Read before this controller was: it played then.
      if (first && pending.contains(row.message)) continue;
      read.add(row.message);
      // Never in view before everything was read: most likely older than that.
      if (first && _$allRead != null) continue;
      _play(row, news);
    }
    if (read.isEmpty) return;
    read.forEach(_take);
    _host.read(read);
    _show('read ${read.length} by sight');
  }

  void _see(int message, List<Reactor> reactors) =>
      (_$seen[message] ??= {}).addAll(reactors.map(_keyOf));

  void _play(UnreadReactionsRow row, List<Reactor> news) {
    void start() {
      for (final reaction in row.policy.effectsOf(news)) {
        _flight.start(
          row.id,
          reaction,
          people: [
            if (kind == ChatKind.group)
              for (final reactor in news)
                if (reactor.reaction == reaction) reactor.user,
          ],
        );
      }
    }

    final delay = row._waited ? Duration.zero : row.policy.arrivalDelay;
    if (delay == Duration.zero) return start();
    late final Timer timer;
    timer = Timer(delay, () {
      _$effects.remove(timer);
      if (_reading.value && _$rows.contains(row)) start();
    });
    _$effects.add(timer);
  }

  // --- The control -----------------------------------------------------------

  /// Goes to the oldest message with an unread reaction. One way at a time:
  /// a press that comes while it is on its way is dropped.
  Future<void> next() async {
    if (isDisposed || _count == 0) return;
    await handle(
      () async {
        setState(
          UnreadReactionsState.processing(
            data: state.data,
            message: 'Asking for the next unread reaction of chat $chat',
          ),
        );
        // The server would name a message whose read it has not heard yet.
        if (_host.pending.messages.isNotEmpty) {
          final settling = _$settling ??= Completer<void>();
          await settling.future.timeout(settlingFor, onTimeout: () {});
          if (isDisposed) return;
        }
        final oldest = await _source.oldest(chat);
        if (isDisposed) return;
        switch (oldest) {
          case final message?:
            await _host.goTo(message);
            if (isDisposed) return;
            await _showChipsOf(message);
          case null:
            readAll();
        }
        if (isDisposed) return;
        setState(
          UnreadReactionsState.idle(
            data: state.data,
            message: oldest == null
                ? 'No unread reaction in chat $chat'
                : 'At message $oldest of chat $chat',
          ),
        );
      },
      error: (error, _) async {
        if (isDisposed) return;
        setState(
          UnreadReactionsState.failed(
            data: state.data,
            message: 'Failed to go to the next unread reaction of chat $chat',
            error: error,
          ),
        );
      },
      name: 'next',
      meta: {'chat': '$chat'},
    );
  }

  // A message taller than the chat lands by its top, its chips under the
  // bottom edge: the chat goes on until they show.
  Future<void> _showChipsOf(int message) async {
    final row = _$rows.where((row) => row.message == message).firstOrNull;
    if ((row, row?.place(), _host.clip) case (
      final row?,
      final place?,
      final clip?,
    ) when place.bottom > clip.bottom && !row.policy.sees(place, clip)) {
      await _host.scrollDown(place.bottom - clip.bottom + margin);
    }
  }

  /// Reads every reaction of the chat, wherever it is; nothing with none
  /// left, so a burst sends one.
  void readAll() {
    if (isDisposed || _count == 0) return;
    for (final row in _$rows) {
      _see(row.message, _newsOf(row));
    }
    _$allRead = _$counted;
    _$read.clear();
    _host.readAll();
    _show('all read');
  }

  @override
  void dispose() {
    _server.removeListener(_onServer);
    _reading.removeListener(_onReading);
    _$unfollow();
    _$letGo?.cancel();
    for (final timer in _$effects) {
      timer.cancel();
    }
    _$settling?.complete();
    _$settling = null;
    _$rows.clear();
    super.dispose();
  }

  static _ReactorKey _keyOf(Reactor reactor) =>
      (reactor.user, reactor.reaction, reactor.date);
}

typedef _ReactorKey = (UserId, Reaction, DateTime);
