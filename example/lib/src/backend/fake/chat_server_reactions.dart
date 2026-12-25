import 'package:collection/collection.dart';
import 'package:content_model/content_model.dart';

/// The reactions one chat of the demo's server holds: who chose what on
/// each message, the oldest choice first. A client is told only the picture
/// made of them ([pictureOf]).
///
/// ## Format
///
/// [toJson] is a JSON object by message id, each value a list of:
///
/// | Key | Value |
/// |---|---|
/// | `user` | the user's id, an int |
/// | `reaction` | the reaction's content key, encoded |
/// | `at` | when it was chosen, microseconds since the epoch, UTC |
/// | `mine` | `true` for the demo account's user; left out otherwise |
/// | `unread` | `true` while the message's author has not seen it; left out otherwise |
final class ChatServerReactions {
  /// No reactions.
  ChatServerReactions();

  /// The reactions [json] holds; null for none. Anything else than
  /// [toJson]'s form throws a [FormatException].
  factory ChatServerReactions.fromJson(Object? json) {
    final reactions = ChatServerReactions();
    switch (json) {
      case null:
        break;
      case final Map<String, Object?> messages:
        for (final MapEntry(:key, :value) in messages.entries) {
          reactions._$reactors[_idOf(key)] = _reactorsOf(value);
        }
      case _:
        throw const FormatException('Demo reactions are not an object');
    }
    return reactions;
  }

  final Map<int, List<Reactor>> _$reactors = {};

  /// Whether no message has a reaction.
  bool get isEmpty => _$reactors.isEmpty;

  /// The messages with a reaction.
  Iterable<int> get messages => _$reactors.keys;

  /// How many messages have a reaction their author has not seen.
  int get unreadMessages => _$reactors.values
      .where((reactors) => reactors.any((reactor) => reactor.unread))
      .length;

  /// The picture of the message [id], as the demo account's user is told
  /// it; null for a message without reactions. [named] tells who reacted
  /// (not in a channel).
  MessageReactions? pictureOf(int id, {bool named = true}) {
    final reactors = _$reactors[id];
    if (reactors == null) return null;
    final counts = <Reaction, int>{};
    final chosen = <Reaction, int>{};
    for (final Reactor(:reaction, :mine) in reactors) {
      counts.update(reaction, (count) => count + 1, ifAbsent: () => 1);
      if (mine) chosen[reaction] = chosen.length;
    }
    return MessageReactions(
      [
        for (final MapEntry(key: reaction, value: count) in counts.entries)
          ReactionCount(reaction, count: count, chosenOrder: chosen[reaction]),
      ],
      recent: named ? reactors : const [],
      canSeeList: named,
    );
  }

  /// Who reacted to the message [id], the newest choice first.
  List<Reactor> reactorsOf(int id) => [...?_$reactors[id]?.reversed];

  /// [user]'s reactions on the message [id] are now [reactions], the whole
  /// set: one they had keeps its date, a new one is dated [at]. Answers
  /// whether anything changed.
  bool choose(
    int id,
    UserId user,
    List<Reaction> reactions, {
    required DateTime at,
    bool mine = false,
    bool unread = false,
  }) {
    final before = _$reactors[id] ?? const <Reactor>[];
    final next = [
      for (final reactor in before)
        if (reactor.user != user || reactions.contains(reactor.reaction))
          reactor,
      for (final reaction in reactions)
        if (!before.any((e) => e.user == user && e.reaction == reaction))
          Reactor(
            user: user,
            reaction: reaction,
            date: at.toUtc(),
            unread: unread,
            mine: mine,
          ),
    ];
    if (next.length == before.length && before.every(next.contains)) {
      return false;
    }
    if (next.isEmpty) {
      _$reactors.remove(id);
    } else {
      _$reactors[id] = next;
    }
    return true;
  }

  /// The oldest message with a reaction its author has not seen; null for
  /// none.
  int? get oldestUnread => [
    for (final MapEntry(key: id, value: reactors) in _$reactors.entries)
      if (reactors.any((reactor) => reactor.unread)) id,
  ].minOrNull;

  /// The author saw the reactions of [only], or every one: answers the
  /// messages that had an unread one.
  List<int> see([Set<int>? only]) {
    final seen = <int>[];
    for (final MapEntry(key: id, value: reactors)
        in _$reactors.entries.toList()) {
      if (!(only?.contains(id) ?? true)) continue;
      if (!reactors.any((reactor) => reactor.unread)) continue;
      seen.add(id);
      _$reactors[id] = [
        for (final Reactor(:user, :reaction, :date, :mine) in reactors)
          Reactor(user: user, reaction: reaction, date: date, mine: mine),
      ];
    }
    return seen;
  }

  /// The message [id] was deleted, its reactions with it.
  void forget(int id) => _$reactors.remove(id);

  /// The form a store keeps; see the class.
  Map<String, Object?> toJson() => {
    for (final MapEntry(key: id, value: reactors) in _$reactors.entries)
      '$id': [
        for (final reactor in reactors)
          {
            _Key.user: reactor.user.value,
            _Key.reaction: reactor.reaction.key.encoded,
            _Key.at: reactor.date.microsecondsSinceEpoch,
            if (reactor.mine) _Key.mine: true,
            if (reactor.unread) _Key.unread: true,
          },
      ],
  };

  static int _idOf(String key) =>
      int.tryParse(key) ??
      (throw FormatException('Demo reactions key is not a message id', key));

  static List<Reactor> _reactorsOf(Object? value) => switch (value) {
    final List<Object?> list => [
      for (final item in list)
        switch (item) {
          {
            _Key.user: final int user,
            _Key.reaction: final String reaction,
            _Key.at: final int at,
          } =>
            Reactor(
              user: UserId(user),
              reaction: Reaction.ofKey(ContentKey.parse(reaction)),
              date: DateTime.fromMicrosecondsSinceEpoch(at, isUtc: true),
              mine: item[_Key.mine] == true,
              unread: item[_Key.unread] == true,
            ),
          _ => throw const FormatException('Not a demo reactor'),
        },
    ],
    _ => throw const FormatException('Demo reactions of a message: no list'),
  };
}

abstract final class _Key {
  static const String user = 'user';
  static const String reaction = 'reaction';
  static const String at = 'at';
  static const String mine = 'mine';
  static const String unread = 'unread';
}
