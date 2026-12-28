import 'package:chat_outbox/src/binding/outbox_history.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';

/// An in-memory [OutboxHistory]: what the test [put] and did not [remove].
///
/// Reads wait at [gate] and fail with [failure] when set; each is recorded
/// before it waits, so a test sees one in flight.
final class OutboxHistory$Fake implements OutboxHistory {
  /// An empty history.
  OutboxHistory$Fake();

  /// While non-null, reads wait for it, so a test can race them.
  Future<void>? gate;

  /// When non-null, every read fails with it.
  Exception? failure;

  /// Every read, oldest first: the ids asked, or null for the whole chat.
  final List<Set<int>?> reads = [];

  final Map<ChatId, Map<int, OutboxStoredMessage>> _$chats = {};

  /// Stores [message] in [chatId], over one of the same id.
  void put(ChatId chatId, OutboxStoredMessage message) =>
      (_$chats[chatId] ??= {})[message.serverId] = message;

  /// Takes the message at [serverId] out of [chatId].
  void remove(ChatId chatId, int serverId) => _$chats[chatId]?.remove(serverId);

  @override
  Future<List<OutboxStoredMessage>> messagesOf(ChatId chatId) =>
      _read(chatId, null);

  @override
  Future<List<OutboxStoredMessage>> messagesAt(
    ChatId chatId,
    Set<int> serverIds,
  ) => _read(chatId, serverIds);

  Future<List<OutboxStoredMessage>> _read(ChatId chatId, Set<int>? ids) async {
    reads.add(ids);
    await gate;
    if (failure case final failure?) throw failure;
    final stored = _$chats[chatId] ?? const <int, OutboxStoredMessage>{};
    return [
      for (final id in stored.keys.toList()..sort())
        if (ids == null || ids.contains(id)) stored[id]!,
    ];
  }
}
