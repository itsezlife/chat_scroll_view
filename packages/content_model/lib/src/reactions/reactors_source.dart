import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/reactions/message_reactions.dart';
import 'package:content_model/src/reactions/reaction.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// Thrown by a [ReactorsSource] or an [UnreadReactionsSource] that could
/// not reach the server: the caller may ask again.
final class ReactionsUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const ReactionsUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => 'ReactionsUnreachable($cause)';
}

/// One page of a message's reactors.
@immutable
final class ReactorsPage {
  /// [reactors], of [total] in the whole list; [nextCursor] when more
  /// follow.
  const ReactorsPage(this.reactors, {required this.total, this.nextCursor});

  /// This page's, the newest first.
  final List<Reactor> reactors;

  /// How many the whole list holds, under the same filter.
  final int total;

  /// What asks for the next page, or null on the last one.
  final String? nextCursor;

  @override
  bool operator ==(Object other) =>
      other is ReactorsPage &&
      ValueEquality.lists(other.reactors, reactors) &&
      other.total == total &&
      other.nextCursor == nextCursor;

  @override
  int get hashCode => Object.hash(Object.hashAll(reactors), total, nextCursor);

  @override
  String toString() =>
      'ReactorsPage(${reactors.length} of $total'
      '${nextCursor == null ? '' : ', more'})';
}

/// Who reacted to a message, page by page.
///
/// ## Failure
///
/// [page] throws [ReactionsUnreachable] when the server cannot be reached;
/// any other throw is the server refusing. Neither changes what the caller
/// already read.
abstract interface class ReactorsSource {
  /// Up to [limit] (at least 1) reactors of [message] in [chat], the newest
  /// first: from the start, or after the page that gave [cursor]. With
  /// [only], those who chose that reaction.
  ///
  /// A cursor is good for the [only] it came with. A message whose reactors
  /// the user may not read ([MessageReactions.canSeeList]), or that has
  /// none, answers an empty page of 0.
  Future<ReactorsPage> page(
    CachedChatId chat,
    int message, {
    required int limit,
    Reaction? only,
    String? cursor,
  });
}
