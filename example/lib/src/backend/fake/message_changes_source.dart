import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:content_model/content_model.dart';

/// The in-process server's side of a catch-up: what was sent, edited or
/// deleted in a chat in this run. A cursor of an earlier run is too far.
///
/// Every message is under the server's id, those too that a device numbering
/// its own rows shows at another one: its chat history leaves them out.
final class MessageChangesSource$Fake implements MessageChangesSource {
  /// The changes of [_server]'s chats, as [_rows] reads them.
  const MessageChangesSource$Fake(this._server, this._rows);

  final ChatServer$Fake _server;
  final ChatServerRows _rows;

  static const ChatMessageCacheCodec _codec = ChatMessageCacheCodec();

  @override
  Future<MessageChanges> changesSince(CachedChatId chat, String? cursor) async {
    try {
      return await _server.requests.answer(
        ChatServerRequest.messageChanges,
        () => _since(ChatId.ofAccount(chat), cursor),
      );
    } on ChatServerUnreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(MessageChangesUnreachable(error), stackTrace);
    }
  }

  Future<MessageChanges> _since(ChatId chatId, String? cursor) async {
    final head = _server.changesCursor;
    final changed = _server.changedSince(chatId, cursor);
    if (changed == null) return MessageChanges.tooFar(cursor: head);
    return MessageChanges.since([
      for (final id in changed) await _changeOf(chatId, id),
    ], cursor: head);
  }

  // The message as it is now, or its delete.
  Future<MessageChange> _changeOf(ChatId chatId, int id) async {
    if (_server.messageAt(chatId, id) case final sent?) {
      return MessageChange.upsert(
        _codec.encode(
          _rows.rowOf(sent, reactions: _server.reactionsOf(chatId, id)),
        ),
      );
    }
    return switch (await _server.messages.startingAt(chatId, id)) {
      final kept? => MessageChange.upsert(
        _codec.encode(kept).withReactions(_server.reactionsOf(chatId, id)),
      ),
      null => MessageChange.delete(id),
    };
  }
}
