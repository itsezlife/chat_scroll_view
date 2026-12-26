import 'package:content_model/content_model.dart';

/// The emoji that can be reactions in the demo, with what draws each:
///
/// | Role | An emoji of the set | A custom emoji |
/// | --- | --- | --- |
/// | still | the moving picture of it, or its glyph where there is none | its own document |
/// | appear, idle, activate | the moving picture of it, where there is one | its own document |
/// | around | none: the package's own effect | none |
///
/// The still is a frame of what plays, so a picture that starts or stops does
/// not turn into the platform's drawing of the same emoji.
final class AppReactionSet implements ReactionSet {
  /// The set, each emoji moving as `animatedOf` says: the custom emoji of
  /// the account's packs that stands for it. Without it, or where it has none,
  /// an emoji is its glyph.
  const AppReactionSet({ContentKey? Function(ContentKey emoji)? animatedOf})
    : _animatedOf = animatedOf;

  final ContentKey? Function(ContentKey emoji)? _animatedOf;

  @override
  List<Reaction> get order => _order;

  static const List<Reaction> _order = [
    Reaction.emoji('👍'),
    Reaction.emoji('❤️'),
    Reaction.emoji('🔥'),
    Reaction.emoji('🥰'),
    Reaction.emoji('👏'),
    Reaction.emoji('😁'),
    Reaction.emoji('🤔'),
    Reaction.emoji('🎉'),
    Reaction.emoji('👎'),
    Reaction.emoji('🤯'),
    Reaction.emoji('😱'),
    Reaction.emoji('🤬'),
    Reaction.emoji('😢'),
    Reaction.emoji('🤩'),
    Reaction.emoji('🤮'),
    Reaction.emoji('💩'),
    Reaction.emoji('🙏'),
    Reaction.emoji('👌'),
    Reaction.emoji('🕊'),
    Reaction.emoji('🤡'),
    Reaction.emoji('🥱'),
    Reaction.emoji('🥴'),
    Reaction.emoji('😍'),
    Reaction.emoji('🐳'),
    Reaction.emoji('🌚'),
    Reaction.emoji('🌭'),
    Reaction.emoji('💯'),
    Reaction.emoji('🤣'),
    Reaction.emoji('⚡'),
    Reaction.emoji('🍌'),
    Reaction.emoji('🏆'),
    Reaction.emoji('💔'),
    Reaction.emoji('🤨'),
    Reaction.emoji('😐'),
    Reaction.emoji('🍓'),
    Reaction.emoji('🍾'),
    Reaction.emoji('💋'),
    Reaction.emoji('😈'),
    Reaction.emoji('😴'),
    Reaction.emoji('😭'),
    Reaction.emoji('🤓'),
    Reaction.emoji('👻'),
    Reaction.emoji('👨‍💻'),
    Reaction.emoji('👀'),
    Reaction.emoji('🎃'),
    Reaction.emoji('🙈'),
    Reaction.emoji('😇'),
    Reaction.emoji('😨'),
    Reaction.emoji('🤝'),
    Reaction.emoji('✍️'),
    Reaction.emoji('🤗'),
    Reaction.emoji('🫡'),
    Reaction.emoji('🎅'),
    Reaction.emoji('🎄'),
    Reaction.emoji('☃️'),
    Reaction.emoji('💅'),
    Reaction.emoji('🤪'),
    Reaction.emoji('🗿'),
    Reaction.emoji('🆒'),
    Reaction.emoji('💘'),
    Reaction.emoji('🙉'),
    Reaction.emoji('🦄'),
    Reaction.emoji('😘'),
    Reaction.emoji('💊'),
    Reaction.emoji('🙊'),
    Reaction.emoji('😎'),
    Reaction.emoji('👾'),
    Reaction.emoji('🤷'),
    Reaction.emoji('😡'),
  ];

  static final Set<Reaction> _set = _order.toSet();

  @override
  bool contains(Reaction reaction) => _set.contains(reaction);

  @override
  ContentKey? contentOf(Reaction reaction, ReactionRole role) =>
      switch ((reaction, role)) {
        (_, ReactionRole.around) => null,
        (Reaction$Custom(:final key), _) => key,
        _ when !contains(reaction) => null,
        (Reaction$Emoji(:final key), ReactionRole.still) =>
          _animatedOf?.call(key) ?? key,
        (
          Reaction$Emoji(:final key),
          ReactionRole.appear || ReactionRole.idle || ReactionRole.activate,
        ) =>
          _animatedOf?.call(key),
      };
}
