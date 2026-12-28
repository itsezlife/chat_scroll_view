import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/sound_platform_target.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/sound_bars.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_viewport_insets.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The player's bar of an open chat: a row under its header, whose height the
/// chat's list keeps clear.
class ChatSoundBars extends StatelessWidget {
  /// The bar of [playback] over the chat [builder] lays out, whose list
  /// reads [insets]. A chat in preview has none ([shown]).
  const ChatSoundBars({
    required this.playback,
    required this.insets,
    required this.shown,
    required this.builder,
    super.key,
  });

  /// What plays.
  final AppPlayback playback;

  /// What the chat's list keeps clear.
  final ChatViewportInsets insets;

  /// Whether the chat shows its bar.
  final bool shown;

  /// Builds the chat with [bar], one layer of its stack.
  final Widget Function(BuildContext context, Widget bar) builder;

  @override
  Widget build(BuildContext context) => SoundBars(
    playback: playback,
    policy: HeaderPanelPolicy.chat(
      playback.platform.target,
      web: playback.platform.isWeb,
    ),
    builder: (context, panels, stack) => _InsetPanels(
      insets: insets,
      height: panels.height,
      shown: shown,
      child: builder(
        context,
        // One widget whether it shows or not: the layers after it keep their
        // state as a preview becomes the chat.
        ListenableBuilder(
          listenable: Listenable.merge([insets.topPadding, panels.height]),
          builder: (context, child) => Positioned(
            // The list's padding has the bar's height in it.
            top: insets.topPadding.value - (shown ? panels.height.value : 0),
            left: 0,
            right: 0,
            child: child!,
          ),
          child: shown ? stack : const SizedBox.shrink(),
        ),
      ),
    ),
  );
}

// Tells the insets how tall the bar is.
class _InsetPanels extends StatefulWidget {
  const _InsetPanels({
    required this.insets,
    required this.height,
    required this.shown,
    required this.child,
  });

  final ChatViewportInsets insets;
  final ValueListenable<double> height;
  final bool shown;
  final Widget child;

  @override
  State<_InsetPanels> createState() => _InsetPanelsState();
}

class _InsetPanelsState extends State<_InsetPanels> {
  @override
  void initState() {
    super.initState();
    widget.height.addListener(_tell);
    // Before the chat under it is built: a chat opened while something plays
    // is laid out under the bar from its first frame.
    _tell();
  }

  @override
  void didUpdateWidget(_InsetPanels oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shown == widget.shown) return;
    // The list is laid out already in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tell();
    });
  }

  @override
  void dispose() {
    widget.height.removeListener(_tell);
    super.dispose();
  }

  void _tell() =>
      widget.insets.setHeaderPanels(widget.shown ? widget.height.value : 0);

  @override
  Widget build(BuildContext context) => widget.child;
}
