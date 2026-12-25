import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatFilterWrite, ChatListLocalChanges;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';

/// The chat list's filter writes (`ChatListCommands.saveFilter`, a pin in a
/// filter, …) sent to the account's server, each settled on the list's local
/// change when its answer comes: one the server did not take (refused, or
/// not reached) shows the filters it has again.
final class ChatListFilterWrites {
  /// Sends through [commands] and settles on [local].
  const ChatListFilterWrites(this._commands, this._local);

  final AccountCommands _commands;
  final ChatListLocalChanges _local;

  /// Sends [write]: the commands' `writeFilter`.
  Future<void> write(ChatFilterWrite write) async {
    var applied = false;
    try {
      applied = (await _commands.filter(write)).isDone;
    } finally {
      _local.settleFilters(applied: applied);
    }
  }
}
