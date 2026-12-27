import 'dart:async';
import 'dart:math' as math;

import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_bar_swipe.dart';
import 'package:chat_ui/src/player/skin/player_repeat_menu.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackRepeat;

/// A button of the player bar's row: a glyph in the room of its part.
///
/// A press within [guard] of the last one does nothing: for one whose second
/// press would reach something else.
class PlayerBarButton extends StatefulWidget {
  /// A button named [label].
  const PlayerBarButton({
    required this.spec,
    required this.label,
    required this.onTap,
    required this.child,
    this.isActive = false,
    this.guard = Duration.zero,
    super.key,
  });

  /// Its size and its ink.
  final PlayerBarPartSpec spec;

  /// What a screen reader says.
  final String label;

  /// Hears a press; null while there is nothing to do.
  final VoidCallback? onTap;

  /// Whether what it switches is on.
  final bool isActive;

  /// How long a press keeps the next one out.
  final Duration guard;

  /// The glyph.
  final Widget child;

  @override
  State<PlayerBarButton> createState() => _PlayerBarButtonState();
}

class _PlayerBarButtonState extends State<PlayerBarButton>
    with _GuardsTaps<PlayerBarButton> {
  @override
  Widget build(BuildContext context) {
    final PlayerBarButton(:spec, :label, :onTap, :isActive, :guard, :child) =
        widget;
    final tokens = ChromeThemeScope.playerBarOf(context);
    final ink = isActive ? tokens.inkActive : tokens.ink;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: ChromeInk(
        color: ink,
        hoverColor: ink,
        circleRadius: spec.ink,
        onTap: onTap == null ? null : () => guarded(guard, onTap),
        child: Center(
          child: ExcludeSemantics(
            child: spec.hasPlate && isActive
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: tokens.plate,
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.square(
                      dimension: spec.ink * 2,
                      child: Center(child: child),
                    ),
                  )
                : child,
          ),
        ),
      ),
    );
  }
}

/// Lets one press through and then none for a while.
mixin _GuardsTaps<T extends StatefulWidget> on State<T> {
  Timer? _guard;

  void guarded(Duration wait, VoidCallback act) {
    if (_guard?.isActive ?? false) return;
    if (wait > Duration.zero) _guard = Timer(wait, () {});
    act();
  }

  @override
  void dispose() {
    _guard?.cancel();
    super.dispose();
  }
}

/// The stock buttons that are a glyph alone: play, close, the neighbours and
/// repeat.
class PlayerBarGlyphButton extends StatelessWidget {
  /// The button of [spec]'s part.
  const PlayerBarGlyphButton({
    required this.view,
    required this.spec,
    this.enters = false,
    super.key,
  });

  /// What it is of.
  final PlayerBarView view;

  /// Its part and size.
  final PlayerBarPartSpec spec;

  /// Whether the row comes in.
  final bool enters;

  @override
  Widget build(BuildContext context) {
    final PlayerBarView(:bar, :shown) = view;
    final tokens = ChromeThemeScope.playerBarOf(context);
    final strings = ChromeStringsScope.playerControlsOf(context);

    Widget button(
      String label,
      ChromeIconId icon,
      VoidCallback? onTap, {
      bool isActive = false,
      Duration guard = Duration.zero,
    }) => PlayerBarButton(
      spec: spec,
      label: label,
      onTap: onTap,
      isActive: isActive,
      guard: guard,
      child: ChromeIcon(
        icon,
        size: spec.glyph,
        color: onTap == null
            ? tokens.iconOff
            : isActive && !spec.hasPlate
            ? tokens.active
            : tokens.icon,
      ),
    );

    return switch (spec.part) {
      PlayerBarPart.toggle => PlayerBarButton(
        spec: spec,
        label: switch (shown.phase) {
          PlayerBarPhase.playing || PlayerBarPhase.loading => strings.pause,
          PlayerBarPhase.paused => strings.play,
          PlayerBarPhase.failed => strings.retry,
        },
        onTap: bar.toggle,
        isActive: true,
        child: PlayerBarToggleGlyph(
          phase: shown.phase,
          spec: view.style.toggle,
          color: tokens.toggle,
          enters: enters,
        ),
      ),
      PlayerBarPart.previous => button(
        strings.previous,
        ChromeIconId.skipPrevious,
        shown.hasPrevious ? bar.previous : null,
      ),
      PlayerBarPart.next => button(
        strings.next,
        ChromeIconId.skipNext,
        shown.hasNext ? bar.next : null,
      ),
      PlayerBarPart.repeat => button(
        PlayerRepeatMenu.labelOf(strings, shown.repeat),
        PlayerRepeatMenu.iconOf(shown.repeat),
        bar.cycleRepeat,
        isActive: shown.repeat != PlaybackRepeat.off,
      ),
      // What plays behind comes in at once: it is not the one to close.
      _ => button(
        strings.close,
        ChromeIconId.close,
        bar.close,
        guard: view.style.tapGuard,
      ),
    };
  }
}

/// The glyph that turns from play to pause and back: one way and the other the
/// same path, so a press on the way turns it round from where it is.
///
/// While the item loads an arc runs round it.
class PlayerBarToggleGlyph extends StatefulWidget {
  /// The glyph of [spec] in [color].
  const PlayerBarToggleGlyph({
    required this.phase,
    required this.spec,
    required this.color,
    this.enters = false,
    super.key,
  });

  /// What the item does.
  final PlayerBarPhase phase;

  /// Its size and motion.
  final PlayerBarToggleSpec spec;

  /// Its colour.
  final Color color;

  /// Whether it turns from play as it is built.
  final bool enters;

  @override
  State<PlayerBarToggleGlyph> createState() => PlayerBarToggleGlyphState();
}

/// The state of a [PlayerBarToggleGlyph].
class PlayerBarToggleGlyphState extends State<PlayerBarToggleGlyph>
    with TickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    value: _isPause && !widget.enters ? 1 : 0,
  );
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
  bool _isStill = false;

  // Where the turn leads: it is built again while it runs, and one started
  // anew each time would never keep its time.
  late double _to = _turn.value;

  bool get _isPause => switch (widget.phase) {
    PlayerBarPhase.playing || PlayerBarPhase.loading => true,
    PlayerBarPhase.paused || PlayerBarPhase.failed => false,
  };

  /// How much of the way to the pause glyph it is, 0 to 1.
  double get pause => _turn.value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isStill = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _follow();
  }

  @override
  void didUpdateWidget(PlayerBarToggleGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  void _follow() {
    _turn.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(widget.spec.morph.duration);
    final to = _isPause ? 1.0 : 0.0;
    if (_isStill) {
      _turn.value = to;
    } else if (_to != to) {
      _turn.animateTo(to);
    }
    _to = to;
    final isLoading = widget.phase == PlayerBarPhase.loading;
    if (isLoading == _ring.isAnimating) return;
    isLoading ? unawaited(_ring.repeat()) : _ring.stop();
  }

  @override
  void dispose() {
    _turn.dispose();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: widget.spec.size,
      painter: _TogglePainter(
        spec: widget.spec,
        color: widget.color,
        turn: _turn,
        ring: widget.phase == PlayerBarPhase.loading ? _ring : null,
      ),
    ),
  );
}

class _TogglePainter extends CustomPainter {
  _TogglePainter({
    required this.spec,
    required this.color,
    required this.turn,
    required this.ring,
  }) : super(repaint: Listenable.merge([turn, ring]));

  final PlayerBarToggleSpec spec;
  final Color color;
  final Animation<double> turn;
  final Animation<double>? ring;

  static const Size _box = Size(44, 44);

  @override
  void paint(Canvas canvas, Size size) {
    final morph = spec.morph;
    // One share for both ways: the frame of the way back at its rest.
    final frame = morph.at(1 - turn.value, toPause: false);
    canvas
      ..save()
      ..scale(size.width / _box.width, size.height / _box.height)
      ..drawPath(morph.glyphOf(frame, _box), Paint()..color = color)
      ..restore();
    if (ring case final ring?) {
      canvas.drawArc(
        Rect.fromCircle(
          center: size.center(Offset.zero),
          radius: spec.ring / 2,
        ),
        ring.value * 2 * math.pi - math.pi / 2,
        math.pi / 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = spec.ringStroke
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_TogglePainter oldDelegate) =>
      oldDelegate.spec != spec ||
      oldDelegate.color != color ||
      oldDelegate.ring != ring;
}

/// What lies under the text and takes the press on it: it opens the item.
class PlayerBarSurface extends StatefulWidget {
  /// The surface of [view].
  const PlayerBarSurface({
    required this.view,
    required this.swipe,
    required this.textWidth,
    super.key,
  });

  /// Where a swipe has the text.
  final PlayerBarSwipe swipe;

  /// How wide the text is.
  final ValueGetter<double> textWidth;

  /// What it opens.
  final PlayerBarView view;

  @override
  State<PlayerBarSurface> createState() => _PlayerBarSurfaceState();
}

class _PlayerBarSurfaceState extends State<PlayerBarSurface>
    with _GuardsTaps<PlayerBarSurface> {
  @override
  Widget build(BuildContext context) {
    final PlayerBarView(:bar, :shown, :style) = widget.view;
    final tokens = ChromeThemeScope.playerBarOf(context);
    final opens = shown.opens != PlayerBarOpens.nothing;
    final radius = style.text.plateRadius;
    final swipe = widget.swipe;
    final speed = ChromeMotionScope.of(context).speed;
    return MouseRegion(
      onEnter: (_) => bar.hoverText(isOver: true),
      onExit: (_) => bar.hoverText(isOver: false),
      opaque: false,
      child: Semantics(
        button: opens,
        label: opens ? ChromeStringsScope.playerControlsOf(context).open : null,
        child: GestureDetector(
          onHorizontalDragStart: shown.canSwipe
              ? (_) => swipe.start(widget.textWidth())
              : null,
          onHorizontalDragUpdate: shown.canSwipe
              ? (details) => swipe.update(widget.view, details.delta.dx)
              : null,
          onHorizontalDragEnd: shown.canSwipe
              ? (details) => swipe.end(
                  widget.view,
                  speed,
                  velocity: details.velocity.pixelsPerSecond.dx,
                )
              : null,
          onHorizontalDragCancel: shown.canSwipe
              ? () => swipe.end(widget.view, speed)
              : null,
          child: ChromeInk(
            color: tokens.ink,
            hoverColor: opens && radius > 0 ? tokens.surfaceOver : null,
            borderRadius: BorderRadius.circular(radius),
            onTap: opens ? () => guarded(style.tapGuard, bar.open) : null,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
