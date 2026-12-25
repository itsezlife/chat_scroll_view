import 'dart:convert';

import 'package:chat_outbox/chat_outbox.dart' as outbox show ChatId;
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_seeds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/backend/fake/message_changes_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, CachedMessage, MessageChangesSource;

/// The in-process server's messages: the history each chat starts with
/// ([ChatSeeds]) as the user's deletes and edits left it, and what was sent or
/// posted into the chat where the rows are numbered by the server.
///
/// The rows the open waits on (the window it opens at and the viewport's
/// first read) are answered at once and parsed in place; a page after them
/// takes [pageLatency], as a server's would, and is parsed off the UI thread.
/// It answers with the network cut too: the history ships with the app.
final class ChatHistoryRemote$Fake implements ChatHistoryRemote {
  /// The messages of [_server]'s chats over [_seeds], as [_rows] reads them.
  ///
  /// [withSent] says the messages sent into a chat are among them, for rows
  /// that sit at the server's ids; without it they are the outbox's to place
  /// ([OutboxHistory$Fake]).
  ChatHistoryRemote$Fake(
    this._server,
    this._rows,
    this._seeds, {
    this.withSent = false,
    this.pageLatency = const Duration(milliseconds: 120),
  });

  final ChatServer$Fake _server;
  final ChatServerRows _rows;
  final ChatSeeds _seeds;

  /// Whether what was sent into a chat is among its messages.
  final bool withSent;

  /// How long a page takes that no open waits on.
  final Duration pageLatency;

  // How many reads of an open are still answered at once, by chat.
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
    if (opens != null) {
      _$opening[chatId] = opens - 1;
    } else if (!scan && pageLatency > Duration.zero) {
      await Future<void>.delayed(pageLatency);
    }
    final seed = await _seeds.of(chatId);
    final shipped = await seed.read(fromId, toId, inPlace: opens != null);
    final changes = _changesOf(chatId);
    final ends = _endsOf(chatId, seed);
    return ChatHistorySpan(
      [
        for (final message in shipped)
          ?_reacted(chatId, changes.apply(message)),
        for (final message in _sentTo(chatId))
          if (message.id >= fromId && message.id <= toId)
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

  // The log keeps the server's stored form, a history the app's own; only the
  // first names its id in the body.
  @override
  IChatMessage rowOf(CachedMessage row) => switch (jsonDecode(row.body)) {
    final Map<String, Object?> stored when stored.containsKey('id') =>
      _rows.rowOf(
        const ChatServerMessageCodec().decode(stored),
        reactions: row.reactions,
      ),
    _ => const ChatMessageCacheCodec().decode(row),
  };

  /// Also the start of an open: the reads right after it are the open's.
  @override
  Future<ChatHistoryEnds> ends(CachedChatId chat) async {
    final chatId = ChatId.ofAccount(chat);
    _$opening[chatId] = _readsOfOpen;
    final ends = _endsOf(chatId, await _seeds.of(chatId));
    return ChatHistoryEnds(newestId: ends?.newest, oldestId: ends?.oldest);
  }

  // The account's chat list carries them.
  @override
  bool get keepsReadMarks => false;

  @override
  Future<int?> readMark(CachedChatId chat) async => null;

  @override
  MessageChangesSource get changes =>
      MessageChangesSource$Fake(_server, _rows, _seeds);

  // A shipped message with the reactions the server holds of it.
  IChatMessage? _reacted(ChatId chatId, IChatMessage? message) =>
      switch (message) {
        final ChatMessage$User message => message.withReactions(
          _server.reactionsOf(chatId, message.id),
        ),
        _ => message,
      };

  HistoryChanges _changesOf(ChatId chatId) => _server.isOpen(chatId)
      ? _server.historyChanges(chatId)
      : HistoryChanges();

  List<ChatServerMessage> _sentTo(ChatId chatId) =>
      withSent ? _server.history(chatId) : const [];

  // The first and the last message kept; null for an empty chat.
  ({int oldest, int newest})? _endsOf(ChatId chatId, ChatSeed seed) {
    final kept = _changesOf(chatId).keptSpan(0, seed.count - 1);
    final sent = _sentTo(chatId);
    return switch ((kept, sent)) {
      (final kept, []) => kept,
      (final kept, [final first, ...]) => (
        oldest: kept?.oldest ?? first.id,
        newest: sent.last.id,
      ),
    };
  }
}

/// The same messages as a chat's binding asks for them, for rows the device
/// numbers itself.
final class OutboxHistory$Fake implements OutboxHistory {
  /// The messages the server stores, as the rows read them.
  const OutboxHistory$Fake(this._server, this._rows);

  final ChatServer$Fake _server;
  final ChatServerRows _rows;

  @override
  Future<List<OutboxStoredMessage>> messagesOf(outbox.ChatId chatId) async => [
    for (final message in _server.history(ChatId.ofOutbox(chatId)))
      _storedOf(ChatId.ofOutbox(chatId), message),
  ];

  @override
  Future<List<OutboxStoredMessage>> messagesAt(
    outbox.ChatId chatId,
    Set<int> serverIds,
  ) async => [
    for (final message in _server.history(ChatId.ofOutbox(chatId)))
      if (serverIds.contains(message.id))
        _storedOf(ChatId.ofOutbox(chatId), message),
  ];

  OutboxStoredMessage _storedOf(ChatId chatId, ChatServerMessage message) =>
      _rows.storedOf(
        message,
        reactions: _server.reactionsOf(chatId, message.id),
      );
}
