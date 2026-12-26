import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatSummary;

/// The backend's chats: all its own, none known before the log is read.
final class AccountChats$Supabase implements AccountChats {
  /// The app opens [startChatId] where no chat is named.
  const AccountChats$Supabase({required this.startChatId});

  /// The backend's id of [start].
  final int startChatId;

  @override
  ChatId get start => ChatId.ofBackend(startChatId);

  @override
  bool get outliveLaunch => true;

  @override
  List<ChatSummary> get bundled => const [];

  // The server has no saved chat yet.
  @override
  bool isSaved(CachedChatId chat) => false;

  @override
  List<BundledItem> get bundledFiles => const [];

  /// The longest file the server takes: 2000 MB.
  static const int fileSizeLimit = 2000 * 1024 * 1024;

  // What the server says of every chat, so nothing is asked. It has no answer
  // yet for a member's rights: who writes is the chat's kind's, every edit may
  // be tried on whoever's message, and the server refuses what it does not
  // take, which the outbox tells as a denial. It counts no members, and its
  // messages carry their files as media, none by an id.
  @override
  Future<ChatFacts> facts(ChatId chat) async => const ChatFacts(
    rights: ChatRights(fileSize: fileSizeLimit, editsEveryMessage: true),
  );
}
