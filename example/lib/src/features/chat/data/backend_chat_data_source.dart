import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/constant/demo_config.dart';
import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/chat_open_window.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_reactions_adapter.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_sync_dto.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/supabase_backend_transport.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_body_markdown.dart';
import 'package:content_model/content_model.dart'
    show
        CachedChatId,
        MessageCache,
        MessageCatchUp,
        MessageReactions,
        SyncChatChanges,
        SyncEngine;
import 'package:flutter/foundation.dart' show Listenable, VoidCallback;
import 'package:json_annotation/json_annotation.dart'
    show CheckedFromJsonException;
import 'package:meta/meta.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Invokes a demo Edge Function and returns parsed JSON (test override supported).
typedef EdgeFunctionInvoker =
    Future<Map<String, dynamic>> Function(
      String functionName,
      Map<String, dynamic> body,
    );

/// Supabase-backed [ChatDataSource] for the demo (Edge Functions, kept
/// current by account sync).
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
  /// [transport] makes the calls as the signed-in user ([markRead]'s
  /// `read_history`); a Supabase transport over [client] unless given.
  BackendChatDataSource({
    required SupabaseClient client,
    this.chatId = DemoConfig.demoChatId,
    this.userId = 1,
    this.requestTimeout = const Duration(seconds: 10),
    EdgeFunctionInvoker? invokeOverride,
    BackendTransport? transport,
    String? writeTag,
  }) : _client = client,
       _invokeOverride = invokeOverride,
       _transport = transport ?? SupabaseBackendTransport.demo(client),
       writeTag = writeTag ?? _newWriteTag();

  /// Creates a new [BackendChatDataSource] instance for testing.
  @visibleForTesting
  factory BackendChatDataSource.forTest({
    required EdgeFunctionInvoker invoke,
    int chatId = 1,
    BackendTransport? transport,
    String? writeTag,
  }) => BackendChatDataSource(
    client: _placeholderClient,
    chatId: chatId,
    invokeOverride: invoke,
    transport: transport,
    writeTag: writeTag,
  );

  /// Connect via `load_chat` and seed newest boundary from `last_message.id`.
  ///
  /// With a [cache] the history is served from it first (see the class
  /// overview), and [sync] keeps it current (the class overview's account
  /// sync); [userId] is the user the chat sends and reads as. Each run of
  /// [catchUp] (the engine's chat-box tier, after the log answered too
  /// long) brings the loaded window up to date as it lands
  /// (`CachedChatHistory.applyCatchUp`). A
  /// `load_chat` the server cannot answer (no connection, a timeout, a
  /// transient error), or has not answered within [openDeadline], opens the
  /// chat from the cache's last known span when it has one. Any other
  /// failure within the deadline, or one with nothing cached, fails the
  /// connect; a refusal after it is logged, as a resync's.
  static Future<BackendChatDataSource> connect({
    required SupabaseClient client,
    int? chatId,
    int userId = 1,
    MessageCache? cache,
    SyncEngine? sync,
    MessageCatchUp? catchUp,
    BackendTransport? transport,
    Duration openDeadline = ChatOpenWindow.deadline,
  }) => BackendChatDataSource(
    client: client,
    chatId: chatId ?? DemoConfig.demoChatId,
    userId: userId,
    transport: transport,
  )._connect(cache, sync, catchUp, openDeadline);

  /// Connects to the test backend and seeds boundaries.
  @visibleForTesting
  static Future<BackendChatDataSource> connectForTest(
    EdgeFunctionInvoker invoke, {
    int chatId = 1,
    MessageCache? cache,
    SyncEngine? sync,
    MessageCatchUp? catchUp,
    BackendTransport? transport,
    Duration openDeadline = ChatOpenWindow.deadline,
  }) => BackendChatDataSource.forTest(
    invoke: invoke,
    chatId: chatId,
    transport: transport,
  )._connect(cache, sync, catchUp, openDeadline);

  /// The key of this chat in the message cache, the same as its key in the
  /// app's other per-chat stores.
  CachedChatId get cacheId => cacheIdOf(chatId);

  /// The message cache's key of the backend chat [chatId]: `backend.` and
  /// the id.
  static CachedChatId cacheIdOf(int chatId) =>
      CachedChatId('$_cachePrefix$chatId');

  /// The backend chat id of the message cache's key [chat], or null when
  /// the key is not a backend chat's (another source's chat).
  static int? chatIdOfCache(CachedChatId chat) => chat.startsWith(_cachePrefix)
      ? int.tryParse(chat.substring(_cachePrefix.length))
      : null;

  static const String _cachePrefix = 'backend.';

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
        BackendConnectionException(:final transient) => transient,
        // The client's own transport errors: the server was not reached.
        Exception() => true,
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

  static final SupabaseClient _placeholderClient = SupabaseClient(
    'http://127.0.0.1:54321',
    'test-anon-key',
  );

  final SupabaseClient _client;

  /// The chat id.
  final int chatId;

  /// The signed-in user whose read state this source reads, writes, and
  /// follows.
  final int userId;

  /// The request timeout.
  final Duration requestTimeout;

  /// Tag stored with every read-state write of this client, so realtime can
  /// tell its echoes from other clients' writes.
  final String writeTag;

  /// The invoke override.
  final EdgeFunctionInvoker? _invokeOverride;

  /// What [markRead] sends as the user: `read_history`.
  final BackendTransport _transport;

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
  /// chat has none. Throws [BackendConnectionException] on a backend error.
  Future<int?> _loadNewestMessageId() async {
    final body = await _invokeJson(
      'load_chat',
      body: <String, dynamic>{'chat_id': chatId},
    );
    final error = body['error'];
    if (error is Map<String, Object?>) {
      final slug = error['slug'];
      if (slug == 'chat_not_found' || slug == 'service_unavailable') {
        throw BackendConnectionException(
          'Supabase is not seeded.\n'
          'Run: supabase db reset',
        );
      }
      throw BackendConnectionException(_formatError(error));
    }

    final chat = body['chat'];
    if (chat is! Map<String, Object?>) {
      throw BackendConnectionException('load_chat returned no chat');
    }

    return switch (chat['last_message']) {
      {'id': final int newestId} => newestId,
      _ => null,
    };
  }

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
    // Scroll chunk math includes id 0; Postgres message ids start at 1.
    final apiFromId = math.max(1, fromId);
    // Lift toId only when the scroll range started below 1 — preserves
    // intentional invalid ranges (e.g. toId < fromId) for API validation.
    final apiToId = fromId < 1 ? math.max(apiFromId, toId) : toId;
    final limit = math.min(apiToId - apiFromId + 1, 256);
    final batch = await _invokeJson(
      'load_messages',
      body: <String, dynamic>{
        'chat_id': chatId,
        'from_id': apiFromId,
        'to_id': apiToId,
        'limit': limit,
      },
    );

    final error = batch['error'];
    if (error is Map<String, Object?>) {
      Error.throwWithStackTrace(
        BackendConnectionException(_formatError(error)),
        StackTrace.current,
      );
    }

    final list = (batch['messages'] as List<Object?>? ?? const <Object?>[])
        .cast<Map<String, Object?>>();
    // A message the server keeps as a tombstone (the DELETED flag) is
    // left out: an id missing from a chunk is a delete, as the catch-up
    // reports it.
    final messages = <IChatMessage>[
      for (final item in list)
        if (!isTombstone(item)) messageFromProtocolJson(item),
    ];

    _applyBoundaryUpdate(
      messages,
      batch,
      scrollFromId: fromId,
      scrollToId: toId,
      apiFromId: apiFromId,
      apiToId: apiToId,
    );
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
  }) => _answerOf('send_message', <String, dynamic>{
    'chat_id': chatId,
    'content': content,
    'sender_id': userId,
    'client_message_id': clientMessageId,
  });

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
  }) => _answerOf('edit_message', <String, dynamic>{
    'chat_id': chatId,
    'content': content,
    'sender_id': userId,
    'edit_id': editId,
    'message_id': ?messageId,
    'client_message_id': ?clientMessageId,
  });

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
  }) => _actionOf('delete_message', <String, dynamic>{
    'chat_id': chatId,
    'sender_id': userId,
    'message_id': ?messageId,
    'client_message_id': ?clientMessageId,
  });

  /// Moves the user's read mark to [messageId] (the RPC `read_history`,
  /// as the signed-in user), tagged with [writeTag]: the action log's
  /// sender for a read mark. Its return through account sync is not a read
  /// elsewhere ([readElsewhere]). Answers as [deleteMessage] does.
  Future<BackendActionAnswer> markRead(int messageId) async {
    _$ownReadMark = math.max(_$ownReadMark, messageId);
    try {
      await _transport.rpc('read_history', {
        'p_chat_id': chatId,
        'p_max_id': messageId,
        'p_write_tag': writeTag,
      });
      return const BackendActionAnswer.applied();
    } on BackendUnreachable {
      return const BackendActionAnswer.unreachable();
    } on BackendRefused catch (refusal) {
      return BackendActionAnswer.refused(refusal.slug);
    }
  }

  // One call of [function] that answers a stored message, read as an
  // outbox answer: never throws for what the server said.
  Future<BackendPublishAnswer> _answerOf(
    String function,
    Map<String, dynamic> request,
  ) => _call(
    function,
    request,
    answered: (body) => BackendPublishAnswer.accepted(
      messageFromProtocolJson(body['message']! as Map<String, Object?>),
    ),
    unreachable: (retryAfter) =>
        BackendPublishAnswer.unreachable(retryAfter: retryAfter),
    refused: BackendPublishAnswer.refused,
  );

  // One call of [function] that changes state, read as an action log
  // answer: never throws for what the server said.
  Future<BackendActionAnswer> _actionOf(
    String function,
    Map<String, dynamic> request,
  ) => _call(
    function,
    request,
    answered: (_) => const BackendActionAnswer.applied(),
    unreachable: (retryAfter) =>
        BackendActionAnswer.unreachable(retryAfter: retryAfter),
    refused: BackendActionAnswer.refused,
  );

  // One call of [function], its answer, a failure that may pass, or a
  // refusal read through the three mappers.
  Future<A> _call<A>(
    String function,
    Map<String, dynamic> request, {
    required A Function(Map<String, dynamic> body) answered,
    required A Function(Duration? retryAfter) unreachable,
    required A Function(String slug) refused,
  }) async {
    A failed(BackendConnectionException error) => switch (error) {
      BackendConnectionException(transient: true, :final retryAfter) =>
        unreachable(retryAfter),
      BackendConnectionException(:final slug) => refused(slug ?? 'unknown'),
    };
    final Map<String, dynamic> body;
    try {
      body = await _invokeJson(function, body: request);
    } on BackendConnectionException catch (error) {
      return failed(error);
    } on Exception {
      // The client's own transport errors (a closed socket, a failed
      // lookup): the server was not reached.
      return unreachable(null);
    }
    if (body['error'] case final Map<String, Object?> error) {
      return failed(
        BackendConnectionException.fromError(error, _formatError(error)),
      );
    }
    return answered(body);
  }

  /// Fetches persisted last-read message id from Postgres (`get_read_state`).
  Future<int?> getLastReadMessageId() async {
    final body = await _invokeJson(
      'get_read_state',
      body: <String, dynamic>{'chat_id': chatId, 'user_id': userId},
    );

    final error = body['error'];
    if (error is Map<String, Object?>) {
      Error.throwWithStackTrace(
        BackendConnectionException(_formatError(error)),
        StackTrace.current,
      );
    }

    final id = body['last_read_message_id'];
    return id is int ? id : null;
  }

  Future<Map<String, dynamic>> _invokeJson(
    String functionName, {
    required Map<String, dynamic> body,
  }) async {
    if (_invokeOverride != null) {
      return _invokeOverride(functionName, body);
    }
    return invokeFunction(_client, functionName, body, timeout: requestTimeout);
  }

  /// Calls the Edge Function [functionName] of [client] with [body] and
  /// answers its JSON, waiting [timeout] at most. A timeout, a 5xx, a 408
  /// or a 429 throws a transient [BackendConnectionException]; a structured
  /// error throws one with its slug.
  static Future<Map<String, dynamic>> invokeFunction(
    SupabaseClient client,
    String functionName,
    Map<String, dynamic> body, {
    required Duration timeout,
  }) async {
    try {
      final response = await client.functions
          .invoke(functionName, body: body)
          .timeout(timeout);
      final data = response.data;
      if (data is Map<String, dynamic>) {
        return data;
      }
      if (data is String && data.isNotEmpty) {
        return jsonDecode(data) as Map<String, dynamic>;
      }
      return <String, dynamic>{};
    } on TimeoutException {
      throw BackendConnectionException(
        'Timed out after ${timeout.inSeconds}s calling $functionName\n'
        'Is Supabase running locally?\n'
        '  supabase start\n'
        '  supabase db reset\n'
        '  supabase functions serve',
        transient: true,
      );
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map<String, dynamic> && details['error'] is Map) {
        final error = details['error']! as Map<String, Object?>;
        throw BackendConnectionException.fromError(error, _formatError(error));
      }
      throw BackendConnectionException(
        '$functionName failed (${e.status}): ${e.reasonPhrase ?? e.details}',
        transient: e.status >= 500 || e.status == 408 || e.status == 429,
      );
    }
  }

  void _applyBoundaryUpdate(
    List<IChatMessage> messages,
    Map<String, Object?> meta, {
    required int scrollFromId,
    required int scrollToId,
    required int apiFromId,
    required int apiToId,
  }) {
    // `has_older` / `has_newer` in [meta] were computed for [apiFromId,
    // apiToId]. [scrollFromId] may be 0 (chunk-0 slot) while [apiFromId] is
    // 1 — missing scroll id 0 in [messages] is expected, not incomplete fetch.
    assert(() {
      final requestedFrom = meta['requested_from'];
      final requestedTo = meta['requested_to'];
      if (requestedFrom is int && requestedFrom != apiFromId) return false;
      if (requestedTo is int && requestedTo != apiToId) return false;
      return true;
    }(), 'load_messages meta range must match apiFromId/apiToId');

    final ids = messages.map((m) => m.id);
    final loadedMin = ids.isEmpty ? null : ids.reduce(math.min);
    final loadedMax = ids.isEmpty ? null : ids.reduce(math.max);

    var oldest = oldestKnownId;
    var newest = newestKnownId;
    if (loadedMin != null) {
      oldest = oldest == null ? loadedMin : math.min(oldest, loadedMin);
    }
    if (loadedMax != null) {
      newest = newest == null ? loadedMax : math.max(newest, loadedMax);
    }

    final hasOlder = meta['has_older'] == true;
    final hasNewer = meta['has_newer'] == true;
    final terminalOldest = meta['oldest_id'] as int?;
    final terminalNewest = meta['newest_id'] as int?;

    seedBoundaries(
      oldestKnownId: hasOlder ? oldest : terminalOldest,
      newestKnownId: hasNewer ? newest : terminalNewest,
      reachedOldest: hasOlder ? null : true,
      reachedNewest: hasNewer ? null : true,
    );
  }

  /// Whether a `MessageJson` is a deleted message the server keeps as a
  /// tombstone: its `flags` hold DELETED (`0x0002`).
  static bool isTombstone(Map<String, Object?> json) => switch (json['flags']) {
    final int flags => flags & _deletedFlag != 0,
    _ => false,
  };

  static const int _deletedFlag = 0x0002;

  /// The message a `MessageJson` of the Edge Functions describes
  /// (`load_messages`, `send_message`, `changes_since`, realtime rows), its
  /// `reactions` as the user sees them: null for none, absent for a caller
  /// the server does not know.
  static UserChatMessage messageFromProtocolJson(Map<String, Object?> json) {
    final extra = json['extra'];
    final legacySender = extra is Map<String, Object?>
        ? extra['legacy_sender'] as String?
        : null;
    final senderId = json['sender_id'] as int? ?? 1;
    final createdAt = switch (json['created_at']) {
      final int createdSec => DateTime.fromMillisecondsSinceEpoch(
        createdSec * 1000,
        isUtc: true,
      ),
      final String createdAtStr =>
        DateTime.tryParse(createdAtStr) ?? DateTime.now().toUtc(),
      _ => DateTime.now().toUtc(),
    };
    final updatedAt = switch (json['updated_at']) {
      final int updatedSec => DateTime.fromMillisecondsSinceEpoch(
        updatedSec * 1000,
        isUtc: true,
      ),
      final String updatedAtStr => DateTime.tryParse(updatedAtStr) ?? createdAt,
      _ => createdAt,
    };

    return UserChatMessage(
      id: json['id']! as int,
      sender: legacySender ?? 'user$senderId',
      createdAt: createdAt,
      updatedAt: updatedAt,
      // Receive fallback — a stored body with no link-class entity is
      // detected here, once, when the message model is made.
      content: ChatBodyMarkdown.received(json['content']! as String),
      reactions: _reactionsOf(json['reactions']),
    );
  }

  static MessageReactions? _reactionsOf(Object? json) {
    try {
      return switch (json) {
        null => null,
        final Map<String, dynamic> picture => BackendReactionsAdapter.pictureOf(
          BackendReactionsDto.fromJson(picture),
        ),
        _ => throw const FormatException('message field "reactions"'),
      };
    } on CheckedFromJsonException {
      throw const FormatException('message field "reactions"');
    }
  }

  static String _formatError(Map<String, Object?> error) {
    final slug = error['slug'];
    final message = error['message'];
    final base = slug != null ? '[$slug] $message' : '$message';
    if (slug == 'service_unavailable') {
      return '$base\nIs Supabase running?\n  supabase start\n  supabase db reset';
    }
    return base.toString();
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

/// Thrown when the demo backend is unreachable or returns an error status.
class BackendConnectionException implements Exception {
  /// Creates a new [BackendConnectionException] instance.
  BackendConnectionException(
    this.message, {
    this.slug,
    this.transient = false,
    this.retryAfter,
  });

  /// The exception for the backend's structured [error] (`slug`,
  /// `retry_after_ms`), read as [message].
  factory BackendConnectionException.fromError(
    Map<String, Object?> error,
    String message,
  ) {
    final slug = switch (error['slug']) {
      final String slug => slug,
      _ => null,
    };
    return BackendConnectionException(
      message,
      slug: slug,
      transient: _transientSlugs.contains(slug),
      retryAfter: switch (error['retry_after_ms']) {
        final int ms when ms > 0 => Duration(milliseconds: ms),
        _ => null,
      },
    );
  }

  /// The slugs the backend's errors table marks safe to retry with
  /// backoff; every other slug needs the user.
  static const Set<String> _transientSlugs = {
    'internal_error',
    'service_unavailable',
    'database_error',
    'rate_limited',
  };

  /// The error message.
  final String message;

  /// The backend's error slug, when it answered one.
  final String? slug;

  /// Whether the failure may pass on its own: no answer in time, a server
  /// error, a rate limit.
  final bool transient;

  /// The wait the backend asked for, with a rate limit.
  final Duration? retryAfter;

  @override
  String toString() => message;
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
