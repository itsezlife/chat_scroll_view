import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:meta/meta.dart';

/// A message the server stores, as the host's history answers it: the row
/// it makes, numbered as the server numbers it, and the client message id
/// it was sent under when the user sent it.
@immutable
final class OutboxStoredMessage {
  /// A stored [message], sent under [clientMessageId] when it is the
  /// user's own.
  const OutboxStoredMessage(this.message, {this.clientMessageId});

  /// The message's row, its id the server's.
  final IChatMessage message;

  /// The client message id the server stored with it, if any: what the
  /// user's own message is matched with the outbox's by.
  final ClientMessageId? clientMessageId;

  /// The server's id of the message.
  int get serverId => message.id;

  // The row is the user's content.
  @override
  String toString() => 'OutboxStoredMessage($serverId, $clientMessageId)';
}

/// Where a chat's binding reads the messages the server stores, for a chat
/// whose rows the host numbers itself (`OutboxNumbering.local`): the host's
/// account cache or repository.
///
/// Account sync tells a chat's follower which messages changed by id alone,
/// and writes them to the account cache first, so [messagesAt] finds them.
/// The same seam answers the messages stored before this run and the ones a
/// history too long to list brought.
///
/// A call that throws is reported (`historyReadFailed`) and reads as nothing:
/// the binding asks for the whole history again at the next restore.
abstract interface class OutboxHistory {
  /// Every message the server stores in [chatId] that the chat's data source
  /// does not load by itself, in ascending server id.
  Future<List<OutboxStoredMessage>> messagesOf(ChatId chatId);

  /// The messages of [chatId] at [serverIds]; one the host does not hold is
  /// left out.
  Future<List<OutboxStoredMessage>> messagesAt(
    ChatId chatId,
    Set<int> serverIds,
  );
}
