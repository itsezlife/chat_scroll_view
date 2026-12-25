import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_ids.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatSummary, MessageCache, MessageCatchUp, SyncEngine;

/// The backend's chats, each served from the message cache first and kept
/// current by account sync. A chat reads and sends as the session's user,
/// which its source waits for (signed in and joined on the first launch).
final class AccountChats$Supabase implements AccountChats {
  /// The chats [_client] reads; the app opens [startChatId] where none is
  /// named.
  const AccountChats$Supabase(
    this._client, {
    required this.startChatId,
    required AccountSession session,
    required MessageCache cache,
  }) : _session = session,
       _cache = cache;

  final BackendClient _client;
  final AccountSession _session;
  final MessageCache _cache;

  /// The backend's id of [start].
  final int startChatId;

  @override
  String get start => BackendIds.chatOf(startChatId).value;

  @override
  bool get outliveLaunch => true;

  @override
  List<ChatSummary> get bundled => const [];

  // The server has no saved chat yet.
  @override
  bool isSaved(CachedChatId chat) => false;

  @override
  Future<ChatDataSource> Function() loaderOf(
    String chatId, {
    SyncEngine? sync,
    MessageCatchUp? catchUp,
  }) =>
      () async => BackendChatDataSource.connect(
        client: _client,
        chatId: BackendIds.chatIdOf(CachedChatId(chatId)) ?? startChatId,
        userId: BackendIds.userIdOf(await _session.signIn()),
        cache: _cache,
        sync: sync,
        catchUp: catchUp,
      );
}
