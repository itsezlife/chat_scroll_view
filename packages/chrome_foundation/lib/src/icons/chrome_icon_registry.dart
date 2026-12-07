import 'package:chrome_foundation/src/icons/chrome_icon_id.dart';
import 'package:chrome_foundation/src/icons/chrome_icon_painter.dart';
import 'package:chrome_foundation/src/icons/lucide/lucide_glyphs.dart';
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

  /// The glyph drawn for an id with no registration: a plain circle.
  static const ChromeIconPainter fallback = ChromeIconPainter.stroke(
    LucideGlyphs.circle,
  );

  /// The chrome's own icons: stroke glyphs of the Lucide set (ISC licence),
  /// 2 wide on a 24 grid. Being stroke glyphs, any two of them morph into
  /// each other (the emoji and keyboard toggle among them).
  static const ChromeIconRegistry stock = ChromeIconRegistry({
    ChromeIconId.emoji: ChromeIconPainter.stroke(LucideGlyphs.smile),
    ChromeIconId.keyboard: ChromeIconPainter.stroke(LucideGlyphs.keyboard),
    ChromeIconId.stickers: ChromeIconPainter.stroke(LucideGlyphs.sticker),
    // An image that plays: the animated-image page.
    ChromeIconId.gif: ChromeIconPainter.stroke(LucideGlyphs.imagePlay),
    ChromeIconId.send: ChromeIconPainter.stroke(LucideGlyphs.sendHorizontal),
    ChromeIconId.confirm: ChromeIconPainter.stroke(LucideGlyphs.check),
    ChromeIconId.voice: ChromeIconPainter.stroke(LucideGlyphs.mic),
    ChromeIconId.attach: ChromeIconPainter.stroke(LucideGlyphs.paperclip),
    ChromeIconId.addPhoto: ChromeIconPainter.stroke(LucideGlyphs.imagePlus),
    ChromeIconId.search: ChromeIconPainter.stroke(LucideGlyphs.search),
    ChromeIconId.close: ChromeIconPainter.stroke(LucideGlyphs.x),
    // Lucide's `delete` is the backspace key.
    ChromeIconId.backspace: ChromeIconPainter.stroke(LucideGlyphs.delete),
    ChromeIconId.reply: ChromeIconPainter.stroke(LucideGlyphs.reply),
    ChromeIconId.edit: ChromeIconPainter.stroke(LucideGlyphs.pencil),
    ChromeIconId.lock: ChromeIconPainter.stroke(LucideGlyphs.lock),
    ChromeIconId.moveUp: ChromeIconPainter.stroke(LucideGlyphs.arrowUpToLine),
    ChromeIconId.moveDown: ChromeIconPainter.stroke(
      LucideGlyphs.arrowDownToLine,
    ),
    ChromeIconId.enlarge: ChromeIconPainter.stroke(LucideGlyphs.maximize2),
    ChromeIconId.shrink: ChromeIconPainter.stroke(LucideGlyphs.minimize2),
    ChromeIconId.delete: ChromeIconPainter.stroke(LucideGlyphs.trash2),
    ChromeIconId.back: ChromeIconPainter.stroke(LucideGlyphs.arrowLeft),
    ChromeIconId.more: ChromeIconPainter.stroke(LucideGlyphs.ellipsisVertical),
    // The mirror of reply's curved arrow.
    ChromeIconId.forward: ChromeIconPainter.stroke(LucideGlyphs.forward),
    ChromeIconId.share: ChromeIconPainter.stroke(LucideGlyphs.share),
    ChromeIconId.save: ChromeIconPainter.stroke(LucideGlyphs.download),
    ChromeIconId.settings: ChromeIconPainter.stroke(LucideGlyphs.settings),
    ChromeIconId.play: ChromeIconPainter.stroke(LucideGlyphs.play),
    ChromeIconId.pause: ChromeIconPainter.stroke(LucideGlyphs.pause),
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
