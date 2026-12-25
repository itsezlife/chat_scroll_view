import 'dart:async';
import 'dart:developer' as dev;
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_message_dto.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_open_window.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, MessageCache, MessageCatchUp, SyncEngine;

/// Supabase-backed [ChatDataSource] over the backend's message functions,
/// kept current by account sync.
///
/// ## Account sync
///
/// The chat has no live channel of its own: account sync ([connect]'s
/// `sync`, the engine over the user's update log) writes every change of
/// it to the message cache and tells the chat ([CachedChatHistory
/// .followSync]): a new message moves [newestKnownId], an edit or a delete
/// refetches its row from the cache, and a history too long to list
/// refetches every loaded span. The user's read marks are not its to hear:
/// the outbox sends them, and knows this device's own coming back.
///
/// ## The device's copy
///
/// With a [MessageCache] ([connect]'s `cache`) the chat's history is served
/// from the device first ([CachedChatHistory]): a span read before shows at
/// once, offline and after a restart, and the server freshens it behind.
/// The rows the chat opens at are read from it ([openWindow]). A connect
/// that cannot reach the server, or whose `load_chat` has not answered
/// within the open's deadline, opens the chat from the cache's last known
/// span instead of failing or waiting ([openedFromCache]); the late
/// `load_chat`'s answer, when it comes, seeds the newest id, and every
/// loaded span is refreshed. What came while away arrives through account
/// sync.
class BackendChatDataSource extends ChatDataSource
    with CachedChatHistory
    implements ChatOpenWindowSource {
  /// Creates a new [BackendChatDataSource] instance.
  ///
  /// [client] makes the calls, as the signed-in user.
  BackendChatDataSource({
    required BackendClient client,
    required this.chatId,
    this.userId = 1,
  }) : _client = client;

  /// Connect via `load_chat` and seed newest boundary from `last_message.id`.
  ///
  /// With a [cache] the history is served from it first (see the class
  /// overview), and [sync] keeps it current (the class overview's account
  /// sync); [userId] is the user the chat sends and reads as. Each run of
  /// [catchUp] (the engine's chat-box tier, after the log answered too
  /// long) brings the loaded window up to date as it lands
  /// (`CachedChatHistory.applyCatchUp`). A `load_chat` the server cannot
  /// answer (no connection, a timeout, a transient error), or has not
  /// answered within [openDeadline], opens the chat from the cache's last
  /// known span when it has one. Any other
  /// failure within the deadline, or one with nothing cached, fails the
  /// connect; a refusal after it is logged, as a resync's.
  static Future<BackendChatDataSource> connect({
    required BackendClient client,
    required int chatId,
    int userId = 1,
    MessageCache? cache,
    SyncEngine? sync,
    MessageCatchUp? catchUp,
    Duration openDeadline = ChatOpenWindow.deadline,
  }) => BackendChatDataSource(
    client: client,
    chatId: chatId,
    userId: userId,
  )._connect(cache, sync, catchUp, openDeadline);

  /// The key of this chat in the message cache, the same as its key in the
  /// app's other per-chat stores.
  CachedChatId get cacheId => ChatId.ofBackend(chatId);

  /// Whether the chat opened from the device's copy ([connect]): the
  /// server had not answered within the open's deadline, or could not be
  /// reached. What it shows may be older than the server until the newest
  /// id is read again.
  bool get openedFromCache => _$openedFromCache;
  bool _$openedFromCache = false;

  Future<BackendChatDataSource> _connect(
    MessageCache? cache,
    SyncEngine? sync,
    MessageCatchUp? catchUp,
    Duration openDeadline,
  ) async {
    if (cache != null) {
      useMessageCache(
        cache,
        chat: cacheId,
        codec: const ChatMessageCacheCodec(),
      );
      if (sync != null) followSync(sync);
      if (catchUp != null) followCatchUp(catchUp);
    }
    final newest = _loadNewestMessageId();
    try {
      // A chat read before does not wait on the server past the open's
      // deadline: it opens from the cache, and the newest id is read again
      // once the server answers.
      if (cache != null &&
          !await _answersWithin(newest, openDeadline) &&
          await restoreBoundsFromCache()) {
        dev.log(
          'load_chat slow; opening chat $chatId from the cache',
          name: 'backend_chat',
        );
        _openFromCache();
        unawaited(_seedLate(newest));
        return this;
      }
      _seedNewest(await newest);
    } on Object catch (error, stackTrace) {
      final unreachable = switch (error) {
        BackendFailure$Unreachable() => true,
        // A body that is not the function's: something else answered.
        FormatException() => true,
        _ => false,
      };
      if (unreachable && await restoreBoundsFromCache()) {
        dev.log(
          'load_chat unreachable; opening chat $chatId from the cache',
          name: 'backend_chat',
          error: error,
        );
        _openFromCache();
        return this;
      }
      dispose();
      Error.throwWithStackTrace(error, stackTrace);
    }
    return this;
  }

  /// The rows the chat opens at, from the device's copy ([cachedMessages]);
  /// none without a cache.
  @override
  Future<List<IChatMessage>> openWindow(int fromId, int toId) =>
      cachedMessages(fromId, toId);

  final BackendClient _client;

  /// The chat id.
  final int chatId;

  /// The signed-in user whose read state this source reads.
  final int userId;

  /// The chat opened from the cache's known span.
  void _openFromCache() => _$openedFromCache = true;

  /// Whether [future] completes, with a value or an error, within
  /// [deadline].
  static Future<bool> _answersWithin(
    Future<Object?> future,
    Duration deadline,
  ) => future
      .then((_) => true, onError: (Object _) => true)
      .timeout(deadline, onTimeout: () => false);

  void _seedNewest(int? newestId) {
    switch (newestId) {
      case final newestId?:
        seedBoundaries(newestKnownId: newestId, reachedNewest: true);
      case null:
        seedBoundaries(reachedOldest: true, reachedNewest: true);
    }
  }

  /// Id of the chat's newest message from `load_chat`, or `null` when the
  /// chat has none.
  Future<int?> _loadNewestMessageId() async =>
      (await _client.loadChat(chatId)).chat.lastMessage?.id;

  /// The connect's `load_chat`, answered after the chat opened from the
  /// cache: its newest id is seeded when it is past the known one, and
  /// every span the chat shows is fetched again, so each is answered from
  /// the cache and refreshed from the server. A failure is logged: account
  /// sync brings what came meanwhile.
  Future<void> _seedLate(Future<int?> newest) async {
    final int? id;
    try {
      id = await newest;
    } on Object catch (error, stackTrace) {
      dev.log(
        'load_chat failed after the chat opened from the cache',
        name: 'backend_chat',
        error: error,
        stackTrace: stackTrace,
      );
      return;
    }
    if (isDisposed) return;
    invalidate();
    if (id != null && id > (newestKnownId ?? 0)) {
      seedBoundaries(newestKnownId: id, reachedNewest: true);
    }
  }

  @override
  Future<List<IChatMessage>> fetchFromServer({
    required int fromId,
    required int toId,
  }) async {
    final range = await _client.loadMessages(
      chatId,
      fromId: fromId,
      toId: toId,
    );
    final messages = BackendAdapter.rowsOf(range);
    _seedRange(range, messages);
    return messages;
  }

  /// Fetches persisted last-read message id from Postgres (`get_read_state`).
  Future<int?> getLastReadMessageId() async =>
      (await _client.readState(chatId, userId: userId)).lastReadMessageId;

  /// Seeds the chat's ends from a loaded [range], of which [messages] are
  /// the rows shown: an end inside the range is the server's own, one
  /// outside is at least as far as what was loaded.
  void _seedRange(BackendMessagesDto range, List<IChatMessage> messages) {
    final ids = messages.map((message) => message.id);
    final BackendMessagesDto(:hasOlder, :hasNewer) = range;
    seedBoundaries(
      oldestKnownId: hasOlder
          ? [
              ...ids,
              ?oldestKnownId,
            ].fold<int?>(null, (least, id) => math.min(least ?? id, id))
          : range.oldestId,
      newestKnownId: hasNewer
          ? [
              ...ids,
              ?newestKnownId,
            ].fold<int?>(null, (most, id) => math.max(most ?? id, id))
          : range.newestId,
      reachedOldest: hasOlder ? null : true,
      reachedNewest: hasNewer ? null : true,
    );
  }
}
