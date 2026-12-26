import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackOrder;

/// How a player says and draws the order its queue is played in, and the rows
/// of the menu that sets it.
abstract final class PlayerOrderMenu {
  /// The rows for the orders in [offered], [active] marked.
  static List<ChromeMenuEntry> entries(
    BuildContext context, {
    required List<PlaybackOrder> offered,
    required PlaybackOrder active,
    required PlayerBarMenuSpec menu,
    required ValueChanged<PlaybackOrder> onChosen,
  }) {
    final strings = ChromeStringsScope.playerControlsOf(context);
    return [
      for (final order in offered)
        ChromeMenuEntry.action(
          id: 'player-order-${order.name}',
          label: labelOf(strings, order),
          icon: menu.hasIcons ? ChromeIcon(iconOf(order)) : null,
          checked: menu.mark == PlayerBarMenuMark.check
              ? order == active
              : null,
          accented: menu.mark == PlayerBarMenuMark.accent && order == active,
          onSelected: () => onChosen(order),
        ),
    ];
  }

  /// What [order] is called.
  static String labelOf(PlayerControlStrings strings, PlaybackOrder order) =>
      switch (order) {
        PlaybackOrder.normal => strings.order,
        PlaybackOrder.reversed => strings.reversed,
        PlaybackOrder.shuffled => strings.shuffled,
      };

  /// The glyph of [order]; the normal one has that of the reversed, which is
  /// then not marked.
  static ChromeIconId iconOf(PlaybackOrder order) =>
      order == PlaybackOrder.shuffled
      ? ChromeIconId.shuffle
      : ChromeIconId.reversed;
}
