import 'package:chat_outbox/src/edits/pending_edit.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:meta/meta.dart';

/// The host's code that sends one pending edit to its server: registered
/// once at start (`ChatEdits.registerSender`), since an edit outlives the
/// run in its journal and is sent again after a restart.
abstract interface class OutgoingEditSender<E> {
  /// Sends [request] and answers what the server said.
  ///
  /// [OutgoingEditRequest.id] is the same on every call of one edit,
  /// retries and restarts included, so the server applies it once.
  ///
  /// A failure to reach the server or hear it (no network, a timeout, a
  /// 5xx, a rate limit) is [OutgoingEditAnswer.unreachable]: the edit stays
  /// pending and goes again. Only the server's refusal is
  /// [OutgoingEditAnswer.rejected]. A throw is read as unreachable while the
  /// device is offline and as a refusal while it is online (an error the
  /// sender did not classify).
  Future<OutgoingEditAnswer> send(OutgoingEditRequest<E> request);
}

/// One server call of a pending edit.
@immutable
final class OutgoingEditRequest<E> {
  /// A call for edit [id] of [target] in [chatId], making it [edit].
  const OutgoingEditRequest({
    required this.chatId,
    required this.target,
    required this.id,
    required this.edit,
  });

  /// The chat.
  final ChatId chatId;

  /// The message: by its server id, or by its client message id for the
  /// user's own message (sent by now: the call waits for its send).
  final EditTarget target;

  /// The edit's key, which the server applies once.
  final EditId id;

  /// The message as the edit makes it.
  final E edit;

  // The edit is the user's content.
  @override
  String toString() => 'OutgoingEditRequest($chatId, $target, $id)';
}

/// What the server answered one edit call.
@immutable
sealed class OutgoingEditAnswer {
  const OutgoingEditAnswer._();

  /// The server applied the edit (or had applied it under this key).
  const factory OutgoingEditAnswer.applied() = OutgoingEditAnswer$Applied;

  /// The server refused it, with the host's short [code] (never user
  /// content): the message goes back to the version the server holds.
  const factory OutgoingEditAnswer.rejected(String code) =
      OutgoingEditAnswer$Rejected;

  /// The server could not be reached or heard: the edit stays pending and
  /// goes again when the network is back, or after the backoff, or after
  /// [retryAfter] when the server named a wait.
  const factory OutgoingEditAnswer.unreachable({Duration? retryAfter}) =
      OutgoingEditAnswer$Unreachable;
}

/// [OutgoingEditAnswer.applied].
final class OutgoingEditAnswer$Applied extends OutgoingEditAnswer {
  /// See [OutgoingEditAnswer.applied].
  const OutgoingEditAnswer$Applied() : super._();
}

/// [OutgoingEditAnswer.rejected].
final class OutgoingEditAnswer$Rejected extends OutgoingEditAnswer {
  /// See [OutgoingEditAnswer.rejected].
  const OutgoingEditAnswer$Rejected(this.code) : super._();

  /// The host's code for the refusal.
  final String code;
}

/// [OutgoingEditAnswer.unreachable].
final class OutgoingEditAnswer$Unreachable extends OutgoingEditAnswer {
  /// See [OutgoingEditAnswer.unreachable].
  const OutgoingEditAnswer$Unreachable({this.retryAfter}) : super._();

  /// The wait the server asked for; null for the engine's backoff.
  final Duration? retryAfter;
}
