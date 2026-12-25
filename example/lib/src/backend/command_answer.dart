import 'package:chat_outbox/chat_outbox.dart' show ChatActionAnswer;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';

/// An account command's outcome, as the outbox's action log hears it.
abstract final class CommandAnswer {
  /// The code of an action the account does not take.
  static const String unsupported = 'demo.unsupported';

  /// The answer of [command] once it ends; [unsupported] refused for none.
  static Future<ChatActionAnswer> of(
    Future<AccountCommandOutcome>? command,
  ) async => switch (await command) {
    AccountCommandOutcome$Done() => const ChatActionAnswer.applied(),
    AccountCommandOutcome$Refused(:final reason) => ChatActionAnswer.rejected(
      reason,
    ),
    AccountCommandOutcome$Unreachable() => const ChatActionAnswer.unreachable(),
    null => const ChatActionAnswer.rejected(unsupported),
  };
}
