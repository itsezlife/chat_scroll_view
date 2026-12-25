import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatScrollController;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:flutter/widgets.dart';

/// The debug tools of a build that has them: what an open chat offers in
/// its header's menu beyond the product.
///
/// A shipped build has none; the chat then shows no entry for them.
abstract interface class DebugTools {
  /// The tools of the chat [subject] describes, made with its screen, which
  /// disposes them.
  ChatDebugTools ofChat(ChatDebugSubject subject);
}

/// What the debug tools read of the open chat.
@immutable
final class ChatDebugSubject {
  /// The chat [chatId] with [rights].
  const ChatDebugSubject({
    required this.chatId,
    required this.rights,
    required this.hasOutbox,
  });

  /// The open chat.
  final ChatId chatId;

  /// What the user may do in it; read once a tool needs it, not as the
  /// screen is made.
  final ChatCapabilitiesHost Function() rights;

  /// Whether the chat is bound to the outbox by now: its source loads after
  /// the screen shows.
  final bool Function() hasOutbox;
}

/// The debug tools of one open chat.
abstract interface class ChatDebugTools {
  /// The tools that can act now, in the order they are listed.
  List<DebugTool> get tools;

  /// Shows [tools] over the chat of [context]; the chosen one opens there.
  Future<void> show(BuildContext context);

  /// What a developer reads of [error], which kept the chat from opening, on
  /// the page that says it did not.
  Widget openFailure(Object error);

  /// The chat's list, as it was made.
  void followScroll(ChatScrollController controller);

  /// The chat's input set, as it was made. It outlives these tools.
  void followInput(ChatInputSet input);

  /// Stops what follows the chat.
  void dispose();
}

/// One named debug tool: what it is called, what it is for in a line, and
/// how it opens over the chat.
@immutable
final class DebugTool {
  /// A tool named [title], described by [description], that [open] opens.
  const DebugTool({
    required this.id,
    required this.icon,
    required this.title,
    required this.description,
    required this.open,
  });

  /// The tool's name for a test.
  final String id;

  /// The row's glyph.
  final IconData icon;

  /// The tool's name.
  final String title;

  /// What the tool does, in a line or two.
  final String description;

  /// Opens the tool over the chat of the context.
  final Future<void> Function(BuildContext context) open;
}
