import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/message_changes_source_supabase.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, MessageChangesSource;

/// The backend's messages of its chats.
final class ChatHistoryRemote$Supabase implements ChatHistoryRemote {
  /// The messages [_client] answers.
  const ChatHistoryRemote$Supabase(this._client);

  final BackendClient _client;

  @override
  Future<List<IChatMessage>> span(
    CachedChatId chat, {
    required int fromId,
    required int toId,
  }) async => BackendAdapter.rowsOf(
    await _client.loadMessages(
      BackendRequestAdapter.chatIdOf(chat),
      fromId: fromId,
      toId: toId,
    ),
  );

  @override
  Future<int?> newestId(CachedChatId chat) async => (await _client.loadChat(
    BackendRequestAdapter.chatIdOf(chat),
  )).chat.lastMessage?.id;

  @override
  MessageChangesSource get changes => MessageChangesSource$Supabase(_client);
}
