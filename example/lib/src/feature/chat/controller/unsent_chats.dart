import 'dart:developer' as dev;

import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:content_model/content_model.dart' show ConnectionStatus;
import 'package:flutter/foundation.dart';

/// Sends on what an earlier run left on its way, with no chat on screen.
///
/// A message goes out only once its chat is restored: its row takes its
/// place under the newest message, which only an open reads. So a chat with a
/// message still sending and not opened this run is opened here as its screen
/// would open it, less the screen, and keeps what was read for when it is
/// shown. A chat whose messages cannot be read now is tried again when the
/// server can be reached.
final class UnsentChats {
  /// Follows the unsent messages of [outbox], opening their chats in [chats];
  /// [connection] says when the server can be reached.
  UnsentChats({
    required ChatRepository chats,
    required AppOutbox outbox,
    required ValueListenable<ConnectionStatus> connection,
  }) : _chats = chats,
       _outbox = outbox,
       _connection = connection {
    _outbox.unsent.changes.addListener(_open);
    _connection.addListener(_onConnection);
    _open();
  }

  final ChatRepository _chats;
  final AppOutbox _outbox;
  final ValueListenable<ConnectionStatus> _connection;

  // The chats opened here or failed to: not tried again until the server
  // can be reached.
  final Set<ChatId> _$tried = {};
  Future<void> _$last = Future.value();
  bool _$disposed = false;

  void _onConnection() {
    if (_connection.value != ConnectionStatus.online) return;
    _$tried.clear();
    _open();
  }

  // One chat at a time: each reads its history.
  void _open() {
    for (final chat in _outbox.unsent.sendingChats) {
      if (_outbox.chat(chat).bindingOrNull != null || !_$tried.add(chat)) {
        continue;
      }
      _$last = _$last.then((_) => _openOne(chat));
    }
  }

  Future<void> _openOne(ChatId chat) async {
    if (_$disposed || _outbox.chat(chat).bindingOrNull != null) return;
    try {
      await _chats.open(chat);
    } on Object catch (error, stackTrace) {
      dev.log(
        'A chat with unsent messages did not open',
        name: 'chat_open',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// Stops following.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _outbox.unsent.changes.removeListener(_open);
    _connection.removeListener(_onConnection);
  }
}
