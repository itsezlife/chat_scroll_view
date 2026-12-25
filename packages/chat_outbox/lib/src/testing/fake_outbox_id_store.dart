import 'package:chat_outbox/src/binding/outbox_id_store.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';

/// An in-memory [OutboxIdStore]: kept over a binding made again, it is the
/// store after a restart.
final class OutboxIdStore$Fake implements OutboxIdStore {
  /// An empty store.
  OutboxIdStore$Fake();

  /// While non-null, reads wait for it, so a test can race them.
  Future<void>? gate;

  /// When non-null, every read fails with it.
  Exception? readFailure;

  /// When non-null, every write fails with it and changes nothing.
  Exception? writeFailure;

  /// Each chat's map as last written.
  final Map<ChatId, Map<int, int>> kept = {};

  @override
  Future<Map<int, int>> read(ChatId chatId) async {
    await gate;
    if (readFailure case final failure?) throw failure;
    return {...?kept[chatId]};
  }

  @override
  Future<void> write(ChatId chatId, Map<int, int> localIds) async {
    if (writeFailure case final failure?) throw failure;
    kept[chatId] = {...localIds};
  }
}
