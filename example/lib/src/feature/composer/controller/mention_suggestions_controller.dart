import 'dart:async';

import 'package:chat_composer/chat_composer.dart' show ComposerInputQuery;
import 'package:chat_scroll_view_example/src/backend/library_sources.dart'
    show LibraryPage;
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/util/server_return_watch.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/mention_suggestions_state.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/mention_token.dart';
import 'package:content_model/content_model.dart' show PageToken;
import 'package:control/control.dart';
import 'package:flutter/foundation.dart';

/// What the token at the caret may become in one chat: asked of the server as
/// the user types.
///
/// | The server | What there is to pick |
/// | --- | --- |
/// | is asked again as the token grows | what fits of its last answer |
/// | has not answered for [slowAfter] | the same, and it is said to be slow |
/// | answers | the answer; none where nothing fits |
/// | is not reached | what there was; asked again as it is back, or by [retry] |
/// | refuses | what there was; asked again by [retry] |
///
/// A token just opened is asked for at once, one typed on after the user
/// paused for [debounce]. Only the answer to what is typed now shows; while
/// the token stays open each answer is kept, so a prefix gone back to asks
/// nothing.
final class MentionSuggestionsController
    extends StateController<MentionSuggestionsState> {
  /// What [directory] suggests in [chat] for the token [query] is at.
  /// [reachable] says when a server that was not reached is worth asking
  /// again.
  MentionSuggestionsController({
    required ChatId chat,
    required MentionDirectory directory,
    required ValueListenable<ComposerInputQuery?> query,
    ValueListenable<bool>? reachable,
  }) : _chat = chat,
       _directory = directory,
       _query = query,
       super(
         initialState: const MentionSuggestionsState.idle(
           data: MentionSuggestionsEntity(),
         ),
       ) {
    query.addListener(_onQuery);
    _returns = ServerReturnWatch(reachable, _askAgain);
    _onQuery();
  }

  /// How long the typing pauses before the server is asked.
  static const Duration debounce = Duration(milliseconds: 150);

  /// How long an answer is out before the server is said to be slow.
  static const Duration slowAfter = Duration(milliseconds: 400);

  /// How many suggestions one request asks for.
  static const int pageSize = 8;

  final ChatId _chat;
  final MentionDirectory _directory;
  final ValueListenable<ComposerInputQuery?> _query;
  late final ServerReturnWatch _returns;

  // The answers since the token opened, by its kind and prefix.
  final Map<(String, String), LibraryPage<MentionSuggestion>> _$answers = {};
  Timer? _$pause;
  Timer? _$slow;

  // The question the state is of: an answer to an earlier one is late.
  int _$turn = 0;
  bool _$readsOn = false;

  void _onQuery() {
    final query = _query.value;
    final had = state.data.query;
    if (query == null) {
      if (had != null) _close();
      return;
    }
    if (had != null && _keyOf(had) == _keyOf(query)) {
      // The caret or the text before it moved: the same question.
      if (had != query) _hold(state.data.copyWith(query: query));
      return;
    }
    _turn();
    if (_$answers[_keyOf(query)] case final answer?) {
      setState(
        MentionSuggestionsState.idle(
          data: MentionSuggestionsEntity(
            query: query,
            items: answer.items,
            next: answer.next,
          ),
          message: 'known',
        ),
      );
      return;
    }
    setState(
      MentionSuggestionsState.processing(
        data: MentionSuggestionsEntity(
          query: query,
          items: [
            if (had?.kind.id == query.kind.id)
              for (final item in state.data.items)
                if (item.matches(query.text)) item,
          ],
        ),
        message: 'changed',
      ),
    );
    if (had == null) {
      unawaited(_ask(query));
    } else {
      _$pause = Timer(debounce, () => unawaited(_ask(query)));
    }
  }

  static (String, String) _keyOf(ComposerInputQuery query) =>
      (query.kind.id, query.text);

  void _close() {
    _turn();
    _$answers.clear();
    setState(
      const MentionSuggestionsState.idle(
        data: MentionSuggestionsEntity(),
        message: 'closed',
      ),
    );
  }

  // What was asked before is late from here on.
  void _turn() {
    _$turn++;
    _$readsOn = false;
    _$pause?.cancel();
    _$slow?.cancel();
  }

  // [data] in the state there is.
  void _hold(MentionSuggestionsEntity data) => setState(
    state.map(
      idle: (s) => MentionSuggestionsState.idle(data: data, message: s.message),
      processing: (s) =>
          MentionSuggestionsState.processing(data: data, message: s.message),
      failed: (s) => MentionSuggestionsState.failed(
        data: data,
        message: s.message,
        error: s.error,
      ),
    ),
  );

  Future<LibraryPage<MentionSuggestion>> _pageOf(
    ComposerInputQuery query, {
    PageToken? after,
  }) async => switch (MentionToken.of(query.kind)) {
    MentionToken(:final kind) => await _directory.suggestions(
      _chat,
      kind,
      query.text,
      limit: pageSize,
      after: after,
    ),
    null => const LibraryPage([]),
  };

  Future<void> _ask(ComposerInputQuery query) {
    final turn = _$turn;
    _$slow = Timer(slowAfter, () => _hold(state.data.copyWith(isSlow: true)));
    return handle(
      () async {
        final answer = await _pageOf(query);
        if (turn != _$turn || isDisposed) return;
        _$slow?.cancel();
        _$answers[_keyOf(query)] = answer;
        setState(
          MentionSuggestionsState.idle(
            data: state.data.copyWith(
              items: answer.items,
              next: answer.next,
              isSlow: false,
            ),
            message: 'answered',
          ),
        );
      },
      error: (error, stackTrace) async {
        if (turn != _$turn || isDisposed) return;
        _$slow?.cancel();
        setState(
          MentionSuggestionsState.failed(
            data: state.data.copyWith(isSlow: false),
            message: 'unanswered',
            error: error,
          ),
        );
      },
      name: 'ask',
    );
  }

  /// Asks again after a failure; nothing in any other state, so a burst of
  /// taps asks once.
  void retry() {
    final query = state.data.query;
    if (!state.isFailed || query == null || isDisposed) return;
    _turn();
    setState(
      MentionSuggestionsState.processing(data: state.data, message: 'retrying'),
    );
    unawaited(_ask(query));
  }

  /// Reads the next page behind what there is, one at a time; one that fails
  /// is read at the next call.
  void loadMore() {
    final MentionSuggestionsEntity(:query, :next) = state.data;
    if (!state.isIdle || _$readsOn || query == null || next == null) return;
    _$readsOn = true;
    final turn = _$turn;
    unawaited(
      handle(
        () async {
          final page = await _pageOf(query, after: next);
          if (turn != _$turn || isDisposed) return;
          final items = [...state.data.items, ...page.items];
          _$answers[_keyOf(query)] = LibraryPage(items, next: page.next);
          _hold(state.data.copyWith(items: items, next: page.next));
        },
        done: () async {
          if (turn == _$turn) _$readsOn = false;
        },
        name: 'loadMore',
      ),
    );
  }

  void _askAgain() {
    if (state.error case MentionsUnreachable()) retry();
  }

  @override
  void dispose() {
    _query.removeListener(_onQuery);
    _returns.dispose();
    _turn();
    super.dispose();
  }
}
