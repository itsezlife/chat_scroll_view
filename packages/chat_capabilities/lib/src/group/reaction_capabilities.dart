import 'package:chat_capabilities/src/capability/capability.dart';
import 'package:content_model/content_model.dart'
    show ReactionDenial, ReactionLimits, ReactionsMode;
import 'package:meta/meta.dart';

/// The reactions group of the chat capabilities: which reactions the chat
/// allows, how many, and whether the user may react at all.
///
/// The reaction policies take its parts ([reactionsMode], [limits] and
/// whether each right is allowed); [reasonFor] turns the denial they answer
/// into the reason the host's feedback hears.
@immutable
final class ReactionCapabilities {
  /// Reactions; each omitted part allows everything, within the default
  /// limits.
  const ReactionCapabilities({
    this.reactionsMode = const ReactionsMode.all(),
    this.ownReactionsMax = ReactionLimits.defaultOwn,
    this.distinctReactionsMax = ReactionLimits.defaultDistinct,
    this.customReactions = const Capability.allowed(),
    this.canReact = const Capability.allowed(),
  });

  /// Which reactions the chat allows: all, a list, or none.
  final ReactionsMode reactionsMode;

  /// The most reactions the user has on one message; at least 1.
  final int ownReactionsMax;

  /// The most different reactions one message holds; at least 1.
  final int distinctReactionsMax;

  /// Whether the user may choose a custom reaction. One already on the
  /// message, or in the chat's list, is open to everyone who may react.
  final Capability customReactions;

  /// The user's right to react in the chat. Taking a reaction of their own
  /// off is always allowed.
  final Capability canReact;

  /// Both limits, as the reaction policies take them.
  ReactionLimits get limits =>
      ReactionLimits(own: ownReactionsMax, distinct: distinctReactionsMax);

  /// Why a reaction was refused with [denial], for the host's feedback: the
  /// host's own reason for the right behind it, or
  /// [DenialReason.reaction] where the chat's rules refused (or a server
  /// did, against a right this value still allows).
  DenialReason reasonFor(ReactionDenial denial) =>
      switch (denial) {
        ReactionDenial.notAllowed => canReact.reason,
        ReactionDenial.customUnavailable => customReactions.reason,
        ReactionDenial.off ||
        ReactionDenial.notInChatList ||
        ReactionDenial.distinctLimit => null,
      } ??
      DenialReason.reaction(denial);

  /// A copy with the given parts replaced.
  ReactionCapabilities copyWith({
    ReactionsMode? reactionsMode,
    int? ownReactionsMax,
    int? distinctReactionsMax,
    Capability? customReactions,
    Capability? canReact,
  }) => ReactionCapabilities(
    reactionsMode: reactionsMode ?? this.reactionsMode,
    ownReactionsMax: ownReactionsMax ?? this.ownReactionsMax,
    distinctReactionsMax: distinctReactionsMax ?? this.distinctReactionsMax,
    customReactions: customReactions ?? this.customReactions,
    canReact: canReact ?? this.canReact,
  );

  @override
  bool operator ==(Object other) =>
      other is ReactionCapabilities &&
      other.reactionsMode == reactionsMode &&
      other.ownReactionsMax == ownReactionsMax &&
      other.distinctReactionsMax == distinctReactionsMax &&
      other.customReactions == customReactions &&
      other.canReact == canReact;

  @override
  int get hashCode => Object.hash(
    reactionsMode,
    ownReactionsMax,
    distinctReactionsMax,
    customReactions,
    canReact,
  );

  @override
  String toString() =>
      'ReactionCapabilities(reactionsMode: $reactionsMode, '
      'ownReactionsMax: $ownReactionsMax, '
      'distinctReactionsMax: $distinctReactionsMax, '
      'customReactions: $customReactions, canReact: $canReact)';
}
