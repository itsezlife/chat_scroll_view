import 'package:content_model/content_model.dart' show CachedChatId, UserId;

/// The backend's ids and the app's, both ways: the only place one becomes
/// the other.
///
/// | The backend | The app |
/// | --- | --- |
/// | a chat's `chat_id` | `backend.<chat_id>`: the message cache's key, and the chat's name everywhere in the app |
/// | a user's `user_id` | [UserId] |
/// | a message's `sender_id` | the row's sender, `user<sender_id>` |
abstract final class BackendIds {
  // --- The backend's to the app's --------------------------------------------

  /// The app's id of the chat [id].
  static CachedChatId chatOf(int id) => CachedChatId('$_chatPrefix$id');

  /// The app's id of the user [id].
  static UserId userOf(int id) => UserId(id);

  /// The sender a message of the user [id] shows.
  static String senderOf(int id) => '$_senderPrefix$id';

  // --- The app's to the backend's --------------------------------------------

  /// The backend's id of [chat]; null when it is another source's chat.
  static int? chatIdOf(CachedChatId chat) => _numberAfter(_chatPrefix, chat);

  /// The backend's id of [chat], which must be a chat of the backend's.
  static int requireChatIdOf(CachedChatId chat) =>
      chatIdOf(chat) ??
      (throw ArgumentError.value(chat, 'chat', 'is not a backend chat'));

  /// The backend's id of [user].
  static int userIdOf(UserId user) => user.value;

  /// The user who shows as [sender]; null for a name of another kind (the
  /// shipped history names its authors).
  static UserId? userOfSender(String sender) =>
      switch (_numberAfter(_senderPrefix, sender)) {
        final id? => UserId(id),
        null => null,
      };

  static const String _chatPrefix = 'backend.';
  static const String _senderPrefix = 'user';

  static int? _numberAfter(String prefix, String text) =>
      text.startsWith(prefix)
      ? int.tryParse(text.substring(prefix.length))
      : null;
}
