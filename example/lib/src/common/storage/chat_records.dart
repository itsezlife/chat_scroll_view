import 'dart:async';
import 'dart:developer' as dev;

import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';

/// One record per chat, under the chat's id, in one namespace of the host's
/// [KeyValueStore] (ADR 023: the host owns persistence).
///
/// A per-chat store keeps its records here and owns only what they say. A
/// chat id must stay stable across launches, and is a key-value name, so it
/// uses the alphabet of one (letters, digits, `_`, `.`, `-`).
///
/// ## The old keys
///
/// Earlier versions kept a chat of the in-process server under
/// `comments.<id>`, and the one with the id `chat` under `comments`. Such a
/// record is found when the chat has none under its id, and moves there; the
/// first write of a chat drops it, so it never comes back over a removed
/// one.
final class ChatRecords {
  /// The records of [namespace] in [_storage].
  ChatRecords(this._storage, {required this.namespace});

  final KeyValueStore _storage;

  /// The key-value namespace of every record.
  final String namespace;

  // The latest write per chat. A read sees a write at once, whether or not
  // the platform has it yet: leaving a chat writes, and opening it again
  // reads, and the platform store may reorder an in-flight write behind a
  // read.
  final Map<ChatId, StoredValue?> _$written = {};

  /// The record of [chatId], or null when there is none.
  ///
  /// Throws an [ArgumentError] for a [chatId] outside the key-value name
  /// alphabet.
  Future<StoredValue?> read(ChatId chatId) async {
    if (_$written.containsKey(chatId)) return _$written[chatId];
    final stored = await _storage.read(namespace, chatId);
    if (_$written.containsKey(chatId)) return _$written[chatId];
    if (stored != null) return stored;
    final old = await _storage.read(namespace, _oldKeyOf(chatId));
    if (_$written.containsKey(chatId)) return _$written[chatId];
    if (old != null) unawaited(_move(chatId, old));
    return old;
  }

  /// Keeps [record] as [chatId]'s, or removes the kept one when [record] is
  /// null.
  ///
  /// [read] sees the write as soon as this is called; the returned future
  /// completes when it reaches the platform store.
  Future<void> write(ChatId chatId, StoredValue? record) async {
    final first = !_$written.containsKey(chatId);
    _$written[chatId] = record;
    await switch (record) {
      null => _storage.remove(namespace, chatId),
      final record => _storage.write(namespace, chatId, record),
    };
    if (first) await _storage.remove(namespace, _oldKeyOf(chatId));
  }

  Future<void> _move(ChatId chatId, StoredValue record) async {
    try {
      await write(chatId, record);
    } on Object catch (error, stackTrace) {
      // It stays where it was, for the next launch to move.
      dev.log(
        "Moving a chat's record to its id failed",
        name: namespace,
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  static String _oldKeyOf(ChatId chatId) =>
      chatId == const ChatId('chat') ? 'comments' : 'comments.$chatId';
}
