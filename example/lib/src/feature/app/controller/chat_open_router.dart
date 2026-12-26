import 'dart:async';

import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_entry.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/chat_open_requests.dart';
import 'package:chat_ui/chat_ui.dart' show HeldOpen;
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/widgets.dart';

/// Opens the chats asked for from outside the chat list
/// ([ChatOpenRequests]: a tapped notification, the in-app banner) on the
/// app's navigator, as the chat's row does: held until its first frame.
///
/// | A request, with | Effect |
/// | --- | --- |
/// | a page, a sheet or another chat open | they close, then the chat opens over the first page: back returns to the list |
/// | a chat the account does not have | what is open closes; nothing opens |
/// | the app not shown yet (the tap launched it) | it waits for [follow] |
final class ChatOpenRouter {
  /// Opens on [navigator]'s navigator.
  ///
  /// [entryOf] answers what a chat opens as, null for none; [onOpen] hears
  /// a chat about to open; [chat] builds its page.
  ChatOpenRouter({
    required this.navigator,
    required this.entryOf,
    required this.onOpen,
    required this.chat,
  });

  /// The app's navigator, once it is mounted.
  final NavigatorState? Function() navigator;

  /// What a chat opens as.
  final ChatListEntry? Function(CachedChatId chat) entryOf;

  /// A chat is about to open.
  final void Function(CachedChatId chat) onOpen;

  /// The page of an entry's chat.
  final Widget Function(BuildContext context, ChatListEntry entry) chat;

  final HeldOpen _opens = HeldOpen();
  void Function()? _$stop;

  /// Opens every chat [requests] asks for from now on, the waiting one
  /// first. Called once the navigator is mounted and not while it builds: a
  /// waiting request pushes at once.
  void follow(ChatOpenRequests requests) {
    _$stop?.call();
    _$stop = requests.listen(_open);
  }

  /// Opens the chat [id], as a request does.
  void open(CachedChatId id) => _open(id);

  void _open(CachedChatId id) {
    final navigator = this.navigator();
    if (navigator == null) return;
    navigator.popUntil((route) => route.isFirst);
    final entry = entryOf(id);
    if (entry == null) return;
    onOpen(id);
    unawaited(
      _opens.push(
        navigator,
        AppPageRoute<void>(builder: (context) => chat(context, entry)),
      ),
    );
  }

  /// Stops following; later requests wait for the next follower.
  void dispose() {
    _$stop?.call();
    _$stop = null;
    _opens.dispose();
  }
}
