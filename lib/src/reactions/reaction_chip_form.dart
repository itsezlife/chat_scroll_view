import 'package:chat_scroll_view/src/reactions/reaction_chip_policy.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// Someone whose picture a reaction chip shows. In a direct chat there are
/// only two, known without a list of reactors.
@immutable
sealed class ReactionChipPerson {
  const ReactionChipPerson._();

  /// The signed-in user.
  const factory ReactionChipPerson.me() = ReactionChipPerson$Me;

  /// The other user of a direct chat.
  const factory ReactionChipPerson.peer() = ReactionChipPerson$Peer;

  /// Another member of a group.
  const factory ReactionChipPerson.member(UserId user) =
      ReactionChipPerson$Member;
}

/// The signed-in user.
final class ReactionChipPerson$Me extends ReactionChipPerson {
  /// The signed-in user.
  const ReactionChipPerson$Me() : super._();

  @override
  bool operator ==(Object other) => other is ReactionChipPerson$Me;

  @override
  int get hashCode => (ReactionChipPerson$Me).hashCode;

  @override
  String toString() => 'me';
}

/// The other user of a direct chat.
final class ReactionChipPerson$Peer extends ReactionChipPerson {
  /// The other user.
  const ReactionChipPerson$Peer() : super._();

  @override
  bool operator ==(Object other) => other is ReactionChipPerson$Peer;

  @override
  int get hashCode => (ReactionChipPerson$Peer).hashCode;

  @override
  String toString() => 'peer';
}

/// Another member of a group.
final class ReactionChipPerson$Member extends ReactionChipPerson {
  /// The member [user].
  const ReactionChipPerson$Member(this.user) : super._();

  /// Who.
  final UserId user;

  @override
  bool operator ==(Object other) =>
      other is ReactionChipPerson$Member && other.user == user;

  @override
  int get hashCode => user.hashCode;

  @override
  String toString() => 'member($user)';
}

/// What one **reaction chip** shows beside its picture: how many chose the
/// reaction, or who.
///
/// | Chat | Form |
/// | --- | --- |
/// | direct | pictures: the user's if they chose it, the peer's otherwise, both when both did |
/// | group, at most three reactions on the message, all by the recent reactors | pictures |
/// | group otherwise | count |
/// | channel | count |
@immutable
sealed class ReactionChipForm {
  const ReactionChipForm._({
    required this.reaction,
    required this.count,
    required this.mine,
  });

  /// The chip counts who chose [reaction].
  const factory ReactionChipForm.count({
    required Reaction reaction,
    required int count,
    required bool mine,
  }) = ReactionChipForm$Count;

  /// The chip shows [people], who chose [reaction].
  factory ReactionChipForm.pictures({
    required Reaction reaction,
    required int count,
    required bool mine,
    required List<ReactionChipPerson> people,
  }) = ReactionChipForm$Pictures;

  /// The most reactions of a group's message shown as pictures.
  static const int maxPictured = 3;

  /// The forms of [effective]'s chips in a chat of [kind], in the order
  /// drawn: `ReactionChipOrder`'s, after the order [lastDrawn].
  ///
  /// The pictures of a group are in the order of the members' ids, so a new
  /// reactor moves none of the others twice; [policy] orders a direct
  /// chat's two.
  static List<ReactionChipForm> of(
    MessageReactions effective, {
    required ChatKind kind,
    required ReactionChipPolicy policy,
    List<Reaction> lastDrawn = const [],
  }) {
    final reactors = <Reaction, List<Reactor>>{};
    for (final reactor in effective.recent) {
      (reactors[reactor.reaction] ??= []).add(reactor);
    }
    final pictured =
        kind == ChatKind.group &&
        effective.total <= maxPictured &&
        effective.counts.every(
          (entry) => reactors[entry.reaction]?.length == entry.count,
        );
    return [
      for (final entry in ReactionChipOrder.of(
        effective,
        kind: kind,
        lastDrawn: lastDrawn,
      ))
        switch (kind) {
          ChatKind.direct => ReactionChipForm.pictures(
            reaction: entry.reaction,
            count: entry.count,
            mine: entry.isMine,
            people: _directPeople(entry, policy),
          ),
          ChatKind.group when pictured => ReactionChipForm.pictures(
            reaction: entry.reaction,
            count: entry.count,
            mine: entry.isMine,
            people: [
              for (final reactor
                  in reactors[entry.reaction]!
                    ..sort((a, b) => a.user.value.compareTo(b.user.value)))
                if (reactor.mine)
                  const ReactionChipPerson.me()
                else
                  ReactionChipPerson.member(reactor.user),
            ],
          ),
          ChatKind.group || ChatKind.channel => ReactionChipForm.count(
            reaction: entry.reaction,
            count: entry.count,
            mine: entry.isMine,
          ),
        },
    ];
  }

  static List<ReactionChipPerson> _directPeople(
    ReactionCount entry,
    ReactionChipPolicy policy,
  ) => switch (entry) {
    ReactionCount(count: >= 2) when policy.ownPictureFirst => const [
      ReactionChipPerson.me(),
      ReactionChipPerson.peer(),
    ],
    ReactionCount(count: >= 2) => const [
      ReactionChipPerson.peer(),
      ReactionChipPerson.me(),
    ],
    ReactionCount(isMine: true) => const [ReactionChipPerson.me()],
    _ => const [ReactionChipPerson.peer()],
  };

  /// The reaction.
  final Reaction reaction;

  /// How many chose it.
  final int count;

  /// Whether the user is one of them: the chip has the chosen colours.
  final bool mine;
}

/// A chip with a count.
final class ReactionChipForm$Count extends ReactionChipForm {
  /// A chip with a count.
  const ReactionChipForm$Count({
    required super.reaction,
    required super.count,
    required super.mine,
  }) : super._();

  @override
  bool operator ==(Object other) =>
      other is ReactionChipForm$Count &&
      other.reaction == reaction &&
      other.count == count &&
      other.mine == mine;

  @override
  int get hashCode => Object.hash(reaction, count, mine);

  @override
  String toString() => 'count($reaction, $count${mine ? ', mine' : ''})';
}

/// A chip with its reactors' pictures.
final class ReactionChipForm$Pictures extends ReactionChipForm {
  /// A chip with the pictures of [people]; the list is copied.
  ReactionChipForm$Pictures({
    required super.reaction,
    required super.count,
    required super.mine,
    required List<ReactionChipPerson> people,
  }) : people = List.unmodifiable(people),
       super._();

  /// Whose pictures, in the order drawn, the first over the next.
  final List<ReactionChipPerson> people;

  @override
  bool operator ==(Object other) =>
      other is ReactionChipForm$Pictures &&
      other.reaction == reaction &&
      other.count == count &&
      other.mine == mine &&
      listEquals(other.people, people);

  @override
  int get hashCode =>
      Object.hash(reaction, count, mine, Object.hashAll(people));

  @override
  String toString() => 'pictures($reaction, $people${mine ? ', mine' : ''})';
}
