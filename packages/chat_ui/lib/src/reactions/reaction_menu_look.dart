import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ReactionChipPolicy,
        ReactionChipPolicy$Desktop,
        ReactionChipPolicy$Mobile;
import 'package:chat_ui/src/reactions/reaction_chips_geometry.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The look of the reactions' small menus: a phone's zooms out of its place
/// over a dimmed chat, a desktop's grows.
abstract final class ReactionMenuLook {
  /// The look under [context], its rows in [style]: of the family the chips
  /// there are of ([ReactionChipsGeometry.policyOf]).
  static ClassicMenuLook of(BuildContext context, ChromeMenuStyle style) =>
      withChips(ReactionChipsGeometry.policyOf(context), style);

  /// The look that goes with [chips], a phone's over a chat darkened by
  /// [dim].
  static ClassicMenuLook withChips(
    ReactionChipPolicy chips,
    ChromeMenuStyle style, {
    double dim = 0.2,
    double cornerRadius = 12,
  }) => switch (chips) {
    ReactionChipPolicy$Mobile() => ClassicMenuLook(
      style: style,
      motion: const AppearMotion.zoom(),
      dim: dim,
      cornerRadius: cornerRadius,
    ),
    ReactionChipPolicy$Desktop() => ClassicMenuLook(
      style: style,
      motion: const AppearMotion.grow(),
      cornerRadius: cornerRadius,
    ),
  };
}
