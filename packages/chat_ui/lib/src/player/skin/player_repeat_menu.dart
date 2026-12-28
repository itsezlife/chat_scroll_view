import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackRepeat;

/// How a player says and draws what repeats, and the rows of a menu that sets
/// it.
abstract final class PlayerRepeatMenu {
  /// The rows for the repeats in [offered], [active] marked.
  static List<ChromeMenuEntry> entries(
    BuildContext context, {
    required List<PlaybackRepeat> offered,
    required PlaybackRepeat active,
    required PlayerBarMenuSpec menu,
    required ValueChanged<PlaybackRepeat> onChosen,
  }) {
    final strings = ChromeStringsScope.playerControlsOf(context);
    return [
      for (final repeat in offered)
        ChromeMenuEntry.action(
          id: 'player-repeat-${repeat.name}',
          label: labelOf(strings, repeat),
          icon: menu.hasIcons ? ChromeIcon(iconOf(repeat)) : null,
          checked: menu.mark == PlayerBarMenuMark.check
              ? repeat == active
              : null,
          accented: menu.mark == PlayerBarMenuMark.accent && repeat == active,
          onSelected: () => onChosen(repeat),
        ),
    ];
  }

  /// What [repeat] is called.
  static String labelOf(PlayerControlStrings strings, PlaybackRepeat repeat) =>
      switch (repeat) {
        PlaybackRepeat.off => strings.repeatOff,
        PlaybackRepeat.all => strings.repeatAll,
        PlaybackRepeat.one => strings.repeatOne,
      };

  /// The glyph of [repeat].
  static ChromeIconId iconOf(PlaybackRepeat repeat) =>
      repeat == PlaybackRepeat.one
      ? ChromeIconId.repeatOne
      : ChromeIconId.repeat;
}
