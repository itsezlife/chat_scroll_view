import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_seeds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show BundledMessages;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatSummary;

/// The bundled chats.
final class AccountChats$Fake implements AccountChats {
  /// Chats that start with [messages].
  const AccountChats$Fake({required this.messages});

  /// What a chat starts with.
  final BundledMessages messages;

  /// The lone chat, which the list does not have.
  @override
  ChatId get start => ChatSeeds.lone;

  // The generated messages are no conversation to come back to.
  @override
  bool get outliveLaunch => switch (messages) {
    BundledMessages.showcase || BundledMessages.sizes => false,
    BundledMessages.comments || BundledMessages.commentsWithShowcase => true,
  };

  @override
  List<ChatSummary> get bundled => BundledAccount.summaries;

  @override
  bool isSaved(CachedChatId chat) =>
      BundledAccount.isSaved(ChatId.ofAccount(chat));
}
