import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_reactions_adapter.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';

/// The demo's chat behind its [ChatReactions]: a choice waits in the app's
/// action log, what the user may do is the chat's capabilities, and a denial
/// goes to its feedback.
///
/// The pending set lives in the action log alone, so it outlives the app and
/// a burst of presses is sent once, as the last set.
final class DemoReactionsHost implements ChatReactionsHost {
  /// The host of [chatId].
  const DemoReactionsHost({
    required this.chatId,
    required ChatActions Function() actions,
    required UserId Function() me,
    required ReactorsSource Function() reactors,
    required int? Function(int id) serverIdAt,
    required MessageReactions? Function(int id) serverReactionsAt,
    required void Function(
      int message,
      MessageReactions Function(MessageReactions? server) taken,
    )
    keep,
    required ReactionCapabilities Function() capabilities,
    required CapabilityFeedback feedback,
    required void Function() onRulesRefused,
  }) : _actions = actions,
       _me = me,
       _reactors = reactors,
       _serverIdAt = serverIdAt,
       _serverReactionsAt = serverReactionsAt,
       _keep = keep,
       _capabilities = capabilities,
       _feedback = feedback,
       _onRulesRefused = onRulesRefused;

  /// The chat.
  final ChatId chatId;

  final ChatActions Function() _actions;
  final UserId Function() _me;
  final ReactorsSource Function() _reactors;
  final int? Function(int id) _serverIdAt;
  final MessageReactions? Function(int id) _serverReactionsAt;
  final void Function(
    int message,
    MessageReactions Function(MessageReactions? server) taken,
  )
  _keep;
  final ReactionCapabilities Function() _capabilities;
  final CapabilityFeedback _feedback;
  final void Function() _onRulesRefused;

  /// Tells [reactions] how a pending action of the chat ended; anything but
  /// a set of reactions is passed over.
  static void settle(ChatReactions reactions, ActionSettlement settlement) {
    final choice = _choiceOf(settlement.pending);
    if (choice == null) return;
    switch (settlement) {
      case ActionSettlement$Applied():
        reactions.taken(choice);
      case ActionSettlement$Rejected(:final code):
        reactions.refused(
          choice,
          denial: BackendReactionsAdapter.denialOf(code),
        );
      case ActionSettlement$Dropped():
        reactions.refused(choice);
    }
  }

  static PendingReactions? _choiceOf(PendingAction? pending) =>
      switch (pending) {
        PendingAction(
          :final id,
          action: ChatAction$Reactions(
            message: EditTarget$Sent(serverMessageId: final message),
            reactions: final set,
          ),
        ) =>
          PendingReactions(id: id, message: message, set: set),
        _ => null,
      };

  @override
  UserId get me => _me();

  @override
  ReactorsSource get reactors => _reactors();

  @override
  ReactionRules get rules {
    final rights = _capabilities();
    return ReactionRules(
      mode: rights.reactionsMode,
      limits: rights.limits,
      canReact: rights.canReact.isAllowed,
      customAvailable: rights.customReactions.isAllowed,
    );
  }

  @override
  int? serverIdAt(int id) => _serverIdAt(id);

  @override
  MessageReactions? serverReactionsAt(int id) => _serverReactionsAt(id);

  @override
  PendingReactions? pendingOf(int message) => _choiceOf(
    _actions().pendingOf(
      chatId,
      PendingActionKind.reaction,
      ActionTarget.message(EditTarget.sent(message)),
    ),
  );

  @override
  void send(int message, List<Reaction> set, {required List<Reaction> was}) {
    final target = EditTarget.sent(message);
    _actions().put(
      chatId,
      ChatAction.reactions(target, set),
      base: ChatAction.reactions(target, was),
    );
  }

  @override
  void keep(
    int message,
    MessageReactions Function(MessageReactions? server) taken,
  ) => _keep(message, taken);

  @override
  void onDenied(ReactionDenial denial) => _feedback.onDenied(
    CapabilityAction.react,
    _capabilities().reasonFor(denial),
    consumer: CapabilityConsumer.reactions,
    correlation: ChatCorrelation(chatId: chatId),
  );

  @override
  void onRulesRefused() => _onRulesRefused();
}
