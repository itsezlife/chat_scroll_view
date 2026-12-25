import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart' show MessageReactions;
import 'package:flutter/rendering.dart' show Rect;

/// One chat's unread reactions over the app's action log and the chat's
/// screen: the reads go to the log, the rest is the screen's.
final class ChatUnreadReactionsHost implements UnreadReactionsHost {
  /// The reads of [chatId] in [actions]; [clipOf], [moving],
  /// [scrollTo] (by the server's id) and [scrollBy] are the screen's.
  const ChatUnreadReactionsHost({
    required this.chatId,
    required this.actions,
    required this.follow,
    required this.clipOf,
    required this.moving,
    required this.scrollTo,
    required this.scrollBy,
  });

  /// The chat.
  final ChatId chatId;

  /// The app's action log.
  final ChatActions actions;

  /// See [UnreadReactionsHost.followReactions].
  final void Function() Function(
    void Function(int message, MessageReactions? reactions) told,
  )
  follow;

  /// See [UnreadReactionsHost.clip].
  final Rect? Function() clipOf;

  /// See [UnreadReactionsHost.isMoving].
  final bool Function() moving;

  /// See [UnreadReactionsHost.goTo].
  final Future<void> Function(int message) scrollTo;

  /// See [UnreadReactionsHost.scrollDown].
  final Future<void> Function(double by) scrollBy;

  @override
  Rect? get clip => clipOf();

  @override
  bool get isMoving => moving();

  @override
  UnreadReactionReads get pending {
    final reads = actions.reactionReadsOf(chatId);
    return (messages: reads.messages, all: reads.all);
  }

  @override
  void Function() followReactions(
    void Function(int message, MessageReactions? reactions) told,
  ) => follow(told);

  @override
  void read(Set<int> messages) =>
      actions.put(chatId, ChatAction.readReactions(messages));

  @override
  void readAll() => actions.put(chatId, const ChatAction.readAllReactions());

  @override
  Future<void> goTo(int message) => scrollTo(message);

  @override
  Future<void> scrollDown(double by) => scrollBy(by);
}
