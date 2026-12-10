import 'package:chat_ui/src/chat_list/chat_avatar.dart';
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/widgets.dart';

/// Who the chats are, told once by the host for every surface that shows a
/// chat: which chat is the user's own saved chat ([isSaved]) and how a
/// chat's picture is drawn over its placeholder ([avatarBuilder]).
///
/// Every [ChatAvatar] under it asks it, so a chat looks the same in its list
/// row, its header, its preview, a question about it and a picker: the
/// saved chat's bookmark everywhere, never its initials in one place. The
/// host mounts it above its navigator, so routes, sheets and alerts see it.
///
/// Whether a chat is the saved one is the account's fact (the chat with the
/// user), not the chat's kind: the server lists it as a direct chat. A host
/// that builds a `ChatListActionPolicy` reads it from here too, so the list's
/// actions (no archive, no mute for the saved chat) follow the same answer.
class ChatIdentityScope extends InheritedWidget {
  /// Tells [child] which chat is saved and how pictures are drawn.
  const ChatIdentityScope({
    required this.isSaved,
    required super.child,
    this.avatarBuilder,
    super.key,
  });

  /// Whether [chat] is the user's own saved chat.
  final bool Function(CachedChatId chat) isSaved;

  /// Draws a chat's picture over its placeholder; null draws the
  /// placeholder alone. Never asked for the saved chat, which has no
  /// picture of its own.
  final ChatAvatarBuilder? avatarBuilder;

  /// The nearest scope above [context], or null; [context] rebuilds when it
  /// changes.
  static ChatIdentityScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatIdentityScope>();

  /// Whether [chat] is the saved chat by the scope above [context], without
  /// a dependency: for a callback that asks once, outside a build. False
  /// with no scope.
  static bool isSavedIn(BuildContext context, CachedChatId chat) =>
      context.getInheritedWidgetOfExactType<ChatIdentityScope>()?.isSaved(
        chat,
      ) ??
      false;

  @override
  bool updateShouldNotify(ChatIdentityScope oldWidget) =>
      oldWidget.isSaved != isSaved || oldWidget.avatarBuilder != avatarBuilder;
}
