import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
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

  // A message of the server carries its files as media, none by an id.
  @override
  ChatDocument? documentOf(String id) => null;

  @override
  List<BundledItem> get bundledFiles => const [];

  // The server counts a chat's members in no answer yet.
  @override
  int? memberCountOf(ChatId chatId, {required ChatDeliveryKind kind}) => null;

  /// The longest file the server takes: 2000 MB.
  static const int fileSizeLimit = 2000 * 1024 * 1024;

  // The server says nothing of a member's rights yet: a channel is read, and
  // everything is allowed in the others. It still refuses what it does not
  // take, and the outbox tells that as a denial.
  @override
  ChatCapabilities capabilitiesOf(
    ChatId chatId, {
    required ChatDeliveryKind kind,
    required int messageLength,
    required DateTime now,
  }) => ChatCapabilities(
    writeAccess: switch (kind) {
      ChatDeliveryKind.channel => const WriteAccess.readOnly(),
      ChatDeliveryKind.privateChat ||
      ChatDeliveryKind.savedMessages ||
      ChatDeliveryKind.group => const WriteAccess.canWrite(),
    },
    limits: ChatLimits(messageLength: messageLength, fileSize: fileSizeLimit),
    // The app lets every edit be tried, on whoever's message; the server
    // refuses the ones it does not take.
    editing: EditingCapabilities.unrestricted,
  );
}
