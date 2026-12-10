import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The check a selected row shows over its avatar's corner, animated both
/// ways: a row selected fills its circle and then draws its tick; a row
/// unselected takes the tick back and then empties the circle, so the
/// check never vanishes at once.
///
/// One progress drives it, over [duration] on [curve] from wherever it
/// stands: its first half fills the circle from the rim inward (a ring
/// whose hole closes), its second half grows the tick's two legs from
/// their corner. A row built already selected shows the check at once;
/// only a change of [selected] animates. The avatar keeps its size.
class ChatListSelectedCheck extends StatefulWidget {
  /// [child] with the check while [selected].
  const ChatListSelectedCheck({
    required this.selected,
    required this.child,
    super.key,
  });

  /// How long the check takes to come or go: 200 ms.
  static const Duration duration = Duration(milliseconds: 200);

  /// The check's easing, both ways: an ease-out (0, 0, 0.58, 1).
  static const Curve curve = Cubic(0, 0, 0.58, 1);

  /// The check's box, 24 square, its circle 21 across (radius 10.5).
  static const double box = 24;

  /// Where the check's centre sits from the avatar's end edge: 6 in.
  static const double endInset = 6;

  /// Where the check's centre sits from the avatar's bottom edge: 7 up.
  static const double bottomInset = 7;

  /// The tick's stroke: 1.9.
  static const double tickWeight = 1.9;

  // The tick's legs at full length, and its corner from the centre.
  static const double _short = 4;
  static const double _long = 9;
  static const Offset _corner = Offset(-1.5, 4);

  /// The tick at [t] (0 none, 1 whole) as one stroke through its corner,
  /// centred on [centre]: a short leg of 4 and a long one of 9 at right
  /// angles, the corner 1.5 before and 4 below the centre.
  static ChromeStrokeGlyph tickAt(double t, Offset centre) {
    final corner = centre + _corner;
    final short = _short * t / math.sqrt2;
    final long = _long * t / math.sqrt2;
    return ChromeStrokeGlyph.polylines([
      [corner.translate(-short, -short), corner, corner.translate(long, -long)],
    ], grid: ChatListSelectedCheck.box);
  }

  /// Whether the check shows.
  final bool selected;

  /// The avatar.
  final Widget child;

  @override
  State<ChatListSelectedCheck> createState() => _ChatListSelectedCheckState();
}

class _ChatListSelectedCheckState extends State<ChatListSelectedCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    value: widget.selected ? 1 : 0,
  );

  @override
  void didUpdateWidget(ChatListSelectedCheck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    final target = widget.selected ? 1.0 : 0.0;
    final speed = ChromeMotionScope.of(context).speed;
    if (speed.isInstant) {
      _progress.value = target;
      return;
    }
    // The same time from wherever it stands, as a reversed check runs its
    // full time back.
    _progress.animateTo(
      target,
      duration: speed.scale(ChatListSelectedCheck.duration),
      curve: ChatListSelectedCheck.curve,
    );
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.chatListOf(context);
    const half = ChatListSelectedCheck.box / 2;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: widget.child),
        PositionedDirectional(
          end: ChatListSelectedCheck.endInset - half,
          bottom: ChatListSelectedCheck.bottomInset - half,
          width: ChatListSelectedCheck.box,
          height: ChatListSelectedCheck.box,
          child: IgnorePointer(
            child: CustomPaint(
              painter: _CheckPainter(
                progress: _progress,
                fill: tokens.selectedCheck,
                tick: tokens.onSelectedCheck,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

final class _CheckPainter extends CustomPainter {
  _CheckPainter({
    required this.progress,
    required this.fill,
    required this.tick,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color fill;
  final Color tick;

  // The filled circle: the 21 circle less half a point.
  static const double _radius = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.value;
    if (p <= 0) return;
    final round = p >= 0.5 ? 1.0 : p / 0.5;
    final check = p < 0.5 ? 0.0 : (p - 0.5) / 0.5;
    final centre = size.center(Offset.zero);
    final hole = _radius * (1 - round);
    // One path: the ring left by the hole, filled once.
    final circle = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: centre, radius: _radius));
    if (hole > 0) {
      circle.addOval(Rect.fromCircle(center: centre, radius: hole));
    }
    canvas.drawPath(circle, Paint()..color = fill);
    if (check > 0) {
      ChatListSelectedCheck.tickAt(
        check,
        centre,
      ).paint(canvas, size, tick, weight: ChatListSelectedCheck.tickWeight);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.progress != progress || old.fill != fill || old.tick != tick;
}
