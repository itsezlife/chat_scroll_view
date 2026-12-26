import 'dart:math' as math;

import 'package:chat_capabilities/chat_capabilities.dart'
    show ReactionCapabilities;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';

/// The reactions of the in-process server; a chat's rules are among its rights
/// ([AccountChats$Fake.facts]).
final class AccountReactions$Fake implements AccountReactions {
  /// The reactions of [_server].
  const AccountReactions$Fake(this._server);

  final ChatServer$Fake _server;

  @override
  Future<AvailableReactions> available() =>
      _reach(_server.availableReactions());

  /// The answer of [call], a server not reached told as the reactions' seams
  /// tell it.
  static Future<T> _reach<T>(Future<T> call) async {
    try {
      return await call;
    } on ChatServerUnreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(ReactionsUnreachable(error), stackTrace);
    }
  }

  @override
  ReactorsSource get reactors => ReactorsSource$Fake(_server);

  @override
  UnreadReactionsSource get unread => UnreadReactionsSource$Fake(_server);

  @override
  Future<ReactionCapabilities>? rightsIn(ChatId chat) => null;
}

/// Who reacted, from the demo's in-process [server]. A cursor is how many
/// reactors came before.
final class ReactorsSource$Fake implements ReactorsSource {
  /// Reads [server].
  const ReactorsSource$Fake(this.server);

  /// The demo's server.
  final ChatServer$Fake server;

  @override
  Future<ReactorsPage> page(
    CachedChatId chat,
    int message, {
    required int limit,
    Reaction? only,
    String? cursor,
  }) => AccountReactions$Fake._reach(
    server.requests.answer(
      ChatServerRequest.reactors,
      () => _pageOf(
        ChatId.ofAccount(chat),
        message,
        limit: limit,
        only: only,
        cursor: cursor,
      ),
    ),
  );

  ReactorsPage _pageOf(
    ChatId chat,
    int message, {
    required int limit,
    required Reaction? only,
    required String? cursor,
  }) {
    final all = [
      for (final reactor in server.reactorsOf(chat, message))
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
final class UnreadReactionsSource$Fake implements UnreadReactionsSource {
  /// Reads [server].
  const UnreadReactionsSource$Fake(this.server);

  /// The demo's server.
  final ChatServer$Fake server;

  @override
  Future<int?> oldest(CachedChatId chat) => AccountReactions$Fake._reach(
    server.requests.answer(
      ChatServerRequest.unreadReaction,
      () => server.oldestUnreadReactionIn(ChatId.ofAccount(chat)),
    ),
  );
}
