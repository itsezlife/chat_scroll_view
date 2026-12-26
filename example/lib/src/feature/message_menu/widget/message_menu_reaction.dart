import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatMessageMenuExpandSlot,
        ChatMessageMenuReactionBuilder,
        ChatMessageMenuStripLayout;
import 'package:chat_ui/chat_ui.dart'
    show
        ReactionFlight,
        ReactionFlightOrigin,
        ReactionPickerLayout,
        ReactionStripPicture;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// One slot of the message menu's reaction strip: the reaction's picture,
/// an emoji's or a custom one's, pressed with the chrome's ink.
class MessageMenuReaction extends StatelessWidget {
  /// The slot of [reaction].
  const MessageMenuReaction({
    required this.reaction,
    required this.set,
    required this.onSelect,
    required this.layout,
    this.picker,
    this.flight,
    super.key,
  });

  /// The slot builder of a strip laid out by [layout] and drawn with [set],
  /// which opens into a [picker], in a chat with [flight].
  static ChatMessageMenuReactionBuilder slotsOf(
    ReactionFlight? flight, {
    required ReactionSet set,
    required ChatMessageMenuStripLayout layout,
    ReactionPickerLayout? picker,
  }) =>
      (context, reaction, onSelect) => MessageMenuReaction(
        reaction: reaction,
        set: set,
        onSelect: onSelect,
        flight: flight,
        layout: layout,
        picker: picker,
      );

  /// The strip's measures.
  final ChatMessageMenuStripLayout layout;

  /// The measures of the picker the strip opens into.
  final ReactionPickerLayout? picker;

  /// The reaction.
  final Reaction reaction;

  /// What draws it.
  final ReactionSet set;

  /// Chooses it.
  final VoidCallback onSelect;

  /// The chat's flight: a picture on its way is out of its slot.
  final ReactionFlight? flight;

  Widget _picture(BuildContext context) => ReactionStripPicture(
    reaction: reaction,
    set: set,
    extent: layout.picture,
    decoded: picker?.pictureSideOn(MediaQuery.sizeOf(context)),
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
      // On the picture, not on the taller slot.
      circleRadius: layout.pressRadius,
      onTap: onSelect,
      child: SizedBox.fromSize(
        size: layout.slot,
        child: Center(
          child: switch (flight) {
            final flight? => ReactionFlightOrigin(
              flight: flight,
              reaction: reaction,
              child: _picture(context),
            ),
            null => _picture(context),
          },
        ),
      ),
    ),
  );
}

/// The control at the end of the message menu's reaction strip, which opens
/// every reaction: a chevron, on a phone cut out of a grey disc.
class MessageMenuReactionExpand extends StatelessWidget {
  /// The control of [slot].
  const MessageMenuReactionExpand({required this.slot, super.key});

  /// How much of the disc's colour is the text's.
  static const double discAlpha = 0.3;

  /// The strip's end.
  final ChatMessageMenuExpandSlot slot;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return Semantics(
      button: true,
      label: ChromeStringsScope.of(context).reaction.expand,
      excludeSemantics: true,
      onTap: slot.onExpand,
      child: ChromeInk(
        color: palette.onSurface.withAlpha(0x14),
        circleRadius: slot.layout.controlPressRadius,
        onTap: slot.onExpand,
        child: slot.framed(
          color: palette.onSurface.withValues(alpha: discAlpha),
          icon: ChromeIcon(
            ChromeIconId.expand,
            size: 20,
            color: slot.layout.controlDisc != null
                ? palette.surface
                : palette.onSurfaceMuted,
          ),
        ),
      ),
    );
  }
}
