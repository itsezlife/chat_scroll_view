/// One pending action of a chat as its publish job's payload carries it:
/// the journal record of a user's change the server has not confirmed.
///
/// ## Format (version 1)
///
/// UTF-8 JSON, one object:
///
/// | Key | Type | Meaning |
/// | --- | --- | --- |
/// | `v` | int | the format version, `1` |
/// | `kind` | string | the action's kind ([PendingActionKind.name]): `edit` |
/// | `chat` | string | the chat's id |
/// | `target` | string | what the action changes, in the kind's form (an edit: `EditTarget.key`) |
/// | `id` | string | the action's id, its server calls' key; no `:` |
/// | `payload` | string | the host's bytes of the change, base64 |
/// | `base` | string or absent | the host's bytes of what the target goes back to when the server refuses the change, base64 |
///
/// The record lives in the transfer engine's journal, which is never a
/// cache: a record that does not decode is reported and its job left alone,
/// never dropped. A later version adds keys or kinds with a new `v`; this
/// decoder refuses any `v` but 1, a missing or mistyped key, an unknown
/// kind and bad base64, each with a [FormatException] naming the field.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:meta/meta.dart';

/// The kinds of pending action. Closed: a kind is added with its publisher.
enum PendingActionKind {
  /// An edit of a message (`ChatEdits`).
  edit,
}

/// One pending action as its journal holds it.
@immutable
final class PendingActionRecord {
  /// A record; [payload] and [base] are copied.
  PendingActionRecord({
    required this.kind,
    required this.chatId,
    required this.target,
    required this.id,
    required Uint8List payload,
    Uint8List? base,
  }) : payload = Uint8List.fromList(payload).asUnmodifiableView(),
       base = switch (base) {
         final base? => Uint8List.fromList(base).asUnmodifiableView(),
         null => null,
       };

  /// The action's kind.
  final PendingActionKind kind;

  /// The chat it belongs to.
  final ChatId chatId;

  /// What it changes, in its kind's form.
  final String target;

  /// Its id: the key of its server calls.
  final String id;

  /// The host's bytes of the change.
  final Uint8List payload;

  /// The host's bytes of what the target goes back to, if the kind reverts.
  final Uint8List? base;

  @override
  bool operator ==(Object other) =>
      other is PendingActionRecord &&
      other.kind == kind &&
      other.chatId == chatId &&
      other.target == target &&
      other.id == id &&
      listEquals(other.payload, payload) &&
      listEquals(other.base, base);

  @override
  int get hashCode => Object.hash(
    kind,
    chatId,
    target,
    id,
    Object.hashAll(payload),
    Object.hashAll(base ?? const <int>[]),
  );

  // The payload and the base are the user's content: their lengths only.
  @override
  String toString() =>
      'PendingActionRecord(${kind.name}, $chatId, $target, $id, '
      '${payload.length} B, ${base?.length} B base)';
}

/// [PendingActionRecord] to its journal bytes and back; see the library
/// docs for the format.
final class PendingActionRecordCodec
    extends Codec<PendingActionRecord, Uint8List> {
  /// The codec.
  const PendingActionRecordCodec();

  /// The format version this codec writes and reads.
  static const int version = 1;

  @override
  Converter<PendingActionRecord, Uint8List> get encoder => const _Encoder();

  @override
  Converter<Uint8List, PendingActionRecord> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String version = 'v';
  static const String kind = 'kind';
  static const String chat = 'chat';
  static const String target = 'target';
  static const String id = 'id';
  static const String payload = 'payload';
  static const String base = 'base';
}

final class _Encoder extends Converter<PendingActionRecord, Uint8List> {
  const _Encoder();

  @override
  Uint8List convert(PendingActionRecord input) => utf8.encode(
    jsonEncode({
      _Key.version: PendingActionRecordCodec.version,
      _Key.kind: input.kind.name,
      _Key.chat: '${input.chatId}',
      _Key.target: input.target,
      _Key.id: input.id,
      _Key.payload: base64.encode(input.payload),
      if (input.base case final base?) _Key.base: base64.encode(base),
    }),
  );
}

final class _Decoder extends Converter<Uint8List, PendingActionRecord> {
  const _Decoder();

  @override
  PendingActionRecord convert(Uint8List input) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(input));
    } on FormatException catch (error) {
      throw FormatException('A pending action is not UTF-8 JSON', error.source);
    }
    final json = switch (decoded) {
      final Map<String, Object?> map => map,
      _ => throw const FormatException('A pending action is a JSON object'),
    };
    final version = _int(json, _Key.version);
    if (version != PendingActionRecordCodec.version) {
      throw FormatException('Unknown pending action version', version);
    }
    final kindName = _string(json, _Key.kind);
    final kind =
        PendingActionKind.values.asNameMap()[kindName] ??
        (throw FormatException('Unknown pending action "kind"', kindName));
    final id = _string(json, _Key.id);
    if (id.isEmpty || id.contains(':')) {
      throw FormatException('A pending action "id" is empty or holds ":"', id);
    }
    return PendingActionRecord(
      kind: kind,
      chatId: ChatId(_string(json, _Key.chat)),
      target: _string(json, _Key.target),
      id: id,
      payload: _bytes(json, _Key.payload),
      base: json.containsKey(_Key.base) ? _bytes(json, _Key.base) : null,
    );
  }

  static int _int(Map<String, Object?> json, String key) => switch (json[key]) {
    final int value => value,
    final value => throw FormatException(
      'A pending action needs an int "$key"',
      value,
    ),
  };

  static String _string(Map<String, Object?> json, String key) =>
      switch (json[key]) {
        final String value => value,
        final value => throw FormatException(
          'A pending action needs a string "$key"',
          value,
        ),
      };

  static Uint8List _bytes(Map<String, Object?> json, String key) {
    final text = _string(json, key);
    try {
      return base64.decode(text);
    } on FormatException {
      throw FormatException('A pending action\'s "$key" is not base64', text);
    }
  }
}
