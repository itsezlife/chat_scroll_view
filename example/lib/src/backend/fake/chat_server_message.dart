import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/fake/account_session.dart';
import 'package:collection/collection.dart' show DeepCollectionEquality;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// One message as the fake server stores it.
@immutable
final class DemoServerMessage {
  /// A message stored at [id].
  const DemoServerMessage({
    required this.id,
    required this.sender,
    required this.body,
    required this.sentAt,
    this.extras = const {},
    this.clientMessageId,
    this.media = const {},
    this.editedAt,
  });

  /// Its id in the chat: the server's sequential counter.
  final int id;

  /// Who sent it.
  final String sender;

  /// Who [sender] is; null for nobody known.
  UserId? get senderId => AccountSession$Fake.idOf(sender);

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
  /// without [removedItems].
  DemoServerMessage edited({
    required DateTime at,
    String? body,
    Set<String> removedItems = const {},
  }) => DemoServerMessage(
    id: id,
    sender: sender,
    body: body ?? this.body,
    sentAt: sentAt,
    extras: extras,
    clientMessageId: clientMessageId,
    media: {
      for (final MapEntry(:key, :value) in media.entries)
        if (!removedItems.contains(key)) key: value,
    },
    editedAt: at,
  );

  @override
  bool operator ==(Object other) =>
      other is DemoServerMessage &&
      other.id == id &&
      other.sender == sender &&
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
  String toString() => 'DemoServerMessage($id, $clientMessageId)';
}

/// [DemoServerMessage] to the row the fake server stores, and back.
///
/// ## Format
///
/// One JSON-compatible map, the server's stored form:
///
/// | Key | Value |
/// |---|---|
/// | `id` | [DemoServerMessage.id], an int |
/// | `sender` | [DemoServerMessage.sender], a string |
/// | `body` | [DemoServerMessage.body], a string |
/// | `sentAt` | [DemoServerMessage.sentAt], microseconds since the epoch, UTC |
/// | `extras` | [DemoServerMessage.extras], a map; left out when empty |
/// | `clientMessageId` | [DemoServerMessage.clientMessageId]; left out when null |
/// | `media` | [DemoServerMessage.media], an object of objects by item id; left out when empty |
/// | `editedAt` | [DemoServerMessage.editedAt], microseconds since the epoch, UTC; left out when null |
///
/// A row missing a field, or holding a value of the wrong type, throws a
/// [FormatException] naming the field.
final class DemoServerMessageCodec
    extends Codec<DemoServerMessage, Map<String, Object?>> {
  /// The codec.
  const DemoServerMessageCodec();

  @override
  Converter<DemoServerMessage, Map<String, Object?>> get encoder =>
      const _RowEncoder();

  @override
  Converter<Map<String, Object?>, DemoServerMessage> get decoder =>
      const _RowDecoder();
}

abstract final class _Key {
  static const String id = 'id';
  static const String sender = 'sender';
  static const String body = 'body';
  static const String sentAt = 'sentAt';
  static const String extras = 'extras';
  static const String clientMessageId = 'clientMessageId';
  static const String media = 'media';
  static const String editedAt = 'editedAt';
}

final class _RowEncoder
    extends Converter<DemoServerMessage, Map<String, Object?>> {
  const _RowEncoder();

  @override
  Map<String, Object?> convert(DemoServerMessage input) => {
    _Key.id: input.id,
    _Key.sender: input.sender,
    _Key.body: input.body,
    _Key.sentAt: input.sentAt.toUtc().microsecondsSinceEpoch,
    if (input.extras.isNotEmpty) _Key.extras: input.extras,
    _Key.clientMessageId: ?input.clientMessageId,
    if (input.media.isNotEmpty) _Key.media: input.media,
    _Key.editedAt: ?input.editedAt?.toUtc().microsecondsSinceEpoch,
  };
}

final class _RowDecoder
    extends Converter<Map<String, Object?>, DemoServerMessage> {
  const _RowDecoder();

  @override
  DemoServerMessage convert(Map<String, Object?> input) => DemoServerMessage(
    id: _read<int>(input, _Key.id),
    sender: _read<String>(input, _Key.sender),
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
