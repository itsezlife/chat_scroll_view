import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/message_changes_source_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_project.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, MessageChangesSource;

/// The backend's messages, each call asked through a chat source made for
/// it and freed after.
///
/// Ticket 10 calls the functions itself; until then the wire is read in one
/// place, the source.
final class ChatHistoryRemote$Supabase implements ChatHistoryRemote {
  /// The messages of [project]'s chats.
  const ChatHistoryRemote$Supabase(this._project);

  final SupabaseProject _project;

  @override
  Future<List<IChatMessage>> span(
    CachedChatId chat, {
    required int fromId,
    required int toId,
  }) => _ask(
    BackendChatDataSource(
      client: _project.client,
      chatId: _idOf(chat),
      transport: _project.transport,
      invokeOverride: _project.invoke,
    ),
    (source) => source.fetchFromServer(fromId: fromId, toId: toId),
  );

  @override
  Future<int?> newestId(CachedChatId chat) async => _ask(
    await BackendChatDataSource.connect(
      client: _project.client,
      chatId: _idOf(chat),
      transport: _project.transport,
      invoke: _project.invoke,
    ),
    (source) async => source.newestKnownId,
  );

  @override
  MessageChangesSource get changes =>
      BackendMessageChanges(invoke: _project.invoke);

  static Future<T> _ask<T>(
    BackendChatDataSource source,
    Future<T> Function(BackendChatDataSource source) question,
  ) async {
    try {
      return await question(source);
    } finally {
      source.dispose();
    }
  }

  static int _idOf(CachedChatId chat) =>
      BackendChatDataSource.chatIdOfCache(chat) ??
      (throw ArgumentError.value(chat, 'chat', 'is not a backend chat'));
}
