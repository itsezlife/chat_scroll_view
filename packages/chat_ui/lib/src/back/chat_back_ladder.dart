import 'package:chat_ui/src/back/chat_back_policy.dart';

/// The layers of an open chat a back closes: the host's seam over the
/// controllers and routes that own them.
abstract interface class ChatBackSurfaces {
  /// What is open now, read anew for each back.
  ChatBackState get state;

  /// Lowers the soft keyboard and takes the focus from its field.
  void closeKeyboard();

  /// Ends the text selection inside one message.
  void clearTextSelection();

  /// Ends the message selection.
  void clearSelection();

  /// Closes the panel in the keyboard's place, or the popup panel.
  void closePanel();

  /// Ends the search; the keyboard goes with its field, and the chat stays
  /// where the last result put it.
  void endSearch();

  /// Leaves the chat and returns whether it did: false where there is
  /// nothing to go back to, or the chat is not a page (a preview).
  ///
  /// A host whose page vetoes pops to run this ladder pops outright here:
  /// asking again would land in the ladder once more.
  bool leave();
}

/// Runs a back in an open chat: closes the layer [ChatBackPolicy] names, or
/// leaves.
final class ChatBackLadder {
  /// A ladder over [surfaces].
  const ChatBackLadder(this.surfaces);

  /// The chat's layers.
  final ChatBackSurfaces surfaces;

  /// One back from [trigger]: closes at most one layer. Returns whether it
  /// left the chat.
  bool run(ChatBackTrigger trigger) {
    switch (ChatBackPolicy.resolve(surfaces.state, trigger)) {
      case ChatBackStep.closeOptionsMenu || ChatBackStep.messageMenu:
        // Their own surfaces take the back.
        break;
      case ChatBackStep.closeKeyboard:
        surfaces.closeKeyboard();
      case ChatBackStep.clearTextSelection:
        surfaces.clearTextSelection();
      case ChatBackStep.clearSelection:
        surfaces.clearSelection();
      case ChatBackStep.closePanel:
        surfaces.closePanel();
      case ChatBackStep.endSearch:
        surfaces.endSearch();
      case ChatBackStep.leave:
        return surfaces.leave();
    }
    return false;
  }
}
