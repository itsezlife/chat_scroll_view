import 'package:content_model/content_model.dart' show CachedChatId;

/// Chats to open from outside the chat list: a tapped notification, the
/// in-app banner. The chat list opens them the way a row does (one route
/// path, held until its first frame); a request made before it listens (a
/// tap that launched the app) waits for it.
final class ChatOpenRequests {
  void Function(CachedChatId chat)? _$opener;
  CachedChatId? _$waiting;

  /// Asks for [chat] to open.
  void request(CachedChatId chat) {
    if (_$opener case final open?) {
      open(chat);
    } else {
      _$waiting = chat;
    }
  }

  /// [open] opens every request from now on, the waiting one first; the
  /// returned function stops it.
  void Function() listen(void Function(CachedChatId chat) open) {
    _$opener = open;
    if (_$waiting case final chat?) {
      _$waiting = null;
      open(chat);
    }
    return () {
      if (identical(_$opener, open)) _$opener = null;
    };
  }
}
