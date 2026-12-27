import 'dart:math' as math;

import 'package:chat_ui/src/view_once/skin/view_once_burn.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:content_model/content_model.dart' show Waveform;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';

/// The waveform of a voice message that burns down from its end: what was
/// played is gone.
class ViewOnceWaveform extends StatelessWidget {
  /// The [bars] of [waveform] by [look], in [color].
  const ViewOnceWaveform({
    required this.waveform,
    required this.bars,
    required this.look,
    required this.color,
    this.order = MediaOnceWaveform.filled,
    this.mirrored = false,
    super.key,
  });

  /// The recording's peaks; null for a flat line.
  final Waveform? waveform;

  /// The bars' measures.
  final MediaWaveformBars bars;

  /// How it drains.
  final ViewOnceVoiceLook look;

  /// The bars and their sparks.
  final Color color;

  /// Which way the recording runs, as its row has it.
  final MediaOnceWaveform order;

  /// Whether the start is at the right.
  final bool mirrored;

  static const ValueListenable<MediaPlaybackState> _rests = _Rests();

  /// How much of a line [width] long is left with [progress] played, as far
  /// as the surface has come ([drain]).
  static double leftOf(double width, double progress, double drain) =>
      width * (1 - progress * drain);

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    final shown = order.orderOf(waveform);
    double left(double width) =>
        leftOf(width, once.controller.progress, once.drain);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final heights = MediaWaveformHeights.of(
          shown,
          bars: bars,
          width: width,
        ).values;
        return ViewOnceBurn(
          sparks: look.sparks,
          emits: (size) {
            final progress = once.controller.progress;
            if (progress >= look.sparksUntil || once.drain < 0.5) return null;
            final edge = left(size.width);
            final bar = (edge / bars.step).floor();
            if (bar < 0 || bar >= heights.length) return null;
            final height = heights[bar];
            return (
              from: Rect.fromLTWH(
                (mirrored ? size.width - edge : edge) - bars.width / 2,
                bars.standsOnBase
                    ? size.height - height
                    : (size.height - height) / 2,
                bars.width,
                height,
              ),
              heading: mirrored ? math.pi : 0,
            );
          },
          painter: (sparks, repaint) => _SparkPainter(
            sparks,
            color,
            // None is left as the row takes over.
            shown: () => once.drain,
            repaint: repaint,
          ),
          child: AnimatedBuilder(
            animation: Listenable.merge([
              once.open,
              once.controller.playback.stateOf(once.request.entry.item.id),
            ]),
            builder: (context, child) => ClipRect(
              clipper: _LeftClipper(left(width), mirrored: mirrored),
              child: child,
            ),
            child: MediaWaveformView(
              bars: bars,
              waveform: shown,
              state: _rests,
              played: color,
              rest: color,
              mirrored: mirrored,
            ),
          ),
        );
      },
    );
  }
}

final class _Rests implements ValueListenable<MediaPlaybackState> {
  const _Rests();

  @override
  MediaPlaybackState get value => const MediaPlaybackState.idle();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

class _LeftClipper extends CustomClipper<Rect> {
  const _LeftClipper(this.left, {required this.mirrored});

  final double left;
  final bool mirrored;

  @override
  Rect getClip(Size size) => mirrored
      ? Rect.fromLTRB(size.width - left, 0, size.width, size.height)
      : Rect.fromLTRB(0, 0, left, size.height);

  @override
  bool shouldReclip(_LeftClipper oldClipper) =>
      oldClipper.left != left || oldClipper.mirrored != mirrored;
}

class _SparkPainter extends CustomPainter {
  const _SparkPainter(
    this.sparks,
    this.color, {
    required this.shown,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final MediaSparks? sparks;
  final Color color;

  /// How opaque they are now.
  final ValueGetter<double> shown;

  @override
  void paint(Canvas canvas, Size size) => sparks?.paint(
    canvas,
    color.withValues(alpha: color.a * shown().clamp(0, 1)),
  );

  @override
  bool shouldRepaint(_SparkPainter oldDelegate) =>
      oldDelegate.sparks != sparks || oldDelegate.color != color;
}
