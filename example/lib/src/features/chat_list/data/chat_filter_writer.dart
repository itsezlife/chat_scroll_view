import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatFilterWrite,
        ChatFilterWrite$Delete,
        ChatFilterWrite$Order,
        ChatFilterWrite$Pin,
        ChatFilterWrite$PinnedOrder,
        ChatFilterWrite$Save,
        ChatListLocalChanges;
import 'package:chat_scroll_view_example/src/features/chat/sync/demo_update_log.dart';

/// The server side of the user's chat filters: where the chat list's
/// filter commands (`ChatListCommands.saveFilter`, a pin in a filter, …)
/// send each [ChatFilterWrite].
///
/// Unlike the chats' own commands these are not in the outbox's action
/// log: a write the server does not take now (unreachable, refused) is
/// answered not applied, and the filters the server has show again.
abstract interface class ChatFilterWriter {
  /// Sends [write]; answers whether the server applied it.
  Future<bool> write(ChatFilterWrite write);

  /// Sends each write through [writer] and settles it on [local] when the
  /// answer comes: the commands' `writeFilter`.
  static void Function(ChatFilterWrite write) settling(
    ChatFilterWriter writer,
    ChatListLocalChanges local,
  ) => (write) async {
    var applied = false;
    try {
      applied = await writer.write(write);
    } finally {
      local.settleFilters(applied: applied);
    }
  };
}

/// The in-process demo server's side: the account's update log
/// ([DemoUpdateLog]), [latency] away, refused while [cut] says the server
/// cannot be reached.
final class DemoLogChatFilterWriter implements ChatFilterWriter {
  /// A writer over [log].
  const DemoLogChatFilterWriter(
    this.log, {
    required this.cut,
    this.latency = const Duration(milliseconds: 400),
  });

  /// The account's update log.
  final DemoUpdateLog log;

  /// Whether the server cannot be reached now.
  final bool Function() cut;

  /// How long a call takes.
  final Duration latency;

  @override
  Future<bool> write(ChatFilterWrite write) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (cut()) return false;
    switch (write) {
      case ChatFilterWrite$Save(:final filter):
        log.saveFilter(filter);
      case ChatFilterWrite$Delete(:final id):
        log.deleteFilter(id);
      case ChatFilterWrite$Order(:final ids):
        log.reorderFilters(ids);
      case ChatFilterWrite$Pin(:final id, :final chat, :final pinned):
        log.pinInFilter(id, chat.value, pinned: pinned);
      case ChatFilterWrite$PinnedOrder(:final id, :final chats):
        log.reorderFilterPinned(id, [for (final chat in chats) chat.value]);
    }
    return true;
  }
}
