import 'package:content_model/content_model.dart';

/// The operations of the `chatList` diagnostics events the chat list's
/// archive pull emits through `ChatDiagnostics.current`, each at the debug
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
  /// `offset`, `extent`.
  pullReleased,

  /// The list stopped after a pull's settle. `offset`, `row` (the archive
  /// row's state).
  pullSettled,

  /// The archive row's state changed. `from`, `to`, `offset`.
  rowState,
}
