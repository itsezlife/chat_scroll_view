import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuReactionBuilder, ChatMessageMenuStripLayout;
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
    required this.layout,
    this.flight,
    super.key,
  });

  /// The slot builder of a strip laid out by [layout], in a chat with
  /// [flight].
  static ChatMessageMenuReactionBuilder slotsOf(
    ReactionFlight? flight, {
    required ChatMessageMenuStripLayout layout,
  }) =>
      (context, reaction, onSelect) => MessageMenuReaction(
        reaction: reaction,
        onSelect: onSelect,
        flight: flight,
        layout: layout,
      );

  /// The strip's measures.
  final ChatMessageMenuStripLayout layout;

  /// The reaction.
  final Reaction reaction;

  /// Chooses it.
  final VoidCallback onSelect;

  /// The chat's flight: a picture on its way is out of its slot.
  final ReactionFlight? flight;

  Widget get _still => ReactionPicture(
    reaction: reaction,
    set: const DemoReactionSet(),
    extent: layout.picture,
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
      borderRadius: BorderRadius.circular(layout.slot.width / 2),
      onTap: onSelect,
      child: SizedBox.fromSize(
        size: layout.slot,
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
