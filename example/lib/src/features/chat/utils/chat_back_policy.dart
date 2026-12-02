import 'package:flutter/foundation.dart';

/// Where a back came from.
enum ChatBackTrigger {
  /// The platform's back: the system button or gesture, or a desktop's
  /// pop key.
  system,

  /// The back button of the chat's header (an X while messages are
  /// selected).
  header,
}

/// What one back does in the chat: the first of the chat's own layers it
/// closes, or leaving the chat when none is open.
enum ChatBackStep {
  /// Closes the header's more-options menu. Its own page takes the back
  /// before the chat sees it; the step names what the user sees.
  closeOptionsMenu,

  /// Lowers the soft keyboard and nothing else. A platform whose keyboard
  /// takes the back itself does this before the app is asked.
  closeKeyboard,

  /// Nothing: the open message menu closes itself on the back.
  messageMenu,

  /// Ends the text selection inside one message.
  clearTextSelection,

  /// Ends the message selection; the header leaves its selection mode.
  clearSelection,

  /// Closes the panel in the keyboard's place, or the popup panel.
  closePanel,

  /// Ends the search: the header comes back, the results go, the chat stays
  /// where the last result put it.
  endSearch,

  /// Leaves the chat.
  leave,
}

/// What of the chat is open when a back arrives.
@immutable
final class ChatBackState {
  /// The chat with what is open in it; nothing by default.
  const ChatBackState({
    this.optionsMenuOpen = false,
    this.keyboardOpen = false,
    this.messageMenuOpen = false,
    this.textSelection = false,
    this.selection = false,
    this.panelOpen = false,
    this.searchOpen = false,
  });

  /// The header's more-options menu is up.
  final bool optionsMenuOpen;

  /// The soft keyboard is up (for the composer or the search field).
  final bool keyboardOpen;

  /// A message's menu is up.
  final bool messageMenuOpen;

  /// A text range inside one message is selected.
  final bool textSelection;

  /// Messages are selected.
  final bool selection;

  /// The panel (emoji, stickers, GIFs) is up.
  final bool panelOpen;

  /// The search is open in the header.
  final bool searchOpen;

  @override
  bool operator ==(Object other) =>
      other is ChatBackState &&
      other.optionsMenuOpen == optionsMenuOpen &&
      other.keyboardOpen == keyboardOpen &&
      other.messageMenuOpen == messageMenuOpen &&
      other.textSelection == textSelection &&
      other.selection == selection &&
      other.panelOpen == panelOpen &&
      other.searchOpen == searchOpen;

  @override
  int get hashCode => Object.hash(
    optionsMenuOpen,
    keyboardOpen,
    messageMenuOpen,
    textSelection,
    selection,
    panelOpen,
    searchOpen,
  );

  @override
  String toString() =>
      'ChatBackState(optionsMenu: $optionsMenuOpen, keyboard: $keyboardOpen, '
      'messageMenu: $messageMenuOpen, textSelection: $textSelection, '
      'selection: $selection, panel: $panelOpen, search: $searchOpen)';
}

/// The order in which back closes the chat's layers, one per back.
///
/// The platform's back closes the innermost layer first: the menu over
/// everything, then the keyboard (a platform's keyboard takes the back
/// before the app does), the message menu, the text selection, the message
/// selection, the panel, the search; with nothing open it leaves the chat.
/// So in search, a back with the keyboard up lowers it, the next ends the
/// search, and only the one after leaves.
///
/// The header's back acts on what the header shows: an X ends the message
/// selection, the search's back ends the search (and the keyboard goes with
/// its field), and otherwise it leaves at once, whatever else is open below.
/// The menu covers the header, so a back there closes the menu first.
abstract final class ChatBackPolicy {
  /// What a back from [trigger] does in [state].
  static ChatBackStep resolve(ChatBackState state, ChatBackTrigger trigger) =>
      switch (trigger) {
        ChatBackTrigger.system => _system(state),
        ChatBackTrigger.header => _header(state),
      };

  static ChatBackStep _system(ChatBackState state) => switch (state) {
    ChatBackState(optionsMenuOpen: true) => ChatBackStep.closeOptionsMenu,
    ChatBackState(keyboardOpen: true) => ChatBackStep.closeKeyboard,
    ChatBackState(messageMenuOpen: true) => ChatBackStep.messageMenu,
    ChatBackState(textSelection: true) => ChatBackStep.clearTextSelection,
    ChatBackState(selection: true) => ChatBackStep.clearSelection,
    ChatBackState(panelOpen: true) => ChatBackStep.closePanel,
    ChatBackState(searchOpen: true) => ChatBackStep.endSearch,
    _ => ChatBackStep.leave,
  };

  static ChatBackStep _header(ChatBackState state) => switch (state) {
    ChatBackState(optionsMenuOpen: true) => ChatBackStep.closeOptionsMenu,
    ChatBackState(selection: true) => ChatBackStep.clearSelection,
    ChatBackState(searchOpen: true) => ChatBackStep.endSearch,
    _ => ChatBackStep.leave,
  };
}
