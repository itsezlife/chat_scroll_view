import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_speed_control.dart';
import 'package:flutter/widgets.dart';

/// The speed button of the player bar's row: a [PlayerSpeedControl] in the
/// bar's style, with the host's menu rows and hint.
class PlayerBarSpeedButton extends StatelessWidget {
  /// The button of [view] in the room of [spec].
  const PlayerBarSpeedButton({
    required this.view,
    required this.spec,
    this.slots = const PlayerBarSlots(),
    super.key,
  });

  /// What it is of.
  final PlayerBarView view;

  /// Its size.
  final PlayerBarPartSpec spec;

  /// The host's own menu rows and hint.
  final PlayerBarSlots slots;

  @override
  Widget build(BuildContext context) {
    final PlayerBarView(:bar, :shown, :style) = view;
    final PlayerBarSlots(:menuEntries, :hint) = slots;
    return PlayerSpeedControl(
      player: bar,
      speed: shown.speed,
      spec: spec,
      look: style.speed,
      menu: style.menu,
      hint: style.hint,
      entries: menuEntries == null
          ? null
          : (context, stock) => menuEntries(context, view, stock),
      hintBuilder: hint == null
          ? null
          : (context, stock) => hint(context, view, stock),
    );
  }
}
