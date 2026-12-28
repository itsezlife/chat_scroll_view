import 'dart:async';

import 'package:chat_ui/src/full_player/skin/full_player_frames.dart';
import 'package:chat_ui/src/full_player/skin/full_player_slots.dart';
import 'package:chat_ui/src/full_player/skin/full_player_specs.dart';
import 'package:chat_ui/src/player/skin/player_bar_clock.dart';
import 'package:chat_ui/src/player/skin/player_seek_area.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackItemKey;

/// The full player's line: how far the track is, held by a press anywhere in
/// its room.
class FullPlayerLine extends StatefulWidget {
  /// The line of [view] by [clock].
  const FullPlayerLine({required this.view, required this.clock, super.key});

  /// What it is of.
  final FullPlayerView view;

  /// The track's position.
  final PlayerBarClock clock;

  @override
  State<FullPlayerLine> createState() => FullPlayerLineState();
}

/// The state of a [FullPlayerLine].
class FullPlayerLineState extends State<FullPlayerLine>
    with TickerProviderStateMixin {
  late final AnimationController _held = AnimationController(vsync: this);
  late final AnimationController _jump = AnimationController(
    vsync: this,
    value: 1,
  );
  late PlaybackItemKey _of = widget.view.shown.item.key;
  double _from = 0;
  double _last = 0;
  Size _size = Size.zero;

  FullPlayerLineSpec get _spec => widget.view.style.controls.line;

  double get _progress {
    final length = widget.view.shown.duration;
    if (length == null || length <= Duration.zero) return 0;
    return widget.clock.position.inMicroseconds / length.inMicroseconds;
  }

  /// The line as it stands now, in its room.
  FullPlayerLineFrame get frame => FullPlayerLineFrame.at(
    _spec,
    _size,
    progress: _last = _progress,
    held: _spec.grow.curve.transform(_held.value),
    jump: _jump.value,
    from: _from,
    buffered: widget.view.shown.buffered,
    duration: widget.view.shown.duration,
  );

  @override
  void didUpdateWidget(FullPlayerLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    final item = widget.view.shown.item.key;
    if (item == _of) return;
    _of = item;
    _from = _last;
    if (_spec.jump <= Duration.zero ||
        MediaQuery.disableAnimationsOf(context)) {
      _jump.value = 1;
      return;
    }
    _jump.duration = ChromeMotionScope.of(context).speed.scale(_spec.jump);
    unawaited(_jump.forward(from: 0));
  }

  @override
  void dispose() {
    _held.dispose();
    _jump.dispose();
    super.dispose();
  }

  void _hold(bool isHeld) {
    _held.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(_spec.grow.duration);
    unawaited(isHeld ? _held.forward() : _held.reverse());
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _size = constraints.biggest;
      final shown = widget.view.shown;
      final pixels = _size.width * MediaQuery.devicePixelRatioOf(context);
      if (shown.duration case final length? when pixels > 0) {
        widget.clock.step = length ~/ (pixels * shown.speed).ceil();
      }
      return PlayerSeekArea(
        player: widget.view.full,
        reading: shown,
        clock: widget.clock,
        overhang: -_spec.reach,
        onHold: _hold,
        child: RepaintBoundary(
          child: CustomPaint(
            size: _size,
            painter: _LinePainter(
              this,
              spec: _spec,
              tokens: ChromeThemeScope.fullPlayerOf(context),
            ),
          ),
        ),
      );
    },
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.line, {required this.spec, required this.tokens})
    : super(
        repaint: Listenable.merge([line.widget.clock, line._held, line._jump]),
      );

  final FullPlayerLineState line;
  final FullPlayerLineSpec spec;
  final FullPlayerTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = line.frame;
    final color = switch (spec.tone) {
      FullPlayerTone.accent => tokens.line,
      FullPlayerTone.strong => tokens.title,
    };
    void bar(Rect rect, Color color) => canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(spec.radius)),
      Paint()..color = color,
    );
    bar(frame.track, tokens.track);
    final faint = color.withValues(alpha: color.a * spec.bufferedAlpha);
    for (final part in frame.buffered) {
      bar(part, faint);
    }
    if (frame.played.width > 0) bar(frame.played, color);
    if (frame.halo > 0) {
      canvas.drawCircle(
        frame.knobs.last.at,
        frame.halo,
        Paint()..color = color.withValues(alpha: color.a * spec.haloAlpha),
      );
    }
    for (final (:at, :radius) in frame.knobs) {
      canvas.drawCircle(at, radius, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) => true;
}
