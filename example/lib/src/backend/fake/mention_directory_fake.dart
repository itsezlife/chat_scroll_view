import 'package:chat_composer/chat_composer.dart' show ComposerQueryKind;
import 'package:chat_scroll_view_example/src/feature/composer/data/mention_directory.dart';

/// A fixed set of users and hashtags, as the chats' members and tag index.
final class MentionDirectory$Fake implements MentionDirectory {
  /// The directory.
  const MentionDirectory$Fake();

  static const List<({String id, String name, String? username})> _users = [
    (id: 'u1', name: 'Alice Smith', username: 'alice'),
    (id: 'u2', name: 'Alan Turing', username: 'alan'),
    (id: 'u3', name: 'Dana Lee', username: null),
    (id: 'u4', name: 'Boris Ivanov', username: 'boris'),
  ];

  static const List<String> _tags = ['tasks', 'tabletop', 'travel', 'design'];

  static const String _username = 'username';
  static const String _hashtag = 'hashtag';

  // The most suggestions a panel offers.
  static const int _limit = 8;

  @override
  List<ComposerQueryKind> get queryKinds => const [
    ComposerQueryKind(id: _username, trigger: '@'),
    ComposerQueryKind(id: _hashtag, trigger: '#'),
  ];

  @override
  bool knowsUser(String id) => _users.any((user) => user.id == id);

  @override
  List<MentionSuggestion> suggestionsOf(String kindId, String prefix) {
    final wanted = prefix.toLowerCase();
    final found = switch (kindId) {
      _username => [
        for (final (:id, :name, :username) in _users)
          if ((username ?? '').startsWith(wanted) ||
              name.toLowerCase().startsWith(wanted))
            // The handle where there is one, else the name.
            MentionSuggestion.user(
              id: id,
              text: switch (username) {
                final username? => '@$username',
                null => name,
              },
            ),
      ],
      _hashtag => [
        for (final tag in _tags)
          if (tag.startsWith(wanted)) MentionSuggestion.hashtag(tag),
      ],
      _ => const <MentionSuggestion>[],
    };
    return found.take(_limit).toList();
  }
}
