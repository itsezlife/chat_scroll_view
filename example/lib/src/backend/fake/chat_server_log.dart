import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:collection/collection.dart' show DeepCollectionEquality;
import 'package:flutter/foundation.dart';

/// One chat of the fake server as a store keeps it: its counter, how far a
/// peer has read it, its messages, the changes it keeps to the history the
/// client shipped with, the reactions, and what was opened.
@immutable
final class ChatServerLog {
  /// A chat whose next message takes [nextId].
  const ChatServerLog({
    required this.nextId,
    this.readUpTo,
    this.messages = const [],
    this.changes = const {},
    this.reactions = const {},
    this.opened = const {},
  });

  /// The id the chat's next message takes.
  final int nextId;

  /// The id up to which a peer has read the chat; null before any read.
  final int? readUpTo;

  /// The stored messages, oldest first.
  final List<ChatServerMessage> messages;

  /// The deletes and edits of messages the server does not store (the
  /// client's shipped history), by message id.
  final Map<int, HistoryChange> changes;

  /// The reactions, the shipped messages' too ([ChatServerReactions.toJson]).
  final Map<String, Object?> reactions;

  /// The messages whose content was opened, the shipped ones too, and when;
  /// null for one kept from before the time was.
  final Map<int, DateTime?> opened;

  @override
  bool operator ==(Object other) =>
      other is ChatServerLog &&
      other.nextId == nextId &&
      other.readUpTo == readUpTo &&
      listEquals(other.messages, messages) &&
      mapEquals(other.changes, changes) &&
      _$json.equals(other.reactions, reactions) &&
      mapEquals(other.opened, opened);

  @override
  int get hashCode => Object.hash(
    nextId,
    readUpTo,
    Object.hashAll(messages),
    Object.hashAllUnordered(
      changes.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
    _$json.hash(reactions),
    Object.hashAllUnordered(opened.keys),
  );

  // The reactions are a JSON value: nested maps and lists compare by value.
  static const DeepCollectionEquality _$json = DeepCollectionEquality();
}

/// The fake server's chats, by chat id, to the text a store keeps, and
/// back.
///
/// ## Format
///
/// One JSON object, a key per chat id, each chat an object:
///
/// | Key | Value |
/// |---|---|
/// | `nextId` | [ChatServerLog.nextId], an int |
/// | `readUpTo` | [ChatServerLog.readUpTo], an int; left out when null |
/// | `messages` | [ChatServerLog.messages], a list of [ChatServerMessageCodec] objects |
/// | `changes` | [ChatServerLog.changes], an object of [HistoryChangeCodec] objects by message id; left out when empty |
/// | `reactions` | [ChatServerLog.reactions], [ChatServerReactions]' form; left out when empty |
/// | `opened` | [ChatServerLog.opened], a list, ascending: `[id, µs]`, or an int without a time; left out when empty |
///
/// Text that is not JSON, or not that shape, throws a [FormatException], the
/// latter naming the field.
final class ChatServerStateCodec
    extends Codec<Map<ChatId, ChatServerLog>, String> {
  /// The codec, its messages read and written by [messages].
  const ChatServerStateCodec({this.messages = const ChatServerMessageCodec()});

  /// The messages' own codec: it knows who wrote those stored without their
  /// sender's id.
  final ChatServerMessageCodec messages;

  /// The version a written value carries.
  static const int version = 1;

  @override
  Converter<Map<ChatId, ChatServerLog>, String> get encoder =>
      _StateEncoder(messages).fuse(json.encoder);

  @override
  Converter<String, Map<ChatId, ChatServerLog>> get decoder =>
      json.decoder.fuse(_StateDecoder(messages));
}

abstract final class _LogKey {
  static const String nextId = 'nextId';
  static const String readUpTo = 'readUpTo';
  static const String messages = 'messages';
  static const String changes = 'changes';
  static const String reactions = 'reactions';
  static const String opened = 'opened';
}

final class _StateEncoder
    extends Converter<Map<ChatId, ChatServerLog>, Object?> {
  const _StateEncoder(this.messages);

  final ChatServerMessageCodec messages;

  @override
  Map<String, Object?> convert(Map<ChatId, ChatServerLog> input) => {
    for (final MapEntry(:key, :value) in input.entries)
      key: {
        _LogKey.nextId: value.nextId,
        _LogKey.readUpTo: ?value.readUpTo,
        _LogKey.messages: [
          for (final message in value.messages) messages.encode(message),
        ],
        if (value.changes.isNotEmpty)
          _LogKey.changes: {
            for (final MapEntry(:key, :value) in value.changes.entries)
              '$key': const HistoryChangeCodec().encode(value),
          },
        if (value.reactions.isNotEmpty) _LogKey.reactions: value.reactions,
        if (value.opened.isNotEmpty)
          _LogKey.opened: [
            for (final id in value.opened.keys.toList()..sort())
              switch (value.opened[id]) {
                final at? => [id, at.microsecondsSinceEpoch],
                null => id,
              },
          ],
      },
  };
}

final class _StateDecoder
    extends Converter<Object?, Map<ChatId, ChatServerLog>> {
  const _StateDecoder(this.messages);

  final ChatServerMessageCodec messages;

  @override
  Map<ChatId, ChatServerLog> convert(Object? input) => switch (input) {
    final Map<String, Object?> chats => {
      for (final MapEntry(:key, :value) in chats.entries)
        ChatId(key): _log(ChatId(key), value),
    },
    _ => throw const FormatException('Server state is not an object'),
  };

  ChatServerLog _log(ChatId chatId, Object? value) => switch (value) {
    {
      _LogKey.nextId: final int nextId,
      _LogKey.messages: final List<Object?> rows,
    } =>
      ChatServerLog(
        nextId: nextId,
        readUpTo: switch (value[_LogKey.readUpTo]) {
          null => null,
          final int id => id,
          _ => throw FormatException(
            'Server chat $chatId "${_LogKey.readUpTo}" is not an int',
          ),
        },
        messages: [for (final message in rows) messages.decode(message)],
        changes: _changes(chatId, value[_LogKey.changes]),
        // Checked here, so a value that does not decode is the log's.
        reactions: ChatServerReactions.fromJson(
          value[_LogKey.reactions],
        ).toJson(),
        opened: switch (value[_LogKey.opened]) {
          null => const <int, DateTime?>{},
          final List<Object?> messages => {
            for (final message in messages)
              ...switch (message) {
                final int id => {id: null},
                [final int id, final int at] => {
                  id: DateTime.fromMicrosecondsSinceEpoch(at, isUtc: true),
                },
                _ => throw FormatException(
                  'Server chat $chatId "${_LogKey.opened}" is not a list of '
                  'messages',
                ),
              },
          },
          _ => throw FormatException(
            'Server chat $chatId "${_LogKey.opened}" is not a list',
          ),
        },
      ),
    _ => throw FormatException(
      'Server chat $chatId needs an int "${_LogKey.nextId}" and a list '
      '"${_LogKey.messages}"',
    ),
  };

  static Map<int, HistoryChange> _changes(ChatId chatId, Object? value) =>
      switch (value) {
        null => const {},
        final Map<String, Object?> changes => {
          for (final MapEntry(:key, :value) in changes.entries)
            _changeId(chatId, key): switch (value) {
              final Map<String, Object?> change =>
                const HistoryChangeCodec().decode(change),
              _ => throw FormatException(
                'Server chat $chatId "${_LogKey.changes}" $key is not an '
                'object',
              ),
            },
        },
        _ => throw FormatException(
          'Server chat $chatId "${_LogKey.changes}" is not an object',
        ),
      };

  static int _changeId(ChatId chatId, String key) =>
      switch (int.tryParse(key)) {
        final id? => id,
        null => throw FormatException(
          'Server chat $chatId "${_LogKey.changes}" key $key is not an id',
        ),
      };
}
