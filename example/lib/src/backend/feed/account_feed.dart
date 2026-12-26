import 'package:content_model/content_model.dart';

/// A server that pushes the account's changes over one connection and answers
/// what the account is now, and keeps no log of what it pushed.
///
/// What was pushed while the connection was down is gone, and nothing it
/// pushes carries a number: whoever follows it learns that it missed something
/// from the connection alone ([follow]) and reads everything again. A device
/// follows it as an update log through `SyncSource$Feed`; a chat's messages
/// are read as any server's (`ChatHistoryRemote`).
///
/// Every request throws [SyncUnreachable] when the server cannot be reached;
/// any other throw is a refusal.
abstract interface class AccountFeed {
  /// Follows the account: [onEvent] with each change as it is pushed, in the
  /// server's order, and [onLink] each time the connection comes up or goes
  /// down, the first time it is up included.
  ///
  /// A connection can die with nothing said (a phone asleep): the side that
  /// owns the socket finds out, by a heartbeat, and says so here.
  ///
  /// The returned function stops it; calling it again does nothing, and no
  /// callback runs after it.
  void Function() follow({
    required void Function(SyncUpdate event) onEvent,
    required void Function({required bool up}) onLink,
  });

  /// A page of the user's chats as they are now, in the list's order: the
  /// first, or the one [after] names; at most [limit].
  Future<ChatListPage> chats({required int limit, PageToken? after});

  /// The chats of [ids] as they are now; one the user is not in is left out.
  Future<List<ChatSummary>> chatsById(Iterable<CachedChatId> ids);

  /// The user's chat filters as they are now, in order.
  Future<ChatFilters> filters();
}
