import 'package:chat_scroll_view_example/src/backend/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:content_model/content_model.dart' show CachedChatId;

/// What the signed-in user opened, told to the backend (`open_content`). A
/// server not reached, or answering something else, is
/// [OpenedContentUnreachable], as is a session that ran out; any other refusal goes up as [BackendFailure$Refused].
///
/// A key of another source's chat (not `backend.<id>`) is a programming error
/// ([ArgumentError]).
final class OpenedContentServer$Supabase implements OpenedContentServer {
  /// The messages [_client] answers for, opened by [session]'s user.
  const OpenedContentServer$Supabase(
    this._client, {
    required BackendSession session,
  }) : _session = session;

  final BackendClient _client;
  final BackendSession _session;

  @override
  Future<void> open(CachedChatId chat, Set<int> messages) =>
      BackendFailure.reach(() async {
        final id = BackendRequestAdapter.chatIdOf(chat);
        await _session.userId();
        try {
          await _client.openContent(id, messages.toList()..sort());
        } on BackendFailure$Refused catch (refusal) {
          if (refusal.slug == _unauthorized) {
            throw OpenedContentUnreachable(refusal);
          }
          rethrow;
        }
      }, OpenedContentUnreachable.new);

  // A session that ran out says nothing of the messages.
  static const String _unauthorized = 'unauthorized';
}
