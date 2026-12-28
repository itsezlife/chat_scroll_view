import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_library/mpx_library.dart'
    show
        SaveDestination,
        SaveDestination$Ask,
        SaveDestination$Downloads,
        SaveDestination$Gallery;

/// The chat's action glyphs by chrome icon id, for the places that take an
/// `IconData` (a menu row) rather than a widget.
///
/// The header's buttons draw the same ids with a `ChromeIcon`; the menu rows
/// take the glyph the stock registry paints for the id, so one action shows
/// one icon in the header and in the menu.
abstract final class MessageMenuIcons {
  /// The glyph the stock registry paints for [id]: a glyph of the bundled
  /// icon font. Every stock id is one; an id painted otherwise is an
  /// [ArgumentError].
  static IconData of(ChromeIconId id) =>
      switch (ChromeIconRegistry.stock.painterFor(id)) {
        ChromeIconPainter$Font(:final icon) => icon,
        final other => throw ArgumentError.value(
          id,
          'id',
          'painted as $other, not as a font glyph',
        ),
      };

  /// The icon of a save to [destination]: the gallery, the downloads, or a
  /// place the user picks.
  static ChromeIconId saveOf(SaveDestination destination) =>
      switch (destination) {
        SaveDestination$Gallery() => ChromeIconId.saveImage,
        SaveDestination$Downloads() => ChromeIconId.save,
        SaveDestination$Ask() => ChromeIconId.saveAs,
      };
}
