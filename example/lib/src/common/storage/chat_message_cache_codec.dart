import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:content_model/content_model.dart'
    show CachedMessage, MediaItem, MediaItemCodec, UserId;

/// A chat message ([ChatMessage$User], [ChatMessage$System]) to the row the
/// device's message cache keeps, and back.
///
/// The row's own fields carry the id, the sender, the two times, the server's
/// reactions and whether the content was opened (which change without the
/// message changing); the rest of the message is the row's body.
///
/// ## Body format
///
/// One JSON object, versioned:
///
/// | Key | Value |
/// |---|---|
/// | `v` | the format version, `3` |
/// | `kind` | `user` or `system` |
/// | `content` | the markdown body, a string |
/// | `senderId` | [ChatMessage$User.senderId], a whole number; left out when unknown |
/// | `protected` | `true` for a protected message; left out otherwise |
/// | `payload` | [ChatMessage$User.payload], an object; left out when empty |
/// | `media` | [ChatMessage$User.media], a list of objects in [MediaItemCodec]'s form (ids, kinds, sizes, durations, file names and sizes, the small preview); left out when empty |
///
/// ## Versions
///
/// | `v` | Change |
/// |---|---|
/// | 1 | the first form; no media (a message with media was not cached) |
/// | 2 | `media` |
/// | 3 | `senderId` |
///
/// Writes the current version and reads every earlier one: a row a build
/// before media wrote still serves its span, and one from before the
/// sender's id is nobody known's until the server freshens it. A body of an unknown version,
/// missing a field or holding a value of the wrong type throws a
/// [FormatException] naming the field; the cache then sends its span to
/// the server again.
final class ChatMessageCacheCodec extends Codec<IChatMessage, CachedMessage> {
  /// The codec.
  const ChatMessageCacheCodec();

  /// The body format [ChatMessageCacheCodec] writes.
  static const int version = 3;

  /// The first body format, without media; still read.
  static const int _v1 = 1;

  /// The format without the sender's id; still read.
  static const int _v2 = 2;

  @override
  Converter<IChatMessage, CachedMessage> get encoder => const _Encoder();

  @override
  Converter<CachedMessage, IChatMessage> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String version = 'v';
  static const String kind = 'kind';
  static const String content = 'content';
  static const String senderId = 'senderId';
  static const String protected = 'protected';
  static const String payload = 'payload';
  static const String media = 'media';
}

const MediaItemCodec _$media = MediaItemCodec();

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
    reactions: switch (input) {
      ChatMessage$User(:final reactions) => reactions,
      _ => null,
    },
    contentOpened: switch (input) {
      ChatMessage$User(:final contentOpened) => contentOpened,
      _ => false,
    },
    contentOpenedAt: switch (input) {
      ChatMessage$User(:final contentOpenedAt) => contentOpenedAt,
      _ => null,
    },
    body: jsonEncode(switch (input) {
      ChatMessage$User(
        :final content,
        :final senderId,
        :final isProtected,
        :final payload,
        :final media,
      ) =>
        {
          _Key.version: ChatMessageCacheCodec.version,
          _Key.kind: _Kind.user,
          _Key.content: content,
          if (senderId != null) _Key.senderId: senderId.value,
          if (isProtected) _Key.protected: true,
          if (payload.isNotEmpty) _Key.payload: payload,
          if (media.isNotEmpty)
            _Key.media: [for (final item in media) _$media.encode(item)],
        },
      ChatMessage$System(:final content) => {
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

  static List<MediaItem> _media(Object? value) => switch (value) {
    null => const [],
    final List<Object?> items => [
      for (final item in items)
        switch (item) {
          final Map<String, Object?> map => _$media.decode(map),
          _ => throw const FormatException(
            'Cached message field "${_Key.media}" holds a non-object',
          ),
        },
    ],
    _ => throw const FormatException(
      'Cached message field "${_Key.media}" is not a list',
    ),
  };

  static Map<String, Object?> _bodyOf(CachedMessage row) => switch (jsonDecode(
    row.body,
  )) {
    final Map<String, Object?> body => body,
    _ => throw const FormatException('Cached message body is not an object'),
  };

  static UserId? _senderId(Map<String, Object?> body) =>
      switch (body[_Key.senderId]) {
        null => null,
        final int id => UserId(id),
        _ => throw const FormatException(
          'Cached message field "${_Key.senderId}" is not a whole number',
        ),
      };

  @override
  IChatMessage convert(CachedMessage input) {
    final body = _bodyOf(input);
    final version = switch (body[_Key.version]) {
      final int v when v == ChatMessageCacheCodec._v1 => v,
      final int v when v == ChatMessageCacheCodec._v2 => v,
      final int v when v == ChatMessageCacheCodec.version => v,
      null => throw const FormatException(
        'Cached message field "${_Key.version}" is missing',
      ),
      final version => throw FormatException(
        'Cached message field "${_Key.version}" is unknown: $version',
      ),
    };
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
      _Kind.user => ChatMessage$User(
        id: input.id,
        sender: input.sender,
        createdAt: input.createdAt,
        updatedAt: input.updatedAt,
        content: content,
        senderId: _senderId(body),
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
        media: version == ChatMessageCacheCodec._v1
            ? const []
            : _media(body[_Key.media]),
        reactions: input.reactions,
        contentOpened: input.contentOpened,
        contentOpenedAt: input.contentOpenedAt,
      ),
      _Kind.system => ChatMessage$System(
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
