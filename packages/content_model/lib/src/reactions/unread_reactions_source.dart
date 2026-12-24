import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/reactions/reactors_source.dart';

/// Where a chat's unread reactions are: the reactions to the user's own
/// messages they have not seen. How many there are is the chat summary's.
///
/// ## Failure
///
/// [oldest] throws [ReactionsUnreachable] when the server cannot be
/// reached; any other throw is the server refusing.
abstract interface class UnreadReactionsSource {
  /// The id of the oldest message of [chat] with an unread reaction, or
  /// null when every one is read.
  Future<int?> oldest(CachedChatId chat);
}
