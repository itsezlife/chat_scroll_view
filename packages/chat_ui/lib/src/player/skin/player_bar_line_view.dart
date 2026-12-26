import 'dart:async';

import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/skin/player_bar_clock.dart';
import 'package:chat_ui/src/player/skin/player_bar_frames.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// The line that tells how far the item is, along the row's lower edge; where
/// the policy lets it seek, a press on it holds the position.
///
/// It runs from left to right in every language.
class PlayerBarProgressLine extends StatefulWidget {
  /// The line of [view]'s item by [clock].
  const PlayerBarProgressLine({
    required this.view,
    required this.clock,
    super.key,
  });

  /// How much of the item a screen reader's step goes.
  static const double step = 0.05;

  /// What it is of.
  final PlayerBarView view;

  /// The item's position.
  final PlayerBarClock clock;

  @override
  State<PlayerBarProgressLine> createState() => PlayerBarProgressLineState();
}

/// The state of a [PlayerBarProgressLine].
class PlayerBarProgressLineState extends State<PlayerBarProgressLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _over = AnimationController(vsync: this);
  Size _size = Size.zero;
  int? _pointer;

  PlayerBarLineSpec get _spec => widget.view.style.line;

  double get _progress {
    final length = widget.view.shown.duration;
    if (length == null || length <= Duration.zero) return 0;
    return widget.clock.position.inMicroseconds / length.inMicroseconds;
  }

  /// The line as it stands now, in the row.
  PlayerBarLineFrame get frame => PlayerBarLineFrame.at(
    _spec,
    Size(_size.width, widget.view.style.extent),
    progress: _progress,
    over: _spec.grow.curve.transform(_over.value),
  );

  bool get _seeks =>
      widget.view.shown.progress == PlayerBarProgress.seeks &&
      widget.view.shown.duration != null;

  @override
  void dispose() {
    if (_pointer != null) {
      // Not while the tree is being taken down: the bar tells its listeners.
      scheduleMicrotask(widget.view.bar.cancelSeek);
    }
    _over.dispose();
    super.dispose();
  }

  void _grow({required bool isOver}) {
    _over.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(_spec.grow.duration);
    isOver ? _over.forward() : _over.reverse();
  }

  Duration _positionAt(double dx) {
    final overhang = _spec.overhang;
    final share = (dx + overhang) / (_size.width + overhang * 2);
    return widget.view.shown.duration! * share.clamp(0.0, 1.0);
  }

  void _onDown(PointerDownEvent event) {
    if (_pointer != null || event.buttons != kPrimaryButton) return;
    _pointer = event.pointer;
    widget.view.bar
      ..beginSeek()
      ..seekTo(_positionAt(event.localPosition.dx));
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer == _pointer && _seeks) {
      widget.view.bar.seekTo(_positionAt(event.localPosition.dx));
    }
  }

  void _onEnd(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    event is PointerUpEvent
        ? widget.view.bar.endSeek()
        : widget.view.bar.cancelSeek();
  }

  Duration _stepped(int steps) {
    final length = widget.view.shown.duration!;
    final to =
        widget.clock.position + length * (PlayerBarProgressLine.step * steps);
    return to < Duration.zero
        ? Duration.zero
        : to > length
        ? length
        : to;
  }

  void _stepBy(int steps) => widget.view.bar
    ..beginSeek()
    ..seekTo(_stepped(steps))
    ..endSeek();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _size = constraints.biggest;
      // As often as the line gets a pixel longer.
      final pixels = _size.width * MediaQuery.devicePixelRatioOf(context);
      final length = widget.view.shown.duration;
      if (length != null && pixels > 0) {
        widget.clock.step = length ~/ (pixels * widget.view.shown.speed).ceil();
      }
      final line = RepaintBoundary(
        child: CustomPaint(
          size: _size,
          painter: _LinePainter(
            this,
            spec: _spec,
            tokens: ChromeThemeScope.playerBarOf(context),
          ),
        ),
      );
      if (!_seeks) return IgnorePointer(child: line);
      final media = ChromeStringsScope.mediaOf(context);
      return Semantics(
        slider: true,
        label: ChromeStringsScope.playerControlsOf(context).position,
        value: media.duration(widget.clock.position),
        increasedValue: media.duration(_stepped(1)),
        decreasedValue: media.duration(_stepped(-1)),
        onIncrease: () => _stepBy(1),
        onDecrease: () => _stepBy(-1),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => _grow(isOver: true),
          onExit: (_) => _grow(isOver: false),
          // The press is the line's at once: neither a swipe over the page nor
          // the text under it has a share in it.
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    () => EagerGestureRecognizer(
                      allowedButtonsFilter: (buttons) =>
                          buttons == kPrimaryButton,
                    ),
                    (_) {},
                  ),
            },
            child: Listener(
              onPointerDown: _onDown,
              onPointerMove: _onMove,
              onPointerUp: _onEnd,
              onPointerCancel: _onEnd,
              child: line,
            ),
          ),
        ),
      );
    },
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.line, {required this.spec, required this.tokens})
    : super(repaint: Listenable.merge([line.widget.clock, line._over]));

  final PlayerBarProgressLineState line;
  final PlayerBarLineSpec spec;
  final PlayerBarTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = line.frame;
    // The frame is in the row, whose lower part this is.
    canvas.translate(0, size.height - line.widget.view.style.extent);
    final radius = Radius.circular(spec.radius);
    if (spec.hasTrack) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(frame.track, radius),
        Paint()..color = tokens.track,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(frame.rect, radius),
      Paint()..color = tokens.line,
    );
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) => true;
}
