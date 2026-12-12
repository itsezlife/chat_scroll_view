import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// How a header's status line changes from one content to the next.
enum StatusLineChange {
  /// The new content shows at once; the line's box eases to its width.
  swap,

  /// The old content fades out moving down as the new one fades in from
  /// above.
  slide,

  /// The two cross-fade in place.
  fade,
}

/// The motion of a header's **status line** (a chat's subtitle, a list's
/// title giving way to the connection status): which [change] and over
/// which [spec].
///
/// [android] is the default everywhere: the line's words change at once,
/// and the line's width eases, so a header pill that hugs its title and
/// subtitle widens or narrows smoothly. [ios] and [crossfade] are the other
/// looks a host may pick.
@immutable
final class StatusLineMotion {
  /// A [change] over [spec].
  const StatusLineMotion({required this.change, required this.spec});

  /// Swap at once, the width easing over 380 ms, ease out quint.
  static const StatusLineMotion android = StatusLineMotion(
    change: StatusLineChange.swap,
    spec: ChromePresenceTiming.lineWidth,
  );

  /// Slide by [slideDistance] and fade, 200 ms, ease in and out.
  static const StatusLineMotion ios = StatusLineMotion(
    change: StatusLineChange.slide,
    spec: ChromePresenceTiming.lineSlide,
  );

  /// Cross-fade, 200 ms, linear.
  static const StatusLineMotion crossfade = StatusLineMotion(
    change: StatusLineChange.fade,
    spec: ChromePresenceTiming.lineFade,
  );

  /// How far a sliding content moves: 4.
  static const double slideDistance = 4;

  /// How the line changes.
  final StatusLineChange change;

  /// Over what time and curve, before the chrome's motion speed.
  final MotionSpec spec;

  @override
  bool operator ==(Object other) =>
      other is StatusLineMotion && other.change == change && other.spec == spec;

  @override
  int get hashCode => Object.hash(change, spec);
}

/// One status line whose content changes by [motion]: the line shows
/// [child], and a [child] with another key is a new content.
///
/// The connection line and a chat's subtitle both change through this, so
/// a header's line moves one way whatever replaced what. Contents start at
/// the line's start edge.
class StatusLineSwitcher extends StatelessWidget {
  /// The line showing [child].
  const StatusLineSwitcher({
    required this.child,
    this.motion = StatusLineMotion.android,
    super.key,
  });

  /// The content; its key tells one content from the next.
  final Widget child;

  /// How a new content comes.
  final StatusLineMotion motion;

  @override
  Widget build(BuildContext context) {
    final spec = motion.spec.withSpeed(ChromeMotionScope.of(context).speed);
    if (spec.duration == Duration.zero) return child;
    return switch (motion.change) {
      StatusLineChange.swap => AnimatedSize(
        duration: spec.duration,
        curve: spec.curve,
        alignment: AlignmentDirectional.centerStart,
        // The words show whole at once; only the box (and a header that
        // hugs it) eases.
        clipBehavior: Clip.none,
        child: child,
      ),
      StatusLineChange.slide || StatusLineChange.fade => AnimatedSwitcher(
        duration: spec.duration,
        switchInCurve: spec.curve,
        switchOutCurve: spec.curve,
        layoutBuilder: (current, previous) => Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [...previous, ?current],
        ),
        transitionBuilder: motion.change == StatusLineChange.fade
            ? AnimatedSwitcher.defaultTransitionBuilder
            : (content, animation) => _Slide(
                incoming: content.key == child.key,
                animation: animation,
                child: content,
              ),
        child: child,
      ),
    };
  }
}

// A content fading with [animation]: the incoming one comes down from above
// into place, the outgoing one (its animation running back to 0) moves on
// down.
class _Slide extends AnimatedWidget {
  const _Slide({
    required this.incoming,
    required Animation<double> animation,
    required this.child,
  }) : super(listenable: animation);

  final bool incoming;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    final away = (1 - t) * StatusLineMotion.slideDistance;
    return Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, incoming ? -away : away),
        child: child,
      ),
    );
  }
}
