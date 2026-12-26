import 'dart:async';

import 'package:chat_composer/chat_composer.dart' show ComposerQueryKind;
import 'package:chat_scroll_view_example/src/backend/library_sources.dart'
    show LibraryPage;
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';

/// What a [MentionDirectory$Scripted] was asked for suggestions.
typedef SuggestionsAsked = ({ChatId chat, String prefix, PageToken? after});

/// A directory a test answers by hand: every request waits until it does.
final class MentionDirectory$Scripted implements MentionDirectory {
  /// The kind its tokens are of.
  static const ComposerQueryKind people = ComposerQueryKind(
    id: 'people',
    trigger: '@',
  );

  /// Every request for suggestions, in order.
  final List<SuggestionsAsked> asked = [];

  /// The answers owed, one for each of [asked].
  final List<Completer<LibraryPage<MentionSuggestion>>> answers = [];

  /// Every question whom a chat may mention, in order.
  final List<({ChatId chat, Set<String> ids})> checked = [];

  /// The answers owed, one for each of [checked].
  final List<Completer<Set<String>>> verdicts = [];

  @override
  List<ComposerQueryKind> get queryKinds => const [people];

  @override
  Future<LibraryPage<MentionSuggestion>> suggestions(
    ChatId chat,
    String kindId,
    String prefix, {
    required int limit,
    PageToken? after,
  }) {
    asked.add((chat: chat, prefix: prefix, after: after));
    return (answers..add(Completer())).last.future;
  }

  @override
  Future<Set<String>> mentionable(ChatId chat, Set<String> ids) {
    checked.add((chat: chat, ids: ids));
    return (verdicts..add(Completer())).last.future;
  }

  /// Answers the request [index] with users of [usernames], more of them after
  /// [next].
  void answer(int index, List<String> usernames, {String? next}) =>
      answers[index].complete(
        LibraryPage([
          for (final name in usernames)
            MentionSuggestion.user(id: name, name: name, username: name),
        ], next: next == null ? null : PageToken(next)),
      );
}
