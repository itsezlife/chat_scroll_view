import 'package:chat_outbox/chat_outbox.dart' show ChatAction;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatFilterWrite;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart' show ChatSummary, RichText;
import 'package:meta/meta.dart';

/// The user's changes to their account, sent to its server: the state of a
/// chat in the list, the chat filters, the contacts, the drafts and the
/// reactions seen. What
/// each one changed comes back through the account's update log.
///
/// Every command answers one [AccountCommandOutcome] and never throws for a
/// server that said no or could not be reached.
abstract interface class AccountCommands {
  /// Applies [action] of the chat [chatId] (a mark unread, a mute, a pin, an
  /// archive, a deleted chat, a folder's pinned order under the folder's own
  /// id); null when it is not the account's to take: a message's action, a
  /// chat of another source, or a read mark of a server that takes it with
  /// the chat's messages.
  Future<AccountCommandOutcome>? chatState(ChatId chatId, ChatAction action);

  /// Applies [write] to the user's chat filters.
  ///
  /// Not in the outbox's action log, unlike [chatState]: a write the server
  /// does not take now is over, and the filters it has show again.
  Future<AccountCommandOutcome> filter(ChatFilterWrite write);

  /// Makes the other user of the direct [chat] a contact ([contact]) or not;
  /// refused ([AccountCommandOutcome.notDirect]) for any other chat.
  Future<AccountCommandOutcome> contact(
    ChatSummary chat, {
    required bool contact,
  });

  /// Keeps [text] as the user's draft of the chat [chatId]; null or blank
  /// text clears it.
  Future<AccountCommandOutcome> draft(ChatId chatId, RichText? text);

  /// The user saw the reactions to their messages in the chat [chatId] (they
  /// opened it): none of it counts as unread any more. Done where the server
  /// counts none.
  Future<AccountCommandOutcome> reactionsSeen(ChatId chatId);
}

/// How a command ended.
@immutable
sealed class AccountCommandOutcome {
  const AccountCommandOutcome._();

  /// The server applied it, or held what it asks for already.
  const factory AccountCommandOutcome.done() = AccountCommandOutcome$Done;

  /// The server, or the command's own check, said no for [reason]: asking
  /// again changes nothing.
  const factory AccountCommandOutcome.refused(String reason) =
      AccountCommandOutcome$Refused;

  /// The server could not be reached, or could not answer now.
  const factory AccountCommandOutcome.unreachable() =
      AccountCommandOutcome$Unreachable;

  /// The refusal of a contact of a chat that is not direct.
  static const String notDirect = 'not_a_direct_chat';

  /// The refusal of a command that names a chat this server does not have.
  static const String unknownChat = 'unknown_chat';

  /// Whether the server has what the command asked for.
  bool get isDone => this is AccountCommandOutcome$Done;
}

/// [AccountCommandOutcome.done].
final class AccountCommandOutcome$Done extends AccountCommandOutcome {
  /// See [AccountCommandOutcome.done].
  const AccountCommandOutcome$Done() : super._();

  @override
  bool operator ==(Object other) => other is AccountCommandOutcome$Done;

  @override
  int get hashCode => (AccountCommandOutcome$Done).hashCode;

  @override
  String toString() => 'AccountCommandOutcome.done';
}

/// [AccountCommandOutcome.refused].
final class AccountCommandOutcome$Refused extends AccountCommandOutcome {
  /// See [AccountCommandOutcome.refused].
  const AccountCommandOutcome$Refused(this.reason) : super._();

  /// The server's short code, never the user's content.
  final String reason;

  @override
  bool operator ==(Object other) =>
      other is AccountCommandOutcome$Refused && other.reason == reason;

  @override
  int get hashCode => Object.hash(AccountCommandOutcome$Refused, reason);

  @override
  String toString() => 'AccountCommandOutcome.refused($reason)';
}

/// [AccountCommandOutcome.unreachable].
final class AccountCommandOutcome$Unreachable extends AccountCommandOutcome {
  /// See [AccountCommandOutcome.unreachable].
  const AccountCommandOutcome$Unreachable() : super._();

  @override
  bool operator ==(Object other) => other is AccountCommandOutcome$Unreachable;

  @override
  int get hashCode => (AccountCommandOutcome$Unreachable).hashCode;

  @override
  String toString() => 'AccountCommandOutcome.unreachable';
}
