import 'package:chat_outbox/chat_outbox.dart' as outbox show ChatId;
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/message_changes_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, CachedMessage, MessageChangesSource;

/// The in-process server's messages ([ChatServerHistory]): the history each
/// chat starts with as the user's deletes and edits left it, and what was sent
/// or posted into the chat where the rows are numbered by the server.
///
/// Every read is a request like any other ([ChatServerRequests]): the device's
/// copy is what shows a chat the server cannot be asked for. The rows an open
/// waits on (the window it opens at and the viewport's first read) are parsed
/// in place, a page after them off the UI thread.
final class ChatHistoryRemote$Fake implements ChatHistoryRemote {
  /// The messages of [_server]'s chats, as [_rows] reads them.
  ///
  /// [withSent] says the messages sent into a chat are among them, for rows
  /// that sit at the server's ids; without it they are the outbox's to place
  /// ([OutboxHistory$Fake]).
  ChatHistoryRemote$Fake(this._server, this._rows, {this.withSent = false});

  final ChatServer$Fake _server;
  final ChatServerRows _rows;

  /// Whether what was sent into a chat is among its messages.
  final bool withSent;

  // How many reads of an open are still parsed in place, by chat.
  final Map<ChatId, int> _$opening = {};

  static const int _readsOfOpen = 2;

  @override
  Future<ChatHistorySpan> span(
    CachedChatId chat, {
    required int fromId,
    required int toId,
    bool scan = false,
  }) async {
    final chatId = ChatId.ofAccount(chat);
    final opens = switch (_$opening[chatId]) {
      final left? when left > 0 && !scan => left,
      _ => null,
    };
    if (opens != null) _$opening[chatId] = opens - 1;
    final (:starting, :sent, :ends) = await _reach(
      _server.messages.span(
        chatId,
        fromId: fromId,
        toId: toId,
        withSent: withSent,
        inPlace: opens != null,
      ),
    );
    return ChatHistorySpan(
      [
        ...starting,
        for (final message in sent)
          _rows.rowOf(
            message,
            reactions: _server.reactionsOf(chatId, message.id),
          ),
      ],
      oldestId: ends?.oldest,
      newestId: ends?.newest,
      hasOlder: ends != null && ends.oldest < fromId,
      hasNewer: ends != null && ends.newest > toId,
    );
  }

  // The log's rows keep the server's stored form, a history's the app's own.
  @override
  IChatMessage rowOf(CachedMessage row) =>
      switch (_server.bodies.tryDecode(row.body)) {
        final stored? => _rows.rowOf(stored, reactions: row.reactions),
        null => const ChatMessageCacheCodec().decode(row),
      };

  /// Also the start of an open: the reads right after it are the open's.
  @override
  Future<ChatHistoryEnds> ends(CachedChatId chat) async {
    final chatId = ChatId.ofAccount(chat);
    _$opening[chatId] = _readsOfOpen;
    final ends = await _reach(
      _server.messages.ends(chatId, withSent: withSent),
    );
    return ChatHistoryEnds(newestId: ends?.newest, oldestId: ends?.oldest);
  }

  // The account's chat list carries them.
  @override
  bool get keepsReadMarks => false;

  @override
  Future<int?> readMark(CachedChatId chat) async => null;

  @override
  MessageChangesSource get changes => MessageChangesSource$Fake(_server, _rows);

  static Future<T> _reach<T>(Future<T> call) async {
    try {
      return await call;
    } on ChatServerUnreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(ChatHistoryUnreachable(error), stackTrace);
    }
  }
}

/// What was sent into the chats, for rows the device numbers itself: the
/// device's own copy, which outlives a server that cannot be reached. It is
/// read from the server's records, which this process keeps for both.
final class OutboxHistory$Fake implements OutboxHistory {
  /// The messages the server stores, as the rows read them.
  const OutboxHistory$Fake(this._server, this._rows);

  final ChatServer$Fake _server;
  final ChatServerRows _rows;

  @override
  Future<List<OutboxStoredMessage>> messagesOf(outbox.ChatId chatId) =>
      _sentTo(ChatId.ofOutbox(chatId));

  @override
  Future<List<OutboxStoredMessage>> messagesAt(
    outbox.ChatId chatId,
    Set<int> serverIds,
  ) => _sentTo(ChatId.ofOutbox(chatId), ids: serverIds);

  Future<List<OutboxStoredMessage>> _sentTo(
    ChatId chatId, {
    Set<int>? ids,
  }) async => [
    for (final message in _server.messages.sent(chatId, ids: ids))
      _storedOf(chatId, message),
  ];

  OutboxStoredMessage _storedOf(ChatId chatId, ChatServerMessage message) =>
      _rows.storedOf(
        message,
        reactions: _server.reactionsOf(chatId, message.id),
      );
}
