import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListLocalChange;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/account_notifications.dart';
import 'package:chat_ui/chat_ui.dart' show ChatReadSink;

/// Where the reads of one chat go: its outbox's action log, which holds a
/// burst for a moment, sends the highest mark, and keeps it across a lost
/// connection or a restart; the chat list, which shows the read at once; and
/// the chat's notifications, which go at once too.
final class ChatReadSink$Account implements ChatReadSink {
  /// The reads of [chatId], shown in the list of [accountSync] and taken off
  /// [notifications]; each null for an app without it.
  ChatReadSink$Account({
    required ChatId chatId,
    required AccountSync? accountSync,
    required AccountNotifications? notifications,
  }) : _chatId = chatId,
       _accountSync = accountSync,
       _notifications = notifications;

  final ChatId _chatId;
  final AccountSync? _accountSync;
  final AccountNotifications? _notifications;

  /// The chat being read; null until it is open. Nothing is sent of a chat
  /// whose read marks no server keeps ([OpenedChat.sendsReadMarks]).
  OpenedChat? chat;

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
    _accountSync?.localChanges.put(
      _chatId,
      ChatListLocalChange.readUpTo(upTo, read: incoming),
    );
    _notifications?.notifications.readHere(_chatId, upTo);
  }

  @override
  void flush() => _sending?.outbox.binding.flushActions();

  // The chat being read is the one no notice shows for.
  @override
  void visibilityChanged({required bool visible}) {
    final shown = _notifications?.visibleChat;
    if (visible) {
      shown?.shown(_chatId);
    } else {
      shown?.hidden(_chatId);
    }
  }
}
