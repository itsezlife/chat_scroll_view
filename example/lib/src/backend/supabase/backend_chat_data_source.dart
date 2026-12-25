import 'dart:async';
import 'dart:developer' as dev;
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_ids.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_message_dto.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_open_window.dart';
import 'package:content_model/content_model.dart'
    show
        CachedChatId,
        MessageCache,
        MessageCatchUp,
        SyncChatChanges,
        SyncEngine;
import 'package:flutter/foundation.dart' show Listenable, VoidCallback;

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
/// refetches every loaded span and notifies [historyStale]. A read mark of
/// the user's above the highest this source sent ([markRead]) is a read on
/// another device and notifies [readElsewhere]; one at or below it is this
/// device's own coming back. [dispose] stops following and silences both.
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
  /// [writeTag] defaults to a fresh random tag, so each instance counts as
  /// its own client.
  ///
  /// [client] makes the calls, as the signed-in user.
  BackendChatDataSource({
    required BackendClient client,
    required this.chatId,
    this.userId = 1,
    String? writeTag,
  }) : _client = client,
       writeTag = writeTag ?? _newWriteTag();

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
  CachedChatId get cacheId => BackendIds.chatOf(chatId);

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
    if (sync != null) _$unfollowChat = sync.followChat(cacheId, _onSync);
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

  /// The signed-in user whose read state this source reads, writes, and
  /// follows.
  final int userId;

  /// Tag stored with every read-state write of this client, so realtime can
  /// tell its echoes from other clients' writes.
  final String writeTag;

  /// Notifies once per read mark of the user's in this chat, from account
  /// sync, above the highest this source sent: a read on another device.
  /// Never without account sync, and never after [dispose].
  Listenable get readElsewhere => _readElsewhere;
  final _readElsewhere = _ChatSignal();

  /// Notifies when account sync could not list what changed in the chat
  /// (its history too long): every loaded span is fetched again, and the
  /// screen puts the unread boundary back at the read mark.
  Listenable get historyStale => _historyStale;
  final _historyStale = _ChatSignal();

  /// The highest read mark this source sent.
  int _$ownReadMark = -1;

  void Function()? _$unfollowChat;

  void _onSync(SyncChatChanges changes) {
    if (isDisposed) return;
    if (changes.tooLong) _historyStale.notify();
    if (changes.readInboxMaxId case final mark? when mark > _$ownReadMark) {
      _readElsewhere.notify();
    }
  }

  static String _newWriteTag() {
    final random = math.Random.secure();
    return [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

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

  /// Asks the `send_message` Edge Function to store a text message, once
  /// per [clientMessageId]: the outbox's sender, which calls it on every
  /// attempt of one message with the same id. The server keeps the id
  /// beside the message (a unique index on chat, sender and id) and answers
  /// a repeat with the message it stored the first time, so a resend after
  /// a lost answer never stores a second copy.
  ///
  /// [content] is the markdown body the composer sent, already detected and
  /// encoded ([ChatBodyMarkdown.send]); it goes to the server as given. The
  /// accepted message is the one the server returns, not [content]: the
  /// body the backend stored (it trims the body, and a stricter ingest
  /// could rewrite it further), so every client shows the same text.
  ///
  /// Nothing is inserted here: the outbox's row becomes the message once it
  /// is sent. Answers what the server said, never throws for it:
  ///
  /// | Server | Answer |
  /// | --- | --- |
  /// | the stored message | [BackendPublishAnswer.accepted] |
  /// | a timeout, no connection, an HTTP 5xx / 408 / 429, a transient slug (`internal_error`, `service_unavailable`, `database_error`, `rate_limited`) | [BackendPublishAnswer.unreachable], with `retry_after_ms` when given |
  /// | any other error slug | [BackendPublishAnswer.refused] with the slug |
  Future<BackendPublishAnswer> publish({
    required String content,
    required String clientMessageId,
  }) => _published(
    () => _client.sendMessage(
      chatId,
      senderId: userId,
      content: content,
      clientMessageId: clientMessageId,
    ),
  );

  /// Asks the `edit_message` Edge Function to make the user's message
  /// [content], once per [editId]: the outbox's edit sender, which calls it
  /// on every attempt of one edit with the same id. The message is named
  /// by [messageId], or by the [clientMessageId] it was sent under (an
  /// edit made while it was on its way). The server keeps the last edit id
  /// beside the message and answers a repeat with the message as it
  /// stands, applying nothing again.
  ///
  /// Answers as [publish] does: the edited message as stored, unreachable
  /// for a failure that may pass, refused with the slug for any other
  /// (`message_not_found`, `forbidden` for another user's message,
  /// `message_too_large`, `malformed_frame`).
  Future<BackendPublishAnswer> edit({
    required String content,
    required String editId,
    int? messageId,
    String? clientMessageId,
  }) => _published(
    () => _client.editMessage(
      chatId,
      senderId: userId,
      content: content,
      editId: editId,
      messageId: messageId,
      clientMessageId: clientMessageId,
    ),
  );

  /// Asks the `delete_message` Edge Function to delete the user's message
  /// for everyone: the action log's sender, which calls it on every
  /// attempt of one delete. The message is named by [messageId], or by the
  /// [clientMessageId] it was sent under (a delete made while it was on
  /// its way, sent once its send landed). The server flags it deleted
  /// (its id is never reused, and the catch-up reports it), and answers a
  /// message deleted already, or one it never stored, as deleted: a
  /// resend after a lost answer changes nothing.
  ///
  /// | Server | Answer |
  /// | --- | --- |
  /// | deleted (now or before) | [BackendActionAnswer.applied] |
  /// | a timeout, no connection, an HTTP 5xx / 408 / 429, a transient slug | [BackendActionAnswer.unreachable] |
  /// | any other slug (`forbidden` for another sender's message, `malformed_frame`) | [BackendActionAnswer.refused] |
  Future<BackendActionAnswer> deleteMessage({
    int? messageId,
    String? clientMessageId,
  }) => _applied(
    () => _client.deleteMessage(
      chatId,
      senderId: userId,
      messageId: messageId,
      clientMessageId: clientMessageId,
    ),
  );

  /// Moves the user's read mark to [messageId] (the RPC `read_history`,
  /// as the signed-in user), tagged with [writeTag]: the action log's
  /// sender for a read mark. Its return through account sync is not a read
  /// elsewhere ([readElsewhere]). Answers as [deleteMessage] does.
  Future<BackendActionAnswer> markRead(int messageId) {
    _$ownReadMark = math.max(_$ownReadMark, messageId);
    return _applied(
      () => _client.readHistory(chatId, maxId: messageId, writeTag: writeTag),
    );
  }

  // A call that answers a stored message, as the outbox hears it.
  static Future<BackendPublishAnswer> _published(
    Future<BackendStoredMessageDto> Function() call,
  ) => _answered(
    () async => BackendPublishAnswer.accepted(
      BackendAdapter.rowOf((await call()).message),
    ),
    unreachable: (retryAfter) =>
        BackendPublishAnswer.unreachable(retryAfter: retryAfter),
    refused: BackendPublishAnswer.refused,
  );

  // A call that changes state, as the action log hears it.
  static Future<BackendActionAnswer> _applied(Future<void> Function() call) =>
      _answered(
        () async {
          await call();
          return const BackendActionAnswer.applied();
        },
        unreachable: (retryAfter) =>
            BackendActionAnswer.unreachable(retryAfter: retryAfter),
        refused: BackendActionAnswer.refused,
      );

  // [call]'s answer, never a throw for what the server said: a failure that
  // may pass, or a refusal, is an answer too.
  static Future<A> _answered<A>(
    Future<A> Function() call, {
    required A Function(Duration? retryAfter) unreachable,
    required A Function(String slug) refused,
  }) async {
    try {
      return await call();
    } on BackendFailure catch (failure) {
      return switch (failure) {
        BackendFailure$Unreachable(:final retryAfter) => unreachable(
          retryAfter,
        ),
        BackendFailure$Refused(:final slug) => refused(slug),
      };
    } on FormatException {
      // A body that is not the function's: something else answered. Asked
      // again it changes nothing, by the ids the calls carry.
      return unreachable(null);
    }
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

  @override
  void dispose() {
    _$unfollowChat?.call();
    _$unfollowChat = null;
    _readElsewhere.dispose();
    _historyStale.dispose();
    super.dispose();
  }
}

/// Event-only [Listenable] behind [BackendChatDataSource.readElsewhere] and
/// [BackendChatDataSource.historyStale]: dedup on add, snapshot dispatch,
/// silent after [dispose].
final class _ChatSignal implements Listenable {
  final _listeners = <VoidCallback>[];
  bool _disposed = false;

  @override
  void addListener(VoidCallback listener) {
    if (_disposed || _listeners.contains(listener)) return;
    _listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  void notify() {
    if (_disposed) return;
    for (final listener in List.of(_listeners, growable: false)) {
      listener();
    }
  }

  void dispose() {
    _disposed = true;
    _listeners.clear();
  }
}

/// What the backend answered a publish ([BackendChatDataSource.publish]).
sealed class BackendPublishAnswer {
  const BackendPublishAnswer();

  /// The server stored [message] (now, or on an earlier attempt).
  const factory BackendPublishAnswer.accepted(UserChatMessage message) =
      BackendPublishAnswer$Accepted;

  /// The server could not be reached or asked to come back later.
  const factory BackendPublishAnswer.unreachable({Duration? retryAfter}) =
      BackendPublishAnswer$Unreachable;

  /// The server refused the message for [slug].
  const factory BackendPublishAnswer.refused(String slug) =
      BackendPublishAnswer$Refused;
}

/// [BackendPublishAnswer.accepted].
final class BackendPublishAnswer$Accepted extends BackendPublishAnswer {
  /// See [BackendPublishAnswer.accepted].
  const BackendPublishAnswer$Accepted(this.message);

  /// The message as the server stored it.
  final UserChatMessage message;
}

/// [BackendPublishAnswer.unreachable].
final class BackendPublishAnswer$Unreachable extends BackendPublishAnswer {
  /// See [BackendPublishAnswer.unreachable].
  const BackendPublishAnswer$Unreachable({this.retryAfter});

  /// The wait the server asked for; null for the engine's backoff.
  final Duration? retryAfter;
}

/// [BackendPublishAnswer.refused].
final class BackendPublishAnswer$Refused extends BackendPublishAnswer {
  /// See [BackendPublishAnswer.refused].
  const BackendPublishAnswer$Refused(this.slug);

  /// The backend's error slug.
  final String slug;
}

/// What the backend answered a state change ([BackendChatDataSource
/// .deleteMessage], [BackendChatDataSource.markRead]).
sealed class BackendActionAnswer {
  const BackendActionAnswer();

  /// The server holds the change (now, or from an earlier attempt).
  const factory BackendActionAnswer.applied() = BackendActionAnswer$Applied;

  /// The server could not be reached or asked to come back later.
  const factory BackendActionAnswer.unreachable({Duration? retryAfter}) =
      BackendActionAnswer$Unreachable;

  /// The server refused the change for [slug].
  const factory BackendActionAnswer.refused(String slug) =
      BackendActionAnswer$Refused;
}

/// [BackendActionAnswer.applied].
final class BackendActionAnswer$Applied extends BackendActionAnswer {
  /// See [BackendActionAnswer.applied].
  const BackendActionAnswer$Applied();
}

/// [BackendActionAnswer.unreachable].
final class BackendActionAnswer$Unreachable extends BackendActionAnswer {
  /// See [BackendActionAnswer.unreachable].
  const BackendActionAnswer$Unreachable({this.retryAfter});

  /// The wait the server asked for; null for the engine's backoff.
  final Duration? retryAfter;
}

/// [BackendActionAnswer.refused].
final class BackendActionAnswer$Refused extends BackendActionAnswer {
  /// See [BackendActionAnswer.refused].
  const BackendActionAnswer$Refused(this.slug);

  /// The backend's error slug.
  final String slug;
}
