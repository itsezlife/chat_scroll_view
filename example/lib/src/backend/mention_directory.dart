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

  /// What the server lists at all, which the client knows of its API: a kind
  /// that is not here is not worth asking for.
  Set<MentionKind> get kinds;

  /// [limit] of what [prefix] may begin the name of in [chat], of one [kind],
  /// best first, after the cursor [after]; an empty page where nothing matches
  /// or the server does not list the kind.
  Future<LibraryPage<MentionSuggestion>> suggestions(
    ChatId chat,
    MentionKind kind,
    String prefix, {
    required int limit,
    PageToken? after,
  });

  /// Which of [ids] are of users a message of [chat] may mention.
  ///
  /// Asked for the mentions a paste brought in: the clipboard's claim about an
  /// id is never the answer (ADR 034). The server checks each mention again as
  /// it takes the message.
  Future<Set<UserId>> mentionable(ChatId chat, Set<UserId> ids);
}

/// The [MentionDirectory] of a server that lists nobody.
final class MentionDirectory$None implements MentionDirectory {
  /// The empty directory.
  const MentionDirectory$None();

  @override
  Set<MentionKind> get kinds => const {};

  @override
  Future<LibraryPage<MentionSuggestion>> suggestions(
    ChatId chat,
    MentionKind kind,
    String prefix, {
    required int limit,
    PageToken? after,
  }) async => const LibraryPage<MentionSuggestion>([]);

  @override
  Future<Set<UserId>> mentionable(ChatId chat, Set<UserId> ids) async =>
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

/// What a message may name.
enum MentionKind {
  /// A user.
  user,

  /// A hashtag.
  hashtag,
}

/// One thing a message may name, as the server answers it.
@immutable
sealed class MentionSuggestion {
  const MentionSuggestion();

  /// The user [id].
  const factory MentionSuggestion.user({
    required UserId id,
    required String name,
    String? username,
  }) = MentionSuggestion$User;

  /// The hashtag [tag], without its `#`.
  const factory MentionSuggestion.hashtag(String tag) =
      MentionSuggestion$Hashtag;

  /// What a prefix finds it by.
  List<String> get terms;

  /// Whether [prefix] finds it, as the server would say.
  bool matches(String prefix) {
    final wanted = prefix.toLowerCase();
    return terms.any((term) => term.toLowerCase().startsWith(wanted));
  }
}

/// See [MentionSuggestion.user].
final class MentionSuggestion$User extends MentionSuggestion {
  /// See [MentionSuggestion.user].
  const MentionSuggestion$User({
    required this.id,
    required this.name,
    this.username,
  });

  /// Who it is.
  final UserId id;

  /// Their name.
  final String name;

  /// Their username, without its `@`; null for one who has none.
  final String? username;

  @override
  List<String> get terms => [?username, name];
}

/// See [MentionSuggestion.hashtag].
final class MentionSuggestion$Hashtag extends MentionSuggestion {
  /// See [MentionSuggestion.hashtag].
  const MentionSuggestion$Hashtag(this.tag);

  /// The tag, without its `#`.
  final String tag;

  @override
  List<String> get terms => [tag];
}
