import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatFilterWrite, ChatListLocalChanges;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:flutter/foundation.dart' show ValueChanged;

/// The chat list's filter writes (`ChatListCommands.saveFilter`, a pin in a
/// filter, …) sent to the account's server, each settled on the list's local
/// change when its answer comes: one the server did not take (refused, or
/// not reached) shows the filters it has again, and is told to the page the
/// user is on ([addNotTakenListener]).
final class ChatListFilterWrites {
  /// Sends through [commands] and settles on [local].
  ChatListFilterWrites(this._commands, this._local);

  final AccountCommands _commands;
  final ChatListLocalChanges _local;
  final List<ValueChanged<AccountCommandOutcome>> _$notTaken = [];

  /// Tells [listener] of each write the server did not take, once the
  /// filters are back, for a notice.
  ///
  /// Only the listener added last hears it: the chat list listens for its
  /// own page, and a page opened over it that changes the folders too
  /// listens while it is open, so the notice shows once, on the page over
  /// the others. Adding a listener twice is a no-op.
  void addNotTakenListener(ValueChanged<AccountCommandOutcome> listener) {
    if (!_$notTaken.contains(listener)) _$notTaken.add(listener);
  }

  /// Stops [listener]; the one added before it hears the next.
  void removeNotTakenListener(ValueChanged<AccountCommandOutcome> listener) =>
      _$notTaken.remove(listener);

  /// Sends [write]: the commands' `writeFilter`.
  Future<void> write(ChatFilterWrite write) async {
    AccountCommandOutcome? outcome;
    try {
      outcome = await _commands.filter(write);
    } finally {
      _local.settleFilters(applied: outcome?.isDone ?? false);
    }
    if (!outcome.isDone) _$notTaken.lastOrNull?.call(outcome);
  }
}
