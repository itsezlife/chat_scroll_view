import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';

/// A chat's screen, on record: 600 of it show, from 100.
final class RecordedUnreadHost implements UnreadReactionsHost {
  final List<Set<int>> reads = [];
  int allReads = 0;
  final List<int> gone = [];

  /// Holds the way to a message; at once when null.
  Completer<void>? going;

  @override
  Rect? clip = const Rect.fromLTRB(0, 100, 400, 700);

  @override
  bool isMoving = false;

  @override
  UnreadReactionReads pending = UnreadReactionsBench.nothing;

  void Function(int message, MessageReactions? reactions)? _told;

  /// Whether a controller follows the server's reactions.
  bool get isFollowed => _told != null;

  /// The server tells [message]'s reactions, those of the users in [unreadBy]
  /// unread.
  void tell(int message, Map<int, Reaction> unreadBy) =>
      _told?.call(message, unreadReactionsBy(unreadBy));

  @override
  void Function() followReactions(
    void Function(int message, MessageReactions? reactions) told,
  ) {
    _told = told;
    return () => _told = null;
  }

  @override
  void read(Set<int> messages) {
    reads.add(messages);
    pending = (messages: {...pending.messages, ...messages}, all: pending.all);
  }

  @override
  void readAll() {
    allReads++;
    pending = (messages: const {}, all: true);
  }

  /// How far down it was scrolled past the message it went to.
  final List<double> down = [];

  @override
  Future<void> scrollDown(double by) async => down.add(by);

  @override
  Future<void> goTo(int message) async {
    gone.add(message);
    await going?.future;
  }
}

/// A row of the bench, 30 tall at [top].
final class BenchRow {
  BenchRow(this._bench, this._id, this.top, Map<int, Reaction> unreadBy) {
    _row = UnreadReactionsRow(
      message: _id,
      id: _id,
      reactions: unreadReactionsBy(unreadBy),
      policy: _bench.policy,
      place: () => Rect.fromLTWH(0, top, 200, 30),
    );
    _bench.controller.attach(_row);
  }

  final UnreadReactionsBench _bench;
  final int _id;
  double top;
  late final UnreadReactionsRow _row;

  void show(Map<int, Reaction> unreadBy) {
    _row.reactions = unreadReactionsBy(unreadBy);
    _bench.controller.changed(_row);
  }

  void leave() => _bench.controller.detach(_row);
}

/// A picture with the reactions of the users in [by], all unread.
MessageReactions unreadReactionsBy(Map<int, Reaction> by) => MessageReactions(
  [
    for (final reaction in by.values.toSet())
      ReactionCount(
        reaction,
        count: by.values.where((other) => other == reaction).length,
      ),
  ],
  recent: [
    for (final MapEntry(key: user, value: reaction) in by.entries)
      Reactor(
        user: UserId(user),
        reaction: reaction,
        date: DateTime.utc(2026),
        unread: true,
      ),
  ],
);

/// An [UnreadReactionsController] of a group over fakes, a phone's.
final class UnreadReactionsBench {
  UnreadReactionsBench() {
    phone();
    flight.runs.addListener(_onRuns);
  }

  static const UnreadReactionReads nothing = (messages: {}, all: false);

  final chat = const CachedChatId('chat');
  final server = ValueNotifier<int?>(0);
  final reading = ValueNotifier(true);
  final host = RecordedUnreadHost();
  final source = FakeUnreadReactionsSource({});
  final flight = ReactionFlight(set: reactionSet);

  /// Every effect started, in order.
  final List<(int, Reaction)> effects = [];
  final Set<ReactionFlightRun> _known = {};

  UnreadReactionsPolicy policy = const UnreadReactionsPolicy.mobile();

  late final controller = UnreadReactionsController(
    chat: chat,
    kind: ChatKind.group,
    server: server,
    reading: reading,
    source: source,
    host: host,
    flight: flight,
  );

  void _onRuns() {
    for (final run in flight.runs.value) {
      if (_known.add(run)) effects.add((run.message, run.reaction));
    }
  }

  void phone() => flight.configure(
    policy: const ReactionFlightPolicy.mobile(),
    animates: true,
  );

  void desktop() {
    policy = const UnreadReactionsPolicy.desktop();
    flight.configure(
      policy: const ReactionFlightPolicy.desktop(),
      animates: true,
    );
  }

  BenchRow row(
    int id, {
    required Map<int, Reaction> unreadBy,
    required double top,
  }) => BenchRow(this, id, top, unreadBy);

  /// A frame, as a scroll draws one.
  Future<void> frame(WidgetTester tester) {
    tester.binding.scheduleFrame();
    return tester.pump();
  }

  void dispose() {
    controller.dispose();
    flight.dispose();
    server.dispose();
    reading.dispose();
  }
}
