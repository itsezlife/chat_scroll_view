import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_opening.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/chat_draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:content_model/content_model.dart'
    show MessageCache, MessageCatchUp, SyncEngine;

/// What an open chat is made of over the account's server.
abstract final class ChatComposition {
  /// The chats of [backend], each history from [cache] first and kept current
  /// by [sync] where account sync runs.
  static ChatRepository repository({
    required AccountBackend backend,
    required MessageCache cache,
    required AppOutbox outbox,
    required ChatCenterBandStore centerBands,
    required ChatDraftStore drafts,
    required AccountSync? sync,
  }) => ChatRepository$Account(
    opening: opening(
      session: backend.session,
      outbox: outbox,
      centerBands: centerBands,
      drafts: drafts,
      sync: sync,
    ),
    history: (chatId) => history(
      chatId,
      backend: backend,
      cache: cache,
      sync: sync?.engine,
      catchUp: sync?.chatBoxes,
    ),
    outlivesLaunch: backend.chats.outliveLaunch,
  );

  /// Opens the history of [chatId] on [backend], from [cache] first, kept
  /// current by [sync] and [catchUp].
  ///
  /// The user is signed in first (on the first launch the server is asked):
  /// which messages are their own shows with the first row.
  static Future<ChatHistory> history(
    ChatId chatId, {
    required AccountBackend backend,
    required MessageCache cache,
    SyncEngine? sync,
    MessageCatchUp? catchUp,
  }) async {
    await backend.session.signIn();
    return ChatHistory.open(
      backend.history,
      chat: chatId,
      numbering: backend.messages.numbering,
      cache: cache,
      sync: sync,
      catchUp: catchUp,
    );
  }

  /// The steps every repository of the app's chats opens one with.
  static ChatOpening opening({
    required AccountSession session,
    required AppOutbox outbox,
    required ChatCenterBandStore centerBands,
    required ChatDraftStore drafts,
    required AccountSync? sync,
  }) => ChatOpening(
    outbox: outbox,
    session: session,
    centerBands: centerBands,
    drafts: drafts,
    accountReadMark: sync?.readMarkOf,
  );
}
