import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuReactionBuilder, ChatMessageMenuReactions;
import 'package:chat_scroll_view_example/src/features/chat/data/demo_reaction_set.dart';
import 'package:chat_ui/chat_ui.dart'
    show ReactionFlight, ReactionFlightOrigin, ReactionPicture;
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
    this.flight,
    super.key,
  });

  /// The strip's slot builder in a chat with [flight].
  static ChatMessageMenuReactionBuilder slotsOf(ReactionFlight? flight) =>
      (context, reaction, onSelect) => MessageMenuReaction(
        reaction: reaction,
        onSelect: onSelect,
        flight: flight,
      );

  /// The picture's place in a slot at [slot].
  static Rect pictureIn(Rect slot) =>
      Rect.fromCenter(center: slot.center, width: _picture, height: _picture);

  /// The reaction.
  final Reaction reaction;

  /// Chooses it.
  final VoidCallback onSelect;

  /// The chat's flight: a picture on its way is out of its slot.
  final ReactionFlight? flight;

  static const double _picture = 26;

  Widget get _still => ReactionPicture(
    reaction: reaction,
    set: const DemoReactionSet(),
    extent: _picture,
  );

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
          child: switch (flight) {
            final flight? => ReactionFlightOrigin(
              flight: flight,
              reaction: reaction,
              child: _still,
            ),
            null => _still,
          },
        ),
      ),
    ),
  );
}
