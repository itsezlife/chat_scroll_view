import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:chat_ui/src/player/player_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_hint_view.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_bar_speed_menu.dart';
import 'package:chat_ui/src/player/skin/player_menu_anchor.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/widgets.dart';

/// A player's speed button: the speed in digits, its menu and the hint that
/// there is one.
///
/// A press, a hold and a resting pointer are the player's to judge; the menu
/// opens when it asks for it (`addSpeedMenuListener`), one at a time, and
/// goes with the button. A finger that held the button goes on over the rows and
/// picks the one it is lifted on.
class PlayerSpeedControl extends StatefulWidget {
  /// The button of [player], at [speed], in the room of [spec].
  const PlayerSpeedControl({
    required this.player,
    required this.speed,
    required this.spec,
    required this.look,
    required this.menu,
    this.hint = const PlayerBarHintSpec(),
    this.entries,
    this.hintBuilder,
    super.key,
  });

  /// Finds the outline.
  static const ValueKey<String> outlineKey = ValueKey('player bar speed');

  /// Takes what the user does.
  final PlayerControls player;

  /// The speed on it.
  final double speed;

  /// Its size.
  final PlayerBarPartSpec spec;

  /// How the speed is written on it.
  final PlayerBarSpeedSpec look;

  /// Its menu.
  final PlayerBarMenuSpec menu;

  /// Its hint.
  final PlayerBarHintSpec hint;

  /// The host's own menu rows, in place of the stock ones it is given.
  final List<ChromeMenuEntry> Function(
    BuildContext context,
    List<ChromeMenuEntry> stock,
  )?
  entries;

  /// The host's own hint, in place of the stock one it is given.
  final Widget Function(BuildContext context, Widget stock)? hintBuilder;

  @override
  State<PlayerSpeedControl> createState() => _PlayerSpeedControlState();
}

class _PlayerSpeedControlState extends State<PlayerSpeedControl> {
  final GlobalKey<PlayerMenuAnchorState> _menu = GlobalKey();

  @override
  void initState() {
    super.initState();
    widget.player.addSpeedMenuListener(_open);
  }

  @override
  void didUpdateWidget(PlayerSpeedControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player == widget.player) return;
    oldWidget.player.removeSpeedMenuListener(_open);
    widget.player.addSpeedMenuListener(_open);
  }

  @override
  void dispose() {
    widget.player.removeSpeedMenuListener(_open);
    super.dispose();
  }

  void _open() => _menu.currentState?.open();

  List<ChromeMenuEntry>? _entries(BuildContext context) {
    if (widget.player.reading == null) return null;
    final stock = PlayerBarSpeedMenu.entries(
      context,
      player: widget.player,
      menu: widget.menu,
    );
    return widget.entries?.call(context, stock) ?? stock;
  }

  @override
  Widget build(BuildContext context) {
    final PlayerSpeedControl(:player, :speed) = widget;
    final spec = widget.look;
    final tokens = ChromeThemeScope.playerBarOf(context);
    final digits = PlayerBarSpeed.format(speed);
    final isActive = !PlayerBarSpeed.isSame(speed, 1);
    final color = isActive && !widget.spec.hasPlate
        ? tokens.active
        : tokens.icon;
    final roll = spec.roll;
    return PlayerMenuAnchor(
      key: _menu,
      menu: widget.menu,
      follows: player,
      entries: _entries,
      onHold: player.holdSpeed,
      onHover: player.hoverSpeed,
      onPressUnder: player.tapSpeed,
      onClosed: player.closeSpeedMenu,
      child: PlayerBarHint(
        player: player,
        spec: widget.hint,
        builder: widget.hintBuilder,
        child: MergeSemantics(
          child: PlayerBarButton(
            spec: widget.spec,
            label: ChromeStringsScope.playerControlsOf(
              context,
            ).speedButton(digits),
            onTap: player.tapSpeed,
            isActive: isActive,
            // Digits wider than the button stick out of it, never cut.
            child: OverflowBox(
              maxWidth: double.infinity,
              fit: OverflowBoxFit.deferToChild,
              child: MediaQuery.withNoTextScaling(
                child: CustomPaint(
                  key: PlayerSpeedControl.outlineKey,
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
