import 'dart:convert';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:content_model/content_model.dart' show ContentKey;

/// [ChatFacts] ↔ the text a device keeps of a chat.
///
/// ## Format
///
/// One JSON object; what the server did not say is left out:
///
/// | Key | Value |
/// |---|---|
/// | `rights` | [ChatFacts.rights], an object: `writes`, `media` (a reason by the name of a [MediaKind]), `stickers` (a reason), `slowMode` (milliseconds), `fileSize` (bytes), `editsEveryMessage` |
/// | `members` | [ChatFacts.memberCount] |
/// | `documents` | [ChatFacts.documents], by id: `key` ([ContentKey.encoded]), `name`, `mimeType`, `byteSize` |
///
/// A reason is an object whose `is` names it: `everyone`, `restricted` (with
/// `until`, microseconds since the epoch, or for good), `unlockable` and
/// `other` (with their `tag`). One of another name reads as restricted: a
/// newer build's denial is still one. A kind of media this build does not
/// know, and a document that does not decode, are left out. Text with no
/// `rights`, or that is no JSON, throws a [FormatException].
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
  static const String members = 'members';
  static const String documents = 'documents';
}

abstract final class _RightsKey {
  static const String writes = 'writes';
  static const String media = 'media';
  static const String stickers = 'stickers';
  static const String slowMode = 'slowMode';
  static const String fileSize = 'fileSize';
  static const String editsEveryMessage = 'editsEveryMessage';
}

abstract final class _ReasonKey {
  static const String name = 'is';
  static const String until = 'until';
  static const String tag = 'tag';
}

abstract final class _Reason {
  static const String everyone = 'everyone';
  static const String restricted = 'restricted';
  static const String unlockable = 'unlockable';
  static const String other = 'other';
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
    _Key.rights: _rights(input.rights),
    _Key.members: ?input.memberCount,
    if (input.documents.isNotEmpty)
      _Key.documents: {
        for (final MapEntry(key: id, value: document)
            in input.documents.entries)
          id: _document(document),
      },
  };

  static Map<String, Object?> _rights(ChatRights rights) => {
    _RightsKey.writes: ?rights.writes,
    if (rights.media.isNotEmpty)
      _RightsKey.media: {
        for (final MapEntry(key: kind, value: reason) in rights.media.entries)
          kind.name: _reason(reason),
      },
    if (rights.stickers case final reason?)
      _RightsKey.stickers: _reason(reason),
    _RightsKey.slowMode: ?rights.slowMode?.inMilliseconds,
    _RightsKey.fileSize: ?rights.fileSize,
    if (rights.editsEveryMessage) _RightsKey.editsEveryMessage: true,
  };

  static Map<String, Object?> _reason(DenialReason reason) => switch (reason) {
    DenialReason$Everyone() => {_ReasonKey.name: _Reason.everyone},
    DenialReason$Unlockable(:final kind) => {
      _ReasonKey.name: _Reason.unlockable,
      _ReasonKey.tag: kind,
    },
    DenialReason$Other(:final tag) => {
      _ReasonKey.name: _Reason.other,
      _ReasonKey.tag: tag,
    },
    DenialReason$Restricted(:final until) => {
      _ReasonKey.name: _Reason.restricted,
      _ReasonKey.until: ?until?.microsecondsSinceEpoch,
    },
    // Raised by the packages over the rights, never said by a server.
    DenialReason$NoWriteAccess() ||
    DenialReason$SendPending() ||
    DenialReason$NotEditable() ||
    DenialReason$Reaction() => {_ReasonKey.name: _Reason.restricted},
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
    {_Key.rights: final Map<String, Object?> rights} => ChatFacts(
      rights: _rights(rights),
      memberCount: _as(input[_Key.members]),
      documents: {
        if (input[_Key.documents] case final Map<String, Object?> documents)
          for (final MapEntry(key: id, :value) in documents.entries)
            id: ?_document(value),
      },
    ),
    _ => throw const FormatException(
      'The facts of a chat need an object "${_Key.rights}"',
    ),
  };

  static ChatRights _rights(Map<String, Object?> rights) => ChatRights(
    writes: _as(rights[_RightsKey.writes]),
    media: {
      if (rights[_RightsKey.media] case final Map<String, Object?> media)
        for (final kind in MediaKind.values) kind: ?_reason(media[kind.name]),
    },
    stickers: _reason(rights[_RightsKey.stickers]),
    slowMode: switch (rights[_RightsKey.slowMode]) {
      final int interval when interval > 0 => Duration(milliseconds: interval),
      _ => null,
    },
    fileSize: _as(rights[_RightsKey.fileSize]),
    editsEveryMessage: rights[_RightsKey.editsEveryMessage] == true,
  );

  static DenialReason? _reason(Object? value) => switch (value) {
    {_ReasonKey.name: _Reason.everyone} => const DenialReason.everyone(),
    {_ReasonKey.name: _Reason.unlockable, _ReasonKey.tag: final String kind} =>
      DenialReason.unlockable(kind),
    {_ReasonKey.name: _Reason.other, _ReasonKey.tag: final String tag} =>
      DenialReason.other(tag),
    {_ReasonKey.name: _Reason.restricted, _ReasonKey.until: final int until} =>
      DenialReason.restricted(
        until: DateTime.fromMicrosecondsSinceEpoch(until, isUtc: true),
      ),
    {_ReasonKey.name: String()} => const DenialReason.restricted(),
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
