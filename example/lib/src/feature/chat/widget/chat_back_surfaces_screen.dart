import 'dart:async';

import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_session.dart';
import 'package:chat_ui/chat_ui.dart' show ChatBackState, ChatBackSurfaces;
import 'package:flutter/widgets.dart';

/// The layers a back closes in the chat on screen: those of its session, the
/// soft keyboard, the header's menu, and the page itself.
final class ChatBackSurfaces$Screen implements ChatBackSurfaces {
  /// The layers of [session], on the page [context] is in.
  const ChatBackSurfaces$Screen({
    required BuildContext context,
    required ChatSession session,
    required SoftKeyboardPort softKeyboard,
    required bool optionsMenuOpen,
  }) : _context = context,
       _session = session,
       _softKeyboard = softKeyboard,
       _optionsMenuOpen = optionsMenuOpen;

  final BuildContext _context;
  final ChatSession _session;
  final SoftKeyboardPort _softKeyboard;
  final bool _optionsMenuOpen;

  @override
  ChatBackState get state {
    final selection = _session.viewport.selection;
    final input = _session.composer.input;
    return ChatBackState(
      optionsMenuOpen: _optionsMenuOpen,
      keyboardOpen: input.keyboardUp,
      messageMenuOpen: _session.commands.menu.isPresenting,
      textSelection: selection.isTextSelectionActive,
      selection: selection.isSelectionMode,
      panelOpen: input.isPanelVisible,
      searchOpen: _session.search.controller.isOpen,
    );
  }

  @override
  void closeKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(_softKeyboard.hide());
  }

  @override
  void clearTextSelection() => _session.viewport.selection.clearTextSelection();

  @override
  void clearSelection() => _session.viewport.selection.clear();

  @override
  void closePanel() => unawaited(_session.composer.input.handleBack());

  @override
  void endSearch() {
    FocusManager.instance.primaryFocus?.unfocus();
    _session.search.controller.close();
  }

  // `pop`, not `maybePop`: the chat's pop scope vetoes every pop to close its
  // own layers first, so `maybePop` would land here again.
  @override
  bool leave() {
    // Out of any route: a chat that was a preview, its card still bouncing,
    // not pushed yet. The navigator's top is another page.
    if (ModalRoute.of(_context) == null) return false;
    final navigator = Navigator.of(_context);
    if (!navigator.canPop()) return false;
    navigator.pop();
    return true;
  }
}
