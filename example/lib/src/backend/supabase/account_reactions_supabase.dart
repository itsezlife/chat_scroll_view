import 'package:chat_capabilities/chat_capabilities.dart'
    show ReactionCapabilities;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_library_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_reactions_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';

/// The backend's reactions, asked as the signed-in user:
///
/// | | RPC |
/// | --- | --- |
/// | who reacted | `get_message_reactors` |
/// | the oldest unread one | `get_oldest_unread_reaction` |
/// | the user's rights | `get_reaction_rules` |
/// | which there are | `get_available_reactions` |
///
/// A server not reached, or answering something else, is
/// [ReactionsUnreachable], and so is a project without the function's
/// migration; a refusal goes up as [BackendFailure$Refused].
final class AccountReactions$Supabase
    implements AccountReactions, ReactorsSource, UnreadReactionsSource {
  /// The reactions [_client] answers to [session]'s user.
  const AccountReactions$Supabase(
    this._client, {
    required BackendSession session,
  }) : _session = session;

  final BackendClient _client;
  final BackendSession _session;

  /// The first question of a launch, maybe the first ever: the session joins
  /// before it.
  @override
  Future<AvailableReactions> available() => _reach(() async {
    await _session.userId();
    return BackendLibraryAdapter.reactionsOf(
      await _client.availableReactions(),
    );
  });

  @override
  ReactorsSource get reactors => this;

  @override
  UnreadReactionsSource get unread => this;

  /// A key of another source's chat is a programming error ([ArgumentError]).
  @override
  Future<ReactorsPage> page(
    CachedChatId chat,
    int message, {
    required int limit,
    Reaction? only,
    String? cursor,
  }) => _reach(() async {
    final page = await _client.messageReactors(
      BackendRequestAdapter.chatIdOf(chat),
      message,
      limit: limit,
      reaction: only == null ? null : BackendReactionsAdapter.textOf(only),
      cursor: cursor,
    );
    return ReactorsPage(
      BackendReactionsAdapter.reactorsOf(page.reactors),
      total: page.total,
      nextCursor: page.nextCursor,
    );
  });

  /// A key of another source's chat is a programming error ([ArgumentError]).
  @override
  Future<int?> oldest(CachedChatId chat) => _reach(
    () => _client.oldestUnreadReaction(BackendRequestAdapter.chatIdOf(chat)),
  );

  @override
  Future<ReactionCapabilities>? rightsIn(ChatId chat) =>
      switch (chat.backendId) {
        final id? => _reach(
          () async =>
              BackendReactionsAdapter.rightsOf(await _client.reactionRules(id)),
        ),
        null => null,
      };

  // A body that is not the function's is something else answering for it: not
  // reached either.
  static Future<T> _reach<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on BackendFailure$Unreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(ReactionsUnreachable(error), stackTrace);
    } on BackendFailure$Malformed catch (error, stackTrace) {
      Error.throwWithStackTrace(ReactionsUnreachable(error), stackTrace);
    }
  }
}
