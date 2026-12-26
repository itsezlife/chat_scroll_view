import 'package:chat_ui/src/player/player_bar_controller.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_bar_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// What a part of the player bar's row is built from.
@immutable
final class PlayerBarView {
  /// [shown] of [bar] in [style].
  const PlayerBarView({
    required this.bar,
    required this.shown,
    required this.style,
  });

  /// Takes what the user does; its `position` is read while painting.
  final PlayerBarController bar;

  /// What the row shows: the last item while the row leaves.
  final PlayerBarState$Shown shown;

  /// The row's style.
  final PlayerBarStyle style;
}

/// Draws a part of the row in place of [stock], which may be used in it. It is
/// given the room of the part's `PlayerBarPartSpec`.
typedef PlayerBarPartBuilder =
    Widget Function(BuildContext context, PlayerBarView view, Widget stock);

/// The rows of a menu in place of [stock].
typedef PlayerBarMenuEntries =
    List<ChromeMenuEntry> Function(
      BuildContext context,
      PlayerBarView view,
      List<ChromeMenuEntry> stock,
    );

/// The parts of the player bar's row a host draws itself; null keeps the
/// stock one.
@immutable
final class PlayerBarSlots {
  /// Slots for the given parts.
  const PlayerBarSlots({
    this.parts = const {},
    this.text,
    this.line,
    this.hint,
    this.menuEntries,
    this.orderEntries,
  });

  /// The controls and the time.
  final Map<PlayerBarPart, PlayerBarPartBuilder> parts;

  /// The lines of text.
  final PlayerBarPartBuilder? text;

  /// The line that tells how far the item is.
  final PlayerBarPartBuilder? line;

  /// The hint under the speed button.
  final PlayerBarPartBuilder? hint;

  /// The speed menu's rows.
  final PlayerBarMenuEntries? menuEntries;

  /// The order menu's rows.
  final PlayerBarMenuEntries? orderEntries;
}
