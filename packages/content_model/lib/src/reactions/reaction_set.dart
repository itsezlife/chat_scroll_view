import 'package:content_model/src/identity/content_key.dart';
import 'package:content_model/src/reactions/reaction.dart';

/// What a reaction's content is drawn for.
enum ReactionRole {
  /// The still picture: a chip, and the picture that flies to one. A frame
  /// of what the other roles play, where they have content: the surfaces go
  /// from one to the other in place.
  still,

  /// A strip slot coming in, played once.
  appear,

  /// A strip slot at rest and under the pointer.
  idle,

  /// What the picture does as the reaction is chosen: played once in its
  /// chip, and over and over in the large picture beside who chose it.
  activate,

  /// The effect around a chip that was just chosen.
  around,
}

/// The unicode emoji that are reactions, in their default order, with the
/// content each is drawn with. The host's: a product ships its own set.
///
/// A surface asks for one role and has its own answer when there is no
/// content for it, so a set may start with none and gain it role by role.
abstract interface class ReactionSet {
  /// The set's reactions in default order, each once, emoji only.
  List<Reaction> get order;

  /// Whether [reaction] is an emoji of the set. False for a custom one: the
  /// chat's rules say who may choose those, not the set.
  bool contains(Reaction reaction);

  /// The content [reaction] is drawn with as [role], or null when it has
  /// none: then the surface falls back (the emoji's own glyph for a still,
  /// a scale for an appearance, the still at rest or swelling as it is
  /// chosen, a swarm of small copies around).
  ///
  /// A custom reaction is its own content in every role but
  /// [ReactionRole.around], for which it has none.
  ContentKey? contentOf(Reaction reaction, ReactionRole role);
}
