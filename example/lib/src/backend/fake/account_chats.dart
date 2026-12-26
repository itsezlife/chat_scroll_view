import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';

/// The chats of the in-process server's account.
final class AccountChats$Fake implements AccountChats {
  /// The chats of [_server].
  const AccountChats$Fake(this._server);

  final ChatServer$Fake _server;

  @override
  Future<ChatFacts> facts(ChatId chat) async {
    try {
      return await _server.chatFacts(chat);
    } on ChatServerUnreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(ChatsUnreachable(error), stackTrace);
    }
  }
}
