/// The JSON parts of a stored chat summary: its top message and its draft,
/// each a column of `chat_summaries` holding one JSON object.
///
/// The rest of the summary is plain columns. These two are values of more
/// than one field that are null as a whole, and the draft holds rich text
/// (the rich-text wire of `RichText.toJson`), so each is one JSON object
/// rather than a group of nullable columns that must all be set or all null.
///
/// ## Format
///
/// | Part | Object |
/// | --- | --- |
/// | top message, version 3 | `{"v": 3, "id": int, "sender": string, "date": int, "preview": <preview>, "outgoing": bool}` |
/// | top message, version 2 (read only) | the same, its thumbs without a descriptor |
/// | top message, version 1 (read only) | the same with `"preview"` a plain string, read as words only |
/// | draft, version 1 | `{"v": 1, "text": <rich text>, "date": int}` |
///
/// A preview is `{"kind": string, "count": int, "text": (rich text),
/// "thumbs": [{"key": string, "plays": bool, "spoiler": bool,
/// "descriptor": object?}], "file": string?, "emoji": string?,
/// "viewOnce": true?, "staysFor": int?, "goesAt": int?,
/// "spent": true?}`: the kind is
/// `MessagePreviewKind.value` (an unknown one reads as words), the key
/// `ContentKey.encoded` (a thumb whose key does not parse is dropped), the
/// descriptor what the item is (`ContentDescriptorCodec`'s form: its form,
/// size and small preview, so a row draws it before its chat is opened),
/// left out when the thumb names only its key. Version 3 added the
/// descriptor; a version 2 thumb reads without one. A descriptor that does
/// not read, or names another key, is dropped and the thumb kept.
/// `viewOnce` and `spent` are left out when false; a preview written before
/// them reads as false. `staysFor` is how many seconds what it shows stays
/// once opened, and `goesAt` when it goes, a date; each is left out when null.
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
  static const String kind = 'kind';
  static const String count = 'count';
  static const String thumbs = 'thumbs';
  static const String key = 'key';
  static const String plays = 'plays';
  static const String spoiler = 'spoiler';
  static const String file = 'file';
  static const String emoji = 'emoji';
  static const String viewOnce = 'viewOnce';
  static const String staysFor = 'staysFor';
  static const String goesAt = 'goesAt';
  static const String spent = 'spent';
  static const String descriptor = 'descriptor';

  /// The version the top message's encoder writes.
  static const int topMessage = 3;

  /// The version the draft's encoder writes.
  static const int draft = 1;
}

final class _TopMessageEncoder extends Converter<ChatTopMessage, String> {
  const _TopMessageEncoder();

  @override
  String convert(ChatTopMessage input) => jsonEncode({
    _Key.version: _Key.topMessage,
    _Key.id: input.id,
    _Key.sender: input.sender,
    _Key.date: input.date.microsecondsSinceEpoch,
    _Key.preview: _preview(input.preview),
    _Key.outgoing: input.outgoing,
  });

  static Map<String, Object?> _preview(MessagePreview preview) => {
    _Key.kind: preview.kind.value,
    _Key.count: preview.count,
    _Key.text: preview.text.toJson(),
    _Key.thumbs: [
      for (final thumb in preview.thumbs)
        {
          _Key.key: thumb.content.encoded,
          _Key.plays: thumb.plays,
          _Key.spoiler: thumb.spoiler,
          if (thumb.descriptor case final descriptor?)
            _Key.descriptor: const ContentDescriptorCodec().encode(descriptor),
        },
    ],
    _Key.file: ?preview.fileName,
    _Key.emoji: ?preview.emoji,
    if (preview.viewOnce) _Key.viewOnce: true,
    _Key.staysFor: ?preview.staysFor?.inSeconds,
    _Key.goesAt: ?preview.goesAt?.microsecondsSinceEpoch,
    if (preview.spent) _Key.spent: true,
  };
}

final class _TopMessageDecoder extends Converter<String, ChatTopMessage> {
  const _TopMessageDecoder();

  @override
  ChatTopMessage convert(String input) {
    final json = _Read.object(input);
    final version = _Read.version(json, input);
    final preview = switch (version) {
      1 => MessagePreview.text(_Read.field<String>(json, _Key.preview, input)),
      2 || 3 => _preview(
        _Read.field<Map<String, Object?>>(json, _Key.preview, input),
        input,
      ),
      _ => throw FormatException(
        'A top message of version $version, not one this build reads',
        input,
      ),
    };
    return ChatTopMessage(
      id: _Read.field<int>(json, _Key.id, input),
      sender: _Read.field<String>(json, _Key.sender, input),
      date: _Read.date(json, input),
      preview: preview,
      outgoing: _Read.field<bool>(json, _Key.outgoing, input),
    );
  }

  static MessagePreview _preview(Map<String, Object?> json, String source) =>
      MessagePreview(
        kind: MessagePreviewKind.fromValue(
          _Read.field<String>(json, _Key.kind, source),
        ),
        count: _Read.field<int>(json, _Key.count, source),
        text: RichText.fromJson(json[_Key.text]),
        thumbs: [
          for (final thumb in _Read.field<List<Object?>>(
            json,
            _Key.thumbs,
            source,
          ))
            if (thumb case {
              _Key.key: final String key,
              _Key.plays: final bool plays,
              _Key.spoiler: final bool spoiler,
            })
              if (ContentKey.tryParse(key) case final content?)
                switch (_descriptor(thumb[_Key.descriptor], content)) {
                  final descriptor? => MessagePreviewThumb.of(
                    descriptor,
                    plays: plays,
                    spoiler: spoiler,
                  ),
                  null => MessagePreviewThumb(
                    content,
                    plays: plays,
                    spoiler: spoiler,
                  ),
                },
        ],
        fileName: switch (json[_Key.file]) {
          final String name => name,
          _ => null,
        },
        emoji: switch (json[_Key.emoji]) {
          final String emoji => emoji,
          _ => null,
        },
        viewOnce: json[_Key.viewOnce] == true,
        staysFor: switch (json[_Key.staysFor]) {
          final int seconds => Duration(seconds: seconds),
          _ => null,
        },
        goesAt: switch (json[_Key.goesAt]) {
          final int at => DateTime.fromMicrosecondsSinceEpoch(at, isUtc: true),
          _ => null,
        },
        spent: json[_Key.spent] == true,
      );

  // The thumb's descriptor, or null when it has none, does not read or
  // describes another key: the thumb still shows by its key, and the
  // host's pipeline describes it.
  static ContentDescriptor? _descriptor(Object? json, ContentKey content) {
    if (json case final Map<String, Object?> map) {
      try {
        final descriptor = const ContentDescriptorCodec().decode(map);
        return descriptor.key == content ? descriptor : null;
      } on FormatException {
        return null;
      }
    }
    return null;
  }
}

final class _DraftEncoder extends Converter<ChatDraft, String> {
  const _DraftEncoder();

  @override
  String convert(ChatDraft input) => jsonEncode({
    _Key.version: _Key.draft,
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
