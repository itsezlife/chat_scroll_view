import 'package:chat_composer/chat_composer.dart' show ComposerQueryKind;
import 'package:chat_scroll_view_example/src/backend/library_sources.dart'
    show LibraryPage;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// Who and what a message may name, asked of the server the account is on: a
/// chat's members, the hashtags used in it, and whether a mention a paste
/// brought in is of somebody the chat may mention.
///
/// The composer knows neither the members nor the tags, and the app holds no
/// list of them: each answer is of one chat.
///
/// A call throws [MentionsUnreachable] when the server cannot be reached or
/// could not answer now; anything else thrown is the server's refusal.
abstract interface class MentionDirectory {
  /// A directory that knows nobody: no token opens a panel, and a pasted
  /// mention is sent as its text.
  const factory MentionDirectory.none() = MentionDirectory$None;

  /// The tokens that open a panel (`@`, `#`): what this app offers over the
  /// server, known without asking it.
  List<ComposerQueryKind> get queryKinds;

  /// [limit] of what [prefix], typed in [chat] after the trigger of the kind
  /// [kindId], may become, best first, after the cursor [after]; an empty page
  /// where nothing matches or the kind is unknown.
  Future<LibraryPage<MentionSuggestion>> suggestions(
    ChatId chat,
    String kindId,
    String prefix, {
    required int limit,
    PageToken? after,
  });

  /// Which of [ids] are of users a message of [chat] may mention.
  ///
  /// Asked for the mentions a paste brought in: the clipboard's claim about an
  /// id is never the answer (ADR 034). The server checks each mention again as
  /// it takes the message.
  Future<Set<String>> mentionable(ChatId chat, Set<String> ids);
}

/// The [MentionDirectory] of a server that lists nobody.
final class MentionDirectory$None implements MentionDirectory {
  /// The empty directory.
  const MentionDirectory$None();

  @override
  List<ComposerQueryKind> get queryKinds => const [];

  @override
  Future<LibraryPage<MentionSuggestion>> suggestions(
    ChatId chat,
    String kindId,
    String prefix, {
    required int limit,
    PageToken? after,
  }) async => const LibraryPage<MentionSuggestion>([]);

  @override
  Future<Set<String>> mentionable(ChatId chat, Set<String> ids) async =>
      const {};
}

/// The server of a [MentionDirectory] was not reached: asked again later, it
/// may answer.
final class MentionsUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const MentionsUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => switch (cause) {
    final cause? => '$cause',
    null => 'The server was not reached',
  };
}

/// One thing a suggestion panel offers in place of the typed token.
@immutable
final class MentionSuggestion {
  /// A suggestion called [label], found by each of [terms], that puts
  /// [replacement] in the text.
  const MentionSuggestion({
    required this.label,
    required this.terms,
    required this.replacement,
  });

  /// A mention of the user [id], reading the [username] where there is one,
  /// else the [name], and a space after it.
  factory MentionSuggestion.user({
    required String id,
    required String name,
    String? username,
  }) {
    final text = username == null ? name : '@$username';
    return MentionSuggestion(
      label: text,
      terms: [?username, name],
      replacement: RichText('$text ', [
        Entity(0, text.length, EntityKind.mention(id)),
      ]),
    );
  }

  /// The hashtag [tag] and a space after it.
  factory MentionSuggestion.hashtag(String tag) => MentionSuggestion(
    label: '#$tag',
    terms: [tag],
    replacement: RichText('#$tag ', [
      Entity(0, tag.length + 1, EntityKind.hashtag(tag)),
    ]),
  );

  /// What the panel shows.
  final String label;

  /// What a prefix finds it by.
  final List<String> terms;

  /// What replaces the token when it is picked.
  final RichText replacement;

  /// Whether [prefix] finds it, as the server would say.
  bool matches(String prefix) {
    final wanted = prefix.toLowerCase();
    return terms.any((term) => term.toLowerCase().startsWith(wanted));
  }
}
