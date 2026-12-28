import 'package:chat_ui/src/view_once/skin/view_once_frame.dart';
import 'package:chat_ui/src/view_once/skin/view_once_ring.dart';
import 'package:chat_ui/src/view_once/skin/view_once_round_cover.dart';
import 'package:chat_ui/src/view_once/skin/view_once_round_line.dart';
import 'package:chat_ui/src/view_once/skin/view_once_round_row.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A round video on its surface: the host's [still] picture, the moving one
/// from its first frame, the ring that burns down, and the line at its foot.
///
/// What its [row] draws over the picture leaves on the way out and is back on
/// the way home (`ViewOnceRoundFrame`).
class ViewOnceRound extends StatelessWidget {
  /// A round video over [still].
  const ViewOnceRound({
    required this.still,
    this.row,
    this.travels = true,
    super.key,
  });

  /// What shows until the first frame.
  final Widget still;

  /// The rest of its row; null for a row of the [still] picture alone.
  final ViewOnceRoundRow? row;

  /// Whether it comes from its row or goes back to it; else it has nothing of
  /// it.
  final bool travels;

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    final look = once.style.round;
    final id = once.request.entry.item.id;
    final row = travels ? this.row : null;
    final line = look.row;
    final ring = IgnorePointer(
      child: AnimatedBuilder(
        animation: once.ringOpen,
        builder: (context, child) => child!,
        child: ViewOnceRing(
          look: look.ring,
          color: const Color(0xFFFFFFFF),
          shows: () => once.ringOpen.value,
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        ClipOval(
          child: ValueListenableBuilder(
            valueListenable: once.controller.playback.pictureOf(id),
            builder: (context, picture, _) => _Layers(
              still: still,
              veil: switch (row) {
                ViewOnceRoundRow(:final diameter, :final veil?) => FittedBox(
                  fit: BoxFit.fill,
                  child: SizedBox.square(dimension: diameter, child: veil),
                ),
                _ => null,
              },
              travels: travels,
              picture: picture,
            ),
          ),
        ),
        once.slots.ring?.call(context, once, ring) ?? ring,
        if (row?.control case final control?)
          IgnorePointer(
            child: Center(
              child: _Leaving(
                opacityOf: (frame) => frame.control,
                child: control,
              ),
            ),
          ),
        if (line != null)
          Positioned.fill(
            child: ViewOnceRoundLine(row: line, home: row),
          )
        else if (row case ViewOnceRoundRow(
          :final time?,
          :final timePlace?,
          :final diameter,
        ))
          ViewOnceRoundTime(
            place: timePlace,
            diameter: diameter,
            bottom: diameter - timePlace.bottom,
            child: _Leaving(opacityOf: (frame) => frame.control, child: time),
          ),
      ],
    );
  }
}

/// [child] as opaque as the frame has it.
class _Leaving extends StatelessWidget {
  const _Leaving({required this.opacityOf, required this.child});

  final double Function(ViewOnceRoundFrame frame) opacityOf;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge([once.open, once.ringOpen]),
      builder: (context, child) => Opacity(
        opacity: opacityOf(
          ViewOnceRoundFrame.at(
            once.open.value,
            once.ringOpen.value,
            opens: once.style.round.behind != null,
          ),
        ),
        child: child,
      ),
      child: child,
    );
  }
}

/// The pictures of the circle, the row's [veil] on top.
class _Layers extends StatelessWidget {
  const _Layers({
    required this.still,
    required this.veil,
    required this.travels,
    required this.picture,
  });

  final Widget still;
  final Widget? veil;
  final bool travels;
  final WidgetBuilder? picture;

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    final look = once.style.round;
    final behind = look.behind;
    final opens = behind != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (behind != null) ...[
          // Only in the hole: where the row has no picture yet, nothing dark
          // comes with the circle.
          ClipOval(
            clipper: _HoleClipper(once.ringOpen),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: behind),
                if (picture case final picture?) Builder(builder: picture),
              ],
            ),
          ),
        ] else ...[
          still,
          AnimatedOpacity(
            opacity: picture == null ? 0 : 1,
            duration: ChromeMotionScope.of(context).speed.scale(look.pictureIn),
            child: switch (picture) {
              final picture? => Builder(builder: picture),
              null => const SizedBox.expand(),
            },
          ),
        ],
        AnimatedBuilder(
          animation: Listenable.merge([once.open, once.ringOpen]),
          builder: (context, _) {
            final frame = travels || opens
                ? ViewOnceRoundFrame.at(
                    once.open.value,
                    once.ringOpen.value,
                    opens: opens,
                  )
                : ViewOnceRoundFrame.there;
            return Visibility(
              visible: frame.isVeiled,
              maintainState: true,
              child: switch (veil) {
                final veil? when opens => Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(opacity: frame.still, child: still),
                    ViewOnceRoundCover(hole: frame.hole, left: 0, child: veil),
                  ],
                ),
                final veil? => Opacity(opacity: frame.veil, child: veil),
                // The still picture is the row's own cover.
                null when opens => ViewOnceRoundCover(
                  hole: frame.hole,
                  left: frame.still,
                  child: still,
                ),
                null => const SizedBox.shrink(),
              },
            );
          },
        ),
      ],
    );
  }
}

/// The hole in the veil with all of its soft edge.
class _HoleClipper extends CustomClipper<Rect> {
  _HoleClipper(this.ring) : super(reclip: ring);

  final Animation<double> ring;

  @override
  Rect getClip(Size size) => Rect.fromCircle(
    center: size.center(Offset.zero),
    // A hole as wide as the circle leaves none of it out.
    radius:
        size.shortestSide *
        ViewOnceRoundCover.reachOf(ring.value.clamp(0.0, 1.0)),
  );

  @override
  bool shouldReclip(_HoleClipper oldClipper) => oldClipper.ring != ring;
}
