import 'package:chat_outbox/src/message/outgoing_message.dart';
import 'package:meta/meta.dart';

/// What a cancel of an outgoing message, or of one of its items, did.
enum OutgoingCancelOutcome {
  /// The message's job is cancelled and the message is Absent; its row left
  /// the provisional tail (or, see [OutgoingCancelled.rowRemoved], is the
  /// host's to remove). Also while the message's sender call is out: should
  /// the server store it all the same, the host hears of the copy
  /// ([OutgoingStoredAfterCancel]).
  cancelled,

  /// The item left the message, which goes on with the rest: the other
  /// items of an album, or its text alone.
  itemDropped,

  /// The server already accepted the message: it stays sent, and the host
  /// may delete it as any sent message.
  tooLate,

  /// A cancel of the message (or of this item) was already accepted; this
  /// one changes nothing.
  dropped,

  /// There is no such outgoing message, or no such item in it.
  unknown,
}

/// A message the outbox cancelled, as `ChatOutbox(onCancelled:)` hands it
/// to the host.
@immutable
final class OutgoingCancelled {
  /// [message], cancelled; [rowRemoved] tells whether its id strategy took
  /// its row out of the tail.
  const OutgoingCancelled({required this.message, required this.rowRemoved});

  /// The message as it was last, its status `cancelled`, at its last
  /// position. Absent from now on: the outbox answers nothing for it.
  final OutgoingMessage message;

  /// Whether the row left the provisional tail with the cancel. False for a
  /// row the strategy no longer moves (an appended message settled it): the
  /// host's duty is then to remove the row at `message.position` itself.
  final bool rowRemoved;

  @override
  String toString() =>
      'OutgoingCancelled(${message.clientMessageId}, '
      'rowRemoved: $rowRemoved)';
}

/// An item that left its outgoing message, which goes on, as
/// `ChatOutbox(onItemDropped:)` hands it to the host.
@immutable
final class OutgoingItemDropped {
  /// [item], which was at [index], left [message].
  const OutgoingItemDropped({
    required this.message,
    required this.item,
    required this.index,
  });

  /// The message without the item, at its current position: the host's
  /// duty is to drop the item from its row there.
  final OutgoingMessage message;

  /// The item that left.
  final OutgoingItem item;

  /// The item's index in the message before it left.
  final int index;

  @override
  String toString() =>
      'OutgoingItemDropped(${message.clientMessageId}, ${item.id})';
}

/// A message cancelled while its sender call was out, which the server
/// stored all the same, as `ChatOutbox(onStoredAfterCancel:)` hands it to
/// the host.
///
/// The cancel took the row at once, and the late accept puts nothing back:
/// the server's copy is the host's to delete (a delete for everyone of
/// [serverMessageId]) and to keep out of the chat should it arrive through
/// the host's own delivery before the delete lands.
@immutable
final class OutgoingStoredAfterCancel {
  /// [message], cancelled, which the server stored as [serverMessageId].
  const OutgoingStoredAfterCancel({
    required this.message,
    required this.serverMessageId,
  });

  /// The message as it was cancelled, its status `cancelled`.
  final OutgoingMessage message;

  /// The server's id of its copy; null when the sender's accept gave none
  /// (a host whose server issues no ids it reports matches the copy by
  /// client message id).
  final int? serverMessageId;

  @override
  String toString() =>
      'OutgoingStoredAfterCancel(${message.clientMessageId}, '
      'serverMessageId: $serverMessageId)';
}
