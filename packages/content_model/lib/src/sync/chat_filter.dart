import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// A [ChatFilter]'s id, the server's, unique among the user's filters.
extension type const ChatFilterId(int value) implements int {}

/// The kinds of chat a [ChatFilter] includes: combinable flags.
///
/// A chat is of exactly one kind ([ChatFilterKinds.of]); a filter includes
/// it by kind when its kinds contain that one.
///
/// | Flag | Bit | A chat of the kind |
/// | --- | --- | --- |
/// | [contacts] | `0x01` | a direct chat whose other user is a contact (the saved chat too: the server reports it as one) |
/// | [nonContacts] | `0x02` | a direct chat whose other user is not a contact, nor a bot |
/// | [groups] | `0x04` | a group |
/// | [channels] | `0x08` | a channel |
/// | [bots] | `0x10` | a direct chat whose other user is a bot |
extension type const ChatFilterKinds._(int value) {
  /// The kinds of [bits]. Throws an [ArgumentError] on a bit past [all].
  factory ChatFilterKinds(int bits) {
    if (bits & ~all.value != 0 || bits < 0) {
      throw ArgumentError.value(bits, 'bits', 'has a bit past the kinds');
    }
    return ChatFilterKinds._(bits);
  }

  /// No kind: the filter includes chats only by its own sets.
  static const ChatFilterKinds none = ChatFilterKinds._(0);

  /// Direct chats with a contact.
  static const ChatFilterKinds contacts = ChatFilterKinds._(0x01);

  /// Direct chats with someone not a contact.
  static const ChatFilterKinds nonContacts = ChatFilterKinds._(0x02);

  /// Groups.
  static const ChatFilterKinds groups = ChatFilterKinds._(0x04);

  /// Channels.
  static const ChatFilterKinds channels = ChatFilterKinds._(0x08);

  /// Direct chats with a bot.
  static const ChatFilterKinds bots = ChatFilterKinds._(0x10);

  /// Every kind.
  static const ChatFilterKinds all = ChatFilterKinds._(0x1f);

  /// Each single kind, in bit order.
  static const List<ChatFilterKinds> each = [
    contacts,
    nonContacts,
    groups,
    channels,
    bots,
  ];

  /// The one kind [summary] is of.
  static ChatFilterKinds of(ChatSummary summary) => switch (summary.kind) {
    ChatKind.group => groups,
    ChatKind.channel => channels,
    ChatKind.direct when summary.bot => bots,
    ChatKind.direct when summary.contact => contacts,
    ChatKind.direct => nonContacts,
  };

  /// Whether every flag of [other] is set here.
  bool contains(ChatFilterKinds other) => value & other.value == other.value;

  /// Whether no flag is set.
  bool get isEmpty => value == 0;

  /// These kinds and [other]'s.
  ChatFilterKinds operator |(ChatFilterKinds other) =>
      ChatFilterKinds._(value | other.value);

  /// These kinds less [other]'s.
  ChatFilterKinds without(ChatFilterKinds other) =>
      ChatFilterKinds._(value & ~other.value);
}

/// A user's chat filter: a saved rule over the chat list with its own
/// pinned chats, shown as a folder tab.
///
/// ## What it includes ([includes])
///
/// In this order, the first rule that decides wins:
///
/// | Rule | Chat |
/// | --- | --- |
/// | in [never] | out |
/// | in [pinned] or [always] | in |
/// | archived and [excludeArchived] | out |
/// | muted, no unread mention, and [excludeMuted] | out |
/// | nothing unread, not marked unread, no unread mention, and [excludeRead] | out |
/// | its kind ([ChatFilterKinds.of]) in [kinds] | in |
/// | otherwise | out |
///
/// ## Its order ([select])
///
/// Its own [pinned] chats first, in their order, then the rest newest
/// first ([ChatSummary.order] without the main list's pinned ranks).
///
/// ## Canonical sets
///
/// [pinned] holds each chat once; a pinned chat is shown always, so it is
/// in neither [always] nor [never]; [never] holds no chat of [always].
@immutable
final class ChatFilter {
  /// The filter [id] named [title]. The sets are copied and made canonical
  /// (see the class docs); [pinned] keeps its order, first on top.
  ChatFilter({
    required this.id,
    required this.title,
    this.kinds = ChatFilterKinds.none,
    this.excludeMuted = false,
    this.excludeRead = false,
    this.excludeArchived = false,
    Iterable<CachedChatId> always = const [],
    Iterable<CachedChatId> never = const [],
    Iterable<CachedChatId> pinned = const [],
  }) : pinned = List.unmodifiable(<CachedChatId>{...pinned}),
       always = Set.unmodifiable({...always}.difference({...pinned})),
       never = Set.unmodifiable(
         {...never}.difference({...pinned}).difference({...always}),
       );

  /// The longest title, in characters (Unicode scalar values).
  static const int titleLimit = 12;

  /// The id.
  final ChatFilterId id;

  /// The name the tab shows.
  final String title;

  /// The kinds of chat it includes.
  final ChatFilterKinds kinds;

  /// Whether it leaves out muted chats (unless they mention the user).
  final bool excludeMuted;

  /// Whether it leaves out chats with nothing unread.
  final bool excludeRead;

  /// Whether it leaves out archived chats.
  final bool excludeArchived;

  /// The chats it always includes (besides [pinned]).
  final Set<CachedChatId> always;

  /// The chats it never includes.
  final Set<CachedChatId> never;

  /// Its own pinned chats, top first; each is always included.
  final List<CachedChatId> pinned;

  /// How many chats it includes by name: [always] and [pinned]. The
  /// account's limit counts them together.
  int get namedCount => always.length + pinned.length;

  /// Whether [summary] is in it (see the class docs).
  bool includes(ChatSummary summary) {
    final chat = summary.chat;
    if (never.contains(chat)) return false;
    if (always.contains(chat) || pinned.contains(chat)) return true;
    if (excludeArchived && summary.folder == ChatFolder.archive) return false;
    final mentioned = summary.unreadMentions > 0;
    if (excludeMuted && summary.muted && !mentioned) return false;
    if (excludeRead &&
        summary.unreadCount == 0 &&
        !summary.markedUnread &&
        !mentioned) {
      return false;
    }
    return kinds.contains(ChatFilterKinds.of(summary));
  }

  /// The chats of [chats] it includes, in its order (see the class docs).
  List<ChatSummary> select(Iterable<ChatSummary> chats) {
    final rank = {for (final (i, chat) in pinned.indexed) chat: i};
    return [
      for (final summary in chats)
        if (includes(summary)) summary,
    ]..sort((a, b) {
      final pins = switch ((rank[a.chat], rank[b.chat])) {
        (final int x, final int y) => x.compareTo(y),
        (int(), null) => -1,
        (null, int()) => 1,
        (null, null) => 0,
      };
      if (pins != 0) return pins;
      final dated = switch ((a.order.date, b.order.date)) {
        (final DateTime x, final DateTime y) =>
          y.microsecondsSinceEpoch.compareTo(x.microsecondsSinceEpoch),
        (DateTime(), null) => -1,
        (null, DateTime()) => 1,
        (null, null) => 0,
      };
      if (dated != 0) return dated;
      return a.chat.compareTo(b.chat);
    });
  }

  /// This filter with the fields given changed.
  ChatFilter copyWith({
    String? title,
    ChatFilterKinds? kinds,
    bool? excludeMuted,
    bool? excludeRead,
    bool? excludeArchived,
    Iterable<CachedChatId>? always,
    Iterable<CachedChatId>? never,
    Iterable<CachedChatId>? pinned,
  }) => ChatFilter(
    id: id,
    title: title ?? this.title,
    kinds: kinds ?? this.kinds,
    excludeMuted: excludeMuted ?? this.excludeMuted,
    excludeRead: excludeRead ?? this.excludeRead,
    excludeArchived: excludeArchived ?? this.excludeArchived,
    always: always ?? this.always,
    never: never ?? this.never,
    pinned: pinned ?? this.pinned,
  );

  @override
  bool operator ==(Object other) =>
      other is ChatFilter &&
      other.id == id &&
      other.title == title &&
      other.kinds == kinds &&
      other.excludeMuted == excludeMuted &&
      other.excludeRead == excludeRead &&
      other.excludeArchived == excludeArchived &&
      _sameSet(other.always, always) &&
      _sameSet(other.never, never) &&
      ValueEquality.lists(other.pinned, pinned);

  @override
  int get hashCode => Object.hash(
    id,
    title,
    kinds,
    excludeMuted,
    excludeRead,
    excludeArchived,
    Object.hashAllUnordered(always),
    Object.hashAllUnordered(never),
    Object.hashAll(pinned),
  );

  static bool _sameSet(Set<CachedChatId> a, Set<CachedChatId> b) =>
      a.length == b.length && a.containsAll(b);

  // The title is the user's words: it stays out of logs.
  @override
  String toString() =>
      'ChatFilter($id, kinds ${kinds.value}, ${always.length} always, '
      '${never.length} never, ${pinned.length} pinned)';
}

/// The user's chat filters, in the order their tabs stand. "All chats" is
/// not one of them: it is every chat, shown before them.
@immutable
final class ChatFilters {
  /// The filters [all], in order. Throws an [ArgumentError] when two share
  /// an id. Copied and then unmodifiable.
  ChatFilters(Iterable<ChatFilter> all) : all = List.unmodifiable(all) {
    final ids = <ChatFilterId>{};
    for (final filter in this.all) {
      if (!ids.add(filter.id)) {
        throw ArgumentError('Chat filter ${filter.id} is listed twice');
      }
    }
  }

  const ChatFilters._empty() : all = const [];

  /// No filters.
  static const ChatFilters empty = ChatFilters._empty();

  /// The filters, in order.
  final List<ChatFilter> all;

  /// Whether there is none.
  bool get isEmpty => all.isEmpty;

  /// How many there are.
  int get length => all.length;

  /// Their ids, in order.
  List<ChatFilterId> get ids => [for (final filter in all) filter.id];

  /// The id a new filter takes: the lowest from 2 that no filter has (0 and
  /// 1 stay free for "All chats" and the archive, should a server number
  /// them).
  ChatFilterId get nextId {
    final taken = {for (final filter in all) filter.id.value};
    var id = 2;
    while (taken.contains(id)) {
      id++;
    }
    return ChatFilterId(id);
  }

  /// The filter [id], or null.
  ChatFilter? byId(ChatFilterId id) {
    for (final filter in all) {
      if (filter.id == id) return filter;
    }
    return null;
  }

  /// These filters with [filter] in place of the one of its id, or added
  /// last when none has it.
  ChatFilters put(ChatFilter filter) => ChatFilters([
    for (final each in all) each.id == filter.id ? filter : each,
    if (byId(filter.id) == null) filter,
  ]);

  /// These filters without [id].
  ChatFilters remove(ChatFilterId id) => ChatFilters([
    for (final filter in all)
      if (filter.id != id) filter,
  ]);

  /// These filters in the order of [ids]: the ones it names, in its order,
  /// after the ones it does not name (added since, on another device), in
  /// theirs. An id of no filter is passed over.
  ChatFilters reorder(List<ChatFilterId> ids) {
    final named = {...ids};
    return ChatFilters([
      for (final filter in all)
        if (!named.contains(filter.id)) filter,
      for (final id in named) ?byId(id),
    ]);
  }

  @override
  bool operator ==(Object other) =>
      other is ChatFilters && ValueEquality.lists(other.all, all);

  @override
  int get hashCode => Object.hashAll(all);

  @override
  String toString() => 'ChatFilters(${all.length})';
}
