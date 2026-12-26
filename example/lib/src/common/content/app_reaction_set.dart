import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/animation.dart' show AlwaysStoppedAnimation;
import 'package:flutter/foundation.dart' show ValueListenable;

/// The app's reactions: which there are is the server's word ([available]),
/// what draws each is content the app has.
///
/// | Role | An emoji of the set | A custom emoji |
/// | --- | --- | --- |
/// | still | its animated emoji, or its glyph where there is none | its own document |
/// | appear, idle, activate | its animated emoji, where there is one | its own document |
/// | around | none: the package's own effect | none |
///
/// The still is a frame of what plays, so a picture that starts or stops does
/// not turn into the platform's drawing of the same emoji.
///
/// One set lives as long as the account: [order] is what is available now,
/// and changes as [available] does.
final class AppReactionSet implements ReactionSet {
  /// The set of what is [available]; [animated] answers the content that
  /// animates a unicode emoji's key, null where there is none.
  const AppReactionSet({
    required this.available,
    required ContentKey? Function(ContentKey emoji) animated,
  }) : _animated = animated;

  /// A set without any emoji: a chat with no server behind it.
  const AppReactionSet.none()
    : available = const AlwaysStoppedAnimation(AvailableReactions.none),
      _animated = _nothing;

  static ContentKey? _nothing(ContentKey emoji) => null;

  /// The emoji there are.
  final ValueListenable<AvailableReactions> available;

  final ContentKey? Function(ContentKey emoji) _animated;

  @override
  List<Reaction> get order => available.value.order;

  @override
  bool contains(Reaction reaction) => available.value.contains(reaction);

  @override
  ContentKey? contentOf(Reaction reaction, ReactionRole role) => switch ((
    reaction,
    role,
  )) {
    (_, ReactionRole.around) => null,
    (Reaction$Custom(:final key), _) => key,
    _ when !contains(reaction) => null,
    (Reaction$Emoji(:final key), ReactionRole.still) => _animated(key) ?? key,
    (
      Reaction$Emoji(:final key),
      ReactionRole.appear || ReactionRole.idle || ReactionRole.activate,
    ) =>
      _animated(key),
  };
}
