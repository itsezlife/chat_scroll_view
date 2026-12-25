import 'dart:async';

import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_save_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_strings.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The example's progress box of a save: its text, a bar with the percent
/// done, and a cancel, in a chrome alert on a box layer. Back cancels too;
/// a tap outside does nothing, so a stray touch does not stop a save.
abstract final class SaveProgressDialog {
  /// Key of the dialog's cancel button.
  static const ValueKey<String> cancelKey = ValueKey('chrome-alert-cancel');

  /// Shows [progress] over [context]'s root navigator; answers what closes
  /// it, which does nothing once the dialog is gone.
  static VoidCallback show(
    BuildContext context,
    ChatSaveProgress progress, {
    ChatSaveStrings strings = ChatSaveStrings.demo,
  }) {
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = ChromeBoxLayer(
      barrierColor: ChromeAlert.barrier,
      transitionDuration: ChromeMotionScope.of(
        context,
      ).specOf(MotionRole.popupShow).duration,
      barrierDismissible: false,
      builder: (context) =>
          ChromeTextRoot(child: _SaveProgressBody(progress, strings)),
    );
    unawaited(AppNavigator.raise(navigator, route));
    return () {
      if (!route.isActive) return;
      if (route.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(route);
      }
    };
  }
}

class _SaveProgressBody extends StatelessWidget {
  const _SaveProgressBody(this.progress, this.strings);

  final ChatSaveProgress progress;
  final ChatSaveStrings strings;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final text = ChromeTypography.of(
      context,
    ).copyWith(color: palette.onSurface, fontSize: 16);
    return PopScope(
      // Back cancels: the save's own close then pops the box.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) progress.cancel(from: ChatSaveCancelSource.back);
      },
      child: ChromeAlert(
        title: strings.progressMessage,
        cancel: strings.cancel,
        onAnswer: (_) => progress.cancel(),
        content: ValueListenableBuilder<double>(
          valueListenable: progress.fraction,
          builder: (context, fraction, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Bar(fraction: fraction),
              const SizedBox(height: 8),
              Text(
                '${(fraction * 100).round()}%',
                style: text.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A 4 tall rounded bar, the palette's accent over its muted track.
class _Bar extends StatelessWidget {
  const _Bar({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SizedBox(
        height: 4,
        child: Stack(
          children: [
            ColoredBox(
              color: palette.onSurfaceMuted.withAlpha(0x40),
              child: const SizedBox.expand(),
            ),
            FractionallySizedBox(
              widthFactor: fraction.clamp(0.0, 1.0),
              alignment: AlignmentDirectional.centerStart,
              child: ColoredBox(
                color: palette.accent,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
