import 'dart:convert';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:content_model/content_model.dart' show EncodedChatRights;

/// [ChatRights] ↔ a JSON object: the form a chat's summary carries as text
/// ([textOf], [ofText]), and the part of a chat's facts that is its rights.
///
/// ## Format
///
/// What the server did not say is left out:
///
/// | Key | Value |
/// |---|---|
/// | `member` | `false` where the user is no longer in the chat |
/// | `writes` | [ChatRights.writes] |
/// | `media` | [ChatRights.media]: a reason by the name of a [MediaKind] |
/// | `stickers` | [ChatRights.stickers], a reason |
/// | `fileSize` | [ChatRights.fileSize], bytes |
/// | `editsEveryMessage` | `true` where it holds |
///
/// A reason is an object whose `is` names it: `everyone`, `restricted` (with
/// `until`, microseconds since the epoch, or for good), `unlockable` and
/// `other` (with their `tag`). One of another name reads as restricted: a
/// newer build's denial is still one. A kind of media this build does not
/// know is left out. Text that is no JSON object throws a
/// [FormatException].
///
/// Equal rights are written as equal text, whatever order their media came
/// in: a summary is compared by it.
final class ChatRightsCodec extends Codec<ChatRights, Object?> {
  /// The codec.
  const ChatRightsCodec();

  static final Codec<ChatRights, String> _text = const ChatRightsCodec().fuse(
    json,
  );

  /// [rights] as a chat's summary carries them.
  static EncodedChatRights textOf(ChatRights rights) =>
      EncodedChatRights(_text.encode(rights));

  /// The rights [text] says. Throws a [FormatException] for text that says
  /// none.
  static ChatRights ofText(EncodedChatRights text) => _text.decode(text);

  @override
  Converter<ChatRights, Object?> get encoder => const _Encoder();

  @override
  Converter<Object?, ChatRights> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String member = 'member';
  static const String writes = 'writes';
  static const String media = 'media';
  static const String stickers = 'stickers';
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

final class _Encoder extends Converter<ChatRights, Object?> {
  const _Encoder();

  @override
  Map<String, Object?> convert(ChatRights input) => {
    if (!input.member) _Key.member: false,
    _Key.writes: ?input.writes,
    if (input.media.isNotEmpty)
      _Key.media: {
        for (final kind in MediaKind.values)
          if (input.media[kind] case final reason?) kind.name: _reason(reason),
      },
    if (input.stickers case final reason?) _Key.stickers: _reason(reason),
    _Key.fileSize: ?input.fileSize,
    if (input.editsEveryMessage) _Key.editsEveryMessage: true,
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
}

final class _Decoder extends Converter<Object?, ChatRights> {
  const _Decoder();

  @override
  ChatRights convert(Object? input) => switch (input) {
    final Map<String, Object?> rights => ChatRights(
      member: rights[_Key.member] != false,
      writes: _as(rights[_Key.writes]),
      media: {
        if (rights[_Key.media] case final Map<String, Object?> media)
          for (final kind in MediaKind.values) kind: ?_reason(media[kind.name]),
      },
      stickers: _reason(rights[_Key.stickers]),
      fileSize: _as(rights[_Key.fileSize]),
      editsEveryMessage: rights[_Key.editsEveryMessage] == true,
    ),
    _ => throw const FormatException('The rights in a chat are an object'),
  };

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

  // An optional value: of another type it is as good as not said.
  static T? _as<T extends Object>(Object? value) => switch (value) {
    final T value => value,
    _ => null,
  };
}
