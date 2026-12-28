import 'dart:math' as math;

import 'package:chat_ui/src/view_once/skin/view_once_burn.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart'
    show
        MediaCountdownRing,
        MediaCountdownSeconds,
        MediaRunningCountdown,
        MediaSparks;

/// The mark in a viewer's bar that says its photo or video is seen once: a
/// one in a ring that stands still, with sparks off the ring's top while it
/// is looked at.
///
/// What stays for some seconds has their countdown instead, once it runs.
class ViewOnceSeal extends StatelessWidget {
  /// The mark of the surface around it.
  const ViewOnceSeal({super.key});

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    if (once.request.isTimed) return const _Countdown();
    final look = once.style.seal;
    final sparks = look.sparksFor.covers(isIncoming: once.request.isIncoming)
        ? look.sparks
        : null;
    return SizedBox.square(
      dimension: look.size,
      child: ViewOnceBurn(
        sparks: sparks,
        emits: (size) => (
          from:
              size.center(Offset(0, -size.width / 2 * look.ringShare)) &
              Size.zero,
          heading: -math.pi,
        ),
        painter: (sparks, repaint) =>
            _SparksPainter(sparks: sparks, color: look.color, repaint: repaint),
        child: ChromeIcon(
          ChromeIconId.viewOnce,
          size: look.size,
          color: look.color,
        ),
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown();

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    final controller = once.controller;
    final look = once.style.seal.countdown;
    return SizedBox.square(
      dimension: look.size,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final running = switch (controller.countdown) {
            final countdown? => (countdown: countdown, now: controller.now),
            null => null,
          };
          if (running == null &&
              !controller.policy.picture.timed.marksWaiting) {
            return const SizedBox.shrink();
          }
          return DecoratedBox(
            decoration: BoxDecoration(color: look.disc, shape: BoxShape.circle),
            child: MediaCountdownRing(
              running: running,
              look: look.ring,
              color: look.color,
              child: Center(child: _middle(context, look, running)),
            ),
          );
        },
      ),
    );
  }

  Widget _middle(
    BuildContext context,
    ViewOnceCountdownLook look,
    MediaRunningCountdown? running,
  ) => switch ((look.flame, running)) {
    (final size?, _) => Transform.translate(
      offset: look.flameShift,
      child: ChromeIcon(ChromeIconId.flame, size: size, color: look.color),
    ),
    (null, final running?) => MediaCountdownSeconds(
      running: running,
      builder: (context, seconds) => Text(
        ChromeStringsScope.viewOnceOf(context).veiled.seconds(seconds),
        style: ChromeTypography.of(
          context,
        ).merge(look.seconds).copyWith(color: look.color),
        maxLines: 1,
        softWrap: false,
      ),
    ),
    _ => const SizedBox.shrink(),
  };
}

class _SparksPainter extends CustomPainter {
  const _SparksPainter({
    required this.sparks,
    required this.color,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final MediaSparks? sparks;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => sparks?.paint(canvas, color);

  @override
  bool shouldRepaint(_SparksPainter oldDelegate) => true;
}
