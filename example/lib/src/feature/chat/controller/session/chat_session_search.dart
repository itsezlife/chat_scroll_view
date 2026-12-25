import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';

/// The search in the open chat.
final class ChatSession$Search {
  /// Searches [source]; hits show in the list [scroll] moves.
  ChatSession$Search(
    TeardownStack teardowns, {
    required ChatDataSource source,
    required ChatScrollController scroll,
  }) : controller = teardowns.own(
         ChatSearchController(dataSource: source, scroll: scroll),
         (controller) => controller.dispose(),
       );

  /// The search's state and commands.
  final ChatSearchController controller;
}
