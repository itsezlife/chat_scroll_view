import 'dart:async';
import 'dart:ui' as ui;

import 'package:chat_scroll_view_example/src/feature/chat/widget/side_controls/chat_side_control_counter.dart';
import 'package:chat_ui/chat_ui.dart' show PageDownController;
import 'package:chrome_foundation/chrome_foundation.dart'
    show GlassMaterial, GlassSurface, OvershootCurve;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

part 'scroll_to_bottom_fab.dart';

/// The page-down control on screen: a round button above the composer with
/// the count of unread messages on its badge.
///
/// It draws what [controller] says and presses it; when the control shows,
/// what it counts and where a press goes are the controller's
/// ([PageDownController]).
class ChatScrollToBottomButton extends StatelessWidget {
  /// The button of [controller].
  const ChatScrollToBottomButton({
    required this.controller,
    this.bottomInset,
    this.embedded = false,
    super.key,
  });

  /// Key present while the button is meant to be shown, for a test to find.
  static const Key visibleKey = ValueKey<String>('scroll_to_bottom_visible');

  /// Key present while the button is meant to be hidden, for a test to find.
  static const Key hiddenKey = ValueKey<String>('scroll_to_bottom_hidden');

  /// The page-down of the open chat.
  final PageDownController controller;

  /// The space below the button (the composer's), when it places itself.
  final ValueListenable<double>? bottomInset;

  /// Whether the parent places the button and moves it in and out: it then
  /// stands in the parent's box, always at full size.
  final bool embedded;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, state, _) {
      final button = _ScrollToBottomFab(
        count: state.count,
        onTap: () => unawaited(controller.press()),
        visible: embedded || state.isShown,
        // Embedded too, the test keys say whether the control is there.
        chromeVisible: state.isShown,
        animateVisibility: !embedded,
      );
      if (embedded) return button;
      return Positioned(
        right: 12,
        bottom: 0,
        child: switch (bottomInset) {
          final inset? => ValueListenableBuilder(
            valueListenable: inset,
            child: button,
            builder: (context, value, child) => Padding(
              padding: EdgeInsets.only(bottom: value),
              child: child,
            ),
          ),
          null => button,
        },
      );
    },
  );
}
