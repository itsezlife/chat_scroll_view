import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart' show CachedChatId;

/// What was opened, told to the in-process server: a request like any other
/// ([ChatServerRequests]); one that is cut off is [OpenedContentUnreachable].
final class OpenedContentServer$Fake implements OpenedContentServer {
  /// The messages of [_server]'s chats.
  const OpenedContentServer$Fake(this._server);

  final ChatServer$Fake _server;

  @override
  Future<void> open(CachedChatId chat, Set<int> messages) =>
      ChatServerRequests.reach(
        () => _server.requests.answer(
          ChatServerRequest.openContent,
          () => _server.openContent(ChatId.ofAccount(chat), messages),
        ),
        OpenedContentUnreachable.new,
      );
}
