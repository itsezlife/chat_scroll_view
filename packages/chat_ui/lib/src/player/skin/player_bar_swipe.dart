import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/skin/player_bar_frames.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The swipe over the player bar's text to a neighbour: where the text is.
///
/// Let go far or fast enough the text goes on out, the bar takes the step, and
/// what the bar then shows comes in from the other side. The row's gestures
/// feed it; it follows the finger by the style's `PlayerBarSwipeSpec`.
class PlayerBarSwipe extends ChangeNotifier {
  /// A swipe at rest.
  PlayerBarSwipe({required TickerProvider vsync})
    : _settle = AnimationController.unbounded(vsync: vsync) {
    _settle.addListener(notifyListeners);
  }

  final AnimationController _settle;
  double _dx = 0;
  double _width = 1;
  bool _isDragged = false;
  bool _isLeaving = false;

  /// How far the text is from its place.
  double get offset => _settle.value;

  /// Whether the text is out of its place or held.
  bool get isMoving => _isDragged || _settle.isAnimating;

  /// A finger takes hold of a text of [width]. While one goes out nothing
  /// does.
  void start(double width) {
    if (_isLeaving) return;
    _width = width <= 0 ? 1 : width;
    _isDragged = true;
    _dx = offset;
    _settle.stop();
    notifyListeners();
  }

  PlayerBarSwipeFrame _frame(PlayerBarView view, {double velocity = 0}) =>
      PlayerBarSwipeFrame.at(
        view.style.swipe,
        dx: _dx,
        width: _width,
        hasPrevious: view.shown.hasPrevious,
        hasNext: view.shown.hasNext,
        velocity: velocity,
      );

  /// The finger went [by] further.
  void update(PlayerBarView view, double by) {
    if (!_isDragged) return;
    _dx += by;
    _settle.value = _frame(view).offset;
  }

  /// The finger let go with [velocity], pixels a second.
  Future<void> end(
    PlayerBarView view,
    ChromeMotionSpeed speed, {
    double velocity = 0,
  }) async {
    if (!_isDragged) return;
    _isDragged = false;
    final step = _frame(view, velocity: velocity).step;
    final settle = view.style.swipe.settle;
    if (step == 0) return _go(0, settle, speed);
    _isLeaving = true;
    await _go(-_width * step, settle, speed);
    if (_isDisposed) return;
    final item = view.shown.item;
    step > 0 ? view.bar.next() : view.bar.previous();
    _isLeaving = false;
    // The host may have said no: what went out comes back the same way.
    final hasGone = switch (view.bar.value) {
      PlayerBarState$Shown(item: final now) => now != item,
      PlayerBarState$Hidden() => true,
    };
    if (hasGone) _settle.value = _width * step;
    return _go(0, settle, speed);
  }

  Future<void> _go(double to, MotionSpec spec, ChromeMotionSpeed speed) =>
      _settle
          .animateTo(
            to,
            duration: speed.scale(spec.duration),
            curve: spec.curve,
          )
          .orCancel
          .then((_) {}, onError: (_) {});

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    _settle.dispose();
    super.dispose();
  }
}

/// The text of the row where [swipe] has it; while it is out of its place its
/// sides fade over [edge].
class PlayerBarSwipeText extends StatelessWidget {
  /// The text [child] moved by [swipe].
  const PlayerBarSwipeText({
    required this.swipe,
    required this.child,
    this.edge = 0,
    super.key,
  });

  /// Where the text is.
  final PlayerBarSwipe swipe;

  /// How wide its sides fade.
  final double edge;

  /// The text.
  final Widget child;

  static const Color _seen = Color(0xFF000000);
  static const Color _gone = Color(0x00000000);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: swipe,
    child: child,
    builder: (context, child) {
      final isAway = swipe.offset != 0;
      return ClipRect(
        clipBehavior: isAway ? Clip.hardEdge : Clip.none,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (box) {
            final share = isAway && box.width > 0
                ? (edge / box.width).clamp(0.0, 0.5)
                : 0.0;
            return LinearGradient(
              colors: share == 0
                  ? const [_seen, _seen, _seen, _seen]
                  : const [_gone, _seen, _seen, _gone],
              stops: [0, share, 1 - share, 1],
            ).createShader(box);
          },
          child: Transform.translate(
            offset: Offset(swipe.offset, 0),
            child: child,
          ),
        ),
      );
    },
  );
}
