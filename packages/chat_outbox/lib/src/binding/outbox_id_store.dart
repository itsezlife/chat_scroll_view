import 'package:chat_outbox/src/message/outgoing_ids.dart';

/// Where a chat's binding keeps which local id shows which server message,
/// across a restart, for a chat whose rows the host numbers itself
/// (`OutboxNumbering.local`). With it a message comes back where it was, so
/// a failed one between two sent ones stays between them.
///
/// The host implements it over its own persistence. A read or a write that
/// throws is reported (`idsReadFailed`, `idsWriteFailed`) and costs places
/// only: a message without a kept local id goes to the end.
abstract interface class OutboxIdStore {
  /// The local id of each server message of [chatId], by server id, as last
  /// written; empty when none were.
  Future<Map<int, int>> read(ChatId chatId);

  /// Keeps [localIds] (by server id) as [chatId]'s whole map. The binding
  /// makes one write at a time, in order.
  Future<void> write(ChatId chatId, Map<int, int> localIds);
}
