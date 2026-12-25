import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/seed_rights.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFolder, ChatSummary;

/// The chats of the in-process server's account.
final class AccountChats$Fake implements AccountChats {
  /// The chats of [_seed].
  const AccountChats$Fake(this._seed);

  final AccountSeed _seed;

  @override
  ChatId get start => _seed.start;

  @override
  bool get outliveLaunch => _seed.outlivesLaunch;

  @override
  List<ChatSummary> get bundled => [
    for (final chat in _seed.listed)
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
      _seed.chat(ChatId.ofAccount(chat))?.kind ==
      ChatDeliveryKind.savedMessages;

  @override
  ChatDocument? documentOf(String id) => _seed.documents[id];

  @override
  List<BundledItem> get bundledFiles => _seed.files;

  @override
  int? memberCountOf(ChatId chatId, {required ChatDeliveryKind kind}) =>
      switch (kind) {
        ChatDeliveryKind.group ||
        ChatDeliveryKind.channel => _seed.chat(chatId)?.memberCount,
        ChatDeliveryKind.privateChat || ChatDeliveryKind.savedMessages => null,
      };

  @override
  ChatCapabilities capabilitiesOf(
    ChatId chatId, {
    required ChatDeliveryKind kind,
    required int messageLength,
    required DateTime now,
  }) => (_seed.chat(chatId)?.rights ?? SeedRights.forKind(kind)).resolve(
    now,
    messageLength: messageLength,
    terms: _seed.terms,
  );
}
