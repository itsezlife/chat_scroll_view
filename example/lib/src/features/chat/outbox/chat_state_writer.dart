import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/demo_update_log.dart';
import 'package:content_model/content_model.dart' show ChatMute;

/// The server side of the chat list's commands in the action log: where
/// the outbox's action sender takes a chat-level action (a mark unread, a
/// mute, a pin, an archive, a deleted chat, a folder's pinned order, and,
/// where the writer reads them, a read mark) of a chat no open source sends for.
abstract interface class ChatStateWriter {
  /// Applies [action] of [chatId] on the server; null when this writer does
  /// not take the action's kind (the sender's own path does).
  Future<ChatActionAnswer>? write(String chatId, ChatAction action);
}

/// The in-process demo server's side of the commands: the account's update
/// log ([DemoUpdateLog]), [latency] away, unreachable while [cut] says so.
/// Read marks and message deletes are the demo server's own, not this
/// writer's.
final class DemoLogChatStateWriter implements ChatStateWriter {
  /// A writer over [log].
  DemoLogChatStateWriter(
    this.log, {
    required this.cut,
    this.latency = const Duration(milliseconds: 700),
  });

  /// The account's update log.
  final DemoUpdateLog log;

  /// Whether the server cannot be reached now.
  final bool Function() cut;

  /// How long a call takes.
  final Duration latency;

  @override
  Future<ChatActionAnswer>? write(String chatId, ChatAction action) =>
      switch (action) {
        ChatAction$MarkUnread() ||
        ChatAction$Mute() ||
        ChatAction$PinChat() ||
        ChatAction$Archive() ||
        ChatAction$DeleteChat() ||
        ChatAction$PinnedOrder() => _apply(chatId, action),
        _ => null,
      };

  Future<ChatActionAnswer> _apply(String chatId, ChatAction action) async {
    if (cut()) return const ChatActionAnswer.unreachable();
    await Future<void>.delayed(latency);
    if (cut()) return const ChatActionAnswer.unreachable();
    switch (action) {
      case ChatAction$MarkUnread(:final unread):
        log.setMarkedUnread(chatId, marked: unread);
      case ChatAction$Mute(:final mute):
        log.setMuted(chatId, muted: mute.mutedAt(DateTime.now()));
      case ChatAction$PinChat(:final pinned):
        log.setPinned(chatId, pinned: pinned);
      case ChatAction$Archive(:final archived):
        log.setArchived(chatId, archived: archived);
      case ChatAction$DeleteChat(:final how):
        log.deleteChat(chatId, how);
      case ChatAction$PinnedOrder(:final folder, :final chats):
        log.setPinnedOrder(folder, chats);
      case _:
        return const ChatActionAnswer.rejected('demo.unsupported');
    }
    return const ChatActionAnswer.applied();
  }
}

/// Shapes the backend's chat settings take (`update_chat_settings`).
abstract final class ChatSettingsJson {
  /// The `muted_until` of [mute]: Unix seconds, or null for unmuted.
  static int? mutedUntilOf(ChatMute mute) => switch (mute.until) {
    final until? => until.millisecondsSinceEpoch ~/ 1000,
    null => null,
  };
}
