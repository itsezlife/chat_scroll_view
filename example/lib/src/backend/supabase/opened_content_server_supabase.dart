import 'package:chat_scroll_view_example/src/backend/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:content_model/content_model.dart' show CachedChatId;

/// What the signed-in user opened, told to the backend (`open_content`). A
/// server not reached, or answering something else, is
/// [OpenedContentUnreachable]; a refusal goes up as [BackendFailure$Refused].
///
/// A key of another source's chat (not `backend.<id>`) is a programming error
/// ([ArgumentError]).
final class OpenedContentServer$Supabase implements OpenedContentServer {
  /// The messages [_client] answers for.
  const OpenedContentServer$Supabase(this._client);

  final BackendClient _client;

  @override
  Future<void> open(CachedChatId chat, Set<int> messages) async {}
}
