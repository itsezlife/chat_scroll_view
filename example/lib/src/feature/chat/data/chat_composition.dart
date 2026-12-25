import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:content_model/content_model.dart'
    show MessageCache, MessageCatchUp, SyncEngine;

/// What an open chat is made of over the account's server.
abstract final class ChatComposition {
  /// Opens the history of [chatId] on [backend], from [cache] first, kept
  /// current by [sync] and [catchUp].
  ///
  /// The user is signed in first (on the first launch the server is asked):
  /// which messages are their own shows with the first row.
  static Future<ChatHistory> Function() history(
    ChatId chatId, {
    required AccountBackend backend,
    required MessageCache cache,
    SyncEngine? sync,
    MessageCatchUp? catchUp,
  }) => () async {
    await backend.session.signIn();
    return ChatHistory.open(
      backend.history,
      chat: chatId,
      numbering: backend.messages.numbering,
      cache: cache,
      sync: sync,
      catchUp: catchUp,
    );
  };
}
