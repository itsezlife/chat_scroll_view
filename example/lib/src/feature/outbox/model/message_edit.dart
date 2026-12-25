/// The demo's edit model: what a pending edit makes a message, and what it
/// goes back to, as the outbox's `ChatEdits` journals it.
///
/// ## Format
///
/// UTF-8 JSON, one object:
///
/// | Key | Type | Meaning |
/// | --- | --- | --- |
/// | `body` | string | [MessageEdit.body] |
/// | `editedAt` | int or absent | [MessageEdit.editedAt], microseconds since the epoch, UTC; absent for a message never edited |
///
/// The decoder throws a [FormatException] naming the field for a missing
/// or mistyped one, and for bytes that are no JSON object.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_outbox/chat_outbox.dart';
import 'package:meta/meta.dart';

/// A message's text as an edit makes it (or as the server holds it, for an
/// edit's base): its markdown [body] and when it was last edited, null for
/// a message never edited (its "edited" mark is off).
@immutable
final class MessageEdit {
  /// An edit to [body], at [editedAt].
  const MessageEdit({required this.body, this.editedAt});

  /// The markdown body.
  final String body;

  /// When it was last edited; null for never.
  final DateTime? editedAt;

  @override
  bool operator ==(Object other) =>
      other is MessageEdit && other.body == body && other.editedAt == editedAt;

  @override
  int get hashCode => Object.hash(body, editedAt);

  // The body is the user's content.
  @override
  String toString() => 'MessageEdit(${body.length} chars)';
}

/// [MessageEdit] to the bytes `ChatEdits` journals, and back; see the
/// library docs for the format.
final class MessageEditCodec extends OutgoingPayloadCodec<MessageEdit> {
  /// The codec.
  const MessageEditCodec();

  @override
  Converter<MessageEdit, Uint8List> get encoder => const _Encoder();

  @override
  Converter<Uint8List, MessageEdit> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String body = 'body';
  static const String editedAt = 'editedAt';
}

final class _Encoder extends Converter<MessageEdit, Uint8List> {
  const _Encoder();

  @override
  Uint8List convert(MessageEdit input) => utf8.encode(
    jsonEncode({
      _Key.body: input.body,
      if (input.editedAt case final at?)
        _Key.editedAt: at.toUtc().microsecondsSinceEpoch,
    }),
  );
}

final class _Decoder extends Converter<Uint8List, MessageEdit> {
  const _Decoder();

  @override
  MessageEdit convert(Uint8List input) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(input));
    } on FormatException catch (error) {
      throw FormatException('A message edit is not UTF-8 JSON', error.source);
    }
    final json = switch (decoded) {
      final Map<String, Object?> map => map,
      _ => throw const FormatException('A message edit is a JSON object'),
    };
    return MessageEdit(
      body: switch (json[_Key.body]) {
        final String body => body,
        final value => throw FormatException(
          'A message edit needs a string "${_Key.body}"',
          value,
        ),
      },
      editedAt: switch (json[_Key.editedAt]) {
        null => null,
        final int micros => DateTime.fromMicrosecondsSinceEpoch(
          micros,
          isUtc: true,
        ),
        final value => throw FormatException(
          'A message edit\'s "${_Key.editedAt}" is an int',
          value,
        ),
      },
    );
  }
}
