import 'dart:math' as math;

import 'package:content_model/src/presence/user_status.dart';
import 'package:content_model/src/reactions/message_reactions.dart';
import 'package:content_model/src/reactions/reaction.dart';

/// What the user sees on a message: the server's picture with the user's
/// own pending choice laid over it.
///
/// The picture itself is never rewritten to hold the choice, so a refusal
/// needs no revert: without the pending choice the server's picture shows
/// through, whatever arrived meanwhile.
abstract final class EffectiveReactions {
  /// [server] (null: none) with the user's whole [pending] set over it.
  ///
  /// A null [pending] is no overlay; an empty one means the user chose
  /// nothing.
  ///
  /// | Reaction | Effect |
  /// | --- | --- |
  /// | pending, on the message, not the user's | one more, chosen after every one of the server's |
  /// | pending, already the user's | its count and place stay |
  /// | pending, not on the message | appended with a count of 1 |
  /// | the user's, not pending, others chose it too | one less, not chosen |
  /// | the user's, not pending, theirs alone | gone |
  ///
  /// The recent reactors follow: a pending reaction's is the user's own,
  /// fresh ([me] at [chosenAt], the time the choice was made, kept by the
  /// caller so the same choice gives equal pictures) and read; one no longer
  /// chosen goes.
  static MessageReactions of(
    MessageReactions? server,
    List<Reaction>? pending, {
    required UserId me,
    required DateTime chosenAt,
  }) {
    final picture = server ?? MessageReactions.none;
    if (pending == null) return picture;
    final chosen = {...pending};

    var nextOrder = picture.counts.fold(
      0,
      (next, entry) => math.max(next, (entry.chosenOrder ?? -1) + 1),
    );
    // In the order chosen, not the picture's.
    final orders = {
      for (final reaction in chosen)
        reaction: picture.countOf(reaction)?.chosenOrder ?? nextOrder++,
    };

    final counts = [
      for (final entry in picture.counts)
        ?switch ((entry, orders[entry.reaction])) {
          (ReactionCount(isMine: true), _?) => entry,
          (ReactionCount(:final reaction, :final count), final order?) =>
            ReactionCount(reaction, count: count + 1, chosenOrder: order),
          (ReactionCount(isMine: false), null) => entry,
          (ReactionCount(count: <= 1), null) => null,
          (ReactionCount(:final reaction, :final count), null) => ReactionCount(
            reaction,
            count: count - 1,
          ),
        },
      for (final MapEntry(key: reaction, value: order) in orders.entries)
        if (picture.countOf(reaction) == null)
          ReactionCount(reaction, count: 1, chosenOrder: order),
    ];
    return MessageReactions(
      counts,
      // Every one of the user's goes: not chosen any more, or fresh below.
      recent: [
        for (final reactor in picture.recent)
          if (!reactor.mine && reactor.user != me) reactor,
        for (final reaction in chosen)
          Reactor(user: me, reaction: reaction, date: chosenAt, mine: true),
      ],
      canSeeList: picture.canSeeList,
    );
  }
}
