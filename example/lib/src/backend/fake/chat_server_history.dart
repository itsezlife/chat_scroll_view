import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_seeds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';

/// Where a chat of the in-process server begins and ends; null for an empty
/// one.
typedef ChatServerEnds = ({int oldest, int newest})?;

/// The messages of the in-process server's chats: the history each starts with
/// as the user's deletes and edits left it, what was sent or posted into it,
/// and the handlers that read them. Each request goes the way of every other
/// one ([ChatServerRequests]).
final class ChatServerHistory {
  /// The histories of [_server]'s chats, which start with [_starting].
  const ChatServerHistory(this._server, this._starting);

  final ChatServer$Fake _server;
  final ChatSeeds _starting;

  /// The messages of [chatId] from [fromId] to [toId], both included, and
  /// where the chat ends; those of the starting history parsed at once where
  /// [inPlace], else off the UI thread. What was sent into the chat is among
  /// them where [withSent] says so.
  Future<
    ({
      List<IChatMessage> starting,
      List<ChatServerMessage> sent,
      ChatServerEnds ends,
    })
  >
  span(
    ChatId chatId, {
    required int fromId,
    required int toId,
    required bool withSent,
    bool inPlace = false,
  }) => _server.requests.answer(ChatServerRequest.history, () async {
    final seed = await _starting.of(chatId);
    final read = await seed.read(fromId, toId, inPlace: inPlace);
    final changes = _changesOf(chatId);
    return (
      starting: [
        for (final message in read) ?_marked(chatId, changes.apply(message)),
      ],
      sent: [
        for (final message in _sentTo(chatId, withSent: withSent))
          if (message.id >= fromId && message.id <= toId) message,
      ],
      ends: _endsOf(chatId, seed, withSent: withSent),
    );
  });

  /// Where [chatId] begins and ends.
  Future<ChatServerEnds> ends(ChatId chatId, {required bool withSent}) =>
      _server.requests.answer(
        ChatServerRequest.historyEnds,
        () async =>
            _endsOf(chatId, await _starting.of(chatId), withSent: withSent),
      );

  /// What was sent or posted into [chatId], oldest first; the messages of
  /// [ids] alone where given. No request: a device that numbers its own rows
  /// holds what it sent, and this process holds it for the device.
  List<ChatServerMessage> sent(ChatId chatId, {Set<int>? ids}) => [
    for (final message in _server.history(chatId))
      if (ids?.contains(message.id) ?? true) message,
  ];

  /// The message [id] of the history [chatId] starts with, as it is now; null
  /// for one deleted, or not of it. For the server's own use.
  Future<IChatMessage?> startingAt(ChatId chatId, int id) async =>
      switch (await (await _starting.of(chatId)).read(id, id)) {
        [final message] => _marked(chatId, _changesOf(chatId).apply(message)),
        _ => null,
      };

  /// How many messages [chatId] starts with, and the last of them, as the chat
  /// list shows it. For the server's own use.
  Future<({int count, IChatMessage? newest})> listed(ChatId chatId) async =>
      switch (await _starting.listedOf(chatId)) {
        ChatSeed(:final count, :final newest) => (count: count, newest: newest),
      };

  /// How many messages [chatId] opens with. For the server's own use.
  Future<int> startingCount(ChatId chatId) async =>
      (await _starting.of(chatId)).count;

  // A message of the starting history with what the server keeps of it. The
  // user's own there were heard and seen, as they were read, before the server
  // began.
  IChatMessage? _marked(ChatId chatId, IChatMessage? message) =>
      switch (message) {
        final ChatMessage$User message => switch (_server.marksOf(
          chatId,
          message.id,
        )) {
          (:final reactions, :final contentOpened, :final contentOpenedAt)
              when contentOpened || message.isFrom(_server.self.id) =>
            message
                .withReactions(reactions)
                .withContentOpened(at: contentOpenedAt),
          (:final reactions, contentOpened: _, contentOpenedAt: _) =>
            message.withReactions(reactions),
        },
        _ => message,
      };

  HistoryChanges _changesOf(ChatId chatId) => _server.isOpen(chatId)
      ? _server.historyChanges(chatId)
      : HistoryChanges();

  List<ChatServerMessage> _sentTo(ChatId chatId, {required bool withSent}) =>
      withSent ? _server.history(chatId) : const [];

  // The first and the last message kept.
  ChatServerEnds _endsOf(
    ChatId chatId,
    ChatSeed seed, {
    required bool withSent,
  }) {
    final kept = _changesOf(chatId).keptSpan(0, seed.count - 1);
    final sent = _sentTo(chatId, withSent: withSent);
    return switch ((kept, sent)) {
      (final kept, []) => kept,
      (final kept, [final first, ...]) => (
        oldest: kept?.oldest ?? first.id,
        newest: sent.last.id,
      ),
    };
  }
}
