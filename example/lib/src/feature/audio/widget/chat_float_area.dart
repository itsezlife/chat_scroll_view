import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_viewport_insets.dart';
import 'package:chat_ui/chat_ui.dart' show FloatingMediaAreaBox;
import 'package:flutter/widgets.dart';

/// Tells the floating round video where the chat's list shows between its
/// bars: on a desktop it rests in the corners of that column.
///
/// A layer of the chat's stack; it draws nothing and takes no press.
class ChatFloatArea extends StatelessWidget {
  /// The column of the chat with [insets], over which [playback]'s floats.
  const ChatFloatArea({
    required this.playback,
    required this.insets,
    super.key,
  });

  /// What floats.
  final AppPlayback playback;

  /// What the bars over the list cover.
  final ChatViewportInsets insets;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([insets.topPadding, insets.bottomPadding]),
    builder: (context, child) => Positioned.fill(
      top: insets.topPadding.value,
      bottom: insets.bottomPadding.value,
      child: child!,
    ),
    child: IgnorePointer(
      child: FloatingMediaAreaBox(
        areas: playback.floatAreas,
        id: 'chat',
        isMain: true,
        child: const SizedBox.expand(),
      ),
    ),
  );
}
