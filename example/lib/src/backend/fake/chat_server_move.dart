import 'package:chat_scroll_view_example/src/backend/fake/chat_server_log.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

/// The messages a chat of the in-process server stores, moved to the ids
/// after the history the chat starts with.
///
/// The history has the ids `0..count-1` and ships with the app, so a later
/// build may ship a longer one, while the stored messages keep the ids an
/// earlier build gave them. Two messages would then share an id, and what is
/// done to one (a reaction, a delete) would reach the other.
@immutable
final class ChatServerMove {
  const ChatServerMove._({required this.first, required this.count});

  /// The move [log] needs for a chat that starts with [count] messages; null
  /// where its messages already come after them, as after a history that got
  /// shorter.
  static ChatServerMove? of(ChatServerLog log, {required int count}) {
    final first = log.messages.map((message) => message.id).minOrNull;
    final from = first ?? log.nextId;
    return from < count ? ChatServerMove._(first: from, count: count) : null;
  }

  /// The first id that moves.
  final int first;

  /// How many messages the chat starts with now: where [first] goes.
  final int count;

  /// A read mark, or the end of a cleared history, after the move. One before
  /// the stored messages covers the history to its end, however long: nobody
  /// has the history's own messages unread.
  int markOf(int mark) => mark < first ? count - 1 : _idOf(mark);

  /// [log] after the move, everything it keeps of a message going with it.
  /// What it keeps of the history's own messages stays.
  ChatServerLog apply(ChatServerLog log) {
    final stored = {for (final message in log.messages) message.id};
    int idOf(int id) => stored.contains(id) ? _idOf(id) : id;
    return ChatServerLog(
      nextId: _idOf(log.nextId),
      readUpTo: switch (log.readUpTo) {
        final mark? => markOf(mark),
        null => null,
      },
      messages: [
        for (final ChatServerMessage message in log.messages)
          message.at(_idOf(message.id)),
      ],
      changes: {
        for (final MapEntry(:key, :value) in log.changes.entries)
          idOf(key): value,
      },
      reactions: {
        for (final MapEntry(:key, :value) in log.reactions.entries)
          '${idOf(int.parse(key))}': value,
      },
      opened: {
        for (final MapEntry(:key, :value) in log.opened.entries)
          idOf(key): value,
      },
    );
  }

  int _idOf(int id) => id + count - first;
}
