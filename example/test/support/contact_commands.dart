import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:content_model/content_model.dart';

/// Account commands that take contacts alone: each change waits for the
/// test's [answer].
final class ContactCommands implements AccountCommands {
  /// The changes asked for, in order.
  final List<(CachedChatId, bool)> asked = [];

  final List<Completer<AccountCommandOutcome>> _waiting = [];

  /// Answers the oldest change that waits.
  void answer(AccountCommandOutcome outcome) =>
      _waiting.removeAt(0).complete(outcome);

  /// Throws from the oldest change that waits.
  void fail(Object error) => _waiting.removeAt(0).completeError(error);

  @override
  Future<AccountCommandOutcome> contact(
    ChatSummary chat, {
    required bool contact,
  }) {
    asked.add((chat.chat, contact));
    final completer = Completer<AccountCommandOutcome>();
    _waiting.add(completer);
    return completer.future;
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Only contacts are changed here');
}
