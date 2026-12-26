import 'dart:math' as math;

import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A flame at one moment of its loop, in a box of one by one.
@immutable
final class ViewOnceFlameFrame {
  /// A flame [wide] and [tall] times its own size, with [embers] over it.
  const ViewOnceFlameFrame({
    required this.wide,
    required this.tall,
    required this.lick,
    required this.embers,
  });

  /// The frame of [look] so long [into] its loop; the loop comes round.
  factory ViewOnceFlameFrame.at(Duration into, ViewOnceFlameLook look) {
    final loop = look.loop.inMicroseconds;
    final lick = look.lick.inMicroseconds;
    final share = into.inMicroseconds % loop / loop;
    final next = look.swells.indexWhere((swell) => swell.at > share);
    final (wide, tall) = switch (next) {
      -1 => (look.swells.last.wide, look.swells.last.tall),
      0 => (look.swells.first.wide, look.swells.first.tall),
      _ => () {
        final from = look.swells[next - 1];
        final to = look.swells[next];
        final part = look.curve.transform(
          (share - from.at) / (to.at - from.at),
        );
        return (
          from.wide + (to.wide - from.wide) * part,
          from.tall + (to.tall - from.tall) * part,
        );
      }(),
    };
    return ViewOnceFlameFrame(
      wide: wide,
      tall: tall,
      lick: into.inMicroseconds % lick / lick,
      embers: [
        for (final ember in look.embers)
          if (into.inMicroseconds % loop - ember.starts.inMicroseconds
              case final age when age >= 0 && age <= ember.life.inMicroseconds)
            Rect.lerp(ember.from, ember.to, age / ember.life.inMicroseconds)!,
      ],
    );
  }

  /// How much wider than itself it is.
  final double wide;

  /// How much taller; its foot stays where it is.
  final double tall;

  /// How far its tongues are in their own, shorter round, 0 to 1.
  final double lick;

  /// The pieces that came off it and rise.
  final List<Rect> embers;
}

/// The flame of a view-once item: it burns as long as it is shown, which the
/// control does only while the item plays, and stands still where the app shows
/// no motion.
class ViewOnceFlame extends StatefulWidget {
  /// A flame of [look] in [color].
  const ViewOnceFlame({required this.look, required this.color, super.key});

  /// Its look.
  final ViewOnceFlameLook look;

  /// Its colour.
  final Color color;

  @override
  State<ViewOnceFlame> createState() => _ViewOnceFlameState();
}

class _ViewOnceFlameState extends State<ViewOnceFlame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((time) => _into.value = time);
  final ValueNotifier<Duration> _into = ValueNotifier(Duration.zero);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ChromeMotionScope.of(context).speed.isInstant) {
      _ticker.stop();
      _into.value = Duration.zero;
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _into.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(widget.look.size),
    painter: ViewOnceFlamePainter(
      look: widget.look,
      color: widget.color,
      into: _into,
    ),
  );
}

/// Paints a flame at a moment of its loop.
class ViewOnceFlamePainter extends CustomPainter {
  /// The flame of [look], so long [into] its loop.
  const ViewOnceFlamePainter({
    required this.look,
    required this.color,
    required this.into,
  }) : super(repaint: into);

  /// Its look.
  final ViewOnceFlameLook look;

  /// Its colour.
  final Color color;

  /// How long it has burnt.
  final ValueListenable<Duration> into;

  // The foot, which stays while the rest swells.
  static const Offset _foot = Offset(0.485, 0.912);

  /// The outline of [frame] in a box of one by one: a round body, a tongue in
  /// the middle and a lower one at each side, whose tips sway in turn.
  static Path pathOf(ViewOnceFlameFrame frame) {
    double sway(double behind) => math.sin((frame.lick - behind) * 2 * math.pi);
    final tip = Offset(0.48 + 0.055 * sway(0), 0.185 - 0.02 * sway(0.25));
    final left = Offset(0.205 + 0.03 * sway(0.4), 0.52 - 0.08 * sway(0.35));
    final right = Offset(0.775 + 0.025 * sway(0.1), 0.54 + 0.09 * sway(0.35));
    final leftNotch = Offset(0.305, left.dy + 0.085);
    final rightNotch = Offset(0.68, right.dy + 0.07);
    final body = Path()
      ..moveTo(_foot.dx, _foot.dy)
      ..cubicTo(0.6, 0.912, 0.76, 0.86, 0.79, 0.7)
      ..cubicTo(0.8, 0.66, 0.8, right.dy + 0.05, right.dx, right.dy)
      ..cubicTo(
        right.dx - 0.015,
        right.dy + 0.035,
        rightNotch.dx + 0.02,
        rightNotch.dy + 0.01,
        rightNotch.dx,
        rightNotch.dy,
      )
      ..cubicTo(0.7, 0.42, 0.66, 0.29, tip.dx, tip.dy)
      ..cubicTo(
        tip.dx - 0.01,
        tip.dy + 0.08,
        0.31,
        tip.dy + 0.14,
        leftNotch.dx,
        leftNotch.dy,
      )
      ..cubicTo(
        leftNotch.dx - 0.03,
        leftNotch.dy + 0.01,
        left.dx + 0.015,
        left.dy + 0.035,
        left.dx,
        left.dy,
      )
      ..cubicTo(0.17, left.dy + 0.05, 0.165, 0.65, 0.18, 0.7)
      ..cubicTo(0.21, 0.86, 0.37, 0.912, _foot.dx, _foot.dy)
      ..close();
    final swell = Matrix4.identity()
      ..translateByDouble(_foot.dx, _foot.dy, 0, 1)
      ..scaleByDouble(frame.wide, frame.tall, 1, 1)
      ..translateByDouble(-_foot.dx, -_foot.dy, 0, 1);
    final flame = body.transform(swell.storage);
    for (final ember in frame.embers) {
      flame
        ..moveTo(ember.topCenter.dx, ember.top)
        ..cubicTo(
          ember.left,
          ember.top + ember.height * 0.45,
          ember.left - ember.width * 0.15,
          ember.bottom,
          ember.center.dx,
          ember.bottom,
        )
        ..cubicTo(
          ember.right + ember.width * 0.15,
          ember.bottom,
          ember.right,
          ember.top + ember.height * 0.45,
          ember.topCenter.dx,
          ember.top,
        )
        ..close();
    }
    return flame;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width, size.height)
      ..drawPath(
        pathOf(ViewOnceFlameFrame.at(into.value, look)),
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(ViewOnceFlamePainter oldDelegate) =>
      oldDelegate.look != look ||
      oldDelegate.color != color ||
      oldDelegate.into != into;
}
