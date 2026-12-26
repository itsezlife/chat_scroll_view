import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_people.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/library_sources.dart'
    show LibraryPage;
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';

/// Whom and what the chats of the in-process server may name
/// ([ChatServerPeople]).
final class MentionDirectory$Fake implements MentionDirectory {
  /// The people and tags of [_server].
  const MentionDirectory$Fake(this._server);

  final ChatServer$Fake _server;

  @override
  Set<MentionKind> get kinds => const {...MentionKind.values};

  @override
  Future<LibraryPage<MentionSuggestion>> suggestions(
    ChatId chat,
    MentionKind kind,
    String prefix, {
    required int limit,
    PageToken? after,
  }) => switch (kind) {
    MentionKind.user => _reach(() async {
      final page = await _server.people.members(
        chat,
        query: prefix,
        limit: limit,
        after: after,
      );
      return LibraryPage([
        for (final (:id, :name, :username) in page.items)
          MentionSuggestion.user(id: id, name: name, username: username),
      ], next: page.next);
    }),
    MentionKind.hashtag => _reach(() async {
      final page = await _server.people.hashtags(
        chat,
        prefix: prefix,
        limit: limit,
        after: after,
      );
      return LibraryPage([
        for (final tag in page.items) MentionSuggestion.hashtag(tag),
      ], next: page.next);
    }),
  };

  @override
  Future<Set<UserId>> mentionable(ChatId chat, Set<UserId> ids) =>
      _reach(() => _server.people.mentionable(chat, ids));

  static Future<T> _reach<T>(Future<T> Function() ask) =>
      ChatServerRequests.reach(ask, MentionsUnreachable.new);
}
