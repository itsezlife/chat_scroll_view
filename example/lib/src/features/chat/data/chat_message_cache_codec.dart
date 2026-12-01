import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:content_model/content_model.dart' show CachedMessage;

/// A chat message ([UserChatMessage], [SystemChatMessage]) to the row the
/// device's message cache keeps, and back.
///
/// The row's own fields carry the id, the sender and the two times; the
/// rest of the message is the row's body.
///
/// ## Body format
///
/// One JSON object, versioned:
///
/// | Key | Value |
/// |---|---|
/// | `v` | the format version, `1` |
/// | `kind` | `user` or `system` |
/// | `content` | the markdown body, a string |
/// | `protected` | `true` for a protected message; left out otherwise |
/// | `payload` | [UserChatMessage.payload], an object; left out when empty |
///
/// A message with media is not encoded (an [UnsupportedError]): the cache
/// serves the backend chat, whose messages carry none yet, and a media item
/// has no stored form of its own. The source then leaves the span it was in
/// to the server.
///
/// A body of another version, missing a field or holding a value of the
/// wrong type throws a [FormatException] naming the field; the cache then
/// sends its span to the server again.
final class ChatMessageCacheCodec extends Codec<IChatMessage, CachedMessage> {
  /// The codec.
  const ChatMessageCacheCodec();

  /// The body format [ChatMessageCacheCodec] writes.
  static const int version = 1;

  @override
  Converter<IChatMessage, CachedMessage> get encoder => const _Encoder();

  @override
  Converter<CachedMessage, IChatMessage> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String version = 'v';
  static const String kind = 'kind';
  static const String content = 'content';
  static const String protected = 'protected';
  static const String payload = 'payload';
}

abstract final class _Kind {
  static const String user = 'user';
  static const String system = 'system';
}

final class _Encoder extends Converter<IChatMessage, CachedMessage> {
  const _Encoder();

  @override
  CachedMessage convert(IChatMessage input) => CachedMessage(
    id: input.id,
    sender: input.sender,
    createdAt: input.createdAt,
    updatedAt: input.updatedAt,
    body: jsonEncode(switch (input) {
      UserChatMessage(:final media) when media.isNotEmpty =>
        throw UnsupportedError('A message with media is not cached'),
      UserChatMessage(:final content, :final isProtected, :final payload) => {
        _Key.version: ChatMessageCacheCodec.version,
        _Key.kind: _Kind.user,
        _Key.content: content,
        if (isProtected) _Key.protected: true,
        if (payload.isNotEmpty) _Key.payload: payload,
      },
      SystemChatMessage(:final content) => {
        _Key.version: ChatMessageCacheCodec.version,
        _Key.kind: _Kind.system,
        _Key.content: content,
      },
      _ => throw UnsupportedError(
        'A ${input.runtimeType} is not a chat message the cache keeps',
      ),
    }),
  );
}

final class _Decoder extends Converter<CachedMessage, IChatMessage> {
  const _Decoder();

  @override
  IChatMessage convert(CachedMessage input) {
    final body = switch (jsonDecode(input.body)) {
      final Map<String, Object?> body => body,
      _ => throw const FormatException('Cached message body is not an object'),
    };
    switch (body[_Key.version]) {
      case ChatMessageCacheCodec.version:
        break;
      case null:
        throw const FormatException(
          'Cached message field "${_Key.version}" is missing',
        );
      case final version:
        throw FormatException(
          'Cached message field "${_Key.version}" is unknown: $version',
        );
    }
    final content = switch (body[_Key.content]) {
      final String content => content,
      null => throw const FormatException(
        'Cached message field "${_Key.content}" is missing',
      ),
      _ => throw const FormatException(
        'Cached message field "${_Key.content}" is not a string',
      ),
    };
    return switch (body[_Key.kind]) {
      _Kind.user => UserChatMessage(
        id: input.id,
        sender: input.sender,
        createdAt: input.createdAt,
        updatedAt: input.updatedAt,
        content: content,
        isProtected: switch (body[_Key.protected]) {
          null => false,
          final bool protected => protected,
          _ => throw const FormatException(
            'Cached message field "${_Key.protected}" is not a bool',
          ),
        },
        payload: switch (body[_Key.payload]) {
          null => const {},
          final Map<String, Object?> payload => payload,
          _ => throw const FormatException(
            'Cached message field "${_Key.payload}" is not an object',
          ),
        },
      ),
      _Kind.system => SystemChatMessage(
        id: input.id,
        sender: input.sender,
        createdAt: input.createdAt,
        updatedAt: input.updatedAt,
        content: content,
      ),
      null => throw const FormatException(
        'Cached message field "${_Key.kind}" is missing',
      ),
      final kind => throw FormatException(
        'Cached message field "${_Key.kind}" is unknown: $kind',
      ),
    };
  }
}
