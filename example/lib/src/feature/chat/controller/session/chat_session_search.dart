import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_state.dart';

/// The search in the open chat, and the list going to what it finds.
final class ChatSession$Search {
  /// Searches [source]; [actions] goes to the hits.
  ChatSession$Search(
    TeardownStack teardowns, {
    required ChatDataSource source,
    required ChatActions actions,
  }) : controller = teardowns.own(
         ChatSearchController(dataSource: source),
         (controller) => controller.dispose(),
       ),
       _actions = actions;

  final ChatActions _actions;

  /// The search's state and commands.
  final ChatSearchController controller;

  /// Goes to the hit of a search that found something: [current] after
  /// [previous].
  void onStateChanged(ChatSearchState previous, ChatSearchState current) {
    final before = previous.mapOrNull(populated: (s) => s);
    final now = current.mapOrNull(populated: (s) => s);
    if (now == null) return;
    // Index-only commits from [ChatActions.stepSearch] keep the same hits list.
    // Re-animating here would double-fire after every accepted step.
    if (before != null && identical(before.hits, now.hits)) return;
    _actions.showMessage(now.hits[now.index]);
  }

  /// Goes to the next hit, the older one or the newer.
  void step({required bool towardOlder}) =>
      _actions.stepSearch(controller, towardOlder: towardOlder);
}
