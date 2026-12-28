import 'package:content_model/src/reactions/message_reactions.dart';
import 'package:content_model/src/reactions/reaction.dart';
import 'package:content_model/src/reactions/reaction_tap.dart';
import 'package:content_model/src/reactions/reactions_mode.dart';

/// What the strip above a message's menu offers: its reactions in order
/// (none: no strip), whether it expands, and whether it then shows one flat
/// grid of the same reactions rather than the picker.
typedef ReactionStrip = ({
  List<Reaction> reactions,
  bool expands,
  bool flatGrid,
});

/// The order of the strip above a message's menu.
///
/// The first line that matches decides:
///
/// | State | Strip | Expands |
/// | --- | --- | --- |
/// | reactions are off, or the user may not react | none | no |
/// | the message is at the distinct limit | the reactions on the message | no |
/// | the chat has a list of at most [flatListMax] | the list, in its order | no |
/// | the chat has a longer list | the list, in its order | to a flat grid |
/// | the chat allows all | the recent ones, then the set's, each once | to the picker |
///
/// With all allowed, custom recents are left out when the user may not
/// choose custom ones, and so is a recent emoji the set no longer has: no
/// other emoji can be a reaction.
abstract final class ReactionStripOrder {
  /// The longest chat list shown whole, without expanding.
  static const int flatListMax = 16;

  /// The strip for a message showing [effective], from the user's [recents]
  /// (best first) and the reaction set's order [setOrder], under the chat's
  /// [mode] and [limits].
  static ReactionStrip of({
    required List<Reaction> recents,
    required List<Reaction> setOrder,
    required MessageReactions effective,
    ReactionsMode mode = const ReactionsMode.all(),
    ReactionLimits limits = const ReactionLimits(),
    bool canReact = true,
    bool customAvailable = true,
  }) {
    if (!canReact) return _none;
    return switch (mode) {
      ReactionsMode$None() => _none,
      _ when limits.isFull(effective) => (
        reactions: [for (final entry in effective.counts) entry.reaction],
        expands: false,
        flatGrid: false,
      ),
      ReactionsMode$List(:final reactions) => (
        reactions: reactions,
        expands: reactions.length > flatListMax,
        flatGrid: reactions.length > flatListMax,
      ),
      ReactionsMode$All() => (
        reactions: _recentsThenSet(
          recents,
          setOrder.toSet(),
          customAvailable: customAvailable,
        ),
        expands: true,
        flatGrid: false,
      ),
    };
  }

  static const ReactionStrip _none = (
    reactions: [],
    expands: false,
    flatGrid: false,
  );

  static List<Reaction> _recentsThenSet(
    List<Reaction> recents,
    Set<Reaction> set, {
    required bool customAvailable,
  }) => {
    for (final reaction in recents)
      if (switch (reaction) {
        Reaction$Custom() => customAvailable,
        Reaction$Emoji() => set.contains(reaction),
      })
        reaction,
    ...set,
  }.toList();
}
