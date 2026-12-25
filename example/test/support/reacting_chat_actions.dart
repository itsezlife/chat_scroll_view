import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_reaction_choice.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart' show Rect;

import 'chat_actions_fake.dart';

/// Commands that only set reactions, as [choice] does; the rest writes its
/// name down.
final class ReactingChatActions$Fake extends ChatActions$Fake {
  /// Commands over [choice].
  ReactingChatActions$Fake(this.choice);

  /// How a reaction is chosen.
  final MessageReactionChoice choice;

  /// Where the chosen reactions came from, in order.
  final List<Rect?> origins = [];

  @override
  ChatActionOutcome react(
    int messageId,
    Reaction reaction, {
    ReactionTrigger trigger = ReactionTrigger.pick,
    Rect? origin,
    PickSource source = PickSource.collection,
  }) {
    origins.add(origin);
    choice.choose(messageId, reaction, trigger, origin: origin, source: source);
    return const ChatActionOutcome.quiet();
  }
}
