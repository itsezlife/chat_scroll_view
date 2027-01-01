import 'package:chrome_foundation/src/icons/chrome_camera_glyphs.dart';
import 'package:chrome_foundation/src/icons/chrome_icon_id.dart';
import 'package:chrome_foundation/src/icons/chrome_icon_painter.dart';
import 'package:chrome_foundation/src/icons/chrome_language_glyph.dart';
import 'package:chrome_foundation/src/icons/chrome_mark_glyphs.dart';
import 'package:chrome_foundation/src/icons/chrome_player_glyphs.dart';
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
  /// morph, so nothing of the old icon outlives it. The marks Lucide has
  /// no filled glyph for, the pinned mark, the reorder handle and the
  /// reaction heart, are filled outlines of their own
  /// ([ChromeIconId.markIds]).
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
    ChromeIconId.expand: ChromeIconPainter.font(LucideIcons.chevronDown),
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
    ChromeIconId.copy: ChromeIconPainter.font(LucideIcons.copy),
    ChromeIconId.link: ChromeIconPainter.font(LucideIcons.link),
    ChromeIconId.code: ChromeIconPainter.font(LucideIcons.code),
    ChromeIconId.favourite: ChromeIconPainter.font(LucideIcons.star),
    ChromeIconId.unfavourite: ChromeIconPainter.font(LucideIcons.starOff),
    ChromeIconId.pin: ChromeIconPainter.font(LucideIcons.pin),
    ChromeIconId.retry: ChromeIconPainter.font(LucideIcons.refreshCw),
    ChromeIconId.select: ChromeIconPainter.font(LucideIcons.circleCheck),
    ChromeIconId.selectUpTo: ChromeIconPainter.font(LucideIcons.listChecks),
    ChromeIconId.deselect: ChromeIconPainter.font(LucideIcons.circleX),
    ChromeIconId.selectText: ChromeIconPainter.font(LucideIcons.textCursor),
    ChromeIconId.log: ChromeIconPainter.font(LucideIcons.scrollText),
    ChromeIconId.saveImage: ChromeIconPainter.font(LucideIcons.imageDown),
    ChromeIconId.saveAs: ChromeIconPainter.font(LucideIcons.save),
    ChromeIconId.folder: ChromeIconPainter.font(LucideIcons.folderOpen),
    ChromeIconId.image: ChromeIconPainter.font(LucideIcons.image),
    ChromeIconId.unpin: ChromeIconPainter.font(LucideIcons.pinOff),
    ChromeIconId.mute: ChromeIconPainter.font(LucideIcons.bellOff),
    ChromeIconId.unmute: ChromeIconPainter.font(LucideIcons.bell),
    ChromeIconId.archive: ChromeIconPainter.font(LucideIcons.archive),
    ChromeIconId.unarchive: ChromeIconPainter.font(LucideIcons.archiveRestore),
    ChromeIconId.markRead: ChromeIconPainter.font(
      LucideIcons.messageSquareCheck,
    ),
    ChromeIconId.markUnread: ChromeIconPainter.font(
      LucideIcons.messageSquareDot,
    ),
    ChromeIconId.saved: ChromeIconPainter.font(LucideIcons.bookmark),
    ChromeIconId.sending: ChromeIconPainter.font(LucideIcons.clock),
    ChromeIconId.sent: ChromeIconPainter.font(LucideIcons.check),
    ChromeIconId.read: ChromeIconPainter.font(LucideIcons.checkCheck),
    ChromeIconId.muted: ChromeIconPainter.font(LucideIcons.volumeX),
    ChromeIconId.mention: ChromeIconPainter.font(LucideIcons.atSign),
    ChromeIconId.camera: ChromeIconPainter.font(LucideIcons.camera),
    ChromeIconId.video: ChromeIconPainter.font(LucideIcons.film),
    ChromeIconId.audio: ChromeIconPainter.font(LucideIcons.music),
    ChromeIconId.file: ChromeIconPainter.font(LucideIcons.file),
    ChromeIconId.spoiler: ChromeIconPainter.font(LucideIcons.sparkles),
    ChromeIconId.next: ChromeIconPainter.font(LucideIcons.chevronRight),
    ChromeIconId.previous: ChromeIconPainter.font(LucideIcons.chevronLeft),
    ChromeIconId.preview: ChromeIconPainter.font(LucideIcons.eye),
    ChromeIconId.openExternal: ChromeIconPainter.font(LucideIcons.externalLink),
    ChromeIconId.ungroup: ChromeIconPainter.font(LucideIcons.ungroup),
    ChromeIconId.highQuality: ChromeIconPainter.font(LucideIcons.imageUp),
    ChromeIconId.timer: ChromeIconPainter.font(LucideIcons.timer),
    ChromeIconId.hide: ChromeIconPainter.font(LucideIcons.eyeOff),
    // Filled marks Lucide has no glyph for; they cross-fade, never morph.
    ChromeIconId.pinned: ChromeIconPainter.paint(ChromePinnedGlyph.paint),
    ChromeIconId.reorder: ChromeIconPainter.paint(ChromeReorderGlyph.paint),
    ChromeIconId.nextReaction: ChromeIconPainter.stroke(
      ChromeReactionGlyph.outline,
      weight: 1.7,
    ),
    ChromeIconId.switchCamera: ChromeIconPainter.stroke(
      ChromeCameraGlyphs.change,
      weight: 1.8,
    ),
    ChromeIconId.skipPrevious: ChromeIconPainter.stroke(
      ChromePlayerGlyphs.skipPrevious,
      weight: 1.8,
    ),
    ChromeIconId.skipNext: ChromeIconPainter.stroke(
      ChromePlayerGlyphs.skipNext,
      weight: 1.8,
    ),
    ChromeIconId.repeat: ChromeIconPainter.stroke(
      ChromePlayerGlyphs.repeat,
      weight: 1.8,
    ),
    ChromeIconId.repeatOne: ChromeIconPainter.stroke(
      ChromePlayerGlyphs.repeatOne,
      weight: 1.8,
    ),
    ChromeIconId.shuffle: ChromeIconPainter.stroke(
      ChromePlayerGlyphs.shuffle,
      weight: 1.8,
    ),
    ChromeIconId.reversed: ChromeIconPainter.stroke(
      ChromePlayerGlyphs.reversed,
      weight: 1.8,
    ),
    ChromeIconId.cast: ChromeIconPainter.stroke(
      ChromePlayerGlyphs.cast,
      weight: 1.8,
    ),
    ChromeIconId.volumeLow: ChromeIconPainter.stroke(
      ChromePlayerGlyphs.volumeLow,
      weight: 1.8,
    ),
    ChromeIconId.volumeHigh: ChromeIconPainter.stroke(
      ChromePlayerGlyphs.volumeHigh,
      weight: 1.8,
    ),
    ChromeIconId.flash: ChromeIconPainter.stroke(
      ChromeCameraGlyphs.flash,
      weight: 1.8,
    ),
    ChromeIconId.flashOff: ChromeIconPainter.stroke(
      ChromeCameraGlyphs.flashOff,
      weight: 1.8,
    ),
    ChromeIconId.viewOnce: ChromeIconPainter.stroke(
      ChromeViewOnceGlyph.outline,
      weight: 1.8,
    ),
    ChromeIconId.flame: ChromeIconPainter.stroke(ChromeViewOnceGlyph.flame),
    ChromeIconId.add: ChromeIconPainter.stroke(ChromeAddGlyph.outline),
    ChromeIconId.language: ChromeIconPainter.stroke(ChromeLanguageGlyph.globe),
    ChromeIconId.reaction: ChromeIconPainter.paint(ChromeReactionGlyph.paint),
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
