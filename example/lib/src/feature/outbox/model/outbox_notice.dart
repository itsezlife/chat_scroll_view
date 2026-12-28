import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:flutter/foundation.dart' show immutable;

/// What a chat's outbox tells whoever has the chat open, beside the rows it
/// changes: worth a word to the user, once.
@immutable
sealed class OutboxNotice {
  const OutboxNotice();

  /// See [OutboxNotice$SendPhase].
  const factory OutboxNotice.sendPhase(
    OutgoingMessage message,
    OutboxSendPhase phase,
  ) = OutboxNotice$SendPhase;

  /// See [OutboxNotice$Denied].
  const factory OutboxNotice.denied(
    CapabilityAction action,
    DenialReason reason,
  ) = OutboxNotice$Denied;

  /// See [OutboxNotice$EditSettled].
  const factory OutboxNotice.editSettled(
    EditSettlement<MessageEdit> settlement,
  ) = OutboxNotice$EditSettled;

  /// See [OutboxNotice$EditLost].
  const factory OutboxNotice.editLost(OutgoingMessage message) =
      OutboxNotice$EditLost;
}

/// A send started or ended, a retry included.
final class OutboxNotice$SendPhase extends OutboxNotice {
  /// [message] came to [phase].
  const OutboxNotice$SendPhase(this.message, this.phase);

  /// The message, as it was then.
  final OutgoingMessage message;

  /// Where its send stood.
  final OutboxSendPhase phase;
}

/// A send was refused, here or by the server.
final class OutboxNotice$Denied extends OutboxNotice {
  /// [action] was refused for [reason].
  const OutboxNotice$Denied(this.action, this.reason);

  /// What was tried.
  final CapabilityAction action;

  /// Why it may not be done.
  final DenialReason reason;
}

/// An edit ended, its row already showing the outcome.
final class OutboxNotice$EditSettled extends OutboxNotice {
  /// The edit ended as [settlement] says.
  const OutboxNotice$EditSettled(this.settlement);

  /// How it ended.
  final EditSettlement<MessageEdit> settlement;
}

/// A message failed because the file its edit makes cannot be made any more:
/// it is never sent without the edit.
final class OutboxNotice$EditLost extends OutboxNotice {
  /// The edit of [message]'s media is lost.
  const OutboxNotice$EditLost(this.message);

  /// The message, as it failed.
  final OutgoingMessage message;
}
