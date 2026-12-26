import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/skin/player_bar_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_hint_view.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_bar_speed_menu.dart';
import 'package:chat_ui/src/player/skin/player_menu_anchor.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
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
  final GlobalKey<PlayerMenuAnchorState> _menu = GlobalKey();

  @override
  void initState() {
    super.initState();
    widget.view.bar.addSpeedMenuListener(_open);
  }

  @override
  void didUpdateWidget(PlayerBarSpeedButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.view.bar == widget.view.bar) return;
    oldWidget.view.bar.removeSpeedMenuListener(_open);
    widget.view.bar.addSpeedMenuListener(_open);
  }

  @override
  void dispose() {
    widget.view.bar.removeSpeedMenuListener(_open);
    super.dispose();
  }

  void _open() => _menu.currentState?.open();

  List<ChromeMenuEntry>? _entries(BuildContext context) {
    final PlayerBarView(:bar, :style) = widget.view;
    final shown = bar.value;
    if (shown is! PlayerBarState$Shown) return null;
    final view = PlayerBarView(bar: bar, shown: shown, style: style);
    final stock = PlayerBarSpeedMenu.entries(context, view);
    return widget.slots.menuEntries?.call(context, view, stock) ?? stock;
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
    return PlayerMenuAnchor(
      key: _menu,
      menu: style.menu,
      follows: bar,
      entries: _entries,
      onHold: bar.holdSpeed,
      onHover: bar.hoverSpeed,
      onPressUnder: bar.tapSpeed,
      onClosed: bar.closeSpeedMenu,
      child: PlayerBarHint(
        view: widget.view,
        builder: widget.slots.hint,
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
