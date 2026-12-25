import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_state.dart';

/// The search in the open chat, and the list going to what it finds.
final class ChatSession$Search {
  /// Searches [source]; hits show in the list [scroll] moves.
  ChatSession$Search(
    TeardownStack teardowns, {
    required ChatDataSource source,
    required ChatScrollController scroll,
  }) : controller = teardowns.own(
         ChatSearchController(dataSource: source),
         (controller) => controller.dispose(),
       ),
       _scroll = scroll;

  final ChatScrollController _scroll;

  /// The search's state and commands.
  final ChatSearchController controller;

  /// Goes to the hit of a search that found something: [current] after
  /// [previous].
  void onStateChanged(ChatSearchState previous, ChatSearchState current) {
    final before = previous.mapOrNull(populated: (s) => s);
    final now = current.mapOrNull(populated: (s) => s);
    if (now == null) return;
    // Index-only commits from [step] keep the same hits list.
    // Re-animating here would double-fire after every accepted step.
    if (before != null && identical(before.hits, now.hits)) return;
    _goTo(now.hits[now.index]);
  }

  /// Search up/down: one step per in-flight animate under ignore.
  ///
  /// Commit the hit index only when the viewport can accept the navigation.
  /// Advancing first races selection ahead of [AnimateToBusyPolicy.ignore]
  /// drops and kills bound-gated buttons.
  void step({required bool towardOlder}) {
    if (_scroll.isAnimating) return;
    final step = towardOlder ? controller.peekOlder() : controller.peekNewer();
    if (step == null) return;
    controller.selectIndex(step.index);
    _goTo(step.id);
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
}
