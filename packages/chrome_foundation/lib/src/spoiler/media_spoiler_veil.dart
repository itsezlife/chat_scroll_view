import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/spoiler/media_baked_blur.dart';
import 'package:chrome_foundation/src/spoiler/media_spoiler_look.dart';
import 'package:chrome_foundation/src/spoiler/media_spoiler_particles.dart';
import 'package:chrome_foundation/src/spoiler/media_spoiler_quality.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What moves the particles of [MediaSpoilerVeil]s: one for all the veils of a
/// surface, so that they repaint in the same frames.
///
/// The surface's own clock behind a few lines. Two that stand for one clock are
/// equal.
abstract interface class MediaSpoilerClock {
  /// The time of the last frame.
  Duration get now;

  /// Calls [onTick] on the clock's frames, at most every [frameInterval], until
  /// the returned callback is called.
  VoidCallback follow(
    ValueChanged<Duration> onTick, {
    required Duration frameInterval,
  });
}

/// A hidden picture: [child] blurred, under drifting particles, filling the box
/// it is given.
///
/// The picture is blurred once ([MediaBakedBlur]) and the particles are one
/// draw ([MediaSpoilerParticles]), so a surface may show many. It stands in no
/// one's way but a touch's: it takes the ones on it.
///
/// The particles stand still where [moves] is false, under an instant motion
/// speed, while tickers are off, and as soon as nobody sees them: one that is
/// not painted (scrolled away, under an offstage parent, faded out) stops
/// following the [clock] and goes on when it is painted again.
class MediaSpoilerVeil extends StatefulWidget {
  /// Hides [child], a still picture.
  const MediaSpoilerVeil({
    required this.clock,
    required this.seed,
    required this.child,
    this.look = const MediaSpoilerLook.android(),
    this.quality = const MediaSpoilerQuality.high(),
    this.opacity = kAlwaysCompleteAnimation,
    this.moves = true,
    super.key,
  });

  /// Moves the particles.
  final MediaSpoilerClock clock;

  /// Where the particles start: the same seed has them in the same places.
  final int seed;

  /// The picture hidden.
  final Widget child;

  /// The blur and the particles.
  final MediaSpoilerLook look;

  /// What the particles may cost.
  final MediaSpoilerQuality quality;

  /// How opaque it is drawn. It costs no layer.
  final Animation<double> opacity;

  /// Whether the particles may move.
  final bool moves;

  @override
  State<MediaSpoilerVeil> createState() => _MediaSpoilerVeilState();
}

class _MediaSpoilerVeilState extends State<MediaSpoilerVeil> {
  final _Drift _drift = _Drift();

  void _follow() => _drift.follow(
    widget.clock,
    widget.quality.frameInterval,
    moves:
        widget.moves &&
        TickerMode.valuesOf(context).enabled &&
        !ChromeMotionScope.of(context).speed.isInstant,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(MediaSpoilerVeil oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  // The particles repaint often: what is around them does not with them.
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Stack(
      fit: StackFit.expand,
      children: [
        MediaBakedBlur(
          sigma: widget.look.blurSigma,
          dim: widget.look.dim,
          opacity: widget.opacity,
          child: widget.child,
        ),
        MediaSpoilerParticles(
          look: widget.look,
          seed: widget.seed,
          elapsed: _drift,
          quality: widget.quality,
          opacity: widget.opacity,
        ),
      ],
    ),
  );
}

// The time the particles have drifted for. Only a paint reads it, and so it
// knows whether they are seen: a read starts it, and a tick that finds the one
// before it unread stops it.
final class _Drift extends ChangeNotifier implements ValueListenable<Duration> {
  MediaSpoilerClock? _clock;
  Duration _interval = Duration.zero;
  bool _moves = false;

  VoidCallback? _cancel;
  Duration _value = Duration.zero;
  bool _isRead = false;

  @override
  Duration get value {
    _isRead = true;
    if (_clock case final clock? when _moves && _cancel == null) {
      // The clock's time, not their own: another veil of the picture, on a
      // surface that takes over from this one, has them in the same places.
      _value = clock.now;
      _cancel = clock.follow(_tick, frameInterval: _interval);
    }
    return _value;
  }

  void follow(
    MediaSpoilerClock clock,
    Duration interval, {
    required bool moves,
  }) {
    if (clock == _clock && interval == _interval && moves == _moves) return;
    _stop();
    _clock = clock;
    _interval = interval;
    _moves = moves;
    notifyListeners();
  }

  void _tick(Duration now) {
    if (!_isRead) return _stop();
    _isRead = false;
    _value = now;
    notifyListeners();
  }

  void _stop() {
    _cancel?.call();
    _cancel = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}
