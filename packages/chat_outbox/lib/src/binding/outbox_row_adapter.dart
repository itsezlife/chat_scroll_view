import 'package:chat_outbox/src/message/outgoing_message.dart';
import 'package:chat_outbox/src/send/outgoing_message_sender.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart' show MediaItemId;

/// The host's message model, as a chat's binding builds and changes rows of
/// it: [M] is the payload a message is sent with, [E] the content an edit
/// changes.
///
/// Every method answers a new row and changes none; the binding writes it to
/// the data source and keeps which outgoing message it is. Dates arrive in
/// UTC, as the binding's clock resolved them.
abstract interface class OutboxRowAdapter<M, E extends Object> {
  /// The row of outgoing [message], sent with [payload], at
  /// `message.position` and dated [at].
  IChatMessage rowOf(
    OutgoingMessage message,
    M payload, {
    required DateTime at,
  });

  /// The row of [message], whose payload the codec cannot read: something
  /// the user can still delete.
  IChatMessage undecodableRowOf(
    OutgoingMessage message, {
    required DateTime at,
  });

  /// The confirmed row of [sent] at `sent.position`, dated [at], from
  /// `sent.payloadAsStored` when the server gave it. [previous] is the
  /// outgoing row it takes the place of, or null when that left the list.
  /// Sending is not editing: the row's update time is [at] too.
  IChatMessage sentRowOf(
    OutgoingSent<M> sent, {
    required IChatMessage? previous,
    required DateTime at,
  });

  /// [row] dated [at], its update time with it.
  IChatMessage redated(IChatMessage row, DateTime at);

  /// [row] without its media [item].
  IChatMessage withoutItem(IChatMessage row, MediaItemId item);

  /// [row] at [id]: a server's message at its local id.
  IChatMessage renumbered(IChatMessage row, int id);

  /// What an edit of [row] would change, as the row shows it now: the base
  /// a refused edit goes back to. Null for a row that cannot be edited.
  E? contentOf(IChatMessage row);

  /// [row] showing [content], or null when it shows it already.
  ///
  /// [base] is the version an edit's [content] was made from: what the two
  /// share is not the edit's to change, and the row keeps its own of it. Null
  /// for a row going back to the version before an edit.
  IChatMessage? showing(IChatMessage row, E content, {E? base});

  /// The time [payload] was stamped with at its send, or null when it
  /// carries none.
  DateTime? sentAtOf(M payload);
}
