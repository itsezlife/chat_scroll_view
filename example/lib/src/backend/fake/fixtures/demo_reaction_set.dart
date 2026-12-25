import 'package:chat_scroll_view_example/src/feature/packs/data/animated_emoji_pack.dart';
import 'package:content_model/content_model.dart';

/// The emoji that can be reactions in the demo, with what draws each:
///
/// | Role | An emoji of the set | A custom emoji |
/// | --- | --- | --- |
/// | still | the animated pack's file of it, or its glyph where the pack has none | its own document |
/// | appear, idle, activate | the animated pack's file of it, where the pack has one | its own document |
/// | around | none: the package's own effect | none |
///
/// The still is a frame of what plays, so a picture that starts or stops does
/// not turn into the platform's drawing of the same emoji.
final class DemoReactionSet implements ReactionSet {
  /// The set.
  const DemoReactionSet();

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
          AnimatedEmojiPack.stickerFor(key) ?? key,
        (
          Reaction$Emoji(:final key),
          ReactionRole.appear || ReactionRole.idle || ReactionRole.activate,
        ) =>
          AnimatedEmojiPack.stickerFor(key),
      };
}
