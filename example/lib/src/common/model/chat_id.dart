import 'package:chat_outbox/chat_outbox.dart' as outbox;
import 'package:content_model/content_model.dart' show CachedChatId;

/// A chat, by the id the app names it with: on its screen, in the chat
/// list, and as the key of what the device keeps of it (its text is that
/// key, and must stay the same across launches and versions).
///
/// Every conversion of a chat's id is here. An app id is, without one, the
/// id the account's cache and update log take ([CachedChatId]) and the id
/// the outbox takes (`chat_outbox`'s own `ChatId`). An id that comes from
/// either is made the app's with [ChatId.ofAccount] or [ChatId.ofOutbox],
/// and one of the backend, a number, with [ChatId.ofBackend].
extension type const ChatId(String value)
    implements CachedChatId, outbox.ChatId {
  /// The chat the account's cache and update log name [chat].
  const ChatId.ofAccount(CachedChatId chat) : this(chat);

  /// The chat the outbox names [chat].
  const ChatId.ofOutbox(outbox.ChatId chat) : this(chat);

  /// The backend's chat [id]: `backend.<id>`.
  const ChatId.ofBackend(int id) : this('$_backend$id');

  static const String _backend = 'backend.';

  /// The backend's number of this chat; null for a chat of another source.
  int? get backendId => value.startsWith(_backend)
      ? int.tryParse(value.substring(_backend.length))
      : null;
}
