import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_message_dto.dart';
import 'package:content_model/content_model.dart';

/// The backend's side of a catch-up: `changes_since` read as
/// [MessageChanges], its messages in the message cache's row form.
///
/// A key of another source's chat (not `backend.<id>`) is a programming
/// error ([ArgumentError]). Not reaching the server (no connection, a
/// timeout, a transient slug, a body that is not the function's) throws
/// [MessageChangesUnreachable]; a refusal goes up as it is, and so does an
/// answer of the wrong shape.
final class MessageChangesSource$Supabase implements MessageChangesSource {
  /// The changes [_client] answers.
  const MessageChangesSource$Supabase(this._client);

  final BackendClient _client;

  @override
  Future<MessageChanges> changesSince(CachedChatId chat, String? cursor) async {
    final chatId = BackendRequestAdapter.chatIdOf(chat);
    final BackendChangesDto changes;
    try {
      changes = await _client.changesSince(chatId, cursor);
    } on BackendFailure$Unreachable catch (error) {
      throw MessageChangesUnreachable(error);
    } on FormatException catch (error) {
      throw MessageChangesUnreachable(error);
    }
    return BackendAdapter.changesOf(changes);
  }
}
