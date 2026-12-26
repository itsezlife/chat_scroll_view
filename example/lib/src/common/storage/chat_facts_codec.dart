import 'dart:convert';

import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_rights_codec.dart';
import 'package:content_model/content_model.dart' show ContentKey;

/// [ChatFacts] ↔ the text a device keeps of a chat.
///
/// ## Format
///
/// One JSON object; what the server did not say is left out:
///
/// | Key | Value |
/// |---|---|
/// | `rights` | [ChatFacts.rights], as [ChatRightsCodec] writes them |
/// | `slowMode` | [ChatFacts.slowMode], milliseconds; an earlier build wrote it among the `rights`, and it is read there too |
/// | `members` | [ChatFacts.memberCount] |
/// | `documents` | [ChatFacts.documents], by id: `key` ([ContentKey.encoded]), `name`, `mimeType`, `byteSize` |
///
/// A document that does not decode is left out. Text that is no JSON object,
/// or whose `rights` are none, throws a [FormatException].
final class ChatFactsCodec extends Codec<ChatFacts, String> {
  /// The codec.
  const ChatFactsCodec();

  /// The version a written value carries.
  static const int version = 1;

  @override
  Converter<ChatFacts, String> get encoder =>
      const _Encoder().fuse(json.encoder);

  @override
  Converter<String, ChatFacts> get decoder =>
      json.decoder.fuse(const _Decoder());
}

abstract final class _Key {
  static const String rights = 'rights';
  static const String slowMode = 'slowMode';
  static const String members = 'members';
  static const String documents = 'documents';
}

abstract final class _DocumentKey {
  static const String key = 'key';
  static const String name = 'name';
  static const String mimeType = 'mimeType';
  static const String byteSize = 'byteSize';
}

final class _Encoder extends Converter<ChatFacts, Object?> {
  const _Encoder();

  @override
  Map<String, Object?> convert(ChatFacts input) => {
    if (input.rights case final rights?)
      _Key.rights: const ChatRightsCodec().encode(rights),
    _Key.slowMode: ?input.slowMode?.inMilliseconds,
    _Key.members: ?input.memberCount,
    if (input.documents.isNotEmpty)
      _Key.documents: {
        for (final MapEntry(key: id, value: document)
            in input.documents.entries)
          id: _document(document),
      },
  };

  static Map<String, Object?> _document(ChatDocument document) => {
    _DocumentKey.key: document.key.encoded,
    _DocumentKey.name: document.name,
    _DocumentKey.mimeType: ?document.mimeType,
    _DocumentKey.byteSize: ?document.byteSize,
  };
}

final class _Decoder extends Converter<Object?, ChatFacts> {
  const _Decoder();

  @override
  ChatFacts convert(Object? input) => switch (input) {
    final Map<String, Object?> facts => ChatFacts(
      rights: switch (facts[_Key.rights]) {
        null => null,
        final rights => const ChatRightsCodec().decode(rights),
      },
      slowMode: _interval(switch (facts) {
        {_Key.slowMode: final interval} ||
        {_Key.rights: {_Key.slowMode: final interval}} => interval,
        _ => null,
      }),
      memberCount: _as(facts[_Key.members]),
      documents: {
        if (facts[_Key.documents] case final Map<String, Object?> documents)
          for (final MapEntry(key: id, :value) in documents.entries)
            id: ?_document(value),
      },
    ),
    _ => throw const FormatException('The facts of a chat are an object'),
  };

  static Duration? _interval(Object? value) => switch (value) {
    final int interval when interval > 0 => Duration(milliseconds: interval),
    _ => null,
  };

  static ChatDocument? _document(Object? value) => switch (value) {
    {
      _DocumentKey.key: final String text,
      _DocumentKey.name: final String name,
    } =>
      switch (ContentKey.tryParse(text)) {
        final key? => ChatDocument(
          key: key,
          name: name,
          mimeType: _as(value[_DocumentKey.mimeType]),
          byteSize: _as(value[_DocumentKey.byteSize]),
        ),
        null => null,
      },
    _ => null,
  };

  // An optional value: of another type it is as good as not said.
  static T? _as<T extends Object>(Object? value) => switch (value) {
    final T value => value,
    _ => null,
  };
}
