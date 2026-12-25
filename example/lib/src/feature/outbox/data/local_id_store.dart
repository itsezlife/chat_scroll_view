import 'dart:convert';

import 'package:chat_outbox/chat_outbox.dart' show ChatId, OutboxIdStore;
import 'package:content_model/content_model.dart';

/// Which local id shows each server message of a chat, kept across a
/// restart in the host's [KeyValueStore].
///
/// Where the device numbers a chat's rows itself (`LocalIds`), a failed
/// message keeps its id for good and later sends are confirmed below it,
/// so a sent message's local id is not its server id. The chat's history
/// after a restart is the server's messages, each put back at the local id
/// it had; without this map they would have nowhere to go, and the failed
/// rows the outbox restores would take their places.
///
/// One value per chat, under [namespace], written as [LocalIdsCodec]
/// describes.
final class LocalIdStore implements OutboxIdStore {
  /// The ids kept in [store].
  const LocalIdStore(this._store);

  final KeyValueStore _store;

  /// The store namespace the ids live under.
  static const String namespace = 'demo_outbox.local_ids';

  /// The schema version of a written value.
  static const int version = 1;

  /// The local id of each server message of [chatId], by server id, as
  /// last written; empty when none were, or when the value is of another
  /// version or does not decode.
  @override
  Future<Map<int, int>> read(ChatId chatId) async {
    final stored = await _store.read(namespace, _keyOf(chatId));
    if (stored == null || stored.version != version) return const {};
    try {
      return const LocalIdsCodec().decode(stored.value);
    } on FormatException {
      return const {};
    }
  }

  /// Keeps [localIds] (by server id) as [chatId]'s.
  @override
  Future<void> write(ChatId chatId, Map<int, int> localIds) => _store.write(
    namespace,
    _keyOf(chatId),
    StoredValue(const LocalIdsCodec().encode(localIds), version: version),
  );

  // A chat id may hold any character; a store key only letters, digits,
  // `_`, `.` and `-`: the id's UTF-8 bytes in hex.
  static String _keyOf(ChatId chatId) => [
    for (final byte in utf8.encode(chatId))
      byte.toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// A chat's local ids by server id ↔ the text a [LocalIdStore] keeps.
///
/// ## Format
///
/// A JSON object with one key, `ids`: a list of objects, each with
/// `server` (the message's server id) and `local` (the row's local id),
/// both integers, in ascending server id.
///
/// ```json
/// {"ids": [{"server": 20, "local": 21}]}
/// ```
///
/// Decoding throws a [FormatException] naming the field for text that is
/// not that shape, or that gives a server id twice.
final class LocalIdsCodec extends Codec<Map<int, int>, String> {
  /// The codec.
  const LocalIdsCodec();

  @override
  Converter<Map<int, int>, String> get encoder => const _Encoder();

  @override
  Converter<String, Map<int, int>> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String ids = 'ids';
  static const String server = 'server';
  static const String local = 'local';
}

final class _Encoder extends Converter<Map<int, int>, String> {
  const _Encoder();

  @override
  String convert(Map<int, int> input) => jsonEncode({
    _Key.ids: [
      for (final server in input.keys.toList()..sort())
        {_Key.server: server, _Key.local: input[server]},
    ],
  });
}

final class _Decoder extends Converter<String, Map<int, int>> {
  const _Decoder();

  @override
  Map<int, int> convert(String input) {
    final Object? json;
    try {
      json = jsonDecode(input);
    } on FormatException catch (error) {
      throw FormatException('local ids: not JSON (${error.message})');
    }
    final ids = switch (json) {
      {_Key.ids: final List<Object?> ids} => ids,
      _ => throw const FormatException('local ids: no "${_Key.ids}" list'),
    };
    final localIds = <int, int>{};
    for (final entry in ids) {
      switch (entry) {
        case {_Key.server: final int server, _Key.local: final int local}:
          if (localIds.containsKey(server)) {
            throw FormatException(
              'local ids: "${_Key.server}" $server given twice',
            );
          }
          localIds[server] = local;
        case _:
          throw const FormatException(
            'local ids: an entry needs an integer "${_Key.server}" and an '
            'integer "${_Key.local}"',
          );
      }
    }
    return localIds;
  }
}
