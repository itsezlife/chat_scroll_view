import 'package:chat_ui/src/full_player/full_player_controller.dart';
import 'package:chat_ui/src/full_player/full_player_state.dart';
import 'package:chat_ui/src/full_player/skin/full_player_specs.dart';
import 'package:chat_ui/src/full_player/skin/full_player_style.dart';
import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackEnd, PlaybackItem;

/// What a part of the full player is built from.
@immutable
final class FullPlayerView {
  /// [shown] of [full] in [style].
  const FullPlayerView({
    required this.full,
    required this.shown,
    required this.style,
  });

  /// Takes what the user does; its `position` is read while painting.
  final FullPlayerController full;

  /// What it shows: the last track while the surface leaves.
  final FullPlayerState$Open shown;

  /// How it looks.
  final FullPlayerStyle style;
}

/// Draws a part in place of [stock], which may be used in it.
typedef FullPlayerPartBuilder =
    Widget Function(BuildContext context, FullPlayerView view, Widget stock);

/// Draws the row of [item] in place of [stock].
typedef FullPlayerRowBuilder =
    Widget Function(
      BuildContext context,
      FullPlayerView view,
      PlaybackItem item,
      Widget stock,
    );

/// Draws the picture of a track in the room it is given, [stock] being the one
/// of the chat's content, or a glyph where it has none.
typedef FullPlayerArtBuilder =
    Widget Function(
      BuildContext context,
      PlaybackItem item,
      PlayerBarFacts? facts,
      Widget stock,
    );

/// The rows of a menu in place of [stock].
typedef FullPlayerMenuEntries =
    List<ChromeMenuEntry> Function(
      BuildContext context,
      FullPlayerView view,
      List<ChromeMenuEntry> stock,
    );

/// The rows of the menu of [item] in place of [stock].
typedef FullPlayerActionEntries =
    List<ChromeMenuEntry> Function(
      BuildContext context,
      FullPlayerView view,
      PlaybackItem item,
      List<ChromeMenuEntry> stock,
    );

/// The parts of the full player a host draws itself; null keeps the stock one.
@immutable
final class FullPlayerSlots {
  /// Slots for the given parts.
  const FullPlayerSlots({
    this.parts = const {},
    this.controls,
    this.below,
    this.header,
    this.panelHead,
    this.row,
    this.art,
    this.nothingFound,
    this.end,
    this.hint,
    this.speedEntries,
    this.modeEntries,
    this.actionEntries,
  });

  /// The parts of the block of controls.
  final Map<FullPlayerPart, FullPlayerPartBuilder> parts;

  /// All of that block.
  final FullPlayerPartBuilder? controls;

  /// What the host adds under that block, over the screen's edge: a wide
  /// button for something of its own. Null for nothing.
  final Widget Function(BuildContext context, FullPlayerView view)? below;

  /// The bar at the top of the sheet.
  final FullPlayerPartBuilder? header;

  /// The row at the top of the panel.
  final FullPlayerPartBuilder? panelHead;

  /// A row of the list.
  final FullPlayerRowBuilder? row;

  /// The picture of a track: in the block, in a row and large.
  final FullPlayerArtBuilder? art;

  /// What stands in the list when a search finds nothing.
  final FullPlayerPartBuilder? nothingFound;

  /// What stands where the list loads on, or failed to.
  final Widget Function(
    BuildContext context,
    FullPlayerView view,
    PlaybackEnd end,
    Widget stock,
  )?
  end;

  /// The hint under the speed button.
  final FullPlayerPartBuilder? hint;

  /// The speed menu's rows.
  final FullPlayerMenuEntries? speedEntries;

  /// The rows of the menu of repeat and order.
  final FullPlayerMenuEntries? modeEntries;

  /// The rows of the menu of what can be done with a track.
  final FullPlayerActionEntries? actionEntries;
}
