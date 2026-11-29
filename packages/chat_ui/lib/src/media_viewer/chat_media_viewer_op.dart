import 'package:content_model/content_model.dart';

/// The operations of the `media` diagnostics events the chat-wide viewer
/// emits through `ChatDiagnostics.current`.
///
/// Closed: an operation is added here with the path that emits it. Names are
/// stable, since logs filter by them. No event carries user content: ids,
/// counts and enum names only.
enum ChatMediaViewerOp implements DiagnosticOp {
  /// The gallery's window over the chat's media list changed (debug): which
  /// load (`around`, `older`, `newer`, `refresh`), the list, and the counts
  /// before, in and after the window. Correlated by chat, the message the
  /// load was asked around, and its item.
  viewerWindow,

  /// The gallery pages the message alone (debug): `why` is `budget` (the
  /// list was not there in time; it may still take over), `failed`, or
  /// `noList` (a message on its way, a link preview's media).
  viewerAlone,
}
