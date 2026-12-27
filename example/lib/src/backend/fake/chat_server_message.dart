import 'dart:convert';

import 'package:collection/collection.dart' show DeepCollectionEquality;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// One message as the fake server stores it.
@immutable
final class ChatServerMessage {
  /// A message stored at [id].
  const ChatServerMessage({
    required this.id,
    required this.sender,
    required this.body,
    required this.sentAt,
    this.senderId,
    this.extras = const {},
    this.clientMessageId,
    this.media = const {},
    this.editedAt,
  });

  /// Its id in the chat: the server's sequential counter.
  final int id;

  /// The name it shows its sender by.
  final String sender;

  /// Who sent it; null for nobody known.
  final UserId? senderId;

  /// The markdown body.
  final String body;

  /// The message's other fields (link preview, `invertMedia`).
  final Map<String, Object?> extras;

  /// The author's client message id, for a message a client sent; null for
  /// one the server made (a peer's, in the demo).
  final String? clientMessageId;

  /// When the server stored it.
  final DateTime sentAt;

  /// The media the client attached, by item id, each in the client's own
  /// form: the server keeps it with the message and hands it back, and
  /// never reads it. Empty for a message without media.
  final Map<String, Map<String, Object?>> media;

  /// When it was last edited; null for a message never edited.
  final DateTime? editedAt;

  /// This message edited at [at]: its body [body] when given, its media
  /// without [removedItems], each of [media] in the place of the item of its
  /// id, or at the end.
  ChatServerMessage edited({
    required DateTime at,
    String? body,
    Set<String> removedItems = const {},
    Map<String, Map<String, Object?>> media = const {},
  }) => ChatServerMessage(
    id: id,
    sender: sender,
    senderId: senderId,
    body: body ?? this.body,
    sentAt: sentAt,
    extras: extras,
    clientMessageId: clientMessageId,
    media: {
      for (final MapEntry(:key, :value) in this.media.entries)
        if (!removedItems.contains(key)) key: value,
      ...media,
    },
    editedAt: at,
  );

  /// This message stored at [id].
  ChatServerMessage at(int id) => ChatServerMessage(
    id: id,
    sender: sender,
    senderId: senderId,
    body: body,
    sentAt: sentAt,
    extras: extras,
    clientMessageId: clientMessageId,
    media: media,
    editedAt: editedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is ChatServerMessage &&
      other.id == id &&
      other.sender == sender &&
      other.senderId == senderId &&
      other.body == body &&
      other.clientMessageId == clientMessageId &&
      other.sentAt == sentAt &&
      other.editedAt == editedAt &&
      _$extrasEquality.equals(other.extras, extras) &&
      _$extrasEquality.equals(other.media, media);

  @override
  int get hashCode => Object.hash(
    id,
    sender,
    senderId,
    body,
    clientMessageId,
    sentAt,
    editedAt,
    _$extrasEquality.hash(extras),
    _$extrasEquality.hash(media),
  );

  // The extras and the media are JSON values: nested maps and lists compare by value,
  // whatever order their keys were written in.
  static const DeepCollectionEquality _$extrasEquality =
      DeepCollectionEquality();

  // The body is user content: it stays out of logs.
  @override
  String toString() => 'ChatServerMessage($id, $clientMessageId)';
}

/// [ChatServerMessage] to the row the fake server stores, and back.
///
/// ## Format
///
/// One JSON-compatible map, the server's stored form:
///
/// | Key | Value |
/// |---|---|
/// | `id` | [ChatServerMessage.id], an int |
/// | `sender` | [ChatServerMessage.sender], a string |
/// | `senderId` | [ChatServerMessage.senderId], an int; left out when null |
/// | `body` | [ChatServerMessage.body], a string |
/// | `sentAt` | [ChatServerMessage.sentAt], microseconds since the epoch, UTC |
/// | `extras` | [ChatServerMessage.extras], a map; left out when empty |
/// | `clientMessageId` | [ChatServerMessage.clientMessageId]; left out when null |
/// | `media` | [ChatServerMessage.media], an object of objects by item id; left out when empty |
/// | `editedAt` | [ChatServerMessage.editedAt], microseconds since the epoch, UTC; left out when null |
///
/// A row an earlier build stored has no `senderId`: its sender is found by the
/// name, among [legacySenders] alone.
///
/// A row missing a field, or holding a value of the wrong type, throws a
/// [FormatException] naming the field.
final class ChatServerMessageCodec extends Codec<ChatServerMessage, Object?> {
  /// The codec; [legacySenders] says who wrote the rows stored without their
  /// sender's id.
  const ChatServerMessageCodec({this.legacySenders = const {}});

  /// Who a row without a sender's id is from, by the name it shows.
  final Map<String, UserId> legacySenders;

  @override
  Converter<ChatServerMessage, Object?> get encoder => const _RowEncoder();

  @override
  Converter<Object?, ChatServerMessage> get decoder =>
      _RowDecoder(legacySenders);
}

abstract final class _Key {
  static const String id = 'id';
  static const String sender = 'sender';
  static const String senderId = 'senderId';
  static const String body = 'body';
  static const String sentAt = 'sentAt';
  static const String extras = 'extras';
  static const String clientMessageId = 'clientMessageId';
  static const String media = 'media';
  static const String editedAt = 'editedAt';
}

final class _RowEncoder extends Converter<ChatServerMessage, Object?> {
  const _RowEncoder();

  @override
  Map<String, Object?> convert(ChatServerMessage input) => {
    _Key.id: input.id,
    _Key.sender: input.sender,
    _Key.senderId: ?input.senderId?.value,
    _Key.body: input.body,
    _Key.sentAt: input.sentAt.toUtc().microsecondsSinceEpoch,
    if (input.extras.isNotEmpty) _Key.extras: input.extras,
    _Key.clientMessageId: ?input.clientMessageId,
    if (input.media.isNotEmpty) _Key.media: input.media,
    _Key.editedAt: ?input.editedAt?.toUtc().microsecondsSinceEpoch,
  };
}

final class _RowDecoder extends Converter<Object?, ChatServerMessage> {
  const _RowDecoder(this.legacySenders);

  final Map<String, UserId> legacySenders;

  @override
  ChatServerMessage convert(Object? input) => switch (input) {
    final Map<String, Object?> row => _message(row),
    _ => throw const FormatException('A stored message is not an object'),
  };

  ChatServerMessage _message(Map<String, Object?> input) => ChatServerMessage(
    id: _read<int>(input, _Key.id),
    sender: _read<String>(input, _Key.sender),
    senderId: switch (input[_Key.senderId]) {
      final int id => UserId(id),
      // Stored before the rows had the id.
      null => legacySenders[input[_Key.sender]],
      _ => throw const FormatException(
        'Stored message field "${_Key.senderId}" is not an int',
      ),
    },
    body: _read<String>(input, _Key.body),
    sentAt: DateTime.fromMicrosecondsSinceEpoch(
      _read<int>(input, _Key.sentAt),
      isUtc: true,
    ),
    extras: switch (input[_Key.extras]) {
      null => const {},
      final Map<String, Object?> extras => extras,
      _ => throw const FormatException(
        'Stored message field "${_Key.extras}" is not a map',
      ),
    },
    clientMessageId: switch (input[_Key.clientMessageId]) {
      null => null,
      final String id => id,
      _ => throw const FormatException(
        'Stored message field "${_Key.clientMessageId}" is not a string',
      ),
    },
    media: switch (input[_Key.media]) {
      null => const {},
      final Map<String, Object?> media => {
        for (final MapEntry(:key, :value) in media.entries)
          key: switch (value) {
            final Map<String, Object?> item => item,
            _ => throw FormatException(
              'Stored message field "${_Key.media}" item $key is not a map',
            ),
          },
      },
      _ => throw const FormatException(
        'Stored message field "${_Key.media}" is not a map',
      ),
    },
    editedAt: switch (input[_Key.editedAt]) {
      null => null,
      final int micros => DateTime.fromMicrosecondsSinceEpoch(
        micros,
        isUtc: true,
      ),
      _ => throw const FormatException(
        'Stored message field "${_Key.editedAt}" is not an int',
      ),
    },
  );

  static T _read<T>(Map<String, Object?> map, String key) => switch (map[key]) {
    final T value => value,
    null => throw FormatException('Stored message field "$key" is missing'),
    _ => throw FormatException('Stored message field "$key" is not a $T'),
  };
}

/// The body of a cached row the account's update log carries: a
/// [ChatServerMessage] as JSON text.
final class ChatServerBody {
  /// The bodies of the messages [_messages] reads and writes.
  ChatServerBody([this._messages = const ChatServerMessageCodec()]);

  final ChatServerMessageCodec _messages;

  /// A message ↔ its row's body.
  late final Codec<ChatServerMessage, String> codec = _messages.fuse(json);

  /// The message [body] holds; null for a body in the app's own form
  /// (`ChatMessageCacheCodec`), which does not name the message's id. Text
  /// that is no JSON, or an object of this form with a bad field, throws a
  /// [FormatException].
  ///
  /// The two steps of [codec] apart: a device's rows are of both forms, and
  /// only the decoded object tells which. [codec] alone would tell them apart
  /// by failing, or read the text twice.
  ChatServerMessage? tryDecode(String body) => switch (json.decode(body)) {
    final Map<String, Object?> stored when stored.containsKey(_Key.id) =>
      _messages.decode(stored),
    _ => null,
  };
}
