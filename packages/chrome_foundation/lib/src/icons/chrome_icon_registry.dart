import 'package:chrome_foundation/src/icons/chrome_icon_id.dart';
import 'package:chrome_foundation/src/icons/chrome_icon_painter.dart';
import 'package:chrome_foundation/src/icons/lucide/lucide_icons.dart';
import 'package:flutter/foundation.dart';

/// The **chrome icon** registry: semantic id to painter.
///
/// Immutable. [stock] paints every id in [ChromeIconId.stockIds]; a host adds
/// or replaces entries with [withPainters] and supplies the result through a
/// `ChromeIconScope`. An id nobody registered resolves to [fallback], a
/// neutral glyph, so a missing registration is visible but never throws.
@immutable
final class ChromeIconRegistry {
  /// A registry holding exactly [painters].
  const ChromeIconRegistry(this._painters);

  /// The glyph drawn for an id with no registration: a plain circle, a
  /// glyph of the stock font, so it morphs with the stock icons.
  static const ChromeIconPainter fallback = ChromeIconPainter.font(
    LucideIcons.circle,
  );

  /// The chrome's own icons: glyphs of the Lucide icon font (ISC licence),
  /// which this package bundles. Being font glyphs, any two of them morph
  /// into each other (the emoji and keyboard toggle among them) as filled
  /// outlines: a contour without a partner shrinks to a point within the
  /// morph, so nothing of the old icon outlives it.
  static const ChromeIconRegistry stock = ChromeIconRegistry({
    ChromeIconId.emoji: ChromeIconPainter.font(LucideIcons.smile),
    ChromeIconId.keyboard: ChromeIconPainter.font(LucideIcons.keyboard),
    ChromeIconId.stickers: ChromeIconPainter.font(LucideIcons.sticker),
    // An image that plays: the animated-image page.
    ChromeIconId.gif: ChromeIconPainter.font(LucideIcons.imagePlay),
    ChromeIconId.send: ChromeIconPainter.font(LucideIcons.sendHorizontal),
    ChromeIconId.confirm: ChromeIconPainter.font(LucideIcons.check),
    ChromeIconId.voice: ChromeIconPainter.font(LucideIcons.mic),
    ChromeIconId.attach: ChromeIconPainter.font(LucideIcons.paperclip),
    ChromeIconId.addPhoto: ChromeIconPainter.font(LucideIcons.imagePlus),
    ChromeIconId.search: ChromeIconPainter.font(LucideIcons.search),
    ChromeIconId.close: ChromeIconPainter.font(LucideIcons.x),
    // Lucide's `delete` is the backspace key.
    ChromeIconId.backspace: ChromeIconPainter.font(LucideIcons.delete),
    ChromeIconId.reply: ChromeIconPainter.font(LucideIcons.reply),
    ChromeIconId.edit: ChromeIconPainter.font(LucideIcons.pencil),
    ChromeIconId.lock: ChromeIconPainter.font(LucideIcons.lock),
    ChromeIconId.moveUp: ChromeIconPainter.font(LucideIcons.arrowUpToLine),
    ChromeIconId.moveDown: ChromeIconPainter.font(LucideIcons.arrowDownToLine),
    ChromeIconId.enlarge: ChromeIconPainter.font(LucideIcons.maximize2),
    ChromeIconId.shrink: ChromeIconPainter.font(LucideIcons.minimize2),
    ChromeIconId.delete: ChromeIconPainter.font(LucideIcons.trash2),
    ChromeIconId.back: ChromeIconPainter.font(LucideIcons.arrowLeft),
    ChromeIconId.more: ChromeIconPainter.font(LucideIcons.ellipsisVertical),
    // The mirror of reply's curved arrow.
    ChromeIconId.forward: ChromeIconPainter.font(LucideIcons.forward),
    ChromeIconId.share: ChromeIconPainter.font(LucideIcons.share),
    ChromeIconId.save: ChromeIconPainter.font(LucideIcons.download),
    ChromeIconId.settings: ChromeIconPainter.font(LucideIcons.settings),
    ChromeIconId.play: ChromeIconPainter.font(LucideIcons.play),
    ChromeIconId.pause: ChromeIconPainter.font(LucideIcons.pause),
  });

  final Map<ChromeIconId, ChromeIconPainter> _painters;

  /// Whether [id] has a registered painter.
  bool contains(ChromeIconId id) => _painters.containsKey(id);

  /// The painter for [id], or [fallback] when none is registered.
  ChromeIconPainter painterFor(ChromeIconId id) => _painters[id] ?? fallback;

  /// A registry with [painters] added; an id already present is replaced.
  /// This registry is unchanged.
  ChromeIconRegistry withPainters(
    Map<ChromeIconId, ChromeIconPainter> painters,
  ) => ChromeIconRegistry(Map.unmodifiable({..._painters, ...painters}));

  @override
  bool operator ==(Object other) =>
      other is ChromeIconRegistry && mapEquals(other._painters, _painters);

  @override
  int get hashCode => Object.hashAllUnordered(
    _painters.entries.map((e) => Object.hash(e.key, e.value)),
  );
}
