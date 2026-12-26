import 'dart:math' as math;

import 'package:chat_capabilities/chat_capabilities.dart'
    show ReactionCapabilities;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_link.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';

/// The reactions of the in-process server; a chat's rules are among its rights
/// ([AccountChats$Fake.capabilitiesOf]).
final class AccountReactions$Fake implements AccountReactions {
  /// The reactions of [_server].
  const AccountReactions$Fake(this._server);

  final ChatServer$Fake _server;

  @override
  Future<AvailableReactions> available() async {
    try {
      return await _server.availableReactions();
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
/// reactors came before; it never fails.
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
  }) async {
    final all = [
      for (final reactor in server.reactorsOf(ChatId.ofAccount(chat), message))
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
  Future<int?> oldest(CachedChatId chat) async =>
      server.oldestUnreadReactionIn(ChatId.ofAccount(chat));
}
