import 'package:chat_ui/src/player/skin/player_bar_clock.dart';
import 'package:chat_ui/src/player/skin/player_bar_frames.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_seek_area.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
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

  @override
  void dispose() {
    _over.dispose();
    super.dispose();
  }

  void _grow({required bool isOver}) {
    _over.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(_spec.grow.duration);
    isOver ? _over.forward() : _over.reverse();
  }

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
      return PlayerSeekArea(
        player: widget.view.bar,
        reading: widget.view.shown,
        clock: widget.clock,
        overhang: _spec.overhang,
        onHover: (isOver) => _grow(isOver: isOver),
        child: line,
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
