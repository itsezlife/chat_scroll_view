import 'package:chat_composer/chat_composer.dart' show ComposerQueryKind;
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// Who and what a composer's text may name: the lists its suggestion panels
/// draw from (the chat's members, the hashtags in use), and whether a mention
/// a paste brought in is of somebody known.
///
/// The composer knows neither the members nor the tags; the server the
/// account is on answers.
abstract interface class MentionDirectory {
  /// A directory that knows nobody: no token opens a panel, and a pasted
  /// mention is kept as its text.
  const factory MentionDirectory.none() = MentionDirectory$None;

  /// The tokens that open a panel (`@`, `#`).
  List<ComposerQueryKind> get queryKinds;

  /// What [prefix], typed after the trigger of the kind [kindId], may become,
  /// best first; empty where nothing matches or the kind is unknown.
  List<MentionSuggestion> suggestionsOf(String kindId, String prefix);

  /// Whether [id] is the id of a user of the chat: what
  /// `ComposerController.confirmMention` answers for a mention a paste
  /// brought in. The clipboard's claim about the id is never the answer
  /// (ADR 032).
  bool knowsUser(String id);
}

/// The [MentionDirectory] of a server that lists nobody.
final class MentionDirectory$None implements MentionDirectory {
  /// The empty directory.
  const MentionDirectory$None();

  @override
  List<ComposerQueryKind> get queryKinds => const [];

  @override
  List<MentionSuggestion> suggestionsOf(String kindId, String prefix) =>
      const [];

  @override
  bool knowsUser(String id) => false;
}

/// One thing a suggestion panel offers in place of the typed token.
@immutable
final class MentionSuggestion {
  /// A suggestion called [label] that puts [replacement] in the text.
  const MentionSuggestion({required this.label, required this.replacement});

  /// A mention of the user [id], reading [text], and a space after it.
  factory MentionSuggestion.user({required String id, required String text}) =>
      MentionSuggestion(
        label: text,
        replacement: RichText('$text ', [
          Entity(0, text.length, EntityKind.mention(id)),
        ]),
      );

  /// The hashtag [tag] and a space after it.
  factory MentionSuggestion.hashtag(String tag) => MentionSuggestion(
    label: '#$tag',
    replacement: RichText('#$tag ', [
      Entity(0, tag.length + 1, EntityKind.hashtag(tag)),
    ]),
  );

  /// What the panel shows.
  final String label;

  /// What replaces the token when it is picked.
  final RichText replacement;
}
