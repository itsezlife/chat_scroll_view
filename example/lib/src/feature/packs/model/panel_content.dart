import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/controller/scrolling_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/deferred_library_view.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:emoji_data/emoji_data.dart';
import 'package:flutter/foundation.dart' show VoidCallback, immutable;
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:panel_pages/panel_pages.dart';
import 'package:panel_presentation/panel_presentation.dart'
    show DockWidthStore, KeyboardHeightStore;

/// Everything the panel lists, and where a pick from it is recorded: one
/// value, the app's, shared by every chat. It owns nothing it holds.
@immutable
final class PanelContent {
  /// The content of [emoji], [media] and [packs].
  const PanelContent({
    required this.emoji,
    required this.media,
    required this.packs,
    required this.reactions,
    required this.recents,
    required this.recentsShown,
    required this.known,
    required this.keyboardHeights,
    required this.dockWidths,
  });

  /// What the emoji page reads.
  final EmojiPanelContent emoji;

  /// What the GIF and stickers pages read.
  final MediaPanelContent media;

  /// The packs and the user's library of them.
  final PackContent packs;

  /// What the reaction picker lists beside the reactions.
  final ReactionPickerContent reactions;

  /// Where a picked emoji is recorded.
  final RecentsStore recents;

  /// The recents as the panel shows them: those of [recents] as of its last
  /// `commit`.
  final DeferredRecentsStore recentsShown;

  /// What is known of a piece of content: the readers that show a key, or
  /// write it as text, ask it.
  final KnownContent known;

  /// What is known of a piece of content by its key.
  DescribeContent get describe => known.describe;

  /// The keyboard height remembered per orientation, which the panel in the
  /// keyboard's place takes.
  final KeyboardHeightStore keyboardHeights;

  /// The width the user dragged the docked panel to.
  final DockWidthStore dockWidths;
}

/// What the panel's emoji page reads.
@immutable
final class EmojiPanelContent {
  /// The page over [collections].
  const EmojiPanelContent({
    required this.collections,
    required this.search,
    required this.emoji,
    required this.catalog,
    required this.preferences,
    required this.assets,
    required this.previews,
    required this.scrolling,
    required this.memoryPressure,
    required this.glyphCache,
    required this.glyphArtVersion,
    required this.glyphBakeObserver,
  });

  /// What the page lists: the catalogue, then the packs of custom emoji.
  final CollectionSource collections;

  /// Emoji search.
  final EmojiSearchSource search;

  /// The emoji collections, for an emoji's variants.
  final EmojiCollectionSource emoji;

  /// The emoji structure the atlas is planned from.
  final EmojiCatalog catalog;

  /// The variant chosen per emoji and the selected page.
  final PreferenceStore preferences;

  /// The cache the page draws through.
  final ContentAssetScope assets;

  /// The content preview that is up.
  final ContentPreviewController previews;

  /// Whether anything scrolls: the bake holds meanwhile.
  final ScrollingSurfaces scrolling;

  /// Tells the atlas to let go of its pages.
  final SystemMemoryPressure memoryPressure;

  /// Where baked pages persist; null to bake in memory every launch.
  final GlyphCacheStore? glyphCache;

  /// The art version in the atlas cache key.
  final GlyphArtVersionSource glyphArtVersion;

  /// Shown each cell the bake draws.
  final GlyphBakeObserver glyphBakeObserver;
}

/// What the panel's GIF and stickers pages read.
@immutable
final class MediaPanelContent {
  /// The pages over [gifs] and [stickers].
  const MediaPanelContent({
    required this.giphy,
    required this.gifs,
    required this.gifSearch,
    required this.gifSuggestions,
    required this.stickers,
    required this.assets,
    required this.previews,
    required this.trace,
  });

  /// The clips the GIF provider listed this session; null without one.
  final GiphyContent? giphy;

  /// What the GIF page lists.
  final CollectionSource gifs;

  /// Search of the GIF provider; null without one, and the page then has no
  /// search, no strip and no attribution.
  final SearchSource? gifSearch;

  /// What the GIF search lists before anything is typed.
  final CollectionSource? gifSuggestions;

  /// What the stickers page lists.
  final CollectionSource stickers;

  /// The cache the pages draw through.
  final ContentAssetScope assets;

  /// The content preview that is up.
  final ContentPreviewController previews;

  /// Told which catalogue the stickers page shows.
  final MediaTrace trace;
}

/// What the reaction picker of a message lists beside the reactions
/// themselves.
@immutable
final class ReactionPickerContent {
  /// The picker over [packs].
  const ReactionPickerContent({required this.packs, required this.search});

  /// The installed packs of custom emoji alone, listed after the reactions.
  final CollectionSource packs;

  /// The picker's own emoji search: a source answers one surface at a time,
  /// and the emoji page has [EmojiPanelContent.search].
  final EmojiSearchSource search;
}

/// The packs and the user's library, as the panel and the pack sheets read
/// them.
@immutable
final class PackContent {
  /// The packs of [source] beside the [library].
  const PackContent({
    required this.source,
    required this.retryFailed,
    required this.library,
    required this.libraryShown,
    required this.assets,
    required this.previews,
  });

  /// Every pack by its id.
  final PackSource source;

  /// Asks the server again for the packs it did not answer, as the panel
  /// opens; nothing where it answered them all.
  final VoidCallback retryFailed;

  /// The user's own lists: stickers, GIFs and installed packs.
  final ContentLibrary library;

  /// The [library] as the open panel shows it.
  final DeferredLibraryView libraryShown;

  /// The cache the packs' items draw through.
  final ContentAssetScope assets;

  /// The content preview that is up.
  final ContentPreviewController previews;
}
