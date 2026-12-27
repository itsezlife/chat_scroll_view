import 'package:chat_scroll_view_example/src/feature/chat/model/chat_header_action.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart' show ChatKind;
import 'package:flutter/widgets.dart';

/// What of a chat's page is older than its chat: the header, and what stands
/// for the messages until they are there.
///
/// The page before the chat and the open chat lay out the same two widgets,
/// each under its key, so nothing of them starts again as the chat lands: a
/// back that left the page stays shut, an open menu stays open, and the
/// form of the wait leaves over the rows.
final class ChatPageChrome {
  /// The chrome of a chat of [kind] that begins to open, by [policy].
  ChatPageChrome({required ChatOpeningPolicy policy, required ChatKind kind})
    : opening = ChatOpeningController(policy: policy, kind: kind);

  /// The header's mode and the guard on its buttons.
  final ChatHeaderController<ChatHeaderAction> header = ChatHeaderController();

  /// What stands for the messages, and the press that waits for the chat.
  final ChatOpeningController opening;

  /// Whether the header's more-options menu is open.
  bool isMenuOpen = false;

  /// The press the chat landed with, until it is done.
  ChatOpeningPress? _landed;

  /// The header's place in the page.
  final GlobalKey headerKey = GlobalKey(debugLabel: 'ChatHeader');

  /// The place of what stands for the messages.
  final GlobalKey formsKey = GlobalKey(debugLabel: 'ChatOpeningForms');

  /// The chat is there.
  void land() => _landed = opening.land();

  /// The press the chat landed with, once.
  ChatOpeningPress? takeLanded() {
    final landed = _landed;
    _landed = null;
    return landed;
  }

  /// Frees the two controllers.
  void dispose() {
    opening.dispose();
    header.dispose();
  }
}
