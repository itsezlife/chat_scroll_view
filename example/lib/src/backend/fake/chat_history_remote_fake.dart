import 'package:chat_outbox/chat_outbox.dart' as outbox show ChatId;
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, MessageChangesSource;

/// The in-process server's messages: the ones sent or posted into a chat.
///
/// The history a chat ships with is still the chat's own source's, so it is
/// not among them, and nothing lists what changed. Ticket 10 moves the
/// shipped history onto the server and answers [changes].
final class ChatHistoryRemote$Fake implements ChatHistoryRemote {
  /// The messages [server] stores.
  const ChatHistoryRemote$Fake(this._server);

  final DemoChatServer _server;

  @override
  Future<List<IChatMessage>> span(
    CachedChatId chat, {
    required int fromId,
    required int toId,
  }) async => [
    for (final message in _server.history(ChatId.ofAccount(chat)))
      if (message.id >= fromId && message.id <= toId)
        DemoOutbox.rowOfServer(message),
  ];

  @override
  Future<int?> newestId(CachedChatId chat) async =>
      _server.history(ChatId.ofAccount(chat)).lastOrNull?.id;

  @override
  MessageChangesSource? get changes => null;
}

/// The same messages as a chat's binding asks for them, for rows the device
/// numbers itself.
final class OutboxHistory$Fake implements OutboxHistory {
  /// The messages [server] stores.
  const OutboxHistory$Fake(this._server);

  final DemoChatServer _server;

  @override
  Future<List<OutboxStoredMessage>> messagesOf(outbox.ChatId chatId) async => [
    for (final message in _server.history(ChatId.ofOutbox(chatId)))
      _stored(message),
  ];

  @override
  Future<List<OutboxStoredMessage>> messagesAt(
    outbox.ChatId chatId,
    Set<int> serverIds,
  ) async => [
    for (final message in _server.history(ChatId.ofOutbox(chatId)))
      if (serverIds.contains(message.id)) _stored(message),
  ];

  static OutboxStoredMessage _stored(DemoServerMessage message) =>
      OutboxStoredMessage(
        DemoOutbox.rowOfServer(message),
        clientMessageId: switch (message.clientMessageId) {
          final id? => ClientMessageId(id),
          null => null,
        },
      );
}
