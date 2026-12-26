import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/skin/player_bar_controls.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_menu_anchor.dart';
import 'package:chat_ui/src/player/skin/player_order_menu.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackOrder;

/// The order button of the player bar's row: the order that is on, and at a
/// press the menu of those the policy offers.
class PlayerBarOrderButton extends StatefulWidget {
  /// The button of [view] in the room of [spec].
  const PlayerBarOrderButton({
    required this.view,
    required this.spec,
    this.slots = const PlayerBarSlots(),
    super.key,
  });

  /// What it is of.
  final PlayerBarView view;

  /// Its size.
  final PlayerBarPartSpec spec;

  /// The host's own menu rows.
  final PlayerBarSlots slots;

  @override
  State<PlayerBarOrderButton> createState() => _PlayerBarOrderButtonState();
}

class _PlayerBarOrderButtonState extends State<PlayerBarOrderButton> {
  final GlobalKey<PlayerMenuAnchorState> _menu = GlobalKey();

  void _open() => _menu.currentState?.open();

  List<ChromeMenuEntry>? _entries(BuildContext context) {
    final PlayerBarView(:bar, :style) = widget.view;
    final shown = bar.value;
    if (shown is! PlayerBarState$Shown) return null;
    final stock = PlayerOrderMenu.entries(
      context,
      offered: bar.policy.kindOf(shown.item.kind).orders,
      active: shown.order,
      menu: style.orderMenu ?? style.menu,
      onChosen: bar.chooseOrder,
    );
    return widget.slots.orderEntries?.call(
          context,
          PlayerBarView(bar: bar, shown: shown, style: style),
          stock,
        ) ??
        stock;
  }

  @override
  Widget build(BuildContext context) {
    final PlayerBarView(:bar, :shown, :style) = widget.view;
    final spec = widget.spec;
    final tokens = ChromeThemeScope.playerBarOf(context);
    final isActive = shown.order != PlaybackOrder.normal;
    final gesture = bar.policy.orderMenu;
    return PlayerMenuAnchor(
      key: _menu,
      menu: style.orderMenu ?? style.menu,
      follows: bar,
      entries: _entries,
      onHold: gesture == PlayerBarMenuGesture.hold ? _open : null,
      onHover: gesture == PlayerBarMenuGesture.hover ? _open : null,
      child: PlayerBarButton(
        spec: spec,
        label: PlayerOrderMenu.labelOf(
          ChromeStringsScope.playerControlsOf(context),
          shown.order,
        ),
        onTap: _open,
        isActive: isActive,
        child: ChromeIcon(
          PlayerOrderMenu.iconOf(shown.order),
          size: spec.glyph,
          color: isActive && !spec.hasPlate ? tokens.active : tokens.icon,
        ),
      ),
    );
  }
}
