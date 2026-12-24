import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuReactions;
import 'package:chat_scroll_view_example/src/features/chat/data/demo_reaction_set.dart';
import 'package:chat_ui/chat_ui.dart' show ReactionPicture;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// One slot of the message menu's reaction strip: the reaction's picture,
/// an emoji's or a custom one's, pressed with the chrome's ink.
class MessageMenuReaction extends StatelessWidget {
  /// The slot of [reaction].
  const MessageMenuReaction({
    required this.reaction,
    required this.onSelect,
    super.key,
  });

  /// The strip's slot builder (`ChatMessageMenuReactionBuilder`).
  static Widget slot(
    BuildContext context,
    Reaction reaction,
    VoidCallback onSelect,
  ) => MessageMenuReaction(reaction: reaction, onSelect: onSelect);

  /// The reaction.
  final Reaction reaction;

  /// Chooses it.
  final VoidCallback onSelect;

  static const double _picture = 26;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: switch (reaction) {
      Reaction$Emoji(:final emoji) => emoji,
      Reaction$Custom() => null,
    },
    excludeSemantics: true,
    onTap: onSelect,
    child: ChromeInk(
      color: ChromeThemeScope.paletteOf(context).onSurface.withAlpha(0x14),
      borderRadius: const BorderRadius.all(
        Radius.circular(ChatMessageMenuReactions.slot / 2),
      ),
      onTap: onSelect,
      child: SizedBox.square(
        dimension: ChatMessageMenuReactions.slot,
        child: Center(
          child: ReactionPicture(
            reaction: reaction,
            set: const DemoReactionSet(),
            extent: _picture,
          ),
        ),
      ),
    ),
  );
}
