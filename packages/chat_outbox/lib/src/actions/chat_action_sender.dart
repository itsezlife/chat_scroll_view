import 'package:chat_outbox/src/actions/chat_action.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:meta/meta.dart';

/// The host's code that sends one pending action to its server: registered
/// once at start (`ChatActions.registerSender`), since an action outlives
/// the run in its journal and is sent again after a restart.
abstract interface class ChatActionSender {
  /// Sends [request] and answers what the server said.
  ///
  /// [ChatActionRequest.id] is the same on every call of one action,
  /// retries and restarts included, so the server applies it once.
  ///
  /// A failure to reach the server or hear it (no network, a timeout, a
  /// 5xx, a rate limit) is [ChatActionAnswer.unreachable]: the action stays
  /// pending and goes again. Only the server's refusal is
  /// [ChatActionAnswer.rejected]. A throw is read as unreachable while the
  /// device is offline and as a refusal while it is online.
  Future<ChatActionAnswer> send(ChatActionRequest request);
}

/// One server call of a pending action.
@immutable
final class ChatActionRequest {
  /// A call for action [id] in [chatId].
  const ChatActionRequest({
    required this.chatId,
    required this.id,
    required this.action,
  });

  /// The chat.
  final ChatId chatId;

  /// The action's key, which the server applies once.
  final ActionId id;

  /// The change; a message target named by its client message id is sent
  /// by now (the call waited for its send).
  final ChatAction action;

  @override
  String toString() => 'ChatActionRequest($chatId, $id, $action)';
}

/// What the server answered one action call.
@immutable
sealed class ChatActionAnswer {
  const ChatActionAnswer._();

  /// The server applied the action (or had applied it under this key, or
  /// holds the state it sets already: a delete of a message gone).
  const factory ChatActionAnswer.applied() = ChatActionAnswer$Applied;

  /// The server refused it, with the host's short [code] (never user
  /// content).
  const factory ChatActionAnswer.rejected(String code) =
      ChatActionAnswer$Rejected;

  /// The server could not be reached or heard: the action stays pending
  /// and goes again when the network is back, or after the backoff, or
  /// after [retryAfter] when the server named a wait.
  const factory ChatActionAnswer.unreachable({Duration? retryAfter}) =
      ChatActionAnswer$Unreachable;
}

/// [ChatActionAnswer.applied].
final class ChatActionAnswer$Applied extends ChatActionAnswer {
  /// See [ChatActionAnswer.applied].
  const ChatActionAnswer$Applied() : super._();
}

/// [ChatActionAnswer.rejected].
final class ChatActionAnswer$Rejected extends ChatActionAnswer {
  /// See [ChatActionAnswer.rejected].
  const ChatActionAnswer$Rejected(this.code) : super._();

  /// The host's code for the refusal.
  final String code;
}

/// [ChatActionAnswer.unreachable].
final class ChatActionAnswer$Unreachable extends ChatActionAnswer {
  /// See [ChatActionAnswer.unreachable].
  const ChatActionAnswer$Unreachable({this.retryAfter}) : super._();

  /// The wait the server asked for; null for the engine's backoff.
  final Duration? retryAfter;
}
