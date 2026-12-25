import 'package:chat_outbox/chat_outbox.dart' show OutboxNumbering;
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/chat_history_remote_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_open_window.dart';
import 'package:content_model/content_model.dart';

/// The app's chat history over a backend a test answers for.
abstract final class TestHistory {
  /// The backend's messages through [client], read as the user 1.
  static ChatHistoryRemote$Supabase remoteOf(BackendClient client) =>
      ChatHistoryRemote$Supabase(client, session: const AccountSession$Fake());

  /// The backend's chat [chatId], opened as the app opens it.
  static Future<ChatHistory> connect(
    BackendClient client, {
    int chatId = 1,
    MessageCache? cache,
    SyncEngine? sync,
    MessageCatchUp? catchUp,
    Duration deadline = ChatOpenWindow.deadline,
  }) => ChatHistory.open(
    remoteOf(client),
    chat: ChatId.ofBackend(chatId),
    numbering: const OutboxNumbering.server(),
    cache: cache,
    sync: sync,
    catchUp: catchUp,
    deadline: deadline,
  );

  /// The backend's chat [chatId], nothing read of it.
  static ChatHistory unopened(BackendClient client, {int chatId = 1}) =>
      ChatHistory(
        remoteOf(client),
        chat: ChatId.ofBackend(chatId),
        numbering: const OutboxNumbering.server(),
      );
}
