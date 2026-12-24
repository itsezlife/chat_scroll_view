import 'dart:math' as math;

import 'package:chat_capabilities/chat_capabilities.dart'
    show ReactionCapabilities;
import 'package:chat_scroll_view_example/src/features/chat/data/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_reactions_adapter.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_sync_dto.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:content_model/content_model.dart';

/// Who reacted, from the demo backend: the `get_message_reactors` RPC as
/// the signed-in user.
///
/// A server not reached is [ReactionsUnreachable]; a refusal goes up as the
/// transport's [BackendRefused]. A key of another source's chat is a
/// programming error ([ArgumentError]).
final class BackendReactorsSource implements ReactorsSource {
  /// Asks [transport].
  const BackendReactorsSource(this.transport);

  /// The signed-in user's calls.
  final BackendTransport transport;

  /// The most one page holds, by the server; a larger ask gets this many.
  static const int maxPage = 100;

  @override
  Future<ReactorsPage> page(
    CachedChatId chat,
    int message, {
    required int limit,
    Reaction? only,
    String? cursor,
  }) async {
    final answer = await _ReactionsCall.of(transport, 'get_message_reactors', {
      'p_chat_id': _ReactionsCall.chatOf(chat),
      'p_message_id': message,
      'p_limit': math.min(limit, maxPage),
      if (only != null) 'p_reaction': BackendReactionsAdapter.textOf(only),
      'p_cursor': ?cursor,
    });
    final page = BackendReactorsPageDto.fromJson(switch (answer) {
      final Map<String, dynamic> json => json,
      _ => throw const FormatException('get_message_reactors: not an object'),
    });
    return ReactorsPage(
      BackendReactionsAdapter.reactorsOf(page.reactors),
      total: page.total,
      nextCursor: page.nextCursor,
    );
  }
}

/// Where a chat's unread reactions are, from the demo backend: the
/// `get_oldest_unread_reaction` RPC as the signed-in user. Fails as
/// [BackendReactorsSource] does.
final class BackendUnreadReactionsSource implements UnreadReactionsSource {
  /// Asks [transport].
  const BackendUnreadReactionsSource(this.transport);

  /// The signed-in user's calls.
  final BackendTransport transport;

  @override
  Future<int?> oldest(CachedChatId chat) async {
    final answer = await _ReactionsCall.of(
      transport,
      'get_oldest_unread_reaction',
      {'p_chat_id': _ReactionsCall.chatOf(chat)},
    );
    return switch (answer) {
      null => null,
      final int id => id,
      _ => throw const FormatException('get_oldest_unread_reaction: not an id'),
    };
  }
}

/// What the user may do with reactions in a chat, from the demo backend: the
/// `get_reaction_rules` RPC as the signed-in user. Fails as
/// [BackendReactorsSource] does.
final class BackendReactionRulesSource {
  /// Asks [transport].
  const BackendReactionRulesSource(this.transport);

  /// The signed-in user's calls.
  final BackendTransport transport;

  /// The rights in [chat] now.
  Future<ReactionCapabilities> rightsIn(CachedChatId chat) async {
    final answer = await _ReactionsCall.of(transport, 'get_reaction_rules', {
      'p_chat_id': _ReactionsCall.chatOf(chat),
    });
    return BackendReactionsAdapter.rightsOf(
      BackendReactionRulesDto.fromJson(switch (answer) {
        final Map<String, dynamic> json => json,
        _ => throw const FormatException('get_reaction_rules: not an object'),
      }),
    );
  }
}

abstract final class _ReactionsCall {
  static Future<Object?> of(
    BackendTransport transport,
    String function,
    Map<String, Object?> params,
  ) async {
    try {
      return await transport.rpc(function, params);
    } on BackendUnreachable catch (error) {
      throw ReactionsUnreachable(error);
    }
  }

  static int chatOf(CachedChatId chat) =>
      BackendChatDataSource.chatIdOfCache(chat) ??
      (throw ArgumentError.value(chat, 'chat', 'is not a backend chat'));
}
