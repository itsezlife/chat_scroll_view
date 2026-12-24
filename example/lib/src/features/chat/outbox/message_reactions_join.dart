import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_reactions_adapter.dart';
import 'package:chat_ui/chat_ui.dart' show MessageReactors;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show Listenable, ValueNotifier;

/// One chat's reactions: what each message shows, and what a choice does.
///
/// | What happens | What it does |
/// | --- | --- |
/// | the user presses a chip, a strip slot ([react]) | `ReactionTap` decides; the whole new set goes to the action log, or the denial to the chat's feedback |
/// | a message is drawn ([effectiveAt]) | the server's reactions with the pending set over them |
/// | the server took the set | the message keeps it until the server's own picture comes, so the chip does not blink |
/// | the server refused it, or the log dropped it | the pending set goes; the message shows the server's reactions, and a refusal with a reaction code tells the user why |
///
/// The pending set lives in the action log alone, so it outlives the app and
/// a burst of presses is sent once, as the last set.
final class MessageReactionsJoin {
  /// The reactions of [chatId] over its [actions].
  ///
  /// [serverIdAt] answers the server id of the row [id] when the server
  /// stores the message, null for one still sending, failed or not held;
  /// [serverReactionsAt] the reactions the server last told of it. [keep]
  /// hands back the reactions a message has once its set was taken.
  MessageReactionsJoin({
    required this.chatId,
    required this.actions,
    required this.me,
    required this.reactors,
    required this.serverIdAt,
    required this.serverReactionsAt,
    required this.keep,
    required this.capabilities,
    required this.feedback,
    this.onRefused,
    this.now = DateTime.now,
  });

  /// The chat.
  final ChatId chatId;

  /// The app's action log.
  final ChatActions Function() actions;

  /// The account's user.
  final UserId Function() me;

  /// Where the lists of who reacted come from.
  final ReactorsSource Function() reactors;

  /// See [MessageReactionsJoin.new].
  final int? Function(int id) serverIdAt;

  /// See [MessageReactionsJoin.new].
  final MessageReactions? Function(int id) serverReactionsAt;

  /// See [MessageReactionsJoin.new].
  final void Function(int serverId, List<Reaction> set) keep;

  /// What the user may do in the chat now.
  final ReactionCapabilities Function() capabilities;

  /// Where a denial goes.
  final CapabilityFeedback feedback;

  /// Told when the server refused a choice by the chat's rules, after its
  /// denial went to [feedback].
  final void Function()? onRefused;

  /// Dates the user's choices.
  final DateTime Function() now;

  final ValueNotifier<int> _$revision = ValueNotifier(0);

  /// When each pending set was first seen: its reactor's date must not move
  /// from one build to the next.
  final Map<ActionId, DateTime> _$chosenAt = {};

  /// Notifies when the pending sets changed. A change of the server's
  /// reactions is the row's.
  Listenable get changes => _$revision;

  /// Tells the listeners the pending sets were read again (a restart).
  void refresh() => _$revision.value++;

  /// The reactions the message at row [id] shows; none for a row the server
  /// does not store.
  MessageReactions effectiveAt(int id) {
    final serverId = serverIdAt(id);
    if (serverId == null) return MessageReactions.none;
    final server = serverReactionsAt(id);
    return switch (_pendingOf(serverId)) {
      PendingAction(
        id: final action,
        action: ChatAction$Reactions(:final reactions),
      ) =>
        over(server, reactions, _$chosenAt.putIfAbsent(action, now)),
      _ => server ?? MessageReactions.none,
    };
  }

  /// [server] with the user's [set] over it, chosen at [at].
  MessageReactions over(
    MessageReactions? server,
    List<Reaction> set,
    DateTime at,
  ) => EffectiveReactions.of(server, set, me: me(), chosenAt: at);

  /// Who reacted to the message at row [id] of this chat of [kind]; null
  /// for a row the server does not store.
  MessageReactors? reactorsAt(int id, {required ChatKind kind}) =>
      switch (serverIdAt(id)) {
        final serverId? => MessageReactors(
          source: reactors(),
          chat: CachedChatId(chatId),
          message: serverId,
          reactions: effectiveAt(id),
          kind: kind,
        ),
        null => null,
      };

  /// What the menu's strip offers over the message at row [id]: the host's
  /// set in [setOrder] after the user's [recents], by the chat's rules and
  /// what is on the message.
  ReactionStrip stripAt(
    int id, {
    required List<Reaction> setOrder,
    List<Reaction> recents = const [],
  }) {
    final rights = capabilities();
    return ReactionStripOrder.of(
      recents: recents,
      setOrder: setOrder,
      effective: effectiveAt(id),
      mode: rights.reactionsMode,
      limits: rights.limits,
      canReact: rights.canReact.isAllowed,
      customAvailable: rights.customReactions.isAllowed,
    );
  }

  /// The user's quick reaction in the chat: the [preferred] one, or the first
  /// the chat offers from its list or [setOrder]; null with reactions off.
  Reaction? quickReaction(
    Reaction? preferred, {
    required List<Reaction> setOrder,
  }) => switch (capabilities().reactionsMode) {
    ReactionsMode$None() => null,
    ReactionsMode$List(:final reactions) => preferred ?? reactions.firstOrNull,
    ReactionsMode$All() => preferred ?? setOrder.firstOrNull,
  };

  /// What [react] would do, without doing it.
  ReactionTapResult resultOf(
    int id,
    Reaction reaction,
    ReactionTrigger trigger,
  ) {
    final rights = capabilities();
    return ReactionTap.of(
      effective: effectiveAt(id),
      trigger: trigger,
      reaction: reaction,
      limits: rights.limits,
      mode: rights.reactionsMode,
      canReact: rights.canReact.isAllowed,
      customAvailable: rights.customReactions.isAllowed,
    );
  }

  /// What choosing [reaction] in the strip or the picker would do.
  ReactionTapResult resultOfPick(int id, Reaction reaction) =>
      resultOf(id, reaction, ReactionTrigger.pick);

  /// The user chose [reaction] through [trigger] on the message at row [id].
  /// Answers what the policy decided; unchanged for a row the server does
  /// not store.
  ReactionTapResult react(int id, Reaction reaction, ReactionTrigger trigger) {
    final serverId = serverIdAt(id);
    if (serverId == null) return const ReactionTapResult.unchanged();
    final result = resultOf(id, reaction, trigger);
    switch (result) {
      case ReactionTapResult$Set(:final reactions):
        final target = EditTarget.sent(serverId);
        actions().put(
          chatId,
          ChatAction.reactions(target, reactions),
          base: ChatAction.reactions(
            target,
            serverReactionsAt(id)?.own ?? const [],
          ),
        );
        refresh();
      case ReactionTapResult$Denied(:final denial):
        deny(denial);
      case ReactionTapResult$Unchanged():
        break;
    }
    return result;
  }

  /// A pending action of the chat ended; anything but a set of reactions is
  /// passed over.
  void onSettled(ActionSettlement settlement) {
    final PendingAction(:id, :action) = settlement.pending;
    if (action case ChatAction$Reactions(
      message: EditTarget$Sent(serverMessageId: final serverId),
      :final reactions,
    )) {
      _$chosenAt.remove(id);
      switch (settlement) {
        case ActionSettlement$Applied():
          keep(serverId, reactions);
        case ActionSettlement$Rejected(:final code):
          if (BackendReactionsAdapter.denialOf(code) case final denial?) {
            deny(denial);
            onRefused?.call();
          }
        case ActionSettlement$Dropped():
          break;
      }
      refresh();
    }
  }

  /// Frees [changes].
  void dispose() => _$revision.dispose();

  PendingAction? _pendingOf(int serverId) => actions().pendingOf(
    chatId,
    PendingActionKind.reaction,
    ActionTarget.message(EditTarget.sent(serverId)),
  );

  /// Tells the user why [denial] stood in the way of a choice.
  void deny(ReactionDenial denial) => feedback.onDenied(
    CapabilityAction.react,
    capabilities().reasonFor(denial),
    consumer: CapabilityConsumer.reactions,
    correlation: ChatCorrelation(chatId: chatId),
  );
}
