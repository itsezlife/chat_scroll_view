import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:flutter/foundation.dart';

/// One send as a client hands it to the fake server.
@immutable
final class ChatServerSend {
  /// A send of [body] from [sender] to [chatId].
  const ChatServerSend({
    required this.chatId,
    required this.clientMessageId,
    required this.sender,
    required this.body,
    this.proposedId,
    this.extras = const {},
    this.itemIds = const [],
    this.media = const {},
  });

  /// The chat.
  final ChatId chatId;

  /// The client's id of the message: the server's idempotency key.
  final String clientMessageId;

  /// The id the client proposes; null to take whatever is next.
  final int? proposedId;

  /// Who sends it.
  final String sender;

  /// The markdown body.
  final String body;

  /// The message's other fields.
  final Map<String, Object?> extras;

  /// The ids of the items the send carries, as uploaded.
  final List<String> itemIds;

  /// What the client says each item is, by item id, in its own form: kept
  /// with the stored message ([ChatServerMessage.media]).
  final Map<String, Map<String, Object?>> media;
}

/// What the fake server answers a send.
@immutable
sealed class ChatServerAnswer {
  /// The send is stored as [message]; [missing] are the messages before it
  /// that the client's proposal shows it lacks.
  const factory ChatServerAnswer.accepted(
    ChatServerMessage message, {
    List<ChatServerMessage> missing,
  }) = ChatServerAnswer$Accepted;

  /// The proposal is not the next id: [nextId] is, after [missing].
  const factory ChatServerAnswer.conflict({
    required int nextId,
    List<ChatServerMessage> missing,
  }) = ChatServerAnswer$Conflict;

  /// The send is rejected with [code]; a try again may pass.
  const factory ChatServerAnswer.rejected(String code) =
      ChatServerAnswer$Rejected;

  /// The server refuses the send as not allowed in the chat.
  const factory ChatServerAnswer.denied() = ChatServerAnswer$Denied;

  /// The server asks for [itemIds] again: their references expired.
  const factory ChatServerAnswer.reupload(Set<String> itemIds) =
      ChatServerAnswer$Reupload;

  const ChatServerAnswer._();
}

/// [ChatServerAnswer.accepted].
final class ChatServerAnswer$Accepted extends ChatServerAnswer {
  /// See [ChatServerAnswer.accepted].
  const ChatServerAnswer$Accepted(this.message, {this.missing = const []})
    : super._();

  /// The message as stored.
  final ChatServerMessage message;

  /// The messages between the client's proposal and [message].
  final List<ChatServerMessage> missing;
}

/// [ChatServerAnswer.conflict].
final class ChatServerAnswer$Conflict extends ChatServerAnswer {
  /// See [ChatServerAnswer.conflict].
  const ChatServerAnswer$Conflict({
    required this.nextId,
    this.missing = const [],
  }) : super._();

  /// The server's next id.
  final int nextId;

  /// The messages from the proposal up to [nextId].
  final List<ChatServerMessage> missing;
}

/// [ChatServerAnswer.rejected].
final class ChatServerAnswer$Rejected extends ChatServerAnswer {
  /// See [ChatServerAnswer.rejected].
  const ChatServerAnswer$Rejected(this.code) : super._();

  /// The server's code.
  final String code;
}

/// [ChatServerAnswer.denied].
final class ChatServerAnswer$Denied extends ChatServerAnswer {
  /// See [ChatServerAnswer.denied].
  const ChatServerAnswer$Denied() : super._();
}

/// [ChatServerAnswer.reupload].
final class ChatServerAnswer$Reupload extends ChatServerAnswer {
  /// See [ChatServerAnswer.reupload].
  const ChatServerAnswer$Reupload(this.itemIds) : super._();

  /// The items to upload again.
  final Set<String> itemIds;
}
