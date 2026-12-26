import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_seeds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/chat_member_counts.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show BundledMessages;
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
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

  @override
  ChatDocument? documentOf(String id) => BundledDocuments.document(id);

  @override
  List<BundledItem> get bundledFiles => const [
    ...BundledDocuments.all,
    ...BundledPhotos.all,
    ...BundledSounds.all,
  ];

  @override
  int? memberCountOf(ChatId chatId, {required ChatDeliveryKind kind}) =>
      switch (kind) {
        ChatDeliveryKind.group => ChatMemberCounts.membersOf(chatId),
        ChatDeliveryKind.channel => ChatMemberCounts.subscribersOf(chatId),
        ChatDeliveryKind.privateChat || ChatDeliveryKind.savedMessages => null,
      };

  @override
  ChatCapabilities capabilitiesOf(
    ChatId chatId, {
    required ChatDeliveryKind kind,
    required int messageLength,
    required DateTime now,
  }) => SeedChatRights.ofChat(
    chatId,
    kind: kind,
  ).resolve(now, messageLength: messageLength);
}
