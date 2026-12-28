import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuPickerBuilder;
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_offer.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_reactions.dart';
import 'package:chat_ui/chat_ui.dart' show ReactionPicker, ReactionPickerLayout;

/// The full reaction picker a message menu's strip opens.
abstract final class MessageMenuPicker {
  /// The picker over the message of [offer], measured by [layout]; null for a
  /// strip that does not expand, or a chat without a picker.
  static ChatMessageMenuPickerBuilder? builderOf(
    MessageMenuOffer offer,
    MessageMenuReactions? reactions, {
    required ReactionPickerLayout layout,
  }) {
    final chat = reactions?.binding.chat;
    final content = reactions?.picker;
    final strip = offer.strip;
    if (reactions == null || chat == null || content == null) return null;
    if (!strip.expands) return null;
    final id = offer.request.messageId;
    return (context, session) => ReactionPicker(
      session: session,
      reactions: strip.reactions,
      set: reactions.binding.set,
      assets: content.assets,
      flat: strip.flatGrid,
      packs: content.packs,
      search: content.search,
      chosen: offer.chosen,
      resultOf: (reaction) => chat.resultOfPick(id, reaction),
      onDenied: chat.deny,
      flight: reactions.binding.flight,
      keyboard: content.keyboard,
      layout: layout,
    );
  }
}
