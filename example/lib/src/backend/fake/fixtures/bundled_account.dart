import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rights.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_histories.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_mentions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_people.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/chat_member_counts.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/discussion_authors.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show AppConfig, BundledMessages;
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:content_model/content_model.dart' show KeyValueStore, UserId;

/// The account the app ships with, for a run with no server of its own: the
/// one place its fixtures become the in-process server's seed.
abstract final class BundledAccount {
  /// The in-process server of the account ([seed]), its chats the ones [store]
  /// keeps.
  static Future<ChatServer$Fake> serve(
    KeyValueStore store, {
    required BundledMessages messages,
    required List<String> showcaseClips,
    required List<BundledItem> showcaseFiles,
    required Duration? readDelay,
  }) => ChatServer$Fake.load(
    store,
    seed: seed(
      messages: messages,
      showcaseClips: showcaseClips,
      showcaseFiles: showcaseFiles,
    ),
    readDelay: readDelay,
  );

  /// The user the account is.
  static const SelfUser me = SelfUser(UserId(1), 'Hixie');

  /// The account, its chats opening with [messages], a showcase with
  /// [showcaseClips] among its bodies, whose files are [showcaseFiles].
  static AccountSeed seed({
    BundledMessages messages = BundledMessages.commentsWithShowcase,
    List<String> showcaseClips = const [],
    List<BundledItem> showcaseFiles = const [],
  }) => AccountSeed(
    self: me,
    // The same chat id is another conversation in each, so the device's copy
    // of one is not another's.
    account: switch (messages) {
      BundledMessages.commentsWithShowcase => 'demo',
      final messages => 'demo.${messages.name}',
    },
    people: BundledPeople.all,
    chats: chats,
    histories: BundledHistories(
      messages: messages,
      self: me,
      showcaseClips: showcaseClips,
    ),
    documents: {
      for (final document in BundledDocuments.all)
        document.id: document.document,
    },
    files: [
      ...BundledDocuments.all,
      ...BundledPhotos.all,
      ...BundledSounds.all,
      ...showcaseFiles,
    ],
    packs: BundledPacks.packs,
    content: BundledPacks.items,
    hashtags: const {AppConfig.bundledChat: BundledMentions.tags},
    reactions: BundledReactions.all,
    legacySenders: DiscussionAuthors.namesOf(me.id),
  );

  static final List<UserId> _members = [
    for (final member in BundledPeople.members) member.id,
  ];

  /// The chats, newest first; the archived ones are older than the rest,
  /// and the unlisted one is last.
  static final List<SeedChat> chats = [
    SeedChat(
      id: const ChatId('design-review'),
      title: 'Design review',
      actors: _members,
      memberCount: ChatMemberCounts.membersOf(const ChatId('design-review')),
    ),
    SeedChat(
      id: const ChatId('ada'),
      title: 'Ada',
      actors: [BundledPeople.ada.id],
      kind: ChatDeliveryKind.privateChat,
      contact: true,
    ),
    const SeedChat(
      id: ChatId('saved'),
      title: 'Saved Messages',
      kind: ChatDeliveryKind.savedMessages,
      contact: true,
    ),
    SeedChat(
      id: const ChatId('moderated'),
      title: 'Moderated group',
      actors: _members,
      memberCount: ChatMemberCounts.membersOf(const ChatId('moderated')),
      rights: ChatServerRights.banned,
    ),
    SeedChat(
      id: const ChatId('slow-lane'),
      title: 'Slow lane',
      actors: _members,
      memberCount: ChatMemberCounts.membersOf(const ChatId('slow-lane')),
      rights: ChatServerRights.slowMode,
    ),
    SeedChat(
      id: const ChatId('release-train'),
      title: 'Release train',
      memberCount: ChatMemberCounts.subscribersOf(
        const ChatId('release-train'),
      ),
      kind: ChatDeliveryKind.channel,
    ),
    SeedChat(
      id: const ChatId('grace'),
      title: 'Grace',
      actors: [BundledPeople.grace.id],
      kind: ChatDeliveryKind.privateChat,
    ),
    SeedChat(
      id: const ChatId('perf-notes'),
      title: 'Perf notes',
      memberCount: ChatMemberCounts.subscribersOf(const ChatId('perf-notes')),
      kind: ChatDeliveryKind.channel,
    ),
    SeedChat(
      id: const ChatId('helper-bot'),
      title: 'Helper Bot',
      actors: [BundledPeople.helperBot.id],
      kind: ChatDeliveryKind.privateChat,
      bot: true,
    ),
    SeedChat(
      id: const ChatId('weekly-digest'),
      title: 'Weekly digest',
      memberCount: ChatMemberCounts.subscribersOf(
        const ChatId('weekly-digest'),
      ),
      kind: ChatDeliveryKind.channel,
      archived: true,
      unread: true,
    ),
    SeedChat(
      id: const ChatId('old-project'),
      title: 'Old project',
      actors: _members,
      memberCount: ChatMemberCounts.membersOf(const ChatId('old-project')),
      archived: true,
    ),
    SeedChat(
      id: const ChatId('linus'),
      title: 'Linus',
      actors: [BundledPeople.linus.id],
      kind: ChatDeliveryKind.privateChat,
      archived: true,
    ),
    // The one the app opens where none is named: not in the list.
    SeedChat(
      id: AppConfig.bundledChat,
      title: 'Chat',
      memberCount: ChatMemberCounts.membersOf(AppConfig.bundledChat),
      listed: false,
    ),
  ];
}
