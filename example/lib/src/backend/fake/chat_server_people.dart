import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/library_sources.dart'
    show LibraryPage;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';

/// One chat of the in-process server's account, as the server's own parts read
/// it: who it is with and how it is listed. What it was made from stays the
/// server's.
extension type const ChatServerChat(SeedChat _chat) {
  /// The chat's id.
  ChatId get id => _chat.id;

  /// Its title.
  String get title => _chat.title;

  /// What kind of conversation it is.
  ChatDeliveryKind get kind => _chat.kind;

  /// The kind as the update log names it.
  ChatKind get loggedKind => _chat.loggedKind;

  /// The other user of a direct chat; null for any other.
  UserId? get peer => _chat.peer;

  /// Who types and writes in it beside the user.
  List<UserId> get actors => _chat.actors;

  /// How many members it has; null for a chat of two and for the saved one.
  int? get memberCount => _chat.memberCount;

  /// Whether its other user starts as a contact.
  bool get contact => _chat.contact;

  /// Whether its other user is a bot.
  bool get bot => _chat.bot;

  /// Whether it starts in the archive.
  bool get archived => _chat.archived;

  /// Whether it starts marked unread.
  bool get unread => _chat.unread;
}

/// One person the in-process server knows.
extension type const ChatServerPerson(SeedPerson _person) {
  /// The first id of anyone but the signed-in user.
  static const int firstId = SeedPerson.firstId;

  /// Who they are.
  UserId get id => _person.id;

  /// The name their messages show.
  String get name => _person.name;

  /// The name their send actions show.
  String get firstName => _person.firstName;
}

/// Someone a message may mention, as the server answers them: the [id] the
/// message names them with, and what they are found by.
typedef ChatServerMember = ({String id, String name, String? username});

/// Whom and what a message of a chat may name, and the server's handlers over
/// them. Each request goes the way of every other one ([ChatServerRequests]).
final class ChatServerPeople {
  /// The people of [_server], as [_seed] has them.
  const ChatServerPeople(this._server, this._seed);

  final ChatServer$Fake _server;
  final AccountSeed _seed;

  /// [limit] of those who may be mentioned in [chatId] and whose name or
  /// username begins with [query], after the cursor [after]: the two of a
  /// direct chat; of any other its members first, then everyone else the
  /// server knows.
  Future<LibraryPage<ChatServerMember>> members(
    ChatId chatId, {
    required String query,
    required int limit,
    PageToken? after,
  }) => _server.requests.answer(ChatServerRequest.members, () {
    final wanted = query.toLowerCase();
    return _page(
      [
        for (final member in _mentionableIn(chatId))
          if ((member.username ?? '').toLowerCase().startsWith(wanted) ||
              member.name.toLowerCase().startsWith(wanted))
            member,
      ],
      limit,
      after,
    );
  });

  /// [limit] of the hashtags used in [chatId] that begin with [prefix], after
  /// the cursor [after]: the last used first, then those of the history the
  /// chat starts with.
  Future<LibraryPage<String>> hashtags(
    ChatId chatId, {
    required String prefix,
    required int limit,
    PageToken? after,
  }) => _server.requests.answer(ChatServerRequest.hashtags, () {
    final wanted = prefix.toLowerCase();
    final used = {
      for (final message in _server.history(chatId).reversed)
        for (final match in _tag.allMatches(message.body)) match[1]!,
      ...?_seed.hashtags[chatId],
    };
    return _page(
      [
        for (final tag in used)
          if (tag.toLowerCase().startsWith(wanted)) tag,
      ],
      limit,
      after,
    );
  });

  /// Which of [ids] are of someone a message of [chatId] may mention.
  Future<Set<String>> mentionable(ChatId chatId, Set<String> ids) =>
      _server.requests.answer(
        ChatServerRequest.mentionable,
        () => {
          for (final member in _mentionableIn(chatId))
            if (ids.contains(member.id)) member.id,
        },
      );

  // A tag as a message's text spells it: after a space or at the start, so a
  // heading and the end of an address are none.
  static final RegExp _tag = RegExp(
    r'(?<![^\s(\[])#([\p{L}\p{N}_]*\p{L}[\p{L}\p{N}_]*)',
    unicode: true,
  );

  Iterable<ChatServerMember> _mentionableIn(ChatId chatId) {
    final members = _seed.actorsIn(chatId);
    final people = switch (_seed.chat(chatId)?.kind) {
      // The saved chat is with the user alone.
      ChatDeliveryKind.privateChat || ChatDeliveryKind.savedMessages => [
        ...members,
        SeedPerson.self(_seed.self),
      ],
      _ => {...members, ..._seed.people},
    };
    return [
      for (final SeedPerson(:id, :name, :username) in people)
        (id: '${id.value}', name: name, username: username),
    ];
  }

  // A cursor is how many came before.
  static LibraryPage<T> _page<T>(List<T> all, int limit, PageToken? after) {
    final start = switch (after) {
      final after? => int.parse(after.value),
      null => 0,
    };
    final end = start + limit;
    return LibraryPage(
      all.skip(start).take(limit).toList(),
      next: end < all.length ? PageToken('$end') : null,
    );
  }
}
