import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_project.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatSummary, MessageCache, MessageCatchUp, SyncEngine;

/// The backend's chats, each served from the message cache first and kept
/// current by account sync. A chat reads and sends as the session's user,
/// which its source waits for (signed in and joined on the first launch).
final class AccountChats$Supabase implements AccountChats {
  /// The chats of [project]; the app opens [startChatId] where none is
  /// named.
  const AccountChats$Supabase(
    this._project, {
    required this.startChatId,
    required AccountSession session,
    required BackendTransport transport,
    required MessageCache cache,
  }) : _session = session,
       _transport = transport,
       _cache = cache;

  final SupabaseProject _project;
  final AccountSession _session;
  final BackendTransport _transport;
  final MessageCache _cache;

  /// The backend's id of [start].
  final int startChatId;

  @override
  String get start => BackendChatDataSource.cacheIdOf(startChatId).value;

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
        client: _project.client,
        chatId:
            BackendChatDataSource.chatIdOfCache(CachedChatId(chatId)) ??
            startChatId,
        userId: (await _session.signIn()).value,
        cache: _cache,
        sync: sync,
        catchUp: catchUp,
        transport: _transport,
        invoke: _project.invoke,
      );
}
