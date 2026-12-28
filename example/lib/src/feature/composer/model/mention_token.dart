import 'package:chat_composer/chat_composer.dart' show ComposerQueryKind;
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:content_model/content_model.dart'
    show Entity, EntityKind, RichText;

/// The tokens that open the suggestion panel, and which of the server's
/// answers each is for.
///
/// Where a token opens is this app's to say; whether there is anything to
/// suggest for it is the server's ([MentionDirectory.kinds]).
enum MentionToken {
  /// `@`: whom to mention.
  username(MentionKind.user, ComposerQueryKind(id: 'username', trigger: '@')),

  /// `#`: a hashtag.
  hashtag(MentionKind.hashtag, ComposerQueryKind(id: 'hashtag', trigger: '#'));

  const MentionToken(this.kind, this.query);

  /// What the server is asked for.
  final MentionKind kind;

  /// The token as the composer looks for it.
  final ComposerQueryKind query;

  /// The tokens of [kinds], for the composer to look for.
  static List<ComposerQueryKind> queriesOf(Set<MentionKind> kinds) => [
    for (final token in values)
      if (kinds.contains(token.kind)) token.query,
  ];

  /// The token [query] is of; null for one of another panel.
  static MentionToken? of(ComposerQueryKind query) =>
      values.where((token) => token.query == query).firstOrNull;
}

/// How a suggestion reads in the panel and in the text.
extension MentionSuggestionText on MentionSuggestion {
  /// What the panel shows.
  String get label => switch (this) {
    MentionSuggestion$User(username: final username?) => '@$username',
    MentionSuggestion$User(:final name) => name,
    MentionSuggestion$Hashtag(:final tag) => '#$tag',
  };

  /// What replaces the token when it is picked: the [label] as what it names,
  /// and a space to type on after.
  RichText get replacement {
    final text = label;
    return RichText('$text ', [
      Entity(0, text.length, switch (this) {
        MentionSuggestion$User(:final id) => EntityKind.mention('${id.value}'),
        MentionSuggestion$Hashtag(:final tag) => EntityKind.hashtag(tag),
      }),
    ]);
  }
}
