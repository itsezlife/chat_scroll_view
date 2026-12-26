import 'package:chat_ui/src/view_once/skin/view_once_ring.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// A round video on its surface: the host's [still] picture, the moving one
/// over it from its first frame, and the ring that burns down.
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
          child: Stack(
            fit: StackFit.expand,
            children: [
              still,
              ValueListenableBuilder(
                valueListenable: once.controller.playback.pictureOf(id),
                builder: (context, picture, _) => AnimatedOpacity(
                  opacity: picture == null ? 0 : 1,
                  duration: ChromeMotionScope.of(
                    context,
                  ).speed.scale(look.pictureIn),
                  child: picture == null
                      ? const SizedBox.expand()
                      : Builder(builder: picture),
                ),
              ),
            ],
          ),
        ),
        once.slots.ring?.call(context, once, ring) ?? ring,
      ],
    );
  }
}
