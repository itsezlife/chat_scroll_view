import 'package:flutter/widgets.dart';
import 'package:mpx_ui/mpx_ui.dart' show ViewerFlightLink;

/// Where the chat's list stands on screen for a media viewer opened from one
/// of its cells: the picture flies between the cell and the viewer there.
@immutable
final class ChatViewerStage {
  /// The stage of the list whose flight layer hears [flightLink].
  const ChatViewerStage({required this.visibleBand, required this.flightLink});

  /// Where the chat shows its messages now, in global coordinates as drawn;
  /// null while the list is not laid out.
  final Rect? Function() visibleBand;

  /// The flight layer over the list and under the bars.
  final ViewerFlightLink flightLink;
}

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
