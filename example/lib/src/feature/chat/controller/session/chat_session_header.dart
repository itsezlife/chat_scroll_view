import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_search.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_header_action.dart';
import 'package:chat_ui/chat_ui.dart' show ChatHeaderController;

/// What the chat's header shows, as the search and the selection of the open
/// chat stand.
final class ChatSession$Header {
  /// The header over the search of [search] and the selection's actions of
  /// [commands]: [shown], the header already on the page, or one of its own.
  ChatSession$Header(
    TeardownStack teardowns, {
    required ChatSession$Commands commands,
    required ChatSession$Search search,
    ChatHeaderController<ChatHeaderAction>? shown,
  }) : _commands = commands,
       _search = search {
    controller =
        shown ??
        teardowns.own(
          ChatHeaderController(),
          (controller) => controller.dispose(),
        );
    _onSearch();
    _onSelection();
    commands.selectionActions.addListener(_onSelection);
    teardowns.add(() => commands.selectionActions.removeListener(_onSelection));
    search.controller.addListener(_onSearch);
    teardowns.add(() => search.controller.removeListener(_onSearch));
  }

  final ChatSession$Commands _commands;
  final ChatSession$Search _search;

  /// The header's mode, its selection and the guard on its back.
  late final ChatHeaderController<ChatHeaderAction> controller;

  /// Whether the more-options menu is open: a back closes it first.
  bool isMenuOpen = false;

  void _onSelection() {
    final (:count, :actions) = _commands.selectionActions.value;
    controller.setSelection(count, actions: actions);
  }

  void _onSearch() => controller.setSearchOpen(open: _search.controller.isOpen);
}
