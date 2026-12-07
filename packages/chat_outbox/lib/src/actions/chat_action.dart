import 'dart:typed_data';

import 'package:chat_outbox/src/actions/chat_action_policy.dart';
import 'package:chat_outbox/src/edits/pending_action_record.dart';
import 'package:chat_outbox/src/edits/pending_edit.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:meta/meta.dart';

/// A pending action's identity: issued when the action is made, the key
/// every server call of it carries (so the server applies it once), never
/// reused, never containing `:`.
extension type const ActionId(String value) implements String {}

/// What a pending action changes: one message, or the chat itself.
///
/// A message is named as an edit names it ([EditTarget]), so the actions
/// and the edits of one message share its line (`ChatEdits.groupOf`) and
/// keep the order the user made them in.
@immutable
sealed class ActionTarget {
  const ActionTarget._();

  /// The message [message].
  const factory ActionTarget.message(EditTarget message) = ActionTarget$Message;

  /// The chat itself.
  const factory ActionTarget.chat() = ActionTarget$Chat;

  /// The target read back from [key] ([ActionTarget.key]'s form). Throws a
  /// [FormatException] for any other text.
  factory ActionTarget.parse(String key) => switch (key) {
    ActionTarget$Chat._key => const ActionTarget.chat(),
    _ => ActionTarget.message(EditTarget.parse(key)),
  };

  /// The target as one string: the message's `EditTarget.key`, or `chat`.
  /// Stable: journal records and ordering groups carry it.
  String get key;

  /// The target's form.
  ActionTargetForm get form;
}

/// [ActionTarget.message].
final class ActionTarget$Message extends ActionTarget {
  /// See [ActionTarget.message].
  const ActionTarget$Message(this.message) : super._();

  /// The message.
  final EditTarget message;

  @override
  String get key => message.key;

  @override
  ActionTargetForm get form => ActionTargetForm.message;

  @override
  bool operator ==(Object other) =>
      other is ActionTarget$Message && other.message == message;

  @override
  int get hashCode => Object.hash(ActionTarget$Message, message);

  @override
  String toString() => 'ActionTarget.message($message)';
}

/// [ActionTarget.chat].
final class ActionTarget$Chat extends ActionTarget {
  /// See [ActionTarget.chat].
  const ActionTarget$Chat() : super._();

  static const String _key = 'chat';

  @override
  String get key => _key;

  @override
  ActionTargetForm get form => ActionTargetForm.chat;

  @override
  bool operator ==(Object other) => other is ActionTarget$Chat;

  @override
  int get hashCode => (ActionTarget$Chat).hashCode;

  @override
  String toString() => 'ActionTarget.chat()';
}

/// One small change of the user's to a chat or a message, as the action
/// log keeps it (`ChatActions`): its kind, its target and what it sets.
///
/// A delete and a read mark have forms of their own, since the log
/// coalesces and waits by what they hold; every other kind is a
/// [ChatAction.state]: the whole new state, in the host's bytes.
@immutable
sealed class ChatAction {
  const ChatAction._();

  /// A delete of [message]: for everyone, or for the user alone.
  const factory ChatAction.delete(
    EditTarget message, {
    required bool forEveryone,
  }) = ChatAction$Delete;

  /// The chat read up to the message [upTo] (by its server id).
  const factory ChatAction.readMark(int upTo) = ChatAction$ReadMark;

  /// The new state [value] (the host's bytes, copied) of a [kind] that has
  /// no form of its own ([PendingActionKind.reaction], `clearHistory`,
  /// `mute`, `archive`, `pinChat`, `draft`) on [target]. Throws an
  /// [ArgumentError] for another kind, or a target of the wrong form
  /// ([ChatActionPolicy.ruleOf]).
  factory ChatAction.state(
    PendingActionKind kind,
    ActionTarget target,
    Uint8List value,
  ) = ChatAction$State;

  /// The action read back from a journal record's [kind], [target] and
  /// [payload] ([payload]'s form). Throws a [FormatException] for a record
  /// it cannot read.
  factory ChatAction.decode(
    PendingActionKind kind,
    String target,
    Uint8List payload,
  ) {
    final at = ActionTarget.parse(target);
    return switch ((kind, at)) {
      (PendingActionKind.delete, ActionTarget$Message(:final message)) =>
        ChatAction.delete(
          message,
          forEveryone: switch (payload) {
            [1] => true,
            [0] => false,
            _ => throw const FormatException('A delete payload is 0 or 1'),
          },
        ),
      (PendingActionKind.readMark, ActionTarget$Chat())
          when payload.length == 8 =>
        ChatAction.readMark(ByteData.sublistView(payload).getInt64(0)),
      _ => switch (ChatAction$State._problemOf(kind, at)) {
        final problem? => throw FormatException(
          'Not a pending action: $problem',
          target,
        ),
        null => ChatAction.state(kind, at, payload),
      },
    };
  }

  /// The kind.
  PendingActionKind get kind;

  /// What it changes.
  ActionTarget get target;

  /// The bytes a journal record carries ([ChatAction.decode] reads them).
  Uint8List get payload;
}

/// [ChatAction.delete].
final class ChatAction$Delete extends ChatAction {
  /// See [ChatAction.delete].
  const ChatAction$Delete(this.message, {required this.forEveryone})
    : super._();

  /// The message.
  final EditTarget message;

  /// Whether every member loses it, or the user alone.
  final bool forEveryone;

  @override
  PendingActionKind get kind => PendingActionKind.delete;

  @override
  ActionTarget get target => ActionTarget.message(message);

  @override
  Uint8List get payload => Uint8List.fromList([if (forEveryone) 1 else 0]);

  @override
  bool operator ==(Object other) =>
      other is ChatAction$Delete &&
      other.message == message &&
      other.forEveryone == forEveryone;

  @override
  int get hashCode => Object.hash(ChatAction$Delete, message, forEveryone);

  @override
  String toString() => 'ChatAction.delete($message, forEveryone: $forEveryone)';
}

/// [ChatAction.readMark].
final class ChatAction$ReadMark extends ChatAction {
  /// See [ChatAction.readMark].
  const ChatAction$ReadMark(this.upTo) : super._();

  /// The server id of the newest message read.
  final int upTo;

  @override
  PendingActionKind get kind => PendingActionKind.readMark;

  @override
  ActionTarget get target => const ActionTarget.chat();

  @override
  Uint8List get payload =>
      (ByteData(8)..setInt64(0, upTo)).buffer.asUint8List();

  @override
  bool operator ==(Object other) =>
      other is ChatAction$ReadMark && other.upTo == upTo;

  @override
  int get hashCode => Object.hash(ChatAction$ReadMark, upTo);

  @override
  String toString() => 'ChatAction.readMark($upTo)';
}

/// [ChatAction.state].
final class ChatAction$State extends ChatAction {
  /// See [ChatAction.state].
  ChatAction$State(this.kind, this.target, Uint8List value)
    : value = Uint8List.fromList(value).asUnmodifiableView(),
      super._() {
    if (_problemOf(kind, target) case final problem?) {
      throw ArgumentError.value(kind, 'kind', problem);
    }
  }

  // Why [kind] on [target] is not a state action, or null when it is.
  static String? _problemOf(PendingActionKind kind, ActionTarget target) =>
      switch (kind) {
        PendingActionKind.edit ||
        PendingActionKind.delete ||
        PendingActionKind.readMark => '${kind.name} has a form of its own',
        _ when const ChatActionPolicy().ruleOf(kind).target != target.form =>
          '$target is not a target of ${kind.name}',
        _ => null,
      };

  @override
  final PendingActionKind kind;

  @override
  final ActionTarget target;

  /// The host's bytes of the new state.
  final Uint8List value;

  @override
  Uint8List get payload => value;

  @override
  bool operator ==(Object other) =>
      other is ChatAction$State &&
      other.kind == kind &&
      other.target == target &&
      listEquals(other.value, value);

  @override
  int get hashCode =>
      Object.hash(ChatAction$State, kind, target, Object.hashAll(value));

  // The value is the user's.
  @override
  String toString() =>
      'ChatAction.state(${kind.name}, $target, ${value.length} B)';
}

/// An action the server has not confirmed: [action] in [chatId] under
/// [id], and, for a kind that reverts on a refusal, the state the target
/// goes back to ([base]).
@immutable
final class PendingAction {
  /// Action [id] in [chatId].
  const PendingAction({
    required this.chatId,
    required this.id,
    required this.action,
    this.base,
  });

  /// The chat.
  final ChatId chatId;

  /// Its identity, the key of its server calls.
  final ActionId id;

  /// The change.
  final ChatAction action;

  /// What the target shows again when the server refuses the change (a
  /// kind whose rule reverts): the state the server holds. Null for a kind
  /// that drops.
  final ChatAction? base;

  /// This action with [base] in place of its own.
  PendingAction withBase(ChatAction? base) =>
      PendingAction(chatId: chatId, id: id, action: action, base: base);

  @override
  bool operator ==(Object other) =>
      other is PendingAction &&
      other.chatId == chatId &&
      other.id == id &&
      other.action == action &&
      other.base == base;

  @override
  int get hashCode => Object.hash(chatId, id, action, base);

  @override
  String toString() => 'PendingAction($chatId, $id, $action)';
}

/// How a pending action ended, as the host's `onSettled` hears it.
@immutable
sealed class ActionSettlement {
  const ActionSettlement._(this.pending);

  /// The server applied it.
  const factory ActionSettlement.applied(PendingAction pending) =
      ActionSettlement$Applied;

  /// The server refused it with [code] (the sender's). [revert]: the kind
  /// goes back ([PendingAction.base]); otherwise it is dropped silently and
  /// the host shows nothing.
  const factory ActionSettlement.rejected(
    PendingAction pending,
    String code, {
    required bool revert,
  }) = ActionSettlement$Rejected;

  /// It never reached the server: its message is gone (a send cancelled
  /// before the server had it), or a delete of its message took its
  /// place. Nothing to show.
  const factory ActionSettlement.dropped(PendingAction pending) =
      ActionSettlement$Dropped;

  /// The action.
  final PendingAction pending;
}

/// [ActionSettlement.applied].
final class ActionSettlement$Applied extends ActionSettlement {
  /// See [ActionSettlement.applied].
  const ActionSettlement$Applied(super.pending) : super._();
}

/// [ActionSettlement.rejected].
final class ActionSettlement$Rejected extends ActionSettlement {
  /// See [ActionSettlement.rejected].
  const ActionSettlement$Rejected(
    super.pending,
    this.code, {
    required this.revert,
  }) : super._();

  /// The sender's code for the refusal.
  final String code;

  /// Whether the target goes back to [PendingAction.base].
  final bool revert;
}

/// [ActionSettlement.dropped].
final class ActionSettlement$Dropped extends ActionSettlement {
  /// See [ActionSettlement.dropped].
  const ActionSettlement$Dropped(super.pending) : super._();
}
