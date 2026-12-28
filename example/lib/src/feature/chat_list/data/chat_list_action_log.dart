import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFolder, ChatSummary;

/// The chat list's commands over the outbox's action log: each
/// [ChatListWrite] a command makes is put in the log as its chat-level
/// action (kept across a lost connection and a restart, sent with one key),
/// and each action's end settles the list's local change.
///
/// | Write | Action | Local slot settled |
/// | --- | --- | --- |
/// | read up to | read mark | read (not by an older mark than the one shown) |
/// | unread mark | mark unread | read |
/// | pinned | pin chat | pin |
/// | mute | mute | mute |
/// | archived | archive | folder |
/// | delete | delete chat | presence |
///
/// A folder's pinned order is the folder's, not a chat's: it goes in the
/// log under the folder's own id ([pinnedOrderChatOf]), one order per
/// folder with the latest winning, and its end settles the folder's
/// pinned order on the local changes.
final class ChatListActionLog {
  /// The commands' way into [actions]; [follow] hears their ends through
  /// [addSettledListener].
  ChatListActionLog({
    required this.actions,
    required this.addSettledListener,
    required this.removeSettledListener,
  });

  /// The action log.
  final ChatActions actions;

  /// Registers a listener of each action's end.
  final void Function(void Function(ActionSettlement settlement) listener)
  addSettledListener;

  /// Removes it.
  final void Function(void Function(ActionSettlement settlement) listener)
  removeSettledListener;

  /// Puts [write] of [chat] in the log.
  void write(CachedChatId chat, ChatListWrite write) =>
      actions.put(ChatId.ofAccount(chat), actionOf(write));

  /// Takes [summary]'s unread mark off when the list shows one, as a chat
  /// does that opens, from its row or from outside the list: at once on
  /// [local], then in the log.
  void clearUnreadMark(ChatSummary summary, ChatListLocalChanges local) {
    final chat = summary.chat;
    // What the list shows: the user's unconfirmed change over the account's.
    final marked = switch (local.changeOf(chat, ChatListLocalSlot.read)) {
      null => summary.markedUnread,
      final change => change is ChatListLocalChange$MarkedUnread,
    };
    if (!marked) return;
    local.put(chat, const ChatListLocalChange.read());
    write(chat, const ChatListWrite.unreadMark(marked: false));
  }

  /// Puts [folder]'s pinned [order] in the log.
  void writePinnedOrder(ChatFolder folder, List<CachedChatId> order) =>
      actions.put(
        pinnedOrderChatOf(folder),
        ChatAction.pinnedOrder(folder, [for (final chat in order) chat.value]),
      );

  /// The id a folder's pinned order is logged under: no chat's id (those
  /// are numbers), and without `:`.
  static ChatId pinnedOrderChatOf(ChatFolder folder) =>
      ChatId('pinned-order-${folder.value}');

  /// The action a [write] is.
  static ChatAction actionOf(ChatListWrite write) => switch (write) {
    ChatListWrite$ReadUpTo(:final upTo) => ChatAction.readMark(upTo),
    ChatListWrite$UnreadMark(:final marked) => ChatAction.markUnread(
      unread: marked,
    ),
    ChatListWrite$Pinned(:final pinned) => ChatAction.pinChat(pinned: pinned),
    ChatListWrite$Mute(:final mute) => ChatAction.mute(mute),
    ChatListWrite$Archived(:final archived) => ChatAction.archive(
      archived: archived,
    ),
    ChatListWrite$Delete(:final how) => ChatAction.deleteChat(how),
  };

  /// The local slot an [action] settles; null for an action no command
  /// makes (a message's).
  static ChatListLocalSlot? slotOf(ChatAction action) => switch (action) {
    ChatAction$ReadMark() || ChatAction$MarkUnread() => ChatListLocalSlot.read,
    ChatAction$PinChat() => ChatListLocalSlot.pin,
    ChatAction$Mute() => ChatListLocalSlot.mute,
    ChatAction$Archive() => ChatListLocalSlot.folder,
    ChatAction$DeleteChat() => ChatListLocalSlot.presence,
    _ => null,
  };

  /// Settles [local]'s changes as their actions end, until the returned
  /// function is called.
  void Function() follow(ChatListLocalChanges local) {
    void onSettled(ActionSettlement settlement) {
      final pending = settlement.pending;
      final applied = switch (settlement) {
        ActionSettlement$Applied() => true,
        ActionSettlement$Rejected() || ActionSettlement$Dropped() => false,
      };
      if (pending.action case ChatAction$PinnedOrder(:final folder)) {
        local.settlePinnedOrder(folder, applied: applied);
        return;
      }
      final slot = slotOf(pending.action);
      if (slot == null) return;
      final chat = ChatId.ofOutbox(pending.chatId);
      // A read mark answered while the chat has read further: the newer
      // mark is still on its way, and its own answer settles the change.
      if ((pending.action, local.changeOf(chat, slot)) case (
        ChatAction$ReadMark(:final upTo),
        ChatListLocalChange$ReadUpTo(upTo: final shown),
      ) when shown > upTo) {
        return;
      }
      local.settle(chat, slot, applied: applied);
    }

    addSettledListener(onSettled);
    return () => removeSettledListener(onSettled);
  }
}
