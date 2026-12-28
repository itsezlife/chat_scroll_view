import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_header_action.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart' show ChatKind;
import 'package:flutter/widgets.dart';

/// What of a chat's page stands before its chat is there: the header with its
/// search, what stands for the messages, and the places of all that goes on
/// as the chat lands.
///
/// The page before the chat and the open chat lay out the same widgets, each
/// under its key, so nothing of them starts again: a back that left the page
/// stays shut, an open menu stays open, the field keeps its text, its focus
/// and its keyboard, and the form of the wait leaves over the rows.
final class ChatPageChrome {
  /// The chrome of a chat of [kind] that begins to open, by [policy].
  ChatPageChrome({required ChatOpeningPolicy policy, required ChatKind kind})
    : opening = ChatOpeningController(policy: policy, kind: kind) {
    search.addListener(_onSearch);
  }

  /// The header's mode and the guard on its buttons.
  final ChatHeaderController<ChatHeaderAction> header = ChatHeaderController();

  /// The search: a query submitted before the chat is there runs with it.
  final ChatSearchController search = ChatSearchController();

  /// What stands for the messages.
  final ChatOpeningController opening;

  /// Whether the header's more-options menu is open.
  bool isMenuOpen = false;

  /// The header's place in the page.
  final GlobalKey headerKey = GlobalKey(debugLabel: 'ChatHeader');

  /// The place of what stands for the messages.
  final GlobalKey formsKey = GlobalKey(debugLabel: 'ChatOpeningForms');

  /// The place of the page's frame: its bulletins, its recording, its panel.
  final GlobalKey frameKey = GlobalKey(debugLabel: 'ChatFrame');

  /// The composer's place in the page.
  final GlobalKey composerKey = GlobalKey(debugLabel: 'ChatComposer');

  /// The composer's glass island.
  final GlobalKey islandKey = GlobalKey(debugLabel: 'ComposerGlass');

  /// The box a popup panel is placed in.
  final GlobalKey panelSpace = GlobalKey(debugLabel: 'PanelSpace');

  void _onSearch() => header.setSearchOpen(open: search.isOpen);

  /// Frees the controllers.
  void dispose() {
    search
      ..removeListener(_onSearch)
      ..dispose();
    opening.dispose();
    header.dispose();
  }
}
