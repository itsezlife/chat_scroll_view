import 'package:chat_composer/chat_composer.dart' show ComposerQueryKind;
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';

/// The users and hashtags of the in-process server's account, as the chats'
/// members and tag index.
final class MentionDirectory$Fake implements MentionDirectory {
  /// The directory of [_seed].
  const MentionDirectory$Fake(this._seed);

  final AccountSeed _seed;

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
  bool knowsUser(String id) => _seed.handles.any((user) => user.id == id);

  @override
  List<MentionSuggestion> suggestionsOf(String kindId, String prefix) {
    final wanted = prefix.toLowerCase();
    final found = switch (kindId) {
      _username => [
        for (final (:id, :name, :username) in _seed.handles)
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
        for (final tag in _seed.hashtags)
          if (tag.startsWith(wanted)) MentionSuggestion.hashtag(tag),
      ],
      _ => const <MentionSuggestion>[],
    };
    return found.take(_limit).toList();
  }
}
