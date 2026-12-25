import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_message_search.dart';
import 'package:control/control.dart';

/// The search in an open chat: looks through all of its messages, takes the
/// list to what it finds and steps it from hit to hit.
///
/// Every query runs at once; a newer one takes the place of the one still
/// running, whose hits are dropped.
///
/// [ChatSearchState$Populated.index] is the hit the list went to last. It
/// moves only when the list can go there: a step while the list still moves
/// to a hit does nothing.
final class ChatSearchController extends StateController<ChatSearchState> {
  /// Searches [dataSource]; hits show in the list [scroll] moves.
  ChatSearchController({
    required ChatDataSource dataSource,
    required ChatScrollController scroll,
    ChatSearchState? initialState,
  }) : _dataSource = dataSource,
       _scroll = scroll,
       super(initialState: initialState ?? const ChatSearchState.closed());

  final ChatDataSource _dataSource;
  final ChatScrollController _scroll;

  // The number of the latest query: an older one still running stops before
  // it tells or moves anything.
  var _searchGeneration = 0;

  /// Whether the search is shown: any state but [ChatSearchState.closed].
  bool get isOpen => !state.isClosed;

  /// Shows the search with nothing looked for yet.
  void open() {
    if (isOpen) return;
    setState(const ChatSearchState.idle());
  }

  /// Hides the search and drops what it found; the list stays where it is.
  void close() {
    _searchGeneration++;
    setState(const ChatSearchState.closed());
  }

  /// Looks through all messages for [rawQuery] and goes to the newest hit.
  void submit(String rawQuery) {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      if (isOpen) setState(const ChatSearchState.idle());
      return;
    }

    final generation = ++_searchGeneration;
    handle(
      () => _runSearch(query, generation),
      error: (error, _) async {
        if (generation != _searchGeneration) return;
        setState(ChatSearchState.failed(query: query, error: error));
      },
      name: 'search',
      meta: {'query': query, 'generation': generation},
    );
  }

  Future<void> _runSearch(String query, int generation) async {
    setState(ChatSearchState.searching(query: query));
    final hits = await ChatMessageSearch.allIds(
      _dataSource,
      query,
      isCancelled: () => generation != _searchGeneration,
    );
    if (generation != _searchGeneration) return;

    if (hits.isEmpty) {
      setState(ChatSearchState.empty(query: query));
      return;
    }
    setState(
      ChatSearchState.populated(
        query: query,
        hits: List<int>.unmodifiable(hits),
        index: hits.length - 1,
      ),
    );
    _goTo(hits.last);
  }

  /// Goes to the next older hit, or the next newer one; nothing at the last
  /// one that way, nor while the list is still on its way to a hit.
  void step({required bool towardOlder}) {
    if (_scroll.isAnimating) return;
    final found = state.mapOrNull(populated: (s) => s);
    if (found == null) return;
    final index = found.index + (towardOlder ? -1 : 1);
    if (index < 0 || index >= found.hits.length) return;
    setState(found.at(index));
    _goTo(found.hits[index]);
  }

  void _goTo(int messageId) => unawaited(
    _scroll.animateTo(
      messageId,
      highlight: true,
      alignment: 0.5,
      loadPolicy: AnimateToLoadPolicy.immediate,
      busyPolicy: AnimateToBusyPolicy.ignore,
    ),
  );

  @override
  void dispose() {
    // A query still running moves no list after this.
    _searchGeneration++;
    super.dispose();
  }
}
