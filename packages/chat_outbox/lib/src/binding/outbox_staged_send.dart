import 'package:attach_model/attach_model.dart';
import 'package:chat_outbox/src/binding/outbox_chat_binding.dart';
import 'package:chat_outbox/src/send/outgoing_send_item.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Rect;

/// One message of a pick that goes out in turn
/// ([OutboxChatBinding.sendInTurn]): what [OutboxChatBinding.send] takes,
/// and the work its row waits for.
@immutable
final class OutboxStagedSend<M> {
  /// [send] with [payload], once [ready] is done.
  const OutboxStagedSend(
    this.send, {
    required this.payload,
    this.ready,
    this.itemIds,
    this.origins,
    this.itemOf,
  });

  /// The message's plan.
  final PlannedSend send;

  /// The payload, from the time the message is stamped with; asked as its
  /// turn comes, after [ready].
  final M Function(DateTime sentAt) payload;

  /// What the row waits for (its pictures' previews read, say); null for
  /// nothing. It is a wait, not a condition: the message goes all the same
  /// when it fails or takes longer than the wait.
  final Future<void> Function()? ready;

  /// The items' ids; see `ChatOutbox.send`.
  final List<MediaItemId>? itemIds;

  /// The items' send origins; see `ChatOutbox.send`.
  final List<Rect?>? origins;

  /// The items' resolver of this send; see `ChatOutbox.send`.
  final OutgoingSendItemResolver? itemOf;
}
