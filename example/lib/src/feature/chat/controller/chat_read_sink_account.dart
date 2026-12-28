import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListLocalChange;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_ui/chat_ui.dart' show ChatReadSink;
import 'package:flutter/foundation.dart' show ValueListenable;

/// Where the reads of one chat go: its outbox's action log, which holds a
/// burst for a moment, sends the highest mark, and keeps it across a lost
/// connection or a restart; the chat list, which shows the read at once; and
/// the chat's notifications, which go at once too.
final class ChatReadSink$Account implements ChatReadSink {
  /// The reads of [chatId], shown in the chat list of [account] and taken
  /// off [notifications], where each is synced.
  ChatReadSink$Account({
    required ChatId chatId,
    required Account account,
    required NotificationsGroup notifications,
  }) : _chatId = chatId,
       _account = account,
       _notifications = notifications;

  final ChatId _chatId;
  final Account _account;
  final NotificationsGroup _notifications;

  /// The chat being read; null until it is open. Nothing is sent of a chat
  /// whose read marks no server keeps ([OpenedChat.sendsReadMarks]).
  OpenedChat? chat;

  /// Whether the open chat's list stands at its newest message; null until it
  /// is open.
  ValueListenable<bool>? isAtTail;

  OpenedChat? get _sending => switch (chat) {
    final chat? when chat.sendsReadMarks => chat,
    _ => null,
  };

  @override
  int? readMarkAt(int id) => _sending?.outbox.binding.serverReadMarkAt(id);

  @override
  int serverIdOf(int id) => _sending?.outbox.binding.serverIdOf(id) ?? id;

  @override
  void markRead(int upTo, {required Set<int> incoming}) {
    _sending?.outbox.markRead(upTo);
    if (_account case Account$Synced(:final sync)) {
      sync.localChanges.put(
        _chatId,
        ChatListLocalChange.readUpTo(upTo, read: incoming),
      );
    }
    if (_notifications case NotificationsGroup$Synced(:final messages)) {
      messages.notifications.readHere(_chatId, upTo);
    }
  }

  @override
  void flush() => _sending?.outbox.binding.flushActions();

  // The chat being read is the one no notice shows for.
  @override
  void visibilityChanged({required bool visible}) {
    if (_notifications case NotificationsGroup$Synced(:final messages)) {
      if (visible) {
        messages.visibleChat.shown(
          _chatId,
          // While the chat still loads it opens at what arrives.
          isAtEnd: () => isAtTail?.value ?? true,
        );
      } else {
        messages.visibleChat.hidden(_chatId);
      }
    }
  }
}
