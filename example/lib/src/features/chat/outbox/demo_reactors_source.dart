import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:content_model/content_model.dart';

/// Who reacted, from the demo's in-process [server]. A cursor is how many
/// reactors came before; it never fails.
final class DemoReactorsSource implements ReactorsSource {
  /// Reads [server].
  const DemoReactorsSource(this.server);

  /// The demo's server.
  final DemoChatServer server;

  @override
  Future<ReactorsPage> page(
    CachedChatId chat,
    int message, {
    required int limit,
    Reaction? only,
    String? cursor,
  }) async {
    final all = [
      for (final reactor in server.reactorsOf('$chat', message))
        if (only == null || reactor.reaction == only) reactor,
    ];
    final start = math.min(int.parse(cursor ?? '0'), all.length);
    final end = math.min(start + limit, all.length);
    return ReactorsPage(
      all.sublist(start, end),
      total: all.length,
      nextCursor: end < all.length ? '$end' : null,
    );
  }
}

/// Where a demo chat's unread reactions are, from the in-process server.
final class DemoUnreadReactionsSource implements UnreadReactionsSource {
  /// Reads [server].
  const DemoUnreadReactionsSource(this.server);

  /// The demo's server.
  final DemoChatServer server;

  @override
  Future<int?> oldest(CachedChatId chat) async =>
      server.oldestUnreadReactionIn('$chat');
}
