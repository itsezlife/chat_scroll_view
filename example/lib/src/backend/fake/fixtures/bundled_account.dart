import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_assets.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_chat_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_media_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// What the in-process server's account starts with. Its archive and unread
/// marks go in once per store ([SyncSource$Fake.load]).
typedef FakeAccountSeed = ({
  List<DemoSyncChat> chats,
  Map<ChatId, ChatDraft> drafts,
  Set<ChatId> archived,
  Set<ChatId> unread,
});

/// One chat of the [BundledAccount]: who it is with, not what it holds
/// ([DemoChatHistory] does).
@immutable
final class BundledChat {
  /// The chat [id], called [title].
  const BundledChat({
    required this.id,
    required this.title,
    this.kind = ChatDeliveryKind.standard,
    this.contact = false,
    this.bot = false,
    this.archived = false,
    this.unread = false,
  });

  /// The chat's id, as the server and the outbox name it.
  final ChatId id;

  /// Its title.
  final String title;

  /// What kind of conversation it is.
  final ChatDeliveryKind kind;

  /// Whether the chat's other user is a contact (the saved chat counts as
  /// one), for the chat filters' kinds.
  final bool contact;

  /// Whether the chat's other user is a bot.
  final bool bot;

  /// Whether the chat starts in the archive.
  final bool archived;

  /// Whether the chat starts marked unread.
  final bool unread;

  // As the update log names the kind: the saved chat is a direct one.
  ChatKind get _logged => switch (kind) {
    ChatDeliveryKind.privateChat ||
    ChatDeliveryKind.savedMessages => ChatKind.direct,
    ChatDeliveryKind.group => ChatKind.group,
    ChatDeliveryKind.channel => ChatKind.channel,
  };
}

/// The account the app ships with, for a run with no server of its own: its
/// chats as data, and what the in-process server's log starts with.
abstract final class BundledAccount {
  /// The chats, newest first; the archived ones are older than the rest.
  static const List<BundledChat> chats = [
    BundledChat(id: ChatId('design-review'), title: 'Design review'),
    BundledChat(
      id: ChatId('ada'),
      title: 'Ada',
      kind: ChatDeliveryKind.privateChat,
      contact: true,
    ),
    BundledChat(
      id: ChatId('saved'),
      title: 'Saved Messages',
      kind: ChatDeliveryKind.savedMessages,
      contact: true,
    ),
    BundledChat(id: ChatId('moderated'), title: 'Moderated group'),
    BundledChat(id: ChatId('slow-lane'), title: 'Slow lane'),
    BundledChat(
      id: ChatId('release-train'),
      title: 'Release train',
      kind: ChatDeliveryKind.channel,
    ),
    BundledChat(
      id: ChatId('grace'),
      title: 'Grace',
      kind: ChatDeliveryKind.privateChat,
    ),
    BundledChat(
      id: ChatId('perf-notes'),
      title: 'Perf notes',
      kind: ChatDeliveryKind.channel,
    ),
    BundledChat(
      id: ChatId('helper-bot'),
      title: 'Helper Bot',
      kind: ChatDeliveryKind.privateChat,
      bot: true,
    ),
    BundledChat(
      id: ChatId('weekly-digest'),
      title: 'Weekly digest',
      kind: ChatDeliveryKind.channel,
      archived: true,
      unread: true,
    ),
    BundledChat(
      id: ChatId('old-project'),
      title: 'Old project',
      archived: true,
    ),
    BundledChat(
      id: ChatId('linus'),
      title: 'Linus',
      kind: ChatDeliveryKind.privateChat,
      archived: true,
    ),
  ];

  /// Whether [chatId] is the user's own saved chat.
  static bool isSaved(ChatId chatId) => chats.any(
    (chat) => chat.kind == ChatDeliveryKind.savedMessages && chat.id == chatId,
  );

  /// The [chats] as the app lists a chat, without their messages: what is
  /// known of them before the log is read.
  static final List<ChatSummary> summaries = List.unmodifiable([
    for (final chat in chats)
      ChatSummary(
        chat: chat.id,
        title: chat.title,
        kind: chat._logged,
        folder: chat.archived ? ChatFolder.archive : ChatFolder.main,
        contact: chat.contact,
        bot: chat.bot,
      ),
  ]);

  /// What the log of [user] starts with: each chat with how many messages its
  /// shipped history holds and the newest, which its row previews as the chat
  /// that opens ends with it (dated [at]), and the draft [draftOf] says the
  /// device kept.
  static Future<FakeAccountSeed> seed({
    required String user,
    required DateTime at,
    required Future<RichText?> Function(ChatId chatId) draftOf,
  }) async {
    final comments = await CommentsAssets.load();
    final now = DateTime.now().toUtc();
    // Side by side: the first frame waits for them.
    final kept = await [for (final chat in chats) draftOf(chat.id)].wait;
    final listed = <DemoSyncChat>[];
    for (final (index, chat) in chats.indexed) {
      final shipped = ChatSeed$Comments.of(
        comments,
        DemoChatHistory.of(chat.id, user: user),
        at: at,
        media: DemoMediaMessages.all,
      );
      listed.add(
        DemoSyncChat(
          id: chat.id,
          title: chat.title,
          kind: chat._logged,
          // The demo's peers are users of their own, one per direct chat.
          peer: switch (chat.kind) {
            ChatDeliveryKind.privateChat => UserId(
              DemoSyncChat.firstPeer + index,
            ),
            _ => null,
          },
          contact: chat.contact,
          bot: chat.bot,
          shippedCount: shipped.count,
          newest: shipped.newest,
          // The chats' own order, newest first.
          date: now.subtract(Duration(hours: index + 1)),
        ),
      );
    }
    return (
      chats: listed,
      // A draft kept on the device dates its chat from the first frame.
      drafts: {
        for (final (index, chat) in chats.indexed)
          if (kept[index] case final text? when text.plain.trim().isNotEmpty)
            chat.id: ChatDraft(text: text, date: now),
      },
      archived: {
        for (final chat in chats)
          if (chat.archived) chat.id,
      },
      unread: {
        for (final chat in chats)
          if (chat.unread) chat.id,
      },
    );
  }
}
