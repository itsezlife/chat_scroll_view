import 'package:content_model/src/data/message_cache.dart';

/// Tells the server which messages the user opened (played or viewed).
///
/// The server's answer is not this call's: the flag comes back to every
/// device of the account through the update log, this one included.
///
/// ## Offline
///
/// [opened] completes once the ids are kept, not once they are sent. The
/// host sends them in batches, and again after a failure or a restart, so an
/// opened message is never lost to a dropped link.
///
/// ## Failure
///
/// The future fails only when the ids could not be kept.
abstract interface class ContentOpenedReport {
  /// The user opened [messages] of [chat]. An id told twice, or one the
  /// server has as opened already, changes nothing.
  Future<void> opened(CachedChatId chat, Set<int> messages);
}
