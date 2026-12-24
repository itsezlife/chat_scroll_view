import 'package:chat_outbox/src/actions/chat_action.dart';
import 'package:chat_outbox/src/edits/pending_action_record.dart';
import 'package:meta/meta.dart';

/// What a kind of pending action changes.
enum ActionTargetForm {
  /// One message.
  message,

  /// The chat itself.
  chat,
}

/// How a new action of a kind and target meets the one pending before it.
enum ActionCoalescing {
  /// The new one is the state from now on; a queued one never goes out.
  latestWins,

  /// The highest wins (a read mark): a new one not above the pending one
  /// changes nothing.
  highest,

  /// Every one counts (messages whose reactions were read): a new one is
  /// added to a queued one, which goes out as both; one that adds nothing
  /// changes nothing.
  union,
}

/// What a server refusal does to the target.
enum ActionRejection {
  /// Nothing: the action is dropped silently and the target stays as the
  /// user left it.
  drop,

  /// The target goes back to the state the server holds, its base.
  revert,
}

/// What a new action did beside the newest pending one of its kind and
/// target ([ChatActionPolicy.put]).
enum ActionPut {
  /// Nothing of its kind and target was pending: it is queued.
  queued,

  /// It took the place of the queued one (no server call out), which
  /// never goes out; the queued one's base stays.
  replaced,

  /// The pending one's server call is out: it is queued behind it.
  behind,

  /// It changes nothing (a read mark not above the pending one, reactions
  /// read that the pending one names already).
  ignored,
}

/// One kind's rule.
@immutable
final class ChatActionRule {
  /// A rule.
  const ChatActionRule({
    required this.target,
    required this.coalescing,
    required this.onRejected,
    this.delay = Duration.zero,
    this.waitsForSend = false,
  });

  /// What the kind changes.
  final ActionTargetForm target;

  /// How a new one meets the pending one.
  final ActionCoalescing coalescing;

  /// What a refusal does.
  final ActionRejection onRejected;

  /// How long a new one is held before it is journaled and sent, so a
  /// burst coalesces into one call; zero sends at once. The window starts
  /// with the first of a burst, so a steady stream still goes every
  /// [delay].
  final Duration delay;

  /// Whether an action on the user's own message still on its way waits
  /// for its send (and is dropped when the send is cancelled).
  final bool waitsForSend;

  @override
  bool operator ==(Object other) =>
      other is ChatActionRule &&
      other.target == target &&
      other.coalescing == coalescing &&
      other.onRejected == onRejected &&
      other.delay == delay &&
      other.waitsForSend == waitsForSend;

  @override
  int get hashCode =>
      Object.hash(target, coalescing, onRejected, delay, waitsForSend);

  @override
  String toString() =>
      '${target.name}, ${coalescing.name}, '
      '${delay.inMilliseconds} ms, '
      '${waitsForSend ? 'waits for its send' : 'no send wait'}, '
      'refused: ${onRejected.name}';
}

/// The action log's policy: each kind's rule, and what a new action does
/// beside the pending one of its kind and target.
///
/// | Kind | Target | Coalescing | Delay | Waits for its send | Refused |
/// | --- | --- | --- | --- | --- | --- |
/// | edit (`ChatEdits`) | message | latest wins | none | yes | revert, with a notice |
/// | delete | message | latest wins | none | yes | drop (the message stays gone here) |
/// | reaction | message | latest wins (the whole set) | none | yes | revert |
/// | read mark | chat | highest | [readMarkDelay] | no | drop |
/// | clear history | chat | latest wins | none | no | drop |
/// | mute | chat | latest wins | none | no | drop |
/// | archive | chat | latest wins | none | no | drop |
/// | pin chat | chat | latest wins | none | no | drop |
/// | draft | chat | latest wins | [draftDelay] | no | drop |
/// | mark unread | chat | latest wins | none | no | drop |
/// | delete chat | chat | latest wins | none | no | drop |
/// | pinned order | chat (the folder's id) | latest wins | none | no | drop |
/// | read reactions | chat | union of the messages | none | no | drop |
/// | read all reactions | chat | latest wins | none | no | drop |
///
/// A new action beside the newest pending one of its kind and target
/// ([put]): none → queued; one queued → it takes its place (replaced),
/// as [replacing] makes it; one in its server call → queued behind it; a
/// read mark not above the pending one, or reactions read that it names
/// already → ignored.
@immutable
final class ChatActionPolicy {
  /// The policy; [readMarkDelay] and [draftDelay] hold a burst of read
  /// marks and of draft changes before one call goes out.
  const ChatActionPolicy({
    this.readMarkDelay = const Duration(seconds: 3),
    this.draftDelay = const Duration(seconds: 1),
  });

  /// How long a read mark is held, coalescing to the highest.
  final Duration readMarkDelay;

  /// How long a draft change is held.
  final Duration draftDelay;

  /// [kind]'s rule.
  ChatActionRule ruleOf(PendingActionKind kind) => switch (kind) {
    PendingActionKind.edit => const ChatActionRule(
      target: ActionTargetForm.message,
      coalescing: ActionCoalescing.latestWins,
      waitsForSend: true,
      onRejected: ActionRejection.revert,
    ),
    PendingActionKind.delete => const ChatActionRule(
      target: ActionTargetForm.message,
      coalescing: ActionCoalescing.latestWins,
      waitsForSend: true,
      onRejected: ActionRejection.drop,
    ),
    PendingActionKind.reaction => const ChatActionRule(
      target: ActionTargetForm.message,
      coalescing: ActionCoalescing.latestWins,
      waitsForSend: true,
      onRejected: ActionRejection.revert,
    ),
    PendingActionKind.readMark => ChatActionRule(
      target: ActionTargetForm.chat,
      coalescing: ActionCoalescing.highest,
      delay: readMarkDelay,
      onRejected: ActionRejection.drop,
    ),
    PendingActionKind.clearHistory ||
    PendingActionKind.mute ||
    PendingActionKind.archive ||
    PendingActionKind.pinChat ||
    PendingActionKind.markUnread ||
    PendingActionKind.deleteChat ||
    PendingActionKind.pinnedOrder ||
    PendingActionKind.readAllReactions => const ChatActionRule(
      target: ActionTargetForm.chat,
      coalescing: ActionCoalescing.latestWins,
      onRejected: ActionRejection.drop,
    ),
    PendingActionKind.readReactions => const ChatActionRule(
      target: ActionTargetForm.chat,
      coalescing: ActionCoalescing.union,
      onRejected: ActionRejection.drop,
    ),
    PendingActionKind.draft => ChatActionRule(
      target: ActionTargetForm.chat,
      coalescing: ActionCoalescing.latestWins,
      delay: draftDelay,
      onRejected: ActionRejection.drop,
    ),
  };

  /// What [next] does beside [newest], the newest pending action of its
  /// kind and target (null for none), whose server call is out when
  /// [newestInCall].
  ActionPut put(
    ChatAction next, {
    required ChatAction? newest,
    required bool newestInCall,
  }) {
    if (newest == null) return ActionPut.queued;
    final changes = switch ((ruleOf(next.kind).coalescing, next, newest)) {
      (
        ActionCoalescing.highest,
        ChatAction$ReadMark(upTo: final a),
        ChatAction$ReadMark(upTo: final b),
      ) =>
        a > b,
      (
        ActionCoalescing.union,
        ChatAction$ReadReactions(messages: final a),
        ChatAction$ReadReactions(messages: final b),
      ) =>
        // A call that is out may have passed the newest reaction by.
        newestInCall || !b.containsAll(a),
      _ => true,
    };
    if (!changes) return ActionPut.ignored;
    return newestInCall ? ActionPut.behind : ActionPut.replaced;
  }

  /// What goes out once [next] takes the place of [queued]
  /// ([ActionPut.replaced]): both together for a kind that coalesces by
  /// union, [next] alone for any other.
  ChatAction replacing(ChatAction next, ChatAction queued) =>
      switch ((ruleOf(next.kind).coalescing, next, queued)) {
        (
          ActionCoalescing.union,
          ChatAction$ReadReactions(messages: final a),
          ChatAction$ReadReactions(messages: final b),
        ) =>
          ChatAction.readReactions(a.union(b)),
        _ => next,
      };
}
