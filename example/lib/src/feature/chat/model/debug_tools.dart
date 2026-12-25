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
  /// The tools of the open chat [subject] describes, made with it; it
  /// disposes them.
  ChatDebugTools ofChat(ChatDebugSubject subject);

  /// What a developer reads of [error], which kept a chat from opening, on
  /// the page that says it did not.
  Widget openFailure(Object error);
}

/// What the debug tools read of the open chat.
@immutable
final class ChatDebugSubject {
  /// The chat [chatId] with [rights].
  const ChatDebugSubject({
    required this.chatId,
    required this.rights,
    this.recent = _none,
  });

  static List<({int id, bool own})> _none() => const [];

  /// The open chat.
  final ChatId chatId;

  /// What the user may do in it.
  final ChatCapabilitiesBinding rights;

  /// Its newest loaded messages the server stores, the newest first: each by
  /// its server id, and whether it is the user's own.
  final List<({int id, bool own})> Function() recent;
}

/// The debug tools of one open chat.
abstract interface class ChatDebugTools {
  /// The tools that can act now, in the order they are listed.
  List<DebugTool> get tools;

  /// Shows [tools] over the chat of [context]; the chosen one opens there.
  Future<void> show(BuildContext context);

  /// The chat's list, as it was made.
  void followScroll(ChatScrollController controller);

  /// The chat's input set, as it was made. It outlives these tools.
  void followInput(ComposerSession input);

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
