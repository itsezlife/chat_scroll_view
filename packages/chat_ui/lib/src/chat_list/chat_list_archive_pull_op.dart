import 'package:content_model/content_model.dart';

/// The operations of the `chatList` diagnostics events the chat list's
/// archive pull and scroll emit through `ChatDiagnostics.current`, each at the debug
/// level.
///
/// Closed: an operation is added here with the path that emits it. Names are
/// stable, since logs filter by them. Offsets are logical pixels of the
/// list's scroll (0 is the archive row's top, the row's height the list's
/// top while the row is hidden); no event carries a chat's title.
enum ChatListArchivePullOp implements DiagnosticOp {
  /// The pull armed: released now, it reveals the row. `shown` (how far the
  /// row is in view), `extent` (the row's height).
  pullArmed,

  /// The pull went back under its line. `shown`, `extent`.
  pullDisarmed,

  /// The finger lifted from a pull. `outcome` (`reveal`, `conceal`),
  /// `offset`, `extent`, `shown` (how far the row was in view), `heldMs`
  /// (how long the pull's clock had run, absent when it was not running).
  pullReleased,

  /// The list stopped after a pull's settle. `offset`, `row` (the archive
  /// row's state).
  pullSettled,

  /// The archive row's state changed. `from`, `to`, `offset`.
  rowState,

  /// The list's new size moved its offset with no scroll (rows went from
  /// under a scrolled list, the hidden row came or went); the header
  /// hears the new offset after the frame. `from`, `to`, `scrolled` (what
  /// the header had last heard).
  offsetCorrected,
}
