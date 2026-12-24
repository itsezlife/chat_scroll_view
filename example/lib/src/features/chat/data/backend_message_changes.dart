import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/features/chat/data/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_reactions_adapter.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_sync_dto.dart';
import 'package:content_model/content_model.dart';
import 'package:json_annotation/json_annotation.dart'
    show CheckedFromJsonException;

/// The demo backend's side of a catch-up: the `changes_since` Edge Function
/// read as [MessageChanges], its messages encoded for the message cache
/// with [codec].
///
/// ## Wire
///
/// Request `{chat_id, cursor?}`; answer:
///
/// | Key | Value |
/// |---|---|
/// | `changes` | a list, oldest first, of `{id, deleted: true}` or `{id, deleted: false, message: MessageJson}` |
/// | `message.reactions` | the message's reactions as the user sees them, null for none; absent for a caller the server does not know |
/// | `cursor` | the cursor to ask from next time, an opaque string |
/// | `too_far` | `true` when the server cannot list the changes (no cursor, one older than its retention, too many) |
///
/// A key of another source's chat (not `backend.<id>`) is a programming
/// error ([ArgumentError]). Not reaching the server (no connection, a
/// timeout, a transient slug) throws [MessageChangesUnreachable]; another
/// error slug throws a [BackendConnectionException]; an answer of the wrong
/// shape a [FormatException] naming the field.
final class BackendMessageChanges implements MessageChangesSource {
  /// Asks the Edge Functions through [invoke].
  const BackendMessageChanges({
    required EdgeFunctionInvoker invoke,
    Codec<IChatMessage, CachedMessage> codec = const ChatMessageCacheCodec(),
  }) : _invoke = invoke,
       _codec = codec;

  final EdgeFunctionInvoker _invoke;
  final Codec<IChatMessage, CachedMessage> _codec;

  @override
  Future<MessageChanges> changesSince(CachedChatId chat, String? cursor) async {
    final chatId =
        BackendChatDataSource.chatIdOfCache(chat) ??
        (throw ArgumentError.value(chat, 'chat', 'is not a backend chat'));
    final Map<String, dynamic> body;
    try {
      body = await _invoke('changes_since', {
        'chat_id': chatId,
        'cursor': ?cursor,
      });
    } on BackendConnectionException catch (error) {
      if (error.transient) throw MessageChangesUnreachable(error);
      rethrow;
    } on Exception catch (error) {
      // The client's own transport errors: the server was not reached.
      throw MessageChangesUnreachable(error);
    }
    if (body['error'] case final Map<String, Object?> error) {
      final failure = BackendConnectionException.fromError(
        error,
        'changes_since: ${error['slug']}',
      );
      if (failure.transient) throw MessageChangesUnreachable(failure);
      throw failure;
    }
    final next = switch (body['cursor']) {
      final String cursor when cursor.isNotEmpty => cursor,
      _ => throw const FormatException('changes_since field "cursor"'),
    };
    if (body['too_far'] == true) return MessageChanges.tooFar(cursor: next);
    return MessageChanges.since(switch (body['changes']) {
      final List<Object?> changes => [
        for (final change in changes) _change(change),
      ],
      _ => throw const FormatException('changes_since field "changes"'),
    }, cursor: next);
  }

  MessageChange _change(Object? change) => switch (change) {
    {'id': final int id, 'deleted': true} => MessageChange.delete(id),
    {
      'id': final int id,
      'deleted': false,
      'message': final Map<String, Object?> message,
    }
        when BackendChatDataSource.isTombstone(message) =>
      MessageChange.delete(id),
    {'deleted': false, 'message': final Map<String, Object?> message} =>
      MessageChange.upsert(
        _codec
            .encode(BackendChatDataSource.messageFromProtocolJson(message))
            .withReactions(_reactions(message['reactions'])),
      ),
    _ => throw const FormatException('changes_since field "changes"'),
  };

  static MessageReactions? _reactions(Object? json) {
    try {
      return switch (json) {
        null => null,
        final Map<String, dynamic> picture => BackendReactionsAdapter.pictureOf(
          BackendReactionsDto.fromJson(picture),
        ),
        _ => throw const FormatException('changes_since field "reactions"'),
      };
    } on CheckedFromJsonException {
      throw const FormatException('changes_since field "reactions"');
    }
  }
}
