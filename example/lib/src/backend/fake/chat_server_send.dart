import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:flutter/foundation.dart';

/// One send as a client hands it to the fake server.
@immutable
final class DemoServerSend {
  /// A send of [body] from [sender] to [chatId].
  const DemoServerSend({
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
  /// with the stored message ([DemoServerMessage.media]).
  final Map<String, Map<String, Object?>> media;
}

/// What the fake server answers a send.
@immutable
sealed class DemoServerAnswer {
  const DemoServerAnswer();
}

/// The send is stored as [message]; [missing] are the messages before it
/// that the client's proposal shows it lacks.
final class DemoServerAccepted extends DemoServerAnswer {
  /// See [DemoServerAccepted].
  const DemoServerAccepted(this.message, {this.missing = const []});

  /// The message as stored.
  final DemoServerMessage message;

  /// The messages between the client's proposal and [message].
  final List<DemoServerMessage> missing;
}

/// The proposal is not the next id: [nextId] is, after [missing].
final class DemoServerConflict extends DemoServerAnswer {
  /// See [DemoServerConflict].
  const DemoServerConflict({required this.nextId, this.missing = const []});

  /// The server's next id.
  final int nextId;

  /// The messages from the proposal up to [nextId].
  final List<DemoServerMessage> missing;
}

/// The send is rejected with [code]; a try again may pass.
final class DemoServerRejected extends DemoServerAnswer {
  /// See [DemoServerRejected].
  const DemoServerRejected(this.code);

  /// The server's code.
  final String code;
}

/// The server refuses the send as not allowed in the chat.
final class DemoServerDenied extends DemoServerAnswer {
  /// See [DemoServerDenied].
  const DemoServerDenied();
}

/// The server asks for [itemIds] again: their references expired.
final class DemoServerReupload extends DemoServerAnswer {
  /// See [DemoServerReupload].
  const DemoServerReupload(this.itemIds);

  /// The items to upload again.
  final Set<String> itemIds;
}
