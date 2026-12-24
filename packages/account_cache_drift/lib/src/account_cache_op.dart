import 'package:content_model/content_model.dart';

/// The operations of the `navigation` diagnostics events the account cache
/// emits through `ChatDiagnostics.current`, correlated by chat and message.
///
/// Closed: an operation is added here with the path that emits it. Names are
/// stable, since logs filter by them. No event carries user content.
enum AccountCacheOp implements DiagnosticOp {
  /// A stored message's reactions did not decode (warning, with the error);
  /// the message is read without any.
  reactionsUnreadable,
}
