import 'package:chat_scroll_view_example/src/feature/message/model/message_reactions_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_reactions.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatReactions, ChatReactionsHost, PendingReactions, ReactionRules;
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_reactions.dart';

/// A chat whose messages the server has, none with a reaction, that allows
/// every one.
final class ChatReactionsHost$Fake extends Fake implements ChatReactionsHost {
  /// What a message's menu takes of such a chat, with the bundled reactions:
  /// the strip alone.
  static MessageMenuReactions menu() {
    final chat = ChatReactions(
      chat: const CachedChatId('chat'),
      host: ChatReactionsHost$Fake(),
    );
    addTearDown(chat.dispose);
    return MessageMenuReactions(
      binding: MessageReactionsBinding(chat: chat, set: TestReactions.bundled),
      recents: () => const [],
    );
  }

  @override
  UserId get me => const UserId(1);

  @override
  final ReactorsSource reactors = _NoReactors();

  @override
  ReactionRules get rules => const ReactionRules();

  @override
  bool takesReactionsAt(int id) => true;

  @override
  int? serverIdAt(int id) => id;

  @override
  MessageReactions? serverReactionsAt(int id) => null;

  @override
  PendingReactions? pendingOf(int message) => null;
}

/// Asked by nothing: no message has a reaction.
final class _NoReactors extends Fake implements ReactorsSource {}
