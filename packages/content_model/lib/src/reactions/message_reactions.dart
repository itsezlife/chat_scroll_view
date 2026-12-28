import 'package:content_model/src/presence/user_status.dart';
import 'package:content_model/src/reactions/reaction.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// How many users chose one [reaction] on a message, and the user's own
/// place in it.
@immutable
final class ReactionCount {
  /// [count] users chose [reaction]; the signed-in user among them when
  /// [chosenOrder] is given.
  const ReactionCount(this.reaction, {required this.count, this.chosenOrder})
    : assert(count > 0, 'A reaction nobody chose is not on the message.');

  /// The reaction.
  final Reaction reaction;

  /// Everyone who chose it, the user included; at least 1.
  final int count;

  /// The user's when non-null: its place among their own, a lower one
  /// chosen earlier.
  final int? chosenOrder;

  /// Whether the user chose it.
  bool get isMine => chosenOrder != null;

  @override
  bool operator ==(Object other) =>
      other is ReactionCount &&
      other.reaction == reaction &&
      other.count == count &&
      other.chosenOrder == chosenOrder;

  @override
  int get hashCode => Object.hash(reaction, count, chosenOrder);

  @override
  String toString() =>
      'ReactionCount($reaction, $count'
      '${isMine ? ', mine: $chosenOrder' : ''})';
}

/// One user's reaction to a message.
@immutable
final class Reactor {
  /// [user] chose [reaction] at [date].
  const Reactor({
    required this.user,
    required this.reaction,
    required this.date,
    this.unread = false,
    this.mine = false,
  });

  /// Who reacted.
  final UserId user;

  /// What they chose.
  final Reaction reaction;

  /// When, compared as an instant.
  final DateTime date;

  /// Whether it is a reaction to the signed-in user's own message they have
  /// not seen yet.
  final bool unread;

  /// Whether [user] is the signed-in user.
  final bool mine;

  @override
  bool operator ==(Object other) =>
      other is Reactor &&
      other.user == user &&
      other.reaction == reaction &&
      other.date.microsecondsSinceEpoch == date.microsecondsSinceEpoch &&
      other.unread == unread &&
      other.mine == mine;

  @override
  int get hashCode =>
      Object.hash(user, reaction, date.microsecondsSinceEpoch, unread, mine);

  @override
  String toString() =>
      'Reactor($user, $reaction${unread ? ', unread' : ''}'
      '${mine ? ', mine' : ''})';
}

/// The whole picture of one message's reactions, as the server gives it to
/// one user. It always arrives whole and replaces the one before.
@immutable
final class MessageReactions {
  /// The picture of [counts], in the server's order, with the last
  /// [maxRecent] of [recent]. The lists are copied and then unmodifiable.
  MessageReactions(
    List<ReactionCount> counts, {
    List<Reactor> recent = const [],
    this.canSeeList = false,
  }) : counts = List.unmodifiable(counts),
       recent = List.unmodifiable(
         recent.length > maxRecent
             ? recent.sublist(recent.length - maxRecent)
             : recent,
       );

  /// The most reactors [recent] holds.
  static const int maxRecent = 3;

  /// A message without reactions.
  static final MessageReactions none = MessageReactions(const []);

  /// Each reaction once, in the server's order. Not the order drawn: that
  /// is `ReactionChipOrder`'s.
  final List<ReactionCount> counts;

  /// A few of the latest reactors, the newest last; at most [maxRecent].
  final List<Reactor> recent;

  /// Whether the user may read the whole list of reactors.
  final bool canSeeList;

  /// Whether nobody reacted.
  bool get isEmpty => counts.isEmpty;

  /// Every reaction of every user.
  int get total => counts.fold(0, (sum, entry) => sum + entry.count);

  /// The user's own reactions, in the order they chose them.
  List<Reaction> get own {
    final mine = [
      for (final ReactionCount(:reaction, :chosenOrder) in counts)
        if (chosenOrder case final order?) (order, reaction),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, reaction) in mine) reaction];
  }

  /// Whether a recent reactor is unread.
  bool get hasUnread => recent.any((reactor) => reactor.unread);

  /// The entry of [reaction], or null when it is not on the message.
  ReactionCount? countOf(Reaction reaction) {
    for (final entry in counts) {
      if (entry.reaction == reaction) return entry;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is MessageReactions &&
      ValueEquality.lists(other.counts, counts) &&
      ValueEquality.lists(other.recent, recent) &&
      other.canSeeList == canSeeList;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(counts), Object.hashAll(recent), canSeeList);

  @override
  String toString() =>
      'MessageReactions($counts, ${recent.length} recent'
      '${canSeeList ? ', readable' : ''})';
}
