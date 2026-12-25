import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/message_changes_source_supabase.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, CachedMessage, MessageChangesSource;

/// The backend's messages of its chats, read as the session's user.
///
/// A key of another source's chat (not `backend.<id>`) is a programming error
/// ([ArgumentError]).
final class ChatHistoryRemote$Supabase implements ChatHistoryRemote {
  /// The messages [_client] answers, the read marks those of [session]'s
  /// user.
  const ChatHistoryRemote$Supabase(
    this._client, {
    required AccountSession session,
  }) : _session = session;

  final BackendClient _client;
  final AccountSession _session;

  // The backend answers a scan as any other read.
  @override
  Future<ChatHistorySpan> span(
    CachedChatId chat, {
    required int fromId,
    required int toId,
    bool scan = false,
  }) => _reach(() async {
    final range = await _client.loadMessages(
      BackendRequestAdapter.chatIdOf(chat),
      fromId: fromId,
      toId: toId,
    );
    return ChatHistorySpan(
      BackendAdapter.rowsOf(range),
      oldestId: range.oldestId,
      newestId: range.newestId,
      hasOlder: range.hasOlder,
      hasNewer: range.hasNewer,
    );
  });

  @override
  IChatMessage rowOf(CachedMessage row) =>
      const ChatMessageCacheCodec().decode(row);

  @override
  Future<ChatHistoryEnds> ends(CachedChatId chat) => _reach(
    () async => ChatHistoryEnds(
      newestId: (await _client.loadChat(
        BackendRequestAdapter.chatIdOf(chat),
      )).chat.lastMessage?.id,
    ),
  );

  @override
  bool get keepsReadMarks => true;

  @override
  Future<int?> readMark(CachedChatId chat) => _reach(
    () async => (await _client.readState(
      BackendRequestAdapter.chatIdOf(chat),
      userId: (await _session.signIn()).id.value,
    )).lastReadMessageId,
  );

  @override
  MessageChangesSource get changes => MessageChangesSource$Supabase(_client);

  // A body that is not the function's is something else answering for it (a
  // captive portal's page): not reached either.
  static Future<T> _reach<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on BackendFailure$Unreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(ChatHistoryUnreachable(error), stackTrace);
    } on BackendFailure$Malformed catch (error, stackTrace) {
      Error.throwWithStackTrace(ChatHistoryUnreachable(error), stackTrace);
    }
  }
}
