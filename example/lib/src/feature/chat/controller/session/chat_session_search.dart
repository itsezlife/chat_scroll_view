import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';

/// The search in the open chat.
final class ChatSession$Search {
  /// Searches [source]; hits show in the list [scroll] moves. [shown] is the
  /// search already on the page, which outlives the chat; without one it has
  /// its own.
  ChatSession$Search(
    TeardownStack teardowns, {
    required ChatDataSource source,
    required ChatScrollController scroll,
    ChatSearchController? shown,
  }) : controller =
           shown ??
           teardowns.own(
             ChatSearchController(),
             (controller) => controller.dispose(),
           ) {
    teardowns.add(controller.join(dataSource: source, scroll: scroll));
  }

  /// The search's state and commands.
  final ChatSearchController controller;
}
