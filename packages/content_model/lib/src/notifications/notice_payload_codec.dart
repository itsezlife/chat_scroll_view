import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/notifications/message_notice.dart';
import 'package:content_model/src/notifications/push_wake_up.dart';
import 'package:content_model/src/presence/user_status.dart';
import 'package:content_model/src/rich_text/rich_text.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/message_preview.dart';
import 'package:pointycastle/api.dart';
import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/block/modes/gcm.dart';
import 'package:pointycastle/digests/sha256.dart';

/// [PushWakeUp] ↔ the data a push carries for one device.
///
/// ## The data
///
/// Every value a string (a push service's data map; on iOS the top-level
/// keys beside `aps`):
///
/// ```json
/// {"v": "1", "kid": "<key id, base64>", "p": "<sealed notice, base64>"}
/// ```
///
/// `kid` is the device's 8-byte key id, as it registered it. `p` is a
/// 12-byte nonce, then the AES-256-GCM ciphertext of the notice under the
/// device's 32-byte key, then the 16-byte tag; no associated data. Base64
/// is the standard alphabet, padded. Other keys of the map are ignored.
///
/// ## The notice
///
/// UTF-8 JSON; keys are absent when null, ints are JSON numbers:
///
/// | `k` | Fields |
/// | --- | --- |
/// | `msg` | `pts`, `chat`, `chat_kind` (0 private, 1 group, 2 channel), `chat_title`, `chat_avatar`? (URL), `msg` (message id), `sender`, `sender_id`, `avatar`? (the sender's picture URL), `text`?, `media`? (`photo`, `file`), `mention`, `silent`, `date` (Unix seconds) |
/// | `read` | `pts`, `chat`, `max_id` |
/// | `del` | `pts`, `chat`, `ids` |
///
/// `chat`, `msg` and the ids are numbers on the wire; a chat id decodes to
/// its decimal string. A notice with neither `text` nor `media` had its
/// preview hidden (the chat kind's preview is off): it decodes with no
/// preview and reads as a new message; `text` may be empty for media. The
/// encoder writes the keys in the order above, as the server does, so a
/// sealing with the same nonce gives the same data; the decoder does not
/// depend on the order. A message decodes with [NoticeOrigin.push].
///
/// ## Errors
///
/// Data of another version ([UnknownNoticeVersion]: the push only says the
/// account moved, so the host asks the sync), and data for another key id,
/// that does not open under the key (tampered, or sealed for another
/// install) or holds a malformed notice ([FormatException]: the host's
/// background handler shows a bare "New message", since the push said
/// something arrived).
final class NoticePayloadCodec
    extends Codec<PushWakeUp, Map<String, Object?>> {
  /// The codec of the install whose payload key is [key] (32 bytes), named
  /// by [keyId] (8 bytes).
  ///
  /// [nonce] makes each sealing's 12-byte nonce; by default from a secure
  /// random source. A test passes a fixed one to compare with fixtures;
  /// production never does (a nonce must never repeat under one key).
  NoticePayloadCodec({
    required Uint8List key,
    required Uint8List keyId,
    Uint8List Function()? nonce,
  }) : _key = Uint8List.fromList(key),
       _keyId = Uint8List.fromList(keyId),
       _nonce = nonce ?? _randomNonce {
    if (key.length != _keyLength) {
      throw ArgumentError.value(key.length, 'key', 'must be 32 bytes');
    }
    if (keyId.length != _keyIdLength) {
      throw ArgumentError.value(keyId.length, 'keyId', 'must be 8 bytes');
    }
  }

  final Uint8List _key;
  final Uint8List _keyId;
  final Uint8List Function() _nonce;

  /// The wire's version, as the data writes it.
  static const String version = '1';

  static const int _keyLength = 32;
  static const int _keyIdLength = 8;
  static const int _nonceLength = 12;
  static const int _tagLength = 16;

  /// A key id for [key]: the first 8 bytes of its SHA-256. Any 8 bytes do;
  /// this one changes with the key, so a push sealed under an older key is
  /// told apart.
  static Uint8List keyIdOf(Uint8List key) =>
      Uint8List.sublistView(SHA256Digest().process(key), 0, _keyIdLength);

  /// A new random 32-byte payload key, made once per install.
  static Uint8List newKey() => _random(_keyLength);

  /// The key id this codec seals under and accepts.
  Uint8List get keyId => Uint8List.fromList(_keyId);

  @override
  Converter<PushWakeUp, Map<String, String>> get encoder =>
      _NoticePayloadEncoder(this);

  @override
  Converter<Map<String, Object?>, PushWakeUp> get decoder =>
      _NoticePayloadDecoder(this);

  static final Random _secure = Random.secure();

  static Uint8List _random(int length) => Uint8List.fromList([
    for (var i = 0; i < length; i++) _secure.nextInt(256),
  ]);

  static Uint8List _randomNonce() => _random(_nonceLength);

  GCMBlockCipher _cipher({required bool seal, required Uint8List nonce}) =>
      GCMBlockCipher(AESEngine())..init(
        seal,
        AEADParameters(KeyParameter(_key), _tagLength * 8, nonce, Uint8List(0)),
      );
}

/// Data of a wire version this build does not know: the push still says
/// the account moved.
final class UnknownNoticeVersion implements Exception {
  /// The [version] the data named.
  const UnknownNoticeVersion(this.version);

  /// The version the data named, or null when it named none.
  final Object? version;

  @override
  String toString() => 'UnknownNoticeVersion($version)';
}

/// The data's and the notice's keys, shared by both directions.
abstract final class _Key {
  static const String version = 'v';
  static const String keyId = 'kid';
  static const String payload = 'p';

  static const String kind = 'k';
  static const String pts = 'pts';
  static const String chat = 'chat';
  static const String chatKind = 'chat_kind';
  static const String chatTitle = 'chat_title';
  static const String chatAvatar = 'chat_avatar';
  static const String message = 'msg';
  static const String sender = 'sender';
  static const String senderId = 'sender_id';
  static const String avatar = 'avatar';
  static const String text = 'text';
  static const String media = 'media';
  static const String mention = 'mention';
  static const String silent = 'silent';
  static const String date = 'date';
  static const String maxId = 'max_id';
  static const String ids = 'ids';
}

/// The notice's kinds.
abstract final class _Kind {
  static const String message = 'msg';
  static const String read = 'read';
  static const String deleted = 'del';
}

/// [ChatKind] as the protocol numbers it.
abstract final class _ChatKindWire {
  static int of(ChatKind kind) => switch (kind) {
    ChatKind.direct => 0,
    ChatKind.group => 1,
    ChatKind.channel => 2,
  };

  static ChatKind? from(int value) => switch (value) {
    0 => ChatKind.direct,
    1 => ChatKind.group,
    2 => ChatKind.channel,
    _ => null,
  };
}

final class _NoticePayloadEncoder
    extends Converter<PushWakeUp, Map<String, String>> {
  const _NoticePayloadEncoder(this._codec);

  final NoticePayloadCodec _codec;

  @override
  Map<String, String> convert(PushWakeUp input) {
    final notice = utf8.encode(jsonEncode(_notice(input)));
    final nonce = _codec._nonce();
    if (nonce.length != NoticePayloadCodec._nonceLength) {
      throw ArgumentError.value(nonce.length, 'nonce', 'must be 12 bytes');
    }
    final sealed = _codec._cipher(seal: true, nonce: nonce).process(notice);
    return {
      _Key.version: NoticePayloadCodec.version,
      _Key.keyId: base64.encode(_codec._keyId),
      _Key.payload: base64.encode([...nonce, ...sealed]),
    };
  }

  static Map<String, Object> _notice(PushWakeUp input) => switch (input) {
    PushWakeUp$Message(:final notice, :final pts) => {
      _Key.kind: _Kind.message,
      _Key.pts: pts,
      _Key.chat: _number(notice.chat),
      _Key.chatKind: _ChatKindWire.of(notice.chatKind),
      _Key.chatTitle: notice.chatTitle,
      _Key.chatAvatar: ?notice.chatAvatarUrl,
      _Key.message: notice.messageId,
      _Key.sender: notice.sender.name,
      _Key.senderId: ?notice.sender.id,
      _Key.avatar: ?notice.sender.avatarUrl,
      ...?switch (notice.preview) {
        final preview? => {
          _Key.text: preview.text.plain,
          if (preview.kind != MessagePreviewKind.text)
            _Key.media: preview.kind.value,
        },
        null => null,
      },
      _Key.mention: notice.mention,
      _Key.silent: notice.silent,
      _Key.date: notice.date.millisecondsSinceEpoch ~/ 1000,
    },
    PushWakeUp$Read(:final chat, :final maxId, :final pts) => {
      _Key.kind: _Kind.read,
      _Key.pts: pts,
      _Key.chat: _number(chat),
      _Key.maxId: maxId,
    },
    PushWakeUp$Deleted(:final chat, :final ids, :final pts) => {
      _Key.kind: _Kind.deleted,
      _Key.pts: pts,
      _Key.chat: _number(chat),
      _Key.ids: ids,
    },
  };

  static int _number(CachedChatId chat) => switch (int.tryParse(chat)) {
    final id? => id,
    null => throw ArgumentError.value(chat, 'chat', 'is not a number'),
  };
}

final class _NoticePayloadDecoder
    extends Converter<Map<String, Object?>, PushWakeUp> {
  const _NoticePayloadDecoder(this._codec);

  final NoticePayloadCodec _codec;

  @override
  PushWakeUp convert(Map<String, Object?> input) {
    final source = '$input';
    if (input[_Key.version] != NoticePayloadCodec.version) {
      throw UnknownNoticeVersion(input[_Key.version]);
    }
    final keyId = _bytes(input, _Key.keyId, source);
    if (!_same(keyId, _codec._keyId)) {
      throw FormatException('Sealed for another key id', source);
    }
    final sealed = _bytes(input, _Key.payload, source);
    if (sealed.length <
        NoticePayloadCodec._nonceLength + NoticePayloadCodec._tagLength) {
      throw FormatException('The sealed notice is too short', source);
    }
    final nonce = Uint8List.sublistView(
      sealed,
      0,
      NoticePayloadCodec._nonceLength,
    );
    final Uint8List opened;
    try {
      opened = _codec
          ._cipher(seal: false, nonce: nonce)
          .process(
            Uint8List.sublistView(sealed, NoticePayloadCodec._nonceLength),
          );
    } on InvalidCipherTextException {
      throw FormatException('The notice does not open under the key', source);
    }
    final Object? notice;
    try {
      notice = jsonDecode(utf8.decode(opened));
    } on FormatException {
      throw FormatException('The notice is not UTF-8 JSON', source);
    }
    return switch (notice) {
      final Map<String, Object?> notice => _wakeUp(notice, source),
      _ => throw FormatException('The notice is not an object', source),
    };
  }

  static PushWakeUp _wakeUp(Map<String, Object?> notice, String source) {
    final pts = _int(notice, _Key.pts, source);
    return switch (_string(notice, _Key.kind, source)) {
      _Kind.message => PushWakeUp.message(
        _message(notice, source),
        pts: pts,
      ),
      _Kind.read => PushWakeUp.read(
        _chat(notice, source),
        maxId: _int(notice, _Key.maxId, source),
        pts: pts,
      ),
      _Kind.deleted => PushWakeUp.deleted(
        _chat(notice, source),
        ids: switch (notice[_Key.ids]) {
          final List<Object?> ids when ids.every((id) => id is int) =>
            ids.cast<int>(),
          _ => throw FormatException('Expected ${_Key.ids} of ints', source),
        },
        pts: pts,
      ),
      final kind => throw FormatException('Unknown kind "$kind"', source),
    };
  }

  static MessageNotice _message(Map<String, Object?> notice, String source) {
    final kindNumber = _int(notice, _Key.chatKind, source);
    final chatKind = switch (_ChatKindWire.from(kindNumber)) {
      final kind? => kind,
      null => throw FormatException('Unknown chat kind $kindNumber', source),
    };
    return MessageNotice(
      chat: _chat(notice, source),
      messageId: _int(notice, _Key.message, source),
      chatKind: chatKind,
      chatTitle: _string(notice, _Key.chatTitle, source),
      chatAvatarUrl: _optionalString(notice, _Key.chatAvatar, source),
      sender: NoticeSender(
        name: _string(notice, _Key.sender, source),
        id: switch (_optionalInt(notice, _Key.senderId, source)) {
          final id? => UserId(id),
          null => null,
        },
        avatarUrl: _optionalString(notice, _Key.avatar, source),
      ),
      date: DateTime.fromMillisecondsSinceEpoch(
        _int(notice, _Key.date, source) * 1000,
        isUtc: true,
      ),
      mention: _bool(notice, _Key.mention, source),
      silent: _bool(notice, _Key.silent, source),
      preview: _preview(notice, source),
      origin: NoticeOrigin.push,
    );
  }

  static MessagePreview? _preview(Map<String, Object?> notice, String source) {
    final media = _optionalString(notice, _Key.media, source);
    final text = _optionalString(notice, _Key.text, source);
    if (media == null && text == null) return null;
    return MessagePreview(
      kind: MessagePreviewKind.fromValue(media),
      text: RichText.plain(text ?? ''),
    );
  }

  static CachedChatId _chat(Map<String, Object?> notice, String source) =>
      switch (notice[_Key.chat]) {
        final int id => CachedChatId('$id'),
        final String id => CachedChatId(id),
        _ => throw FormatException('Expected a ${_Key.chat}', source),
      };

  static Uint8List _bytes(Map<String, Object?> map, String key, String source) {
    try {
      return base64.decode(_string(map, key, source));
    } on FormatException {
      throw FormatException('Expected base64 in $key', source);
    }
  }

  static String _string(Map<String, Object?> map, String key, String source) =>
      switch (map[key]) {
        final String value => value,
        _ => throw FormatException('Expected a string $key', source),
      };

  static String? _optionalString(
    Map<String, Object?> map,
    String key,
    String source,
  ) => switch (map[key]) {
    final String value => value,
    null => null,
    _ => throw FormatException('Expected a string $key', source),
  };

  static int _int(Map<String, Object?> map, String key, String source) =>
      switch (map[key]) {
        final int value => value,
        _ => throw FormatException('Expected an int $key', source),
      };

  static int? _optionalInt(
    Map<String, Object?> map,
    String key,
    String source,
  ) => switch (map[key]) {
    final int value => value,
    null => null,
    _ => throw FormatException('Expected an int $key', source),
  };

  static bool _bool(Map<String, Object?> map, String key, String source) =>
      switch (map[key]) {
        final bool value => value,
        null => false,
        _ => throw FormatException('Expected a bool $key', source),
      };

  static bool _same(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
