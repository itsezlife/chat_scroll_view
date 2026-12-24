import 'package:content_model/src/reactions/message_reactions.dart';
import 'package:content_model/src/reactions/reaction.dart';
import 'package:content_model/src/reactions/reactions_mode.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// How many reactions a message takes.
@immutable
final class ReactionLimits {
  /// Limits; each omitted one takes its default.
  const ReactionLimits({
    this.own = defaultOwn,
    this.distinct = defaultDistinct,
  });

  /// [own] when the chat sets none.
  static const int defaultOwn = 1;

  /// [distinct] when the chat sets none.
  static const int defaultDistinct = 11;

  /// The most reactions one user has on a message.
  final int own;

  /// The most different reactions a message holds.
  final int distinct;

  /// Whether [reactions] hold as many different ones as a message takes, so
  /// no new one fits.
  bool isFull(MessageReactions reactions) =>
      reactions.counts.length >= distinct;

  @override
  bool operator ==(Object other) =>
      other is ReactionLimits && other.own == own && other.distinct == distinct;

  @override
  int get hashCode => Object.hash(own, distinct);

  @override
  String toString() => 'ReactionLimits(own: $own, distinct: $distinct)';
}

/// Where the user named a reaction.
enum ReactionTrigger {
  /// A chip on the message.
  chip,

  /// The menu's strip or the picker.
  pick,

  /// The quick reaction: a double press, or the pointer's control.
  quick,
}

/// Why a reaction was not set.
enum ReactionDenial {
  /// Reactions are off in the chat.
  off,

  /// The chat allows a list of reactions, and this one is not on it.
  notInChatList,

  /// A custom reaction the user may not choose here.
  customUnavailable,

  /// The message holds as many different reactions as it takes. Only a
  /// server refuses with it (another user's reaction came first); the
  /// policy answers [ReactionTapResult.unchanged].
  distinctLimit,

  /// The user may not react in the chat.
  notAllowed,
}

/// What naming a reaction does ([ReactionTap.of]).
@immutable
sealed class ReactionTapResult {
  /// The user's whole set is now [reactions], in the order chosen; empty
  /// for none.
  const factory ReactionTapResult.set(List<Reaction> reactions) =
      ReactionTapResult$Set;

  /// Refused for [denial].
  const factory ReactionTapResult.denied(ReactionDenial denial) =
      ReactionTapResult$Denied;

  /// Nothing happens, and nothing is said.
  const factory ReactionTapResult.unchanged() = ReactionTapResult$Unchanged;

  const ReactionTapResult._();
}

/// [ReactionTapResult.set].
final class ReactionTapResult$Set extends ReactionTapResult {
  /// See [ReactionTapResult.set].
  const ReactionTapResult$Set(this.reactions) : super._();

  /// The user's reactions from now on, in the order chosen.
  final List<Reaction> reactions;

  @override
  bool operator ==(Object other) =>
      other is ReactionTapResult$Set &&
      ValueEquality.lists(other.reactions, reactions);

  @override
  int get hashCode =>
      Object.hash(ReactionTapResult$Set, Object.hashAll(reactions));

  @override
  String toString() => 'ReactionTapResult.set($reactions)';
}

/// [ReactionTapResult.denied].
final class ReactionTapResult$Denied extends ReactionTapResult {
  /// See [ReactionTapResult.denied].
  const ReactionTapResult$Denied(this.denial) : super._();

  /// Why.
  final ReactionDenial denial;

  @override
  bool operator ==(Object other) =>
      other is ReactionTapResult$Denied && other.denial == denial;

  @override
  int get hashCode => Object.hash(ReactionTapResult$Denied, denial);

  @override
  String toString() => 'ReactionTapResult.denied(${denial.name})';
}

/// [ReactionTapResult.unchanged].
final class ReactionTapResult$Unchanged extends ReactionTapResult {
  /// See [ReactionTapResult.unchanged].
  const ReactionTapResult$Unchanged() : super._();

  @override
  bool operator ==(Object other) => other is ReactionTapResult$Unchanged;

  @override
  int get hashCode => (ReactionTapResult$Unchanged).hashCode;

  @override
  String toString() => 'ReactionTapResult.unchanged';
}

/// The one rule for what naming a reaction does, whatever named it.
///
/// The first line that matches decides:
///
/// | State | Trigger | Result |
/// | --- | --- | --- |
/// | the reaction is the user's | any | set without it, even when reactions are off or the user may not react |
/// | reactions are off | any | denied: off |
/// | the user may not react | any | denied: not allowed |
/// | not on the message | chip | unchanged: the chip was on its way out |
/// | not on the message, the chat has a list without it | pick, quick | denied: not in the chat's list |
/// | custom, not on the message nor in the chat's list, custom ones not available | pick, quick | denied: custom unavailable |
/// | not on the message, which is at the distinct limit | pick, quick | unchanged; none of the user's own is given up for it |
/// | the user is at their own limit | any | set with it last, the oldest of the user's own gone |
/// | otherwise | any | set with it last |
///
/// A reaction already on the message is open to everyone who may react,
/// custom or not, listed or not.
abstract final class ReactionTap {
  /// What naming [reaction] through [trigger] does on a message showing
  /// [effective], in a chat of [mode] and [limits] where the user may react
  /// ([canReact]) and may choose custom reactions ([customAvailable]).
  static ReactionTapResult of({
    required MessageReactions effective,
    required ReactionTrigger trigger,
    required Reaction reaction,
    ReactionLimits limits = const ReactionLimits(),
    ReactionsMode mode = const ReactionsMode.all(),
    bool canReact = true,
    bool customAvailable = true,
  }) {
    final own = effective.own;
    if (own.contains(reaction)) {
      return ReactionTapResult.set([
        for (final mine in own)
          if (mine != reaction) mine,
      ]);
    }
    if (mode case ReactionsMode$None()) {
      return const ReactionTapResult.denied(ReactionDenial.off);
    }
    if (!canReact) {
      return const ReactionTapResult.denied(ReactionDenial.notAllowed);
    }
    if (effective.countOf(reaction) == null) {
      if (trigger == ReactionTrigger.chip) {
        return const ReactionTapResult.unchanged();
      }
      switch ((mode, reaction)) {
        case (ReactionsMode$List(:final reactions), _):
          if (!reactions.contains(reaction)) {
            return const ReactionTapResult.denied(ReactionDenial.notInChatList);
          }
        case (_, Reaction$Custom()) when !customAvailable:
          return const ReactionTapResult.denied(
            ReactionDenial.customUnavailable,
          );
        case _:
          break;
      }
      if (limits.isFull(effective)) return const ReactionTapResult.unchanged();
    }
    final over = own.length + 1 - limits.own;
    return ReactionTapResult.set([...own.skip(over > 0 ? over : 0), reaction]);
  }
}
