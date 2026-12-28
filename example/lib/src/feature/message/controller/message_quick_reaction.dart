import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_reaction_choice.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:chat_ui/chat_ui.dart' show ChatReactions;
import 'package:content_model/content_model.dart';
import 'package:flutter/painting.dart' show Rect;

/// What a double press on a message does in a chat, by the user's
/// [QuickReactionSetting]:
///
/// | Setting | On a message the server has | Otherwise |
/// | --- | --- | --- |
/// | react, the quick reaction is the user's | takes it off | |
/// | react, it may be added | adds it, the effect in place | |
/// | react, not allowed here or no room for it | nothing | nothing |
/// | reply | replies | nothing |
/// | nothing | nothing | nothing |
///
/// Nothing while a message is being edited. Where it does nothing
/// [isPossibleAt] is false, and a single press does not wait for a second.
final class MessageQuickReaction {
  /// The double press of a chat with [choice]'s reactions.
  const MessageQuickReaction({
    required this.setting,
    required this.choice,
    required this.set,
    required this.isBusy,
    required this.onReply,
  });

  /// The user's choices.
  final QuickReactionSetting setting;

  /// Sets reactions in the chat.
  final MessageReactionChoice choice;

  /// The reactions there are now, for the default one.
  final AppReactionSet set;

  /// Whether the message at a row is not to be answered now: its edit is on
  /// its way, or the composer is editing.
  final bool Function(int id) isBusy;

  /// Replies to the message at a row.
  final void Function(int id) onReply;

  ChatReactions get _reactions => choice.reactions;

  /// The quick reaction in this chat: the user's
  /// ([QuickReactionSetting.chosenOf]), or the first the chat offers; null
  /// where reactions are off.
  Reaction? get reaction => _reactions.quickReaction(
    setting.chosenOf(set.available.value),
    setOrder: set.order,
  );

  /// Whether a double press on the message at row [id] does anything now.
  bool isPossibleAt(int id) {
    if (_reactions.serverIdAt(id) == null || isBusy(id)) return false;
    return switch (setting.action.value.value) {
      DoublePressAction.nothing => false,
      DoublePressAction.reply => true,
      DoublePressAction.react => switch (reaction) {
        final reaction? => switch (_reactions.resultOf(
          id,
          reaction,
          ReactionTrigger.quick,
        )) {
          ReactionTapResult$Set() => true,
          _ => false,
        },
        null => false,
      },
    };
  }

  /// What the control beside the message at row [id] offers under a pointer:
  /// the quick reaction, then the rest of its menu's strip.
  List<Reaction> offeredAt(int id) {
    if (_reactions.serverIdAt(id) == null || isBusy(id)) return const [];
    final strip = _reactions
        .stripAt(id, setOrder: set.order, recents: choice.recent)
        .reactions;
    final quick = reaction;
    return {...strip.where((offered) => offered == quick), ...strip}.toList();
  }

  /// The user pressed [reaction] in that control, its picture at [picture]
  /// on the screen.
  void pressControl(int id, Reaction reaction, Rect picture) =>
      choice.choose(id, reaction, ReactionTrigger.quick, origin: picture);

  /// The user pressed the message at row [id] twice.
  void pressTwice(int id) {
    if (!isPossibleAt(id)) return;
    switch ((setting.action.value.value, reaction)) {
      case (DoublePressAction.reply, _):
        onReply(id);
      case (DoublePressAction.react, final reaction?):
        choice.choose(id, reaction, ReactionTrigger.quick);
      case _:
        break;
    }
  }
}
