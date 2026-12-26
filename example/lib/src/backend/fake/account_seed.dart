import 'package:chat_scroll_view_example/src/backend/fake/seed_histories.dart';
import 'package:chat_scroll_view_example/src/backend/fake/seed_rights.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:collection/collection.dart' show IterableExtension;
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// What the in-process server starts with: its one account, the people in
/// it, their chats, and what those chats hold.
///
/// Built once and given to the server as it is made (`ChatServer$Fake`),
/// which owns it: every part of the fake backend answers from the server's,
/// so two servers with different seeds share nothing. Who a person is, is
/// their id; a name is only what is shown.
@immutable
final class AccountSeed {
  /// The account of [self]; with no more given, one with no chats.
  const AccountSeed({
    required this.self,
    this.account = 'demo',
    this.start = lone,
    this.outlivesLaunch = true,
    this.people = const [],
    this.chats = const [],
    this.histories = const SeedHistories.none(),
    this.documents = const {},
    this.files = const [],
    this.packs = const [],
    this.content = const [],
    this.terms = const SeedTerms(),
    this.handles = const [],
    this.hashtags = const [],
    this.reactions = AvailableReactions.none,
    this.legacySenders = const {},
  });

  /// The [start] unless given.
  static const ChatId lone = ChatId('chat');

  /// The signed-in user: no one else on the server shares the id.
  final SelfUser self;

  /// Which account the device's cache of these chats is of: another
  /// conversation under the same chat ids is another account.
  final String account;

  /// The chat the app opens where none is named.
  final ChatId start;

  /// Whether a chat holds the same conversation at the next launch.
  final bool outlivesLaunch;

  /// The people of [chats] beside [self].
  final List<SeedPerson> people;

  /// The chats, newest first.
  final List<SeedChat> chats;

  /// The messages the chats start with.
  final SeedHistories histories;

  /// The documents the messages name, by the id they name them with.
  final Map<String, ChatDocument> documents;

  /// The files of the app bundle the messages carry.
  final List<BundledItem> files;

  /// The packs the account starts with, in order.
  final List<Pack> packs;

  /// Every sticker, custom emoji and clip the server has, those of no pack
  /// among them, with the file that stands for its bytes.
  final List<BundledItem> content;

  /// The terms the server's rights are given on.
  final SeedTerms terms;

  /// Whom a message may mention.
  final List<SeedHandle> handles;

  /// The tags a message may name.
  final List<String> hashtags;

  /// The emoji a message may be answered with, in the server's order.
  final AvailableReactions reactions;

  /// Who wrote the messages an earlier build stored: those name their sender
  /// by the name shown alone. Read by the stored form's decoder and nothing
  /// else.
  final Map<String, UserId> legacySenders;

  /// The chats of the account's list, newest first.
  Iterable<SeedChat> get listed => chats.where((chat) => chat.listed);

  /// The chat [id]; null for one the account does not have.
  SeedChat? chat(ChatId id) => chats.firstWhereOrNull((chat) => chat.id == id);

  /// The person [id]; null for one the account does not know.
  SeedPerson? person(UserId id) =>
      people.firstWhereOrNull((person) => person.id == id);

  /// The people who act in the chat [id], in order: a direct chat's other
  /// user, a group's members who write; nobody in the others.
  List<SeedPerson> actorsIn(ChatId id) => [
    for (final user in chat(id)?.actors ?? const <UserId>[]) ?person(user),
  ];
}

/// One person of an [AccountSeed].
@immutable
final class SeedPerson {
  /// The user [id], shown as [name].
  const SeedPerson(this.id, this.name);

  /// The signed-in user, as one of a conversation.
  SeedPerson.self(SelfUser self) : id = self.id, name = self.name;

  /// The first id of anyone but the signed-in user: past every id a backend
  /// gives the user, so the two never meet.
  static const int firstId = 1000000;

  /// Who they are on the server.
  final UserId id;

  /// The name their messages show.
  final String name;

  /// The name their send actions show.
  String get firstName => name.split(' ').first;
}

/// Someone a message may mention, by the [id] the message names them with.
typedef SeedHandle = ({String id, String name, String? username});

/// One chat of an [AccountSeed]: who it is with and what the user may do in
/// it. What it holds is the seed's [AccountSeed.histories].
@immutable
final class SeedChat {
  /// The chat [id], called [title].
  const SeedChat({
    required this.id,
    required this.title,
    this.kind = ChatDeliveryKind.standard,
    this.actors = const [],
    this.memberCount,
    this.rights,
    this.contact = false,
    this.bot = false,
    this.archived = false,
    this.unread = false,
    this.listed = true,
  });

  /// The chat's id, as the server and the outbox name it.
  final ChatId id;

  /// Its title.
  final String title;

  /// What kind of conversation it is.
  final ChatDeliveryKind kind;

  /// Who types and writes in it beside the user: the other user of a direct
  /// chat, some members of a group.
  final List<UserId> actors;

  /// How many members it has (subscribers, of a channel); null for a chat of
  /// two and for the saved one.
  final int? memberCount;

  /// What the user may do in it; null for what its kind allows.
  final SeedRights? rights;

  /// Whether the chat's other user starts as a contact (the saved chat counts
  /// as one), for the chat filters' kinds.
  final bool contact;

  /// Whether the chat's other user is a bot.
  final bool bot;

  /// Whether the chat starts in the archive.
  final bool archived;

  /// Whether the chat starts marked unread.
  final bool unread;

  /// Whether the account's list has it.
  final bool listed;

  /// The other user of a direct chat; null for any other.
  UserId? get peer =>
      kind == ChatDeliveryKind.privateChat ? actors.firstOrNull : null;

  /// The kind as the update log names it: the saved chat is a direct one.
  ChatKind get loggedKind => switch (kind) {
    ChatDeliveryKind.privateChat ||
    ChatDeliveryKind.savedMessages => ChatKind.direct,
    ChatDeliveryKind.group => ChatKind.group,
    ChatDeliveryKind.channel => ChatKind.channel,
  };
}
