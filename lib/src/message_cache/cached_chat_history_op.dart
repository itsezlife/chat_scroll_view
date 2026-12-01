import 'package:content_model/content_model.dart';

/// The operations of the `navigation` diagnostics events a
/// `CachedChatHistory` source emits through `ChatDiagnostics.current`,
/// correlated by chat.
///
/// Closed: an operation is added here with the path that emits it. Names are
/// stable, since logs filter by them. No event carries user content: ids,
/// counts and stage names only.
enum CachedChatHistoryOp implements DiagnosticOp {
  /// A span was answered from the cache (debug): `fromId`, `toId`, `count`.
  servedFromCache,

  /// A span answered from the cache was refreshed from the server (debug):
  /// `fromId`, `toId`, and `changed`, whether the server's differed.
  refreshed,

  /// The refresh of a span answered from the cache failed, the server not
  /// reached (info, with the error): `fromId`, `toId`. The span stays as
  /// served.
  refreshFailed,

  /// The cache could not be read or written, or a message in it did not
  /// decode (warning, with the error): `stage` (`read`, `write`, `put`,
  /// `delete`, `readBounds`, `writeBounds`, `decode`), and `messageId` for
  /// a decode. The source goes on without the cache.
  cacheFailed,
}
