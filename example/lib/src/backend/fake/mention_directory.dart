import 'package:chat_composer/chat_composer.dart' show ComposerQueryKind;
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

  static const String _username = 'username';
  static const String _hashtag = 'hashtag';

  @override
  List<ComposerQueryKind> get queryKinds => const [
    ComposerQueryKind(id: _username, trigger: '@'),
    ComposerQueryKind(id: _hashtag, trigger: '#'),
  ];

  @override
  Future<LibraryPage<MentionSuggestion>> suggestions(
    ChatId chat,
    String kindId,
    String prefix, {
    required int limit,
    PageToken? after,
  }) => switch (kindId) {
    _username => _reach(() async {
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
    _hashtag => _reach(() async {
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
    _ => Future.value(const LibraryPage<MentionSuggestion>([])),
  };

  @override
  Future<Set<String>> mentionable(ChatId chat, Set<String> ids) =>
      _reach(() => _server.people.mentionable(chat, ids));

  static Future<T> _reach<T>(Future<T> Function() ask) async {
    try {
      return await ask();
    } on ChatServerUnreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(MentionsUnreachable(error), stackTrace);
    }
  }
}
