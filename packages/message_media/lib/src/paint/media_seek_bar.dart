import 'dart:ui' show lerpDouble;

import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/paint/media_row_hold.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_audio_row_policy.dart';

/// The bar of a [MediaSeekLine]: a track, the buffered share, the played
/// share and the thumb at its end.
///
/// While the position is held the thumb is larger. A position tick repaints the
/// bar and builds nothing. It takes no pointer:
/// where a tap moves the position is the media view's to say.
class MediaSeekBar extends StatefulWidget {
  /// The bar of the item in [state], [total] long by its descriptor.
  const MediaSeekBar({
    required this.line,
    required this.state,
    required this.played,
    required this.buffered,
    required this.track,
    this.total,
    this.itemId,
    this.hold,
    this.mirrored = false,
    super.key,
  });

  /// The thickness and the thumb.
  final MediaSeekLine line;

  /// The item's playback.
  final ValueListenable<MediaPlaybackState> state;

  /// How long the item is when its state does not say.
  final Duration? total;

  /// The item, which a [hold] of may be; null for one that is never held.
  final MediaItemId? itemId;

  /// What of the message is held.
  final ValueListenable<MediaRowHold?>? hold;

  /// The colour of the played share and of the thumb.
  final Color played;

  /// The colour of the share that can play without waiting.
  final Color buffered;

  /// The colour of the rest.
  final Color track;

  /// Whether the item starts at the right.
  final bool mirrored;

  @override
  State<MediaSeekBar> createState() => _MediaSeekBarState();
}

class _MediaSeekBarState extends State<MediaSeekBar>
    with SingleTickerProviderStateMixin {
  // From the thumb let go to the thumb held.
  late final AnimationController _grown = AnimationController(vsync: this);

  late bool _wasHeld = _isHeld;

  bool get _isHeld => switch (widget.hold?.value) {
    MediaRowHold(:final itemId, isHeld: true) => itemId == widget.itemId,
    _ => false,
  };

  @override
  void initState() {
    super.initState();
    widget.hold?.addListener(_follow);
    if (_wasHeld) _grown.value = 1;
  }

  @override
  void didUpdateWidget(MediaSeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.hold, widget.hold)) {
      oldWidget.hold?.removeListener(_follow);
      widget.hold?.addListener(_follow);
    }
    _follow();
  }

  @override
  void dispose() {
    widget.hold?.removeListener(_follow);
    _grown.dispose();
    super.dispose();
  }

  // The hold tells every move of the finger: only one that begins or ends
  // starts the thumb.
  void _follow() {
    final isHeld = _isHeld;
    if (isHeld == _wasHeld) return;
    _wasHeld = isHeld;
    final target = isHeld ? 1.0 : 0.0;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _grown.value = target;
      return;
    }
    _grown.animateTo(target, duration: widget.line.thumbGrows);
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _SeekBarPainter(widget, _grown),
      size: Size.infinite,
    ),
  );
}

class _SeekBarPainter extends CustomPainter {
  _SeekBarPainter(this.bar, this.grown)
    : super(repaint: Listenable.merge([bar.state, grown]));

  final MediaSeekBar bar;
  final Animation<double> grown;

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
        lerpDouble(line.thumbRadius, line.heldThumbRadius, grown.value)!,
        Paint()..color = bar.played,
      );
    }
  }

  @override
  bool shouldRepaint(_SeekBarPainter oldDelegate) =>
      oldDelegate.bar.line != bar.line ||
      oldDelegate.bar.state != bar.state ||
      oldDelegate.bar.total != bar.total ||
      oldDelegate.bar.played != bar.played ||
      oldDelegate.bar.buffered != bar.buffered ||
      oldDelegate.bar.track != bar.track ||
      oldDelegate.bar.mirrored != bar.mirrored;
}
