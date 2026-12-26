import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFolder, ChatSummary;

/// The chats of the in-process server's account.
final class AccountChats$Fake implements AccountChats {
  /// The chats of [_server].
  const AccountChats$Fake(this._server);

  final ChatServer$Fake _server;

  @override
  ChatId get start => _server.seed.start;

  @override
  bool get outliveLaunch => _server.seed.outlivesLaunch;

  @override
  List<ChatSummary> get bundled => [
    for (final chat in _server.seed.listed)
      ChatSummary(
        chat: chat.id,
        title: chat.title,
        kind: chat.loggedKind,
        folder: chat.archived ? ChatFolder.archive : ChatFolder.main,
        contact: chat.contact,
        bot: chat.bot,
      ),
  ];

  @override
  bool isSaved(CachedChatId chat) =>
      _server.seed.chat(ChatId.ofAccount(chat))?.kind ==
      ChatDeliveryKind.savedMessages;

  @override
  List<BundledItem> get bundledFiles => _server.seed.files;

  @override
  Future<ChatFacts> facts(ChatId chat) async {
    try {
      return await _server.chatFacts(chat);
    } on ChatServerUnreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(ChatsUnreachable(error), stackTrace);
    }
  }
}
