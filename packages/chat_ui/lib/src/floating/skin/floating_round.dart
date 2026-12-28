import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:chat_ui/src/floating/floating_media_controller.dart';
import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:chat_ui/src/floating/floating_media_state.dart';
import 'package:chat_ui/src/floating/skin/floating_media_areas.dart';
import 'package:chat_ui/src/floating/skin/floating_media_motion.dart';
import 'package:chat_ui/src/floating/skin/floating_media_passage.dart';
import 'package:chat_ui/src/floating/skin/floating_round_parts.dart';
import 'package:chat_ui/src/floating/skin/floating_round_style.dart';
import 'package:chat_ui/src/floating/skin/floating_round_surface.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackItem;

/// The round video that floats over the app.
class FloatingRound extends StatefulWidget {
  /// See the fields.
  const FloatingRound({
    required this.controller,
    required this.style,
    this.parts = const FloatingRoundParts(),
    this.areas,
    this.window,
    super.key,
  });

  /// What floats, and where.
  final FloatingMediaController controller;

  /// How it looks and moves.
  final FloatingRoundStyle style;

  /// The parts the host draws.
  final FloatingRoundParts parts;

  /// The areas of this window.
  final FloatingMediaAreas? areas;

  /// The window this is in, one of the controller's; null with one window.
  final Object? window;

  @override
  State<FloatingRound> createState() => _FloatingRoundState();
}

class _FloatingRoundState extends State<FloatingRound>
    with TickerProviderStateMixin {
  // How much of it is there: 0 is away, 1 at rest.
  late final _Way _presence = _Way(this, onDone: _came);
  // How much of it is seen, while it only hides.
  late final _Way _seen = _Way(this)..jump(1);
  late final _Way _thrown = _Way(this, onDone: _flownOut);
  late final Ticker _settling = createTicker(_settle);
  late final Ticker _playing = createTicker((_) => _tellTime());
  final ValueNotifier<int> _moved = ValueNotifier(0);
  // The played share in steps too small to see.
  final ValueNotifier<int> _clock = ValueNotifier(0);
  static const int _clockSteps = 4096;

  PlaybackItem? _item;
  bool _isOn = false;
  bool _isLeaving = false;
  bool _isHere = false;

  FloatingMediaLayout? _layout;
  Rect _rest = Rect.zero;
  // Where its box is while it is not at rest.
  Offset? _away;
  bool _isHeld = false;
  _Release? _release;
  _Flight? _flight;

  Timer? _secondTap;
  Timer? _tapGuard;

  FloatingMediaController get _float => widget.controller;
  FloatingMediaMotion get _motion => widget.style.motion;
  ChromeMotionSpeed get _speed => ChromeMotionScope.of(context).speed;

  @override
  void initState() {
    super.initState();
    _listen(widget);
  }

  bool _isStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isStarted) return;
    _isStarted = true;
    // What floats already as this window comes is simply there.
    _apply(jumps: true);
  }

  @override
  void didUpdateWidget(FloatingRound oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, _float) &&
        identical(oldWidget.areas, widget.areas) &&
        oldWidget.window == widget.window) {
      return;
    }
    _unlisten(oldWidget);
    _listen(widget);
    if (!identical(oldWidget.controller, _float)) _remove();
    _apply(jumps: true);
  }

  @override
  void dispose() {
    _unlisten(widget);
    _secondTap?.cancel();
    _tapGuard?.cancel();
    if (_flight != null) {
      final float = _float;
      // Its listeners build; the tree is being taken down.
      SchedulerBinding.instance.addPostFrameCallback((_) => float.dismissed());
    }
    _presence.dispose();
    _seen.dispose();
    _thrown.dispose();
    _settling.dispose();
    _playing.dispose();
    _moved.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _listen(FloatingRound to) {
    to.controller.addListener(_changed);
    to.controller.addMoveListener(_tellTime);
    to.controller.window.addListener(_changed);
    to.areas?.addListener(_changed);
  }

  void _unlisten(FloatingRound from) {
    from.controller.removeListener(_changed);
    from.controller.removeMoveListener(_tellTime);
    from.controller.window.removeListener(_changed);
    from.areas?.removeListener(_changed);
  }

  void _changed() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _changed());
      return;
    }
    setState(_apply);
  }

  void _apply({bool jumps = false}) {
    final wasHere = _isHere;
    _isHere = widget.window == null || _float.window.value == widget.window;
    if (!_isHere) return _remove();
    switch (_float.value) {
      case FloatingMediaState$Shown(:final item, :final isOn):
        _isOn = isOn;
        _show(item, jumps: jumps || !wasHere);
      case FloatingMediaState$Hidden(:final item):
        _isOn = false;
        // One that never showed comes in once it does.
        if (_item != null) _hide(item);
      case FloatingMediaState$Dismissing(:final item, :final edge):
        if (_flight != null) break;
        _item = item;
        _throwOut(edge);
      case FloatingMediaState$Absent(:final last):
        if (_item == null || _isLeaving) break;
        _isOn = false;
        if (last == FloatingMediaEnd.thrownOut || !_isSeen) {
          _remove();
        } else {
          _isLeaving = true;
          _presence.go(0, _motion.leave.withSpeed(_speed));
        }
    }
    _isOn ? _start(_playing) : _playing.stop();
    _tellTime();
  }

  bool get _isSeen => _seen.goal > 0 && _presence.goal > 0;

  void _show(PlaybackItem item, {required bool jumps}) {
    _isLeaving = false;
    if (jumps) {
      _item = item;
      _presence.jump(1);
      _seen.jump(1);
      return;
    }
    if (_item == null) {
      _presence.jump(0);
      _seen.jump(1);
    }
    _item = item;
    _presence.go(1, _motion.enter.withSpeed(_speed));
    if (_motion.hiding case final hiding?) {
      _seen.go(1, hiding.spec.withSpeed(_speed));
    }
  }

  void _hide(PlaybackItem item) {
    _item = item;
    if (_motion.hiding case final hiding?) {
      _seen.go(0, hiding.spec.withSpeed(_speed));
    } else {
      _presence.go(0, _motion.leave.withSpeed(_speed));
    }
  }

  void _came() {
    if (_isLeaving && _presence.goal == 0 && mounted) setState(_remove);
  }

  void _remove() {
    _item = null;
    _isLeaving = false;
    _isHeld = false;
    _away = null;
    _release = null;
    _flight = null;
    _settling.stop();
    _playing.stop();
    _presence.jump(0);
    _seen.jump(1);
  }

  // Where its box is now.
  Rect get _box => switch (_flight) {
    final flight? => flight.at(_thrown.value) & _rest.size,
    null => (_away ?? _rest.topLeft) & _rest.size,
  };

  double get _edgeOpacity {
    final size = _layout?.size ?? Size.zero;
    if (_flight case final flight? when _motion.out.fades) {
      return flight.opacity * (1 - _thrown.value);
    }
    if (_release case final release?) {
      if (_motion.fadeBack case final back?) {
        return lerpDouble(release.opacity, 1, release.partOf(back))!;
      }
    }
    return _motion.fade.opacityOf(_box, size);
  }

  void _throwOut(AxisDirection edge) {
    final layout = _layout;
    if (layout == null) return;
    final box = _box;
    final rest = _float.policy.rest;
    _flight = _Flight(
      from: box.topLeft,
      to: _motion.out.endOf(
        box,
        edge,
        layout.size,
        rest.rectOf(rest.nearestTo(box, layout), box.size, layout).topLeft,
      ),
      opacity: _edgeOpacity,
    );
    _isHeld = false;
    _release = null;
    _settling.stop();
    _thrown
      ..jump(0)
      ..go(1, _motion.out.spec.withSpeed(_speed));
  }

  void _flownOut() {
    if (_flight != null && mounted) _float.dismissed();
  }

  void _grab(DragStartDetails details) {
    final box = _box;
    _settling.stop();
    _release = null;
    _isHeld = true;
    _away = box.topLeft;
  }

  void _drag(DragUpdateDetails details) {
    if (!_isHeld) return;
    _away = _away! + details.delta;
    _moved.value++;
  }

  void _letGo([Offset velocity = Offset.zero]) {
    if (!_isHeld) return;
    final box = _box;
    final opacity = _edgeOpacity;
    _isHeld = false;
    _float.letGo(box, velocity, _layout!);
    if (_flight != null) return;
    setState(() {
      _rest = _float.rectIn(_layout!);
      _settleFrom(box.topLeft, velocity, opacity);
    });
  }

  void _settleFrom(Offset from, Offset velocity, double opacity) {
    _settling.stop();
    if (_speed.isInstant) {
      _away = null;
      _release = null;
      return;
    }
    _away = from;
    _release = _Release(from: from, velocity: velocity, opacity: opacity);
    unawaited(_settling.start());
  }

  void _settle(Duration elapsed) {
    final release = _release!;
    const second = Duration(seconds: 1);
    // The motion's own time, whatever the speed.
    release.time =
        elapsed * (second.inMicroseconds / _speed.scale(second).inMicroseconds);
    _away = _motion.settle.at(
      release.time,
      release.from,
      _rest.topLeft,
      release.velocity,
    );
    if (_away == null) {
      _release = null;
      _settling.stop();
    }
    _moved.value++;
  }

  void _start(Ticker ticker) {
    if (!ticker.isActive) unawaited(ticker.start());
  }

  void _tellTime() {
    final progress = _float.progress;
    _clock.value = progress == null ? -1 : (progress * _clockSteps).round();
  }

  // Taps count at once: the second of a double tap takes back the first.
  void _tap() {
    if (_tapGuard?.isActive ?? false) return;
    if (_float.policy.reveals) {
      if (_secondTap?.isActive ?? false) {
        _secondTap!.cancel();
        _tapGuard = Timer(widget.style.revealGuard, () {});
        return _float.reveal();
      }
      _secondTap = Timer(widget.style.doubleTap, () {});
    }
    _float.toggle();
  }

  // A window that changed under a float at rest moves it to its new place.
  void _layOut(Size size) {
    final layout = FloatingMediaLayout(
      size: size,
      safe: MediaQuery.viewPaddingOf(context),
      keyboard: MediaQuery.viewInsetsOf(context).bottom,
      areas: widget.areas?.areas ?? const [],
    );
    if (layout == _layout && _rest != Rect.zero) return;
    final was = _layout == null ? null : _box;
    _layout = layout;
    final rest = _float.rectIn(layout);
    final moves = was != null && _isSeen && rest != _rest;
    _rest = rest;
    if (moves && !_isHeld && _flight == null && _release == null) {
      _settleFrom(was.topLeft, Offset.zero, 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    if (item == null) {
      _layout = null;
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        _layOut(constraints.biggest);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              top: 0,
              width: _rest.width,
              height: _rest.height,
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _presence.clock,
                  _seen.clock,
                  _thrown.clock,
                  _moved,
                ]),
                builder: _place,
                child: _touch(context, item),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _place(BuildContext context, Widget? child) {
    final box = _box;
    final frame = _motion.passage.frameAt(
      _presence.value,
      FloatingMediaScene(
        box: box,
        window: _layout!.size,
        room: _float.policy.size.room,
        row: _float.rowRect,
      ),
    );
    final hidden = _motion.hiding?.scale ?? 1;
    final seen = _seen.value;
    final scale = frame.scale * lerpDouble(hidden, 1, seen)!;
    final at = box.topLeft + frame.shift;
    return Transform.translate(
      offset: at,
      child: Transform.scale(
        scale: scale,
        child: Opacity(
          opacity: (frame.opacity * seen * _edgeOpacity).clamp(0, 1).toDouble(),
          child: child,
        ),
      ),
    );
  }

  Widget _touch(BuildContext context, PlaybackItem item) {
    final strings = ChromeStringsScope.playerControlsOf(context);
    final view = FloatingRoundView(
      controller: _float,
      item: item,
      isOn: _isOn,
      style: widget.style,
      clock: _clock,
    );
    final takesTouch = _isHeld || _float.value is FloatingMediaState$Shown;
    return IgnorePointer(
      ignoring: !takesTouch,
      child: Padding(
        padding: EdgeInsets.all(_float.policy.size.room),
        child: Semantics(
          container: true,
          button: true,
          label: _isOn ? strings.pause : strings.play,
          onDismiss: takesTouch ? _float.dismiss : null,
          child: _CircleHit(
            child: GestureDetector(
              onPanStart: _grab,
              onPanUpdate: _drag,
              onPanEnd: (details) => _letGo(details.velocity.pixelsPerSecond),
              onPanCancel: _letGo,
              child: SizedBox.expand(
                key: const ValueKey('floating-round'),
                child: ChromeInk(
                  color: widget.style.ink,
                  borderRadius: BorderRadius.circular(_rest.shortestSide / 2),
                  onTap: _tap,
                  child:
                      widget.parts.surface?.call(context, view) ??
                      FloatingRoundSurface(view: view, parts: widget.parts),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Leaves the corners around the circle to what is under it.
class _CircleHit extends SingleChildRenderObjectWidget {
  const _CircleHit({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCircleHit();
}

class _RenderCircleHit extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      (position - size.center(Offset.zero)).distance <= size.shortestSide / 2 &&
      super.hitTest(result, position: position);
}

/// A value on its way: where from, where to and how.
class _Way {
  _Way(TickerProvider vsync, {VoidCallback? onDone})
    : clock = AnimationController(vsync: vsync) {
    clock.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_isJumping) onDone?.call();
    });
  }

  final AnimationController clock;
  bool _isJumping = false;
  double _from = 0;
  Curve _curve = Curves.linear;

  /// Where it ends.
  double goal = 0;

  /// Where it is.
  double get value => lerpDouble(_from, goal, _curve.transform(clock.value))!;

  /// To [to] from where it is; nothing when it goes there already.
  void go(double to, MotionSpec spec) {
    if (to == goal) return;
    _from = value;
    goal = to;
    _curve = spec.curve;
    clock.duration = spec.duration;
    unawaited(clock.forward(from: 0));
  }

  /// At [to], at once.
  void jump(double to) {
    _isJumping = true;
    _from = goal = to;
    clock.value = 1;
    _isJumping = false;
  }

  void dispose() => clock.dispose();
}

/// A float the finger let go of, on its way to its place.
class _Release {
  _Release({required this.from, required this.velocity, required this.opacity});

  final Offset from;
  final Offset velocity;
  final double opacity;
  Duration time = Duration.zero;

  /// How much of [spec] has run.
  double partOf(MotionSpec spec) => time >= spec.duration
      ? 1
      : spec.curve.transform(
          time.inMicroseconds / spec.duration.inMicroseconds,
        );
}

/// A float that was thrown out, on its way out of the window.
class _Flight {
  const _Flight({required this.from, required this.to, required this.opacity});

  final Offset from;
  final Offset to;
  final double opacity;

  Offset at(double part) => Offset.lerp(from, to, part)!;
}
