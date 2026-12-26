import 'package:chat_ui/src/view_once/skin/view_once_ring.dart';
import 'package:chat_ui/src/view_once/skin/view_once_round_cover.dart';
import 'package:chat_ui/src/view_once/skin/view_once_round_line.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A round video on its surface: the host's [still] picture, the moving one
/// over it from its first frame, the ring that burns down, and the line at its
/// foot.
class ViewOnceRound extends StatelessWidget {
  /// A round video over [still].
  const ViewOnceRound({required this.still, super.key});

  /// What shows until the first frame.
  final Widget still;

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    final look = once.style.round;
    final id = once.request.entry.item.id;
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
            builder: (context, picture, _) => switch (look.behind) {
              final behind? => _Uncovered(
                still: still,
                behind: behind,
                picture: picture,
              ),
              null => Stack(
                fit: StackFit.expand,
                children: [
                  still,
                  AnimatedOpacity(
                    opacity: picture == null ? 0 : 1,
                    duration: ChromeMotionScope.of(
                      context,
                    ).speed.scale(look.pictureIn),
                    child: picture == null
                        ? const SizedBox.expand()
                        : Builder(builder: picture),
                  ),
                ],
              ),
            },
          ),
        ),
        once.slots.ring?.call(context, once, ring) ?? ring,
        if (look.row case final row?)
          Align(
            alignment: Alignment.bottomCenter,
            child: ViewOnceRoundLine(row: row),
          ),
      ],
    );
  }
}

/// The moving [picture], or [behind] until it is there, under the [still] one,
/// which fades and opens from its middle as the surface comes.
class _Uncovered extends StatelessWidget {
  const _Uncovered({
    required this.still,
    required this.behind,
    required this.picture,
  });

  final Widget still;
  final Color behind;
  final WidgetBuilder? picture;

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: behind),
        if (picture case final picture?) Builder(builder: picture),
        AnimatedBuilder(
          animation: Listenable.merge([once.open, once.ringOpen]),
          builder: (context, child) {
            final hole = once.ringOpen.value.clamp(0.0, 1.0);
            return Visibility(
              visible: hole < 1,
              maintainState: true,
              child: ViewOnceRoundCover(
                hole: hole,
                left: 1 - once.open.value.clamp(0.0, 1.0),
                child: child!,
              ),
            );
          },
          child: still,
        ),
      ],
    );
  }
}
