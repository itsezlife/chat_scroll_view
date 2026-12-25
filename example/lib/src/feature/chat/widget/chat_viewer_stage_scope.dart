import 'package:chat_scroll_view_example/src/feature/chat/model/chat_viewer_stage.dart';
import 'package:flutter/widgets.dart';

/// Hands the [stage] of the chat's list to what is opened from its cells.
class ChatViewerStageScope extends InheritedWidget {
  /// [stage], below which are the list's cells.
  const ChatViewerStageScope({
    required this.stage,
    required super.child,
    super.key,
  });

  /// The list's stage.
  final ChatViewerStage stage;

  /// The stage of the list around [cell], or null outside one. The caller
  /// does not rebuild with it.
  static ChatViewerStage? maybeOf(BuildContext cell) =>
      cell.getInheritedWidgetOfExactType<ChatViewerStageScope>()?.stage;

  @override
  bool updateShouldNotify(ChatViewerStageScope oldWidget) =>
      !identical(stage, oldWidget.stage);
}
