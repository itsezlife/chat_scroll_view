import 'dart:convert';

import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:content_model/content_model.dart';

/// Where a chat's held rows sit, kept across a restart in the host's
/// [KeyValueStore], so a failed message comes back where it was (ADR 048
/// amendment "failed messages stay in place").
///
/// Only a strategy over the host's own ids holds rows (`LocalIds`); the
/// outbox writes a chat's held positions each time they change and reads
/// them once, when `pendingFor` restores the chat. It is no second truth
/// about the messages: the publish jobs say which messages there are and
/// what state they are in; this says only which local id a held one had.
/// A position whose message the jobs no longer hold is ignored.
///
/// One value per chat, under [namespace], written as
/// [OutgoingPositionsCodec] describes.
final class OutgoingPositionStore {
  /// The positions kept in [store].
  const OutgoingPositionStore(this._store);

  final KeyValueStore _store;

  /// The store namespace the positions live under.
  static const String namespace = 'chat_outbox.positions';

  /// The schema version of a written value.
  static const int version = 1;

  /// The held positions of [chatId] as last written; empty when none were,
  /// or when the value is of another version or does not decode.
  Future<Map<ClientMessageId, int>> read(ChatId chatId) async {
    final stored = await _store.read(namespace, _keyOf(chatId));
    if (stored == null || stored.version != version) return const {};
    try {
      return const OutgoingPositionsCodec().decode(stored.value);
    } on FormatException {
      return const {};
    }
  }

  /// Keeps [held] as [chatId]'s held positions; none removes the value.
  Future<void> write(ChatId chatId, Map<ClientMessageId, int> held) =>
      held.isEmpty
      ? _store.remove(namespace, _keyOf(chatId))
      : _store.write(
          namespace,
          _keyOf(chatId),
          StoredValue(
            const OutgoingPositionsCodec().encode(held),
            version: version,
          ),
        );

  // A chat id may hold any character; a store key only letters, digits,
  // `_`, `.` and `-`: the id's UTF-8 bytes in hex.
  static String _keyOf(ChatId chatId) => [
    for (final byte in utf8.encode(chatId))
      byte.toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// A chat's held positions ↔ the text an [OutgoingPositionStore] keeps.
///
/// ## Format
///
/// A JSON object with one key, `held`: a list of objects, each with
/// `clientMessageId` (a non-empty string) and `position` (an integer, the
/// row's local id), in ascending position.
///
/// ```json
/// {"held": [{"clientMessageId": "a1", "position": 101}]}
/// ```
///
/// Decoding throws a [FormatException] naming the field for text that is
/// not that shape: not JSON, no `held` list, an entry that is not an
/// object, a missing or mistyped field, or a client message id given twice.
final class OutgoingPositionsCodec
    extends Codec<Map<ClientMessageId, int>, String> {
  /// The codec.
  const OutgoingPositionsCodec();

  @override
  Converter<Map<ClientMessageId, int>, String> get encoder =>
      const _PositionsEncoder();

  @override
  Converter<String, Map<ClientMessageId, int>> get decoder =>
      const _PositionsDecoder();
}

abstract final class _Key {
  static const String held = 'held';
  static const String clientMessageId = 'clientMessageId';
  static const String position = 'position';
}

final class _PositionsEncoder
    extends Converter<Map<ClientMessageId, int>, String> {
  const _PositionsEncoder();

  @override
  String convert(Map<ClientMessageId, int> input) {
    final entries = input.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return jsonEncode({
      _Key.held: [
        for (final MapEntry(:key, :value) in entries)
          {_Key.clientMessageId: '$key', _Key.position: value},
      ],
    });
  }
}

final class _PositionsDecoder
    extends Converter<String, Map<ClientMessageId, int>> {
  const _PositionsDecoder();

  @override
  Map<ClientMessageId, int> convert(String input) {
    final Object? json;
    try {
      json = jsonDecode(input);
    } on FormatException catch (error) {
      throw FormatException('positions: not JSON (${error.message})', input);
    }
    final held = switch (json) {
      {_Key.held: final List<Object?> held} => held,
      _ => throw FormatException('positions: no "${_Key.held}" list', input),
    };
    final positions = <ClientMessageId, int>{};
    for (final entry in held) {
      switch (entry) {
        case {
              _Key.clientMessageId: final String id,
              _Key.position: final int position,
            }
            when id.isNotEmpty:
          if (positions.containsKey(ClientMessageId(id))) {
            throw FormatException(
              'positions: "${_Key.clientMessageId}" $id given twice',
              input,
            );
          }
          positions[ClientMessageId(id)] = position;
        case Map<String, Object?>():
          throw FormatException(
            'positions: an entry needs a non-empty string '
            '"${_Key.clientMessageId}" and an integer "${_Key.position}"',
            input,
          );
        case _:
          throw FormatException(
            'positions: an entry of "${_Key.held}" is not an object',
            input,
          );
      }
    }
    return positions;
  }
}
