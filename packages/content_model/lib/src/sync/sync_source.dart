import 'package:content_model/src/collection/collection_contents.dart';
import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/sync/chat_filter.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/difference.dart';
import 'package:content_model/src/sync/sync_state.dart';
import 'package:content_model/src/sync/sync_update.dart';
import 'package:content_model/src/sync/update_batch.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// One page of the server's chat list: its [chats] and the token of the
/// [next] page.
@immutable
final class ChatListPage {
  /// The page's [chats] and the token of the [next] page, null on the last.
  /// The list is copied and then unmodifiable.
  ChatListPage(List<ChatSummary> chats, {this.next})
    : chats = List.unmodifiable(chats);

  /// The chats of the page, in the list's order.
  final List<ChatSummary> chats;

  /// The token to ask the next page with, or null when this is the last.
  /// Only the source that issued it reads it.
  final PageToken? next;

  @override
  bool operator ==(Object other) =>
      other is ChatListPage &&
      other.next == next &&
      ValueEquality.lists(other.chats, chats);

  @override
  int get hashCode => Object.hash(next, Object.hashAll(chats));

  @override
  String toString() =>
      'ChatListPage(${chats.length} chats${next == null ? ', last' : ''})';
}

/// Thrown by a [SyncSource] that could not reach the server (no connection,
/// a timeout, a transient server error): the sync keeps its cursor and
/// tries again on the next trigger.
final class SyncUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const SyncUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => 'SyncUnreachable($cause)';
}

/// The server side of account sync: the account's update log, its live feed
/// and the chat list.
///
/// The log is one per user, ordered, with a gapless cursor in commit order
/// ([SyncState.pts]). Every change the user must see is in it; typing and
/// online status are not.
///
/// ## Failure
///
/// Every request throws [SyncUnreachable] when the server cannot be reached;
/// any other throw is the server refusing or failing.
abstract interface class SyncSource {
  /// The server's present state: where a device with no state starts.
  Future<SyncState> state();

  /// What changed since [from], in order: [Difference.empty],
  /// [Difference.complete], [Difference.slice] (ask again from its state)
  /// or [Difference.tooLong].
  ///
  /// With a [limit] (the count cutoff of the first difference after a
  /// launch), more than [limit] updates since [from] answer
  /// [Difference.tooLong] at once: past that many, reloading the chat list
  /// costs less than listing them.
  Future<Difference> difference(SyncState from, {int? limit});

  /// A page of the user's chat list, in its order: the first when [after]
  /// is null, else the page [after] names (a [ChatListPage.next] of this
  /// source); at most [limit] chats.
  Future<ChatListPage> chats({required int limit, PageToken? after});

  /// The summaries of [ids] the user is in, in no order; an id the user is
  /// not in is left out.
  Future<List<ChatSummary>> chatsById(Iterable<CachedChatId> ids);

  /// The user's chat filters, in order: asked when the device starts with
  /// no state and after a difference too long, since the log keeps them
  /// current between ([SyncUpdate.filters]).
  Future<ChatFilters> filters();

  /// Starts the live feed: [onBatch] with each batch of the log as it
  /// arrives, and [onResubscribed] each time the feed is back after a drop
  /// (anything in between may be lost, so it is a reconnect). The first
  /// subscribe is not a resubscribe.
  ///
  /// The feed is best effort: a batch may arrive late, twice, out of order
  /// or never; the cursor tells. The returned function stops the feed;
  /// calling it again does nothing, and no callback runs after it.
  void Function() listen({
    required void Function(UpdateBatch batch) onBatch,
    required void Function() onResubscribed,
  });
}
