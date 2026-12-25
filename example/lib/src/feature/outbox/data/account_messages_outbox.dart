import 'package:chat_outbox/chat_outbox.dart' as outbox show ChatId;
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outgoing_payload.dart';

/// A backend's senders as the outbox still holds them: it picks the server
/// by the chat it sends for.
///
/// Ticket 11 gives each backend senders of its own, and the outbox takes
/// them from the bundle; then this goes.
final class AccountMessages$Outbox implements AccountMessages {
  /// The senders of [outbox], asked for on use: the outbox is made after
  /// the backend.
  const AccountMessages$Outbox(this._outbox, {required this.numbering});

  final DemoOutbox Function() _outbox;

  @override
  final OutboxNumbering numbering;

  @override
  OutgoingMessageSender<DemoOutgoingPayload> get sender =>
      _outbox().messageSender;

  @override
  ChatActionSender get actions => _outbox().actionSender;

  @override
  OutgoingEditSender<DemoMessageEdit> get edits => _outbox().editSender;
}

/// The device's row ids as the package's binding keeps them, over the
/// outbox's own store.
///
/// Ticket 14 makes the store the seam's implementation itself.
final class OutboxIdStore$Stored implements OutboxIdStore {
  /// The ids kept in [store].
  const OutboxIdStore$Stored(this._store);

  final DemoLocalIdStore _store;

  @override
  Future<Map<int, int>> read(outbox.ChatId chatId) =>
      _store.read(ChatId.ofOutbox(chatId));

  @override
  Future<void> write(outbox.ChatId chatId, Map<int, int> localIds) =>
      _store.write(ChatId.ofOutbox(chatId), localIds);
}
