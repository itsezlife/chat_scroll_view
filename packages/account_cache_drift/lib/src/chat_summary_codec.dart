/// The JSON parts of a stored chat summary: its top message and its draft,
/// each a column of `chat_summaries` holding one JSON object.
///
/// The rest of the summary is plain columns. These two are values of more
/// than one field that are null as a whole, and the draft holds rich text
/// (the rich-text wire of `RichText.toJson`), so each is one JSON object
/// rather than a group of nullable columns that must all be set or all null.
///
/// ## Format, version 1
///
/// | Part | Object |
/// | --- | --- |
/// | top message | `{"v": 1, "id": int, "sender": string, "date": int, "preview": string, "outgoing": bool}` |
/// | draft | `{"v": 1, "text": <rich text>, "date": int}` |
///
/// Dates are microseconds since the epoch and decode as UTC: the summary
/// compares instants, not zones. `v` is the format's version: a decoder
/// reads the versions it knows and throws a [FormatException] on any other,
/// and on a missing or mistyped field. The table is disposable, so a part a
/// build cannot read is not migrated in place: the table is dropped with the
/// rest of the account cache and filled again from the server.
library;

import 'dart:convert';

import 'package:content_model/content_model.dart';

/// [ChatTopMessage] ↔ its JSON column; see the library docs for the format.
final class ChatTopMessageCodec extends Codec<ChatTopMessage, String> {
  /// The codec.
  const ChatTopMessageCodec();

  @override
  Converter<ChatTopMessage, String> get encoder => const _TopMessageEncoder();

  @override
  Converter<String, ChatTopMessage> get decoder => const _TopMessageDecoder();
}

/// [ChatDraft] ↔ its JSON column; see the library docs for the format.
final class ChatDraftCodec extends Codec<ChatDraft, String> {
  /// The codec.
  const ChatDraftCodec();

  @override
  Converter<ChatDraft, String> get encoder => const _DraftEncoder();

  @override
  Converter<String, ChatDraft> get decoder => const _DraftDecoder();
}

/// The keys of both parts, and the version written.
abstract final class _Key {
  static const String version = 'v';
  static const String id = 'id';
  static const String sender = 'sender';
  static const String date = 'date';
  static const String preview = 'preview';
  static const String outgoing = 'outgoing';
  static const String text = 'text';

  /// The version every encoder writes.
  static const int current = 1;
}

final class _TopMessageEncoder extends Converter<ChatTopMessage, String> {
  const _TopMessageEncoder();

  @override
  String convert(ChatTopMessage input) => jsonEncode({
    _Key.version: _Key.current,
    _Key.id: input.id,
    _Key.sender: input.sender,
    _Key.date: input.date.microsecondsSinceEpoch,
    _Key.preview: input.preview,
    _Key.outgoing: input.outgoing,
  });
}

final class _TopMessageDecoder extends Converter<String, ChatTopMessage> {
  const _TopMessageDecoder();

  @override
  ChatTopMessage convert(String input) {
    final json = _Read.object(input);
    return switch (_Read.version(json, input)) {
      1 => ChatTopMessage(
        id: _Read.field<int>(json, _Key.id, input),
        sender: _Read.field<String>(json, _Key.sender, input),
        date: _Read.date(json, input),
        preview: _Read.field<String>(json, _Key.preview, input),
        outgoing: _Read.field<bool>(json, _Key.outgoing, input),
      ),
      final version => throw FormatException(
        'A top message of version $version, not one this build reads',
        input,
      ),
    };
  }
}

final class _DraftEncoder extends Converter<ChatDraft, String> {
  const _DraftEncoder();

  @override
  String convert(ChatDraft input) => jsonEncode({
    _Key.version: _Key.current,
    _Key.text: input.text.toJson(),
    _Key.date: input.date.microsecondsSinceEpoch,
  });
}

final class _DraftDecoder extends Converter<String, ChatDraft> {
  const _DraftDecoder();

  @override
  ChatDraft convert(String input) {
    final json = _Read.object(input);
    return switch (_Read.version(json, input)) {
      1 => ChatDraft(
        // RichText.fromJson throws a FormatException of its own on text
        // that is not its wire.
        text: RichText.fromJson(json[_Key.text]),
        date: _Read.date(json, input),
      ),
      final version => throw FormatException(
        'A draft of version $version, not one this build reads',
        input,
      ),
    };
  }
}

/// Typed reads shared by both decoders, each throwing a [FormatException]
/// that carries the column's text as its source.
abstract final class _Read {
  static Map<String, Object?> object(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('Not JSON: ${error.message}', source);
    }
    return switch (decoded) {
      final Map<String, Object?> map => map,
      _ => throw FormatException('Expected a JSON object', source),
    };
  }

  static int version(Map<String, Object?> json, String source) =>
      field<int>(json, _Key.version, source);

  static T field<T extends Object>(
    Map<String, Object?> json,
    String key,
    String source,
  ) => switch (json[key]) {
    final T value => value,
    null => throw FormatException('Missing "$key"', source),
    final other => throw FormatException(
      'Expected "$key" to be a $T, got ${other.runtimeType}',
      source,
    ),
  };

  static DateTime date(Map<String, Object?> json, String source) =>
      DateTime.fromMicrosecondsSinceEpoch(
        field<int>(json, _Key.date, source),
        isUtc: true,
      );
}
