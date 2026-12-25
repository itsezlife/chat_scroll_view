import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show Collection;
import 'package:emoji_data/emoji_data.dart';
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_shell/panel_shell.dart';

/// The emoji page of the panel, wired to the app's [Dependencies]: the one
/// place that says how this host composes `panel_pages`' [EmojiPage].
///
/// The chat's input set and the on-device acceptance harness both mount this
/// page, so what the harness measures is what the chat ships.
abstract final class EmojiPanelPage {
  /// The page's id in the shell, and the page the panel opens on first.
  static const String id = 'emoji';

  /// The emoji [PanelPage].
  ///
  /// [frames] paces the bake and [deferChrome] says, when the page mounts,
  /// whether to spread its first frame over several (the panel grows into a
  /// free slot) or mount it at once (it replaces what is on screen).
  static PanelPage of({
    required Dependencies dependencies,
    required BakeFrameSource frames,
    required bool Function() deferChrome,
  }) => PanelPage(
    id: id,
    tab: const PanelTab(icon: ChromeIconId.emoji, labelKey: 'emoji'),
    capabilities: EmojiPagePolicy.pageCapabilities,
    builder: (context, host) => EmojiPage(
      host: host,
      // The catalogue, then the pack of animated emoji after its categories.
      source: dependencies.emojiPageSource,
      searchSource: dependencies.emojiSearch,
      preferences: dependencies.preferences,
      entryOf: dependencies.emojiSource.entryOf,
      assets: dependencies.assets,
      previews: dependencies.previews,
      atlasHostFactory:
          ({
            required devicePixelRatio,
            required glyphBoxExtent,
            required visible,
            required opening,
            required shown,
          }) => GlyphAtlasHost(
            frames: frames,
            devicePixelRatio: devicePixelRatio,
            glyphBoxExtent: glyphBoxExtent,
            visible: visible,
            opening: opening,
            // The bake holds while another page is shown and while anything
            // of the app scrolls: a strip or a page composed during a sticker
            // scroll took that scroll's frames (ADR 022, glyph bake holds).
            glyphsShown: shown,
            scrolling: dependencies.scrolling,
            memoryPressure: dependencies.memoryPressure,
            persistence: switch (dependencies.glyphCache) {
              final cache? => GlyphAtlasPersistence(
                cache: cache,
                artVersion: dependencies.glyphArtVersion,
                devicePixelRatio: devicePixelRatio,
              ),
              null => null,
            },
            observer: dependencies.glyphBakeObserver,
          ),
      // The unfiltered plan: a glyph the probe hides stays planned, so a
      // verdict never re-bakes a page (ADR 006).
      planner: (collections) => planGlyphs(
        collections,
        catalog: dependencies.catalog,
        emojiSource: dependencies.emojiSource,
      ),
      deferChrome: deferChrome(),
    ),
  );

  /// The glyphs the emoji atlas is planned for, in the order that decides
  /// where each is baked: [catalog] as the page shows it (each emoji as its
  /// variant chosen in [emojiSource]), then recents the catalogue lacks,
  /// sorted.
  ///
  /// Unlike [GlyphPlan.of] this does not follow the glyph probe: an emoji the
  /// system cannot draw stays in the plan, so a verdict never changes the
  /// cache key and never re-bakes a page (ADR 006). `null` while the page's
  /// [collections] are not all loaded.
  static GlyphPlan? planGlyphs(
    List<Collection> collections, {
    required EmojiCatalog catalog,
    required EmojiCollectionSource emojiSource,
  }) {
    final shown = GlyphPlan.of(collections);
    if (shown == null) return null;
    final catalogue = <String>[
      for (final entry in catalog.entries)
        emojiSource.shownKeyOf(entry).sequence,
    ];
    final known = catalogue.toSet();
    final extras = <String>[
      for (final glyph in shown.glyphs)
        if (!known.contains(glyph)) glyph,
    ]..sort();
    return GlyphPlan([...catalogue, ...extras]);
  }
}
