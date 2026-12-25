import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:collection/collection.dart' show DeepCollectionEquality;
import 'package:flutter/foundation.dart';

/// One chat of the fake server as a store keeps it: its counter, how far a
/// peer has read it, its messages, the changes it keeps to the history the
/// client shipped with, and the reactions.
@immutable
final class ChatServerLog {
  /// A chat whose next message takes [nextId].
  const ChatServerLog({
    required this.nextId,
    this.readUpTo,
    this.messages = const [],
    this.changes = const {},
    this.reactions = const {},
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

  @override
  bool operator ==(Object other) =>
      other is ChatServerLog &&
      other.nextId == nextId &&
      other.readUpTo == readUpTo &&
      listEquals(other.messages, messages) &&
      mapEquals(other.changes, changes) &&
      _$json.equals(other.reactions, reactions);

  @override
  int get hashCode => Object.hash(
    nextId,
    readUpTo,
    Object.hashAll(messages),
    Object.hashAllUnordered(
      changes.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
    _$json.hash(reactions),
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
///
/// Text that is not JSON, or not that shape, throws a [FormatException], the
/// latter naming the field.
final class ChatServerStateCodec
    extends Codec<Map<ChatId, ChatServerLog>, String> {
  /// The codec.
  const ChatServerStateCodec();

  /// The version a written value carries.
  static const int version = 1;

  @override
  Converter<Map<ChatId, ChatServerLog>, String> get encoder =>
      const _StateEncoder().fuse(json.encoder);

  @override
  Converter<String, Map<ChatId, ChatServerLog>> get decoder =>
      json.decoder.fuse(const _StateDecoder());
}

abstract final class _LogKey {
  static const String nextId = 'nextId';
  static const String readUpTo = 'readUpTo';
  static const String messages = 'messages';
  static const String changes = 'changes';
  static const String reactions = 'reactions';
}

final class _StateEncoder
    extends Converter<Map<ChatId, ChatServerLog>, Object?> {
  const _StateEncoder();

  @override
  Map<String, Object?> convert(Map<ChatId, ChatServerLog> input) => {
    for (final MapEntry(:key, :value) in input.entries)
      key: {
        _LogKey.nextId: value.nextId,
        _LogKey.readUpTo: ?value.readUpTo,
        _LogKey.messages: [
          for (final message in value.messages)
            const ChatServerMessageCodec().encode(message),
        ],
        if (value.changes.isNotEmpty)
          _LogKey.changes: {
            for (final MapEntry(:key, :value) in value.changes.entries)
              '$key': const HistoryChangeCodec().encode(value),
          },
        if (value.reactions.isNotEmpty) _LogKey.reactions: value.reactions,
      },
  };
}

final class _StateDecoder
    extends Converter<Object?, Map<ChatId, ChatServerLog>> {
  const _StateDecoder();

  @override
  Map<ChatId, ChatServerLog> convert(Object? input) => switch (input) {
    final Map<String, Object?> chats => {
      for (final MapEntry(:key, :value) in chats.entries)
        ChatId(key): _log(ChatId(key), value),
    },
    _ => throw const FormatException('Server state is not an object'),
  };

  static ChatServerLog _log(ChatId chatId, Object? value) => switch (value) {
    {
      _LogKey.nextId: final int nextId,
      _LogKey.messages: final List<Object?> messages,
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
        messages: [
          for (final message in messages)
            switch (message) {
              final Map<String, Object?> row =>
                const ChatServerMessageCodec().decode(row),
              _ => throw FormatException(
                'Server chat $chatId "${_LogKey.messages}" holds a '
                'non-object',
              ),
            },
        ],
        changes: _changes(chatId, value[_LogKey.changes]),
        // Checked here, so a value that does not decode is the log's.
        reactions: ChatServerReactions.fromJson(
          value[_LogKey.reactions],
        ).toJson(),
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
