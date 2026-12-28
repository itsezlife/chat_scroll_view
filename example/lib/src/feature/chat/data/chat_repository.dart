import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_opening.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';

/// Opens the app's chats.
abstract interface class ChatRepository {
  /// Whether a chat's id names the same conversation at the next launch
  /// ([OpenedChat.outlivesLaunch]), known before one is read.
  bool get outlivesLaunch;

  /// Reads [chatId] until it can be shown. [kind] is the class of the
  /// conversation, which the marks of the user's messages follow.
  ///
  /// A chat opened before in the app's run comes back with the source it had.
  /// Fails with what kept the chat's messages from being read; the next call
  /// tries again.
  Future<OpenedChat> open(
    ChatId chatId, {
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
  });
}

/// The account's chats: each opens over its history, on whichever server the
/// account is.
final class ChatRepository$Account implements ChatRepository {
  /// Chats whose histories [history] opens. [outlivesLaunch] is whether their
  /// ids name the same conversations at the next launch.
  const ChatRepository$Account({
    required ChatOpening opening,
    required Future<ChatHistory> Function(ChatId chatId) history,
    required this.outlivesLaunch,
  }) : _opening = opening,
       _history = history;

  final ChatOpening _opening;
  final Future<ChatHistory> Function(ChatId chatId) _history;

  @override
  final bool outlivesLaunch;

  @override
  Future<OpenedChat> open(
    ChatId chatId, {
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
  }) => _opening.open(
    chatId,
    kind: kind,
    load: () => _history(chatId),
    outlivesLaunch: outlivesLaunch,
  );
}
