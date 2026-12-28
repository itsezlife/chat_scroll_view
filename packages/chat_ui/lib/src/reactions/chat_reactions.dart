import 'package:chat_ui/src/reactions/reactors_controller.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart'
    show Listenable, ValueNotifier, immutable;

/// What a chat allows the user of reactions, as [ReactionTap] and
/// [ReactionStripOrder] take it.
@immutable
final class ReactionRules {
  /// Rules; each omitted one allows everything, within the default limits.
  const ReactionRules({
    this.mode = const ReactionsMode.all(),
    this.limits = const ReactionLimits(),
    this.canReact = true,
    this.customAvailable = true,
  });

  /// Which reactions the chat has.
  final ReactionsMode mode;

  /// How many a message and the user may have.
  final ReactionLimits limits;

  /// Whether the user may react.
  final bool canReact;

  /// Whether the user may choose custom reactions.
  final bool customAvailable;
}

/// A choice of the user the server has not answered: their whole [set] on
/// the message [message] of the server.
@immutable
final class PendingReactions {
  /// The choice [id].
  const PendingReactions({
    required this.id,
    required this.message,
    required this.set,
  });

  /// What tells this choice from a later one on the same message.
  final Object id;

  /// The message, by its server id.
  final int message;

  /// Every reaction the user has on it, the oldest first.
  final List<Reaction> set;
}

/// The chat behind a [ChatReactions]: its messages, its rules and the log
/// its choices wait in.
abstract interface class ChatReactionsHost {
  /// The account's user.
  UserId get me;

  /// Where the lists of who reacted come from.
  ReactorsSource get reactors;

  /// What the chat allows the user now.
  ReactionRules get rules;

  /// Whether the message at row [id] takes reactions, whatever the chat's
  /// [rules]: one that goes once it was opened does not.
  bool takesReactionsAt(int id);

  /// The server's id of the message at row [id]; null for one still sending,
  /// failed or not held.
  int? serverIdAt(int id);

  /// The reactions the server last told of the message at row [id].
  MessageReactions? serverReactionsAt(int id);

  /// The user's choice on the server's [message] that waits for its answer.
  PendingReactions? pendingOf(int message);

  /// Sends the user's whole [set] on the server's [message], in place of a
  /// choice still waiting; [was] is what the server has of theirs.
  void send(int message, List<Reaction> set, {required List<Reaction> was});

  /// The server took a choice on [message]: its row holds [taken] of the
  /// reactions it has as the server's, until the server tells its own.
  void keep(
    int message,
    MessageReactions Function(MessageReactions? server) taken,
  );

  /// Tells the user why a choice was denied.
  void onDenied(ReactionDenial denial);

  /// The server refused a choice by the chat's rules, after [onDenied]: the
  /// [rules] held are behind the server's.
  void onRulesRefused();
}

/// One chat's reactions: what each message shows, and what a choice does.
///
/// | What happens | What it does |
/// | --- | --- |
/// | the user presses a chip, a strip slot ([react]) | [ReactionTap] decides; the whole new set is sent ([ChatReactionsHost.send]), or the denial told |
/// | a message is drawn ([effectiveAt]) | the server's reactions with the pending set over them |
/// | the server took the set ([taken]) | the message keeps it until the server's own picture comes, so the chip does not blink |
/// | the server refused it, or it was dropped ([refused]) | the message shows the server's reactions again; a denial tells the user why |
///
/// It holds no choice of its own: the pending set is the host's, which may
/// outlive the app and send a burst of presses once, as the last set.
final class ChatReactions {
  /// The reactions of [chat] over [host]; [now] dates the user's choices.
  ChatReactions({
    required this.chat,
    required ChatReactionsHost host,
    DateTime Function() now = DateTime.now,
  }) : _host = host,
       _now = now;

  /// The chat.
  final CachedChatId chat;

  final ChatReactionsHost _host;
  final DateTime Function() _now;

  final ValueNotifier<int> _$revision = ValueNotifier(0);

  /// When each pending set was first seen: its reactor's date must not move
  /// from one build to the next.
  final Map<Object, DateTime> _$chosenAt = {};

  /// Notifies when the pending sets changed. A change of the server's
  /// reactions is the row's.
  Listenable get changes => _$revision;

  /// Tells the listeners the pending sets were read again (a restart).
  void refresh() => _$revision.value++;

  /// See [ChatReactionsHost.serverIdAt].
  int? serverIdAt(int id) => _host.serverIdAt(id);

  /// The reactions the message at row [id] shows; none for a row the server
  /// does not store.
  MessageReactions effectiveAt(int id) {
    final message = serverIdAt(id);
    if (message == null) return MessageReactions.none;
    final server = _host.serverReactionsAt(id);
    return switch (_host.pendingOf(message)) {
      PendingReactions(id: final choice, :final set) => _over(
        server,
        set,
        _$chosenAt.putIfAbsent(choice, _now),
      ),
      null => server ?? MessageReactions.none,
    };
  }

  /// Who reacted to the message at row [id] of this chat of [kind]; null
  /// for a row the server does not store.
  MessageReactors? reactorsAt(int id, {required ChatKind kind}) =>
      switch (serverIdAt(id)) {
        final message? => MessageReactors(
          source: _host.reactors,
          chat: chat,
          message: message,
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
    final rules = _host.rules;
    return ReactionStripOrder.of(
      recents: recents,
      setOrder: setOrder,
      effective: effectiveAt(id),
      mode: rules.mode,
      limits: rules.limits,
      canReact: rules.canReact && _host.takesReactionsAt(id),
      customAvailable: rules.customAvailable,
    );
  }

  /// The user's quick reaction in the chat: the [preferred] one, or the first
  /// the chat offers from its list or [setOrder]; null with reactions off.
  Reaction? quickReaction(
    Reaction? preferred, {
    required List<Reaction> setOrder,
  }) => switch (_host.rules.mode) {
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
    final rules = _host.rules;
    return ReactionTap.of(
      effective: effectiveAt(id),
      trigger: trigger,
      reaction: reaction,
      limits: rules.limits,
      mode: rules.mode,
      canReact: rules.canReact && _host.takesReactionsAt(id),
      customAvailable: rules.customAvailable,
    );
  }

  /// What choosing [reaction] in the strip or the picker would do.
  ReactionTapResult resultOfPick(int id, Reaction reaction) =>
      resultOf(id, reaction, ReactionTrigger.pick);

  /// The user chose [reaction] through [trigger] on the message at row [id].
  /// Answers what the policy decided; unchanged for a row the server does
  /// not store.
  ReactionTapResult react(int id, Reaction reaction, ReactionTrigger trigger) {
    final message = serverIdAt(id);
    if (message == null) return const ReactionTapResult.unchanged();
    final result = resultOf(id, reaction, trigger);
    switch (result) {
      case ReactionTapResult$Set(:final reactions):
        _host.send(
          message,
          reactions,
          was: _host.serverReactionsAt(id)?.own ?? const [],
        );
        refresh();
      case ReactionTapResult$Denied(:final denial):
        deny(denial);
      case ReactionTapResult$Unchanged():
        break;
    }
    return result;
  }

  /// The server took [choice].
  void taken(PendingReactions choice) {
    _$chosenAt.remove(choice.id);
    _host.keep(choice.message, (server) => _over(server, choice.set, _now()));
    refresh();
  }

  /// The server refused [choice], or it was dropped unsent. [denial] is the
  /// chat's rule it broke; null where the user is told nothing.
  void refused(PendingReactions choice, {ReactionDenial? denial}) {
    _$chosenAt.remove(choice.id);
    if (denial != null) {
      deny(denial);
      _host.onRulesRefused();
    }
    refresh();
  }

  /// Tells the user why [denial] stood in the way of a choice.
  void deny(ReactionDenial denial) => _host.onDenied(denial);

  /// Frees [changes].
  void dispose() => _$revision.dispose();

  MessageReactions _over(
    MessageReactions? server,
    List<Reaction> set,
    DateTime at,
  ) => EffectiveReactions.of(server, set, me: _host.me, chosenAt: at);
}
