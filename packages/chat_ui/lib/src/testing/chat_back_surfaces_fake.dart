import 'package:chat_ui/src/back/chat_back_ladder.dart';
import 'package:chat_ui/src/back/chat_back_policy.dart';

/// [ChatBackSurfaces] in memory: a test sets what is open ([state]); each
/// call closes its layer there and adds itself to [log].
final class ChatBackSurfaces$Fake implements ChatBackSurfaces {
  /// Surfaces with [state] open; [canLeave] is what [leave] returns.
  ChatBackSurfaces$Fake({
    this.state = const ChatBackState(),
    this.canLeave = true,
  });

  @override
  ChatBackState state;

  /// Whether there is a page to go back to.
  bool canLeave;

  /// The steps carried out, in order; a [leave] that could not is one too.
  final List<ChatBackStep> log = [];

  @override
  void closeKeyboard() => _close(ChatBackStep.closeKeyboard, keyboard: false);

  @override
  void clearTextSelection() =>
      _close(ChatBackStep.clearTextSelection, textSelection: false);

  @override
  void clearSelection() => _close(
    ChatBackStep.clearSelection,
    textSelection: false,
    selection: false,
  );

  @override
  void closePanel() => _close(ChatBackStep.closePanel, panel: false);

  @override
  void endSearch() =>
      _close(ChatBackStep.endSearch, keyboard: false, search: false);

  @override
  bool leave() {
    log.add(ChatBackStep.leave);
    return canLeave;
  }

  void _close(
    ChatBackStep step, {
    bool keyboard = true,
    bool textSelection = true,
    bool selection = true,
    bool panel = true,
    bool search = true,
  }) {
    log.add(step);
    state = ChatBackState(
      optionsMenuOpen: state.optionsMenuOpen,
      messageMenuOpen: state.messageMenuOpen,
      keyboardOpen: state.keyboardOpen && keyboard,
      textSelection: state.textSelection && textSelection,
      selection: state.selection && selection,
      panelOpen: state.panelOpen && panel,
      searchOpen: state.searchOpen && search,
    );
  }
}
