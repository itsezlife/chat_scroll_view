import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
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
}
