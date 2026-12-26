import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_audio_row_policy.dart';

/// The bar of a [MediaSeekLine]: a track, the buffered share, the played
/// share and the thumb at its end.
///
/// A position tick repaints the bar and builds nothing. It takes no pointer:
/// where a tap moves the position is the media view's to say.
class MediaSeekBar extends StatelessWidget {
  /// The bar of the item in [state], [total] long by its descriptor.
  const MediaSeekBar({
    required this.line,
    required this.state,
    required this.played,
    required this.buffered,
    required this.track,
    this.total,
    this.mirrored = false,
    super.key,
  });

  /// The thickness and the thumb.
  final MediaSeekLine line;

  /// The item's playback.
  final ValueListenable<MediaPlaybackState> state;

  /// How long the item is when its state does not say.
  final Duration? total;

  /// The colour of the played share and of the thumb.
  final Color played;

  /// The colour of the share that can play without waiting.
  final Color buffered;

  /// The colour of the rest.
  final Color track;

  /// Whether the item starts at the right.
  final bool mirrored;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _SeekBarPainter(this), size: Size.infinite),
  );
}

class _SeekBarPainter extends CustomPainter {
  _SeekBarPainter(this.bar) : super(repaint: bar.state);

  final MediaSeekBar bar;

  @override
  void paint(Canvas canvas, Size size) {
    final line = bar.line;
    final (played, buffered) = switch (bar.state.value) {
      final MediaPlaybackState$Active state => (
        state.fractionOf(bar.total),
        state.bufferedFractionOf(bar.total),
      ),
      _ => (0.0, 0.0),
    };
    final middle = size.height / 2;
    void share(double fraction, Color color) {
      if (fraction <= 0) return;
      final width = size.width * fraction.clamp(0.0, 1.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            bar.mirrored ? size.width - width : 0,
            middle - line.thickness / 2,
            width,
            line.thickness,
          ),
          Radius.circular(line.thickness / 2),
        ),
        Paint()..color = color,
      );
    }

    share(1, bar.track);
    if (line.buffered && buffered > played) share(buffered, bar.buffered);
    share(played, bar.played);
    if (line.thumbRadius > 0) {
      final x = size.width * played.clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(bar.mirrored ? size.width - x : x, middle),
        line.thumbRadius,
        Paint()..color = bar.played,
      );
    }
  }

  @override
  bool shouldRepaint(_SeekBarPainter oldDelegate) =>
      oldDelegate.bar.line != bar.line ||
      !identical(oldDelegate.bar.state, bar.state) ||
      oldDelegate.bar.total != bar.total ||
      oldDelegate.bar.played != bar.played ||
      oldDelegate.bar.buffered != bar.buffered ||
      oldDelegate.bar.track != bar.track ||
      oldDelegate.bar.mirrored != bar.mirrored;
}
