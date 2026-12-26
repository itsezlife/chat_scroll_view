import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chat_ui/src/view_once/skin/view_once_flame.dart';
import 'package:chat_ui/src/view_once/skin/view_once_ring.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart'
    show MediaOnceMark, MediaVoiceRowLook, MediaVoiceStatusGlyph;
import 'package:mpx_core/mpx_core.dart' show MediaStatus, MediaStatusIcon;

/// The control of a voice message on its surface: the play glyph gives way to
/// what burns, in a ring that counts down. It takes no press of its own.
class ViewOnceControl extends StatelessWidget {
  /// A control of [look] on a [disc], with [icon] on it.
  const ViewOnceControl({
    required this.look,
    required this.disc,
    required this.icon,
    required this.row,
    super.key,
  });

  /// Its parts.
  final ViewOnceControlLook look;

  /// The disc.
  final Color disc;

  /// The glyph and the ring.
  final Color icon;

  /// The look of the message's row: its play glyph, which the control starts
  /// from and ends in, and its mark, whose room in the disc closes as the mark
  /// goes.
  final MediaVoiceRowLook row;

  /// How much of the draining form shows: none while the item is held.
  static double litOf(ViewOnceScope once) => once.isHeld ? 0 : once.drain;

  Widget get _play => LayoutBuilder(
    builder: (context, constraints) => MediaVoiceStatusGlyph(
      status: const MediaStatus.icon(MediaStatusIcon.play),
      look: row,
      diameter: constraints.biggest.shortestSide,
      color: icon,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: AnimatedBuilder(
            animation: Listenable.merge([once.open, once.controller]),
            builder: (context, _) {
              final lit = litOf(once);
              return CustomPaint(
                painter: _DiscPainter(disc, row.once, lit),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (lit < 1)
                      Positioned.fill(
                        child: Transform.scale(scale: 1 - lit, child: _play),
                      ),
                    if (look.glyph case final glyph? when lit > 0)
                      Transform.scale(
                        scale: lit,
                        child: ChromeIcon(
                          glyph,
                          size: look.glyphSize,
                          color: icon,
                        ),
                      )
                    else if (look.flame case final flame? when lit > 0)
                      Transform.translate(
                        offset: flame.shift,
                        child: Transform.scale(
                          scale: lit,
                          child: ViewOnceFlame(look: flame, color: icon),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        Positioned.fill(
          child: ViewOnceRing(
            look: look.ring,
            color: icon,
            shows: () => litOf(once),
          ),
        ),
      ],
    );
  }
}

/// The "1" on the control: as the surface comes it runs round the disc's edge
/// and shrinks away.
class ViewOnceMark extends StatelessWidget {
  /// The host's own mark, [child], placed by [mark].
  const ViewOnceMark({required this.mark, required this.child, super.key});

  /// Where it stands.
  final MediaOnceMark mark;

  /// It.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge([once.open, once.controller]),
      builder: (context, child) {
        final lit = ViewOnceControl.litOf(once);
        return Transform.translate(
          offset: _shiftOf(mark, lit) - mark.shift,
          child: Transform.scale(scale: 1 - lit, child: child),
        );
      },
      child: child,
    );
  }

  static const double _gone = 190 * math.pi / 180;

  static Offset _shiftOf(MediaOnceMark mark, double lit) =>
      Offset.fromDirection(
        lerpDouble(mark.shift.direction, _gone, lit)!,
        mark.shift.distance,
      );
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter(this.color, this.mark, this.lit);

  final Color color;
  final MediaOnceMark mark;
  final double lit;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final disc = Path()
      ..addOval(Rect.fromCircle(center: centre, radius: size.shortestSide / 2));
    final hole = Path()
      ..addOval(
        Rect.fromCircle(
          center: centre + ViewOnceMark._shiftOf(mark, lit),
          radius: (mark.radius + mark.clear) * (1 - lit),
        ),
      );
    canvas.drawPath(
      lit >= 1 ? disc : Path.combine(PathOperation.difference, disc, hole),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_DiscPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.mark != mark ||
      oldDelegate.lit != lit;
}
