import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_page_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_lead.dart';
import 'package:chat_ui/chat_ui.dart' show ChatBackState, ChatBackSurfaces;
import 'package:flutter/widgets.dart';

/// The layers a back closes in the chat's page: those of its composer, its
/// search and, once the chat is there, its session, the soft keyboard, the
/// header's menu, and the page itself.
final class ChatBackSurfaces$Screen implements ChatBackSurfaces {
  /// The layers over [chrome] and [lead], where it could be made, and those of [session] where the
  /// chat is there, on the page [context] is in.
  const ChatBackSurfaces$Screen({
    required BuildContext context,
    required ChatPageChrome chrome,
    required ChatLead? lead,
    required ChatSession? session,
    required SoftKeyboardPort softKeyboard,
  }) : _context = context,
       _chrome = chrome,
       _lead = lead,
       _session = session,
       _softKeyboard = softKeyboard;

  final BuildContext _context;
  final ChatPageChrome _chrome;
  final ChatLead? _lead;
  final ChatSession? _session;
  final SoftKeyboardPort _softKeyboard;

  ChatSelectionController? get _selection => _session?.viewport.selection;

  @override
  ChatBackState get state => ChatBackState(
    optionsMenuOpen: _chrome.isMenuOpen,
    keyboardOpen: _lead?.input.keyboardUp ?? false,
    messageMenuOpen: _session?.commands.menu.isPresenting ?? false,
    textSelection: _selection?.isTextSelectionActive ?? false,
    selection: _selection?.isSelectionMode ?? false,
    panelOpen: _lead?.input.isPanelVisible ?? false,
    searchOpen: _chrome.search.isOpen,
  );

  @override
  void closeKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(_softKeyboard.hide());
  }

  @override
  void clearTextSelection() => _selection?.clearTextSelection();

  @override
  void clearSelection() => _selection?.clear();

  @override
  void closePanel() => unawaited(_lead?.input.handleBack());

  @override
  void endSearch() {
    FocusManager.instance.primaryFocus?.unfocus();
    _chrome.search.close();
  }

  // `pop`, not `maybePop`: the chat's pop scope vetoes every pop to close its
  // own layers first, so `maybePop` would land here again.
  @override
  bool leave() {
    // Out of any route: a chat that was a preview, its card still bouncing,
    // not pushed yet. The navigator's top is another page.
    final route = ModalRoute.of(_context);
    if (route == null) return false;
    // Nor while the page still slides in, as the system's back does not, or
    // from under another page.
    if (_session == null &&
        (!route.isCurrent ||
            route.popDisposition == RoutePopDisposition.doNotPop)) {
      return false;
    }
    final navigator = Navigator.of(_context);
    if (!navigator.canPop()) return false;
    navigator.pop();
    return true;
  }
}
