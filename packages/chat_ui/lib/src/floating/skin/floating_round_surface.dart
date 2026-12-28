import 'dart:math' as math;

import 'package:chat_ui/src/floating/skin/floating_round_parts.dart';
import 'package:chat_ui/src/floating/skin/floating_round_style.dart';
import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlayerPicture;

/// The stock look of a floating round video, in its circle.
class FloatingRoundSurface extends StatelessWidget {
  /// The look of [view], with the host's [parts].
  const FloatingRoundSurface({
    required this.view,
    this.parts = const FloatingRoundParts(),
    super.key,
  });

  /// What it is of.
  final FloatingRoundView view;

  /// The parts the host draws.
  final FloatingRoundParts parts;

  @override
  Widget build(BuildContext context) {
    final style = view.style;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        parts.disc?.call(context, view) ??
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: style.shadows,
              ),
              child: Padding(
                padding: EdgeInsets.all(style.discInset),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        style.disc ??
                        ChromeThemeScope.of(context).palette.surface,
                  ),
                ),
              ),
            ),
        ClipOval(
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                left: -style.pictureOutset,
                top: -style.pictureOutset,
                right: -style.pictureOutset,
                bottom: -style.pictureOutset,
                child:
                    parts.picture?.call(context, view) ??
                    PlayerPicture(
                      state: view.controller.picture,
                      fit: BoxFit.cover,
                      standIn:
                          parts.standIn?.call(context, view) ??
                          _Still(view: view),
                    ),
              ),
            ],
          ),
        ),
        IgnorePointer(
          child:
              parts.ring?.call(context, view) ??
              RepaintBoundary(child: FloatingRoundRingView(view: view)),
        ),
      ],
    );
  }
}

/// The item's own still, where the app has its content.
class _Still extends StatelessWidget {
  const _Still({required this.view});

  final FloatingRoundView view;

  @override
  Widget build(BuildContext context) {
    final entry = ChatPlaybackEntry.of(view.item);
    if (entry == null || ContentAssetProvider.maybeOf(context) == null) {
      return const SizedBox.expand();
    }
    return LayoutBuilder(
      builder: (context, constraints) => ContentAssetView(
        content: entry.item.descriptor.key,
        preset: ContentAssetPresets.roundVideo(
          diameter: math.max(1, constraints.maxWidth),
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          autoplay: false,
        ),
      ),
    );
  }
}

/// The stock ring of a floating round video.
class FloatingRoundRingView extends StatelessWidget {
  /// The ring of [view].
  const FloatingRoundRingView({required this.view, super.key});

  /// What it is of.
  final FloatingRoundView view;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _RingPainter(view), size: Size.infinite);
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.view) : super(repaint: view.clock);

  final FloatingRoundView view;

  @override
  void paint(Canvas canvas, Size size) {
    final FloatingRoundRing(:color, :inset, :width, :track, :fullWhenUnknown) =
        view.style.ring;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final circle = (Offset.zero & size).deflate(inset);
    if (track != null) canvas.drawOval(circle, line..color = track);
    final progress = view.controller.progress ?? (fullWhenUnknown ? 1 : 0);
    if (progress <= 0) return;
    canvas.drawArc(
      circle,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      line..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.view.style.ring != view.style.ring ||
      oldDelegate.view.item != view.item ||
      !identical(oldDelegate.view.controller, view.controller);
}
