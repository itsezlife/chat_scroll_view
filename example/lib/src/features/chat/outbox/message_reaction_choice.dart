import 'dart:ui' show Rect;

import 'package:chat_scroll_view_example/src/features/chat/outbox/message_reactions_join.dart';
import 'package:chat_ui/chat_ui.dart' show ReactionFlight;
import 'package:content_model/content_model.dart';

/// One way for every choice of a reaction in a chat (a chip, the menu's
/// strip, a double press, the pointer's control): the chat's reactions
/// decide, and a reaction that was added flies to its chip or plays there.
final class MessageReactionChoice {
  /// Chooses through [reactions], shown by [flight].
  const MessageReactionChoice({required this.reactions, required this.flight});

  /// The chat's reactions.
  final MessageReactionsJoin reactions;

  /// The chat's flight; null shows nothing but the chips.
  final ReactionFlight? flight;

  /// The user chose [reaction] through [trigger] on the message at row [id].
  /// [origin] is where its picture was on the screen; without one its effect
  /// plays in place.
  ReactionTapResult choose(
    int id,
    Reaction reaction,
    ReactionTrigger trigger, {
    Rect? origin,
  }) {
    final result = reactions.react(id, reaction, trigger);
    if (result case ReactionTapResult$Set(
      reactions: final set,
    ) when set.contains(reaction)) {
      flight?.start(id, reaction, origin: origin);
    }
    return result;
  }
}
