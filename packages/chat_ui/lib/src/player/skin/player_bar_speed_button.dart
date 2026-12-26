import 'dart:async';

import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/skin/player_bar_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_hint_view.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_bar_speed_menu.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/widgets.dart';

/// The speed button of the player bar's row: the speed in digits, its menu and
/// the hint that there is one.
///
/// A press, a hold and a resting pointer are the bar's to judge; the menu
/// opens when the bar asks for it (`addSpeedMenuListener`), one at a time, and
/// goes with the bar. A finger that held the button goes on over the rows and
/// picks the one it is lifted on.
class PlayerBarSpeedButton extends StatefulWidget {
  /// The button of [view] in the room of [spec].
  const PlayerBarSpeedButton({
    required this.view,
    required this.spec,
    this.slots = const PlayerBarSlots(),
    super.key,
  });

  /// Finds the outline.
  static const ValueKey<String> outlineKey = ValueKey('player bar speed');

  /// What it is of.
  final PlayerBarView view;

  /// Its size.
  final PlayerBarPartSpec spec;

  /// The host's own menu rows and hint.
  final PlayerBarSlots slots;

  @override
  State<PlayerBarSpeedButton> createState() => _PlayerBarSpeedButtonState();
}

class _PlayerBarSpeedButtonState extends State<PlayerBarSpeedButton> {
  ChromeMenuHandle? _menu;
  bool _isHeld = false;
  bool _isHovered = false;
  Timer? _leaving;

  @override
  void initState() {
    super.initState();
    _hear(widget.view);
  }

  @override
  void didUpdateWidget(PlayerBarSpeedButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.view.bar == widget.view.bar) return;
    _forget(oldWidget.view);
    _menu?.close();
    _hear(widget.view);
  }

  @override
  void dispose() {
    _forget(widget.view);
    _watchPointer(on: false);
    // Not while the tree is being taken down: the menu is in it.
    if (_menu case final menu?) scheduleMicrotask(menu.close);
    super.dispose();
  }

  void _hear(PlayerBarView view) => view.bar
    ..addSpeedMenuListener(_open)
    ..addListener(_onBar);

  void _forget(PlayerBarView view) => view.bar
    ..removeSpeedMenuListener(_open)
    ..removeListener(_onBar);

  void _onBar() {
    final menu = _menu;
    if (menu == null) return;
    if (widget.view.bar.value case final PlayerBarState$Shown shown) {
      menu.replaceEntries(_entries(shown));
    } else {
      menu.close();
    }
  }

  List<ChromeMenuEntry> _entries(PlayerBarState$Shown shown) {
    final view = PlayerBarView(
      bar: widget.view.bar,
      shown: shown,
      style: widget.view.style,
    );
    final stock = PlayerBarSpeedMenu.entries(context, view);
    return widget.slots.menuEntries?.call(context, view, stock) ?? stock;
  }

  Rect _anchor() {
    final button = context.findRenderObject()! as RenderBox;
    final page = Overlay.of(context).context.findRenderObject();
    return button.localToGlobal(Offset.zero, ancestor: page) & button.size;
  }

  void _open() {
    if (_menu != null || !(ModalRoute.isCurrentOf(context) ?? true)) return;
    final PlayerBarView(:bar, :shown, :style) = widget.view;
    final menu = _menu = ChromeMenu.show(
      context,
      anchor: _anchor(),
      entries: _entries(shown),
      look: style.menu.look,
      placement: style.menu.placement,
      byHold: _isHeld,
    );
    _watchPointer(on: _isHovered);
    unawaited(
      menu.closed.then((_) {
        _menu = null;
        _watchPointer(on: false);
        bar.closeSpeedMenu();
      }),
    );
  }

  bool _isWatching = false;

  /// While a menu is up that a resting pointer opened: it goes once the
  /// pointer has left it and the button, and a press on the button is still
  /// the button's though the menu's barrier lies over it.
  void _watchPointer({required bool on}) {
    if (!on) _leaving?.cancel();
    if (on == _isWatching) return;
    _isWatching = on;
    final router = GestureBinding.instance.pointerRouter;
    on
        ? router.addGlobalRoute(_onPointer)
        : router.removeGlobalRoute(_onPointer);
  }

  void _onPointer(PointerEvent event) {
    final menu = _menu;
    if (menu == null) return;
    final isOnButton = _anchor().contains(event.position);
    if (event is PointerDownEvent && isOnButton) {
      return widget.view.bar.tapSpeed();
    }
    if (event is! PointerHoverEvent) return;
    if (isOnButton || menu.bounds.contains(event.position)) {
      _leaving?.cancel();
      _leaving = null;
    } else {
      _leaving ??= Timer(widget.view.style.menu.leaveAfter, () {
        _leaving = null;
        menu.close();
      });
    }
  }

  void _onHold(LongPressStartDetails details) {
    _isHeld = true;
    widget.view.bar.holdSpeed();
    _isHeld = false;
  }

  void _onEnter(PointerEnterEvent event) {
    _isHovered = true;
    widget.view.bar.hoverSpeed();
    _isHovered = false;
  }

  @override
  Widget build(BuildContext context) {
    final PlayerBarView(:bar, :shown, :style) = widget.view;
    final spec = style.speed;
    final tokens = ChromeThemeScope.playerBarOf(context);
    final digits = PlayerBarSpeed.format(shown.speed);
    final isActive = !PlayerBarSpeed.isSame(shown.speed, 1);
    final color = isActive && !widget.spec.hasPlate
        ? tokens.active
        : tokens.icon;
    final roll = spec.roll;
    return MouseRegion(
      onEnter: _onEnter,
      opaque: false,
      child: PlayerBarHint(
        view: widget.view,
        builder: widget.slots.hint,
        child: GestureDetector(
          onLongPressStart: _onHold,
          onLongPressMoveUpdate: (details) =>
              _menu?.track(details.globalPosition),
          onLongPressEnd: (_) => _menu?.release(),
          onLongPressCancel: () => _menu?.cancel(),
          child: MergeSemantics(
            child: PlayerBarButton(
              spec: widget.spec,
              label: ChromeStringsScope.playerControlsOf(
                context,
              ).speedButton(digits),
              onTap: bar.tapSpeed,
              isActive: isActive,
              // Digits wider than the button stick out of it, never cut.
              child: OverflowBox(
                maxWidth: double.infinity,
                fit: OverflowBoxFit.deferToChild,
                child: MediaQuery.withNoTextScaling(
                  child: CustomPaint(
                    key: PlayerBarSpeedButton.outlineKey,
                    painter: _OutlinePainter(spec, color),
                    child: SizedBox(
                      height: spec.height,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: spec.padding),
                        child: Align(
                          widthFactor: 1,
                          child: ChromeRollingText(
                            text: '$digits${spec.suffix}',
                            motion: roll ?? ChromeRollingMotion.quick,
                            animate: roll != null,
                            restart: true,
                            style: ChromeTypography.of(context).copyWith(
                              fontSize: spec.fontSize,
                              fontWeight: spec.fontWeight,
                              height: 1,
                              color: color,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.spec, this.color);

  final PlayerBarSpeedSpec spec;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (spec.stroke <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(spec.radius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = spec.stroke
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_OutlinePainter oldDelegate) =>
      oldDelegate.spec != spec || oldDelegate.color != color;
}
