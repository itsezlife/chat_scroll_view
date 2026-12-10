# panel_pages

The shared page scaffold of the panel. A **catalog page** shows the
collections of one kind of content (emoji, stickers, GIFs) in a
`panel_catalog` viewport, loads them as the user scrolls, searches them for
the shell's query, and tells the shell what happened. The kind-specific
decisions are a **page policy**, so a page is a thin composition of a data
source and a policy.

Depends on `panel_shell`, `panel_catalog`, `content_assets`, `glyph_atlas`, `mpx_core`, `content_model`
and `chrome_foundation` (`scripts/check` enforces the direction): never on a
data payload, codec or fetcher. Decisions: [ADR 025](../../docs/adr/025-panel-shell-and-pages.md)
(shell and pages), [ADR 024](../../docs/adr/024-panel-catalog-seams.md)
(catalogue seams), [ADR 022](../../docs/adr/022-asset-cache-and-media-pipeline.md)
(asset cache), [ADR 031](../../docs/adr/031-localization-accessibility-and-input.md)
(strings, semantics, input). Glossary: [Chat chrome](../../docs/chrome/CONTEXT.md),
[Panel Catalog](../../docs/panel-catalog/CONTEXT.md). Constructor requirements:
`CatalogPage` takes `host`, `source`, `policy` and `assets`; `EmojiPage` takes
`host`, `source`, `searchSource`, `preferences`, `entryOf` and `assets`.

## Types

| Type | Role |
| --- | --- |
| `CatalogPage` | The widget. Hosts the viewport on a `CatalogPageModel`, reports picks and scroll activity to its `PanelPageHost`, forwards motion and the visible band to the bake, scrolls to the start on a re-selected tab, restores the browse offset when search results go, builds the policy's top strip and binds the roving-focus keys. Scopes the catalogue theme from the chrome theme. |
| `CatalogPagePolicy`, `CatalogPick`, `CatalogLongPressSession` | What depends on the kind of content: declared capabilities and bottom actions, which collections show, section id, title, geometry, content box, stand-in, skeleton count, empty copy, header action, leaf facts and tag, what a tap picks, long press (eligibility and a session that receives the rest of the gesture), header action handling, the strip and whether it is pinned at the bottom for an arrangement (`stripAtBottom`), the context menu of a right click (`menuOf`, `onMenuAction`, `CatalogMenuEntry`) and the long-press delay per pointer kind (`longPressDelayOf`). Every method has a default for a plain grid of described content. |
| `CatalogContextMenuHost`, `CatalogContextMenuController` | The context menu a page opens at the pointer: `RawMenuAnchor` for the overlay, modal, with the keys of a menu, taking and returning focus and holding the host's auto-hide while open. |
| `EmojiVariantPicker`, `EmojiVariantSession`, `EmojiVariantPickerLayout` | The variant picker: the grid's own cell and glyph box for every option, above the pressed cell, fading, modal, holding auto-hide; a mouse opens it at once for an emoji whose variant was never chosen. |
| `CatalogPageModel` | The state behind a page, without a widget: the snapshot the viewport shows, the loads that near-viewport events cause, search results, progress and result count. Source, search source, policy and strings can be replaced while it lives. |
| `CatalogSnapshotBuilder` | Collections to `CatalogSnapshot`: one section per collection, state mirrored (`idle` and `loading` are a loading section of skeletons, `failed` is the same without an error UI, `loaded` shows leaves or the empty copy). |
| `CatalogPageController` | What a page keeps across being unmounted (catalogue controller, browse offset), held in the shell's per-page registry. |
| `CatalogStickyHeader`, `CatalogScrollMetrics` | The geometry of the page's sticky header, as a pure class fed by the catalogue's scroll: the strip slides up as the user reads on and returns as they read back; an inline search field is the first thing in the content, scrolls away with it and pins when search opens; the two hairlines show while content passes under them. `CatalogPage` paints what it publishes and pads the catalogue by the strip's and the field's extent (the policy's `stripExtent`). |
| `CatalogStripHandle`, `CatalogStripEntry` | A page's top strip's whole connection to the page: the sections to show, the catalogue's scroll events and the jump to a section. |
| `PageScrollReporter` | Catalogue scroll events to the shell's `PageScrollActivity`: drag and fling deltas, one jump per programmatic motion, idle at rest (with whether it rests at an end). |
| `BakeActivityPort`, `CatalogBakeForwarder`, `GlyphAtlasBakePort` | The narrow seam to a glyph bake. The forwarder reports the catalogue's motion as one reporter (a shared baker is held back until every surface rests), hands over the visible band when it settles, and re-reports both to a baker that replaces the first. `GlyphAtlasBakePort` is the one-to-one adapter for a single `GlyphAtlas`; the emoji page reports to its `GlyphAtlasHost`, which reaches every atlas it keeps. |
| `ChromeCatalogTheme` | The one place that knows both the chrome tokens and `PanelCatalogThemeData`: maps colours, leaves geometry and text metrics to the viewport. |
| `CatalogKeyboardFocus`, `CatalogMoveFocusIntent` | The key bindings of roving focus: arrows, Home, End, Enter, Space. |
| `EmojiPage`, `EmojiPagePolicy`, `EmojiPageController`, `EmojiEntryOf` | The emoji page: the policy of eight columns, category titles, recents (only while there are some; a finger's long press on one asks the host to clear them, no header button) and the variant picker; the sections are `EmojiSection`'s (people, nature, food, activity, travel, objects, symbols); the widget loads every collection at once, plans the atlas, wires it and paces its mount; the controller keeps the atlas host across the widget. |
| `EmojiCategoryStrip`, `EmojiCategories`, `EmojiCategoryTab` | The page's strip: one tab per category (people folded into smileys), the active tab following the catalogue, a tap landing on the category's first section and staying active after the jump. Above the catalogue under `touch`; under `pointer` pinned below it as the footer with packs (`EmojiStripFooter`: 30 px slots, the categories folded into one icon that opens while one is active, a slot per `CollectionId.set` section drawn by its cover, a sliding marker, wheel and drag scrolling, centring, edge fades; `assets` draws the covers). |
| `StickersPage`, `StickersPagePolicy` | The stickers page over `CatalogPage`: as many columns as the width holds at 72 each (`SectionLayout.grid(desiredCellWidth: 72, cellExtent: 82, glyphExtent: 66)`: a sticker is drawn at most 66, centred), a 27 px header per pack whose title begins 15 in (`CatalogPagePolicy.headerStartInset`), the favourites (`CollectionId.faved`, titled `PanelStrings.favouriteStickersTitle`) and the recents unless they are known to be empty (a collection that is hidden is never loaded), in the source's order (favourites, recents, packs), a clear button on the recents header that asks the host (`requestClearRecents(SemanticKind.sticker)`), no search. A tap picks the sticker under its own kind; a tap on a pack's title asks the host to open the pack (`requestPack`). Given `previews`, a held sticker (favourites and recents too) opens the content preview and a right click its items. Not ported: search, trending, dragging packs to reorder them. |
| `StickerPackStrip` | The page's strip: a tab for the favourites (`StickerPackStrip.favouritesIcon`) and one for the recents, in the order of their sections, and one per `CollectionId.set` section, drawn by the pack's cover (an animated one plays and loops while its tab is in view, on the playback clock), 36 tall, tabs 33 wide with the picture 26 square, a 30 px mark sliding between them in 350 ms. It follows the catalogue's current section, a tap jumps to the head of the pack's section and the strip ignores the catalogue (and further taps) until the jump ends. One scroll controller, the catalogue's. Under right to left it starts at the right. `StickerPackStrip.pillSizeAt` is the mark's shape through its slide. |
| `GifPage`, `GifRowLayout`, `GifRow`, `GifCell` | The GIF page: each collection as justified rows (`GifRowLayout.of(sizes, width:)`: 100 spans, rows 100 tall, a clip wanting the spans its proportions take at that height, leftover spans shared out, the last row stretched; a 2 px gap above a row and after a cell). A scroll view of rows, not the catalogue viewport, which lays out equal cells. Only the rows in view are built, so only they play; the asset cache's pause layers and playback limits are the whole playback policy. The first section has no title; the others do. Reports picks (the clip's own kind), typed scroll activity and re-selection like any page, but never a rest at an end of its list (only reading back shows the bottom bar there). Keeps its offset in the host's controllers. Given a search source it places the search field itself (`GifPage.searchCapabilities`), pinned over the list, which scrolls under it; what is listed stays until the new text's results arrive, which then replace it from the start of the list, and search open with no text lists the host's `searchSuggestions`. Clips a change adds fade in and the cells of a reflowed row move to their places. Given `previews`, a held clip opens the content preview (a drag up opens its menu) and a right click its items. Not ported: the category chips. |
| `ContentPreviewSession`, `ContentPreviewController`, `ContentPreviewItem`, `ContentPreviewKind`, `ContentPreviewMenu`, `ContentPreviewAction`, `ContentPreviewActions`, `ContentPreviewLayout`, `CatalogContentPreview`, `panelPreviewActions` | The content preview (ADR 044): a sticker, GIF or custom emoji held (200 ms by a finger, 500 ms by a mouse) shows large over a dim of the window, follows the finger to other cells (a GIF drags up instead), and opens its menu after 1.3 s (a GIF 2 s); a lift before the menu closes it, after it keeps it. The menu's items are requests to the opener (`ContentPreviewActions`: send, copy, library edits, view pack); the panel's are the host's events (`panelPreviewActions`). `ContentPreviewSession.show` opens it from any grid (a pack sheet's too), `CatalogContentPreview` is a catalogue grid's delegate for it, and the host's `ContentPreviewController` gives the menus the library and closes the preview on back (`dismiss`). The dim and the blurred still behind it are a `ChromeScrim` with `ChromeScrimPreset.contentPreview`; the session reports the scrim's phases as `overlay` events (`ContentPreviewOp`, owner `contentPreview`). It is the content site of the peek core (`PeekSession` with `PeekPolicy.sticker`, `gif` or `contentPointer`, ADR 056); the controller is a `PeekController`. |
| `StickerPackSheet`, `EmojiPackSheet`, `PackSheet`, `PackSheetAction`, `PackSheetLinks`, `PackEditRequest` | The pack sheets (ADR 044): one pack of stickers or masks, one pack of custom emoji or several, shown by `PackSheet.show` as a bottom sheet on touch (past 3.2/5 of the screen it opens part-way and rises with its grid to the status bar; a press above it, a drag past 0.8 cm or a fast fling dismisses) and a centred 364 px box under a pointer. Effect-free: the packs come from a `PackSource` (a spinner while loading; not found or failed closes and tells `onUnavailable`), the install states from the library's read side, and every effect is asked of the host: the bottom button's edits (`PackSheetAction`: add, remove, or archive an official pack; several packs add the rest or remove all), a several-packs header's Add or Remove (each pack under its title, its count and a pill that cross-fades), a pick (a sticker to send, an emoji to insert; given only for a composer), Share and Copy Link (`PackSheetLinks`). A sticker sheet given `previews` opens the content preview on a hold, on a tap with its menu at once, and its items as a context menu on a right-click (Send only with a pick, no View Pack; a pick closes the sheet first); an emoji sheet given `previews` opens it on a hold (a finger or a held mouse) only, a tap still inserting, with the panel's emoji menu (Send Emoji with a pick, Copy Emoji with `onCopyRequested`), a right-click offering Copy Emoji alone as the panel's emoji page does, and draws the emoji it was opened for (`previewEmoji`) above its card. |
| `EmojiVariantPicker`, `EmojiVariantSession` | The popup of an emoji's base and variants and the long press that drives it: slide and release, or tap an option (a screen reader's long press has no release); `EmojiVariantPicker.optionsOf` is the rule for what it offers. |
| `EmojiTabIconScope`, `EmojiTabIcons` | The strip's art (bundled webp) registered as `ChromeIcon` painters; decoded once per process. |
| `CatalogMenuIcons`, `CatalogMenuIconScope` | The icons the menus lead their items with (the content preview's and the context menu's): the menu drawables, bundled webp, registered as `ChromeIcon` painters and drawn at their own size. |
| `GlyphAtlasHost`, `GlyphPlan`, `GlyphAtlasHostFactory`, `GlyphPlanner` | The atlas of a page that shows baked glyphs: what is planned (the glyphs the collections show, chosen variants only, recents last and sorted), glyphs that join later baked in a layer of their own and never dropped (the host's layered `source` is what the scope draws from, and the host is the page's bake port), replanning behind the old art on a density change, the panel's visible and opening listenables as the bake's pause signals, persistence, residency. |
| `package:panel_pages/testing.dart` | `FakePanelPageHost`, `FakeBakeActivityPort`, `BakeActivityPortContract`. Tests only. |

## Using it

```dart
class StickerPolicy extends CatalogPagePolicy {
  const StickerPolicy();

  @override
  SectionLayout? layoutOf(Collection collection) =>
      const SectionLayout.grid(spanCount: 5, cellAspect: 1);

  @override
  bool hasLongPress(CatalogLeafHit hit, Collection collection) => true;

  @override
  CatalogLongPressSession? beginLongPress(
    BuildContext context,
    CatalogLeafHit hit,
    Collection collection,
    LongPressStartDetails details,
  ) => StickerPreview.show(context, hit.leaf.key);
}

final page = PanelPage(
  id: 'stickers',
  tab: const PanelTab(icon: ChromeIconId.stickers, labelKey: 'stickers'),
  capabilities: const StickerPolicy().capabilities,
  builder: (context, host) => CatalogPage(
    host: host,
    source: stickerSource,
    searchSource: stickerSearch,
    policy: const StickerPolicy(),
    assets: assetScope,
  ),
);
```

- **Loading.** Nothing loads up front. A section announces an edge coming near
  the viewport and the page answers: an idle or failed collection is loaded (a
  failed one is retried when the user scrolls back to it, never in a loop), a
  loaded one with a next page is paged at its trailing edge.
- **Search.** The page maps the shell's query to its `SearchSource` through
  `DebouncedSearch`. While search is open with a query the catalogue is one
  section of results (earlier results stay up while the next query is
  searched); open with no query, it still browses and the policy may narrow
  what shows. The browse offset comes back, one frame after the collections
  are laid out, when the results go.
- **Bake.** Hand the page a `BakeActivityPort` where glyphs are baked. Swap it
  when the atlas is replanned. Where nothing is baked pass none and build the
  scope with `ContentAssetScope.withMedia` without a glyph source: glyphs are drawn
  as text.
- **Scroll.** The page reports `PageScrollDrag` / `PageScrollFling` deltas,
  `PageScrollJump` for programmatic motion and `PageScrollIdle` at rest; the
  shell's bottom bar follows. Reports of a page that is not selected are
  dropped by the shell.

## Host contract

| The host provides | The host must not |
| --- | --- |
| A `ChromeThemeScope` and a `ChromeStringsScope` above every page (both required). | Expect a default theme or language; mount a page without them. |
| The `ContentAssetScope` the page draws through (`assets:`, required), usually the app-wide one, built with `ContentAssetScope.withMedia` so unicode keys fall back to text where no atlas is registered. The host owns and disposes it. | Dispose the scope while a page is mounted, or register an atlas on it by hand while an `EmojiPage` is mounted: the page sets `assets.glyphSource` to its own atlas on mount, keeps it when it unmounts (surfaces outside the panel draw through the same scope) and its controller clears it when the shell disposes it. |
| Sources (`CollectionSource`, optionally `SearchSource`) that own their data and loading; a replacement source may be passed at any time. | Pass a source that publishes in place; every publication is a new list. Expect a failed load to be retried in a loop. |
| A `BakeActivityPort` for the atlas that draws the page's glyphs, replaced when the atlas is. | Report the page's scrolling to the atlas as well; the page is already one reporter. |
| For the emoji page: a `GlyphAtlasHostFactory` that builds a `GlyphAtlasHost` from the bake parts only the host has (frame source, page cache and art version, the glyph probe's observer, memory pressure), or none where nothing is baked; an `EmojiEntryOf` (the data layer's `entryOf`); the `PreferenceStore`. | Plan the atlas itself, or build it before the density of the view is known; hand the page a source that loads slowly and expect baked glyphs for the first leaves (see below). |
| For the stickers and GIF pages: a `CollectionSource` each that lists the personal lists first (the stickers page's favourites as `CollectionId.faved`, then the recents as `CollectionId.recent`; the GIF page's saved GIFs as `CollectionId.recent`; each loaded from the start so it is never hidden unloaded) and then the packs as `CollectionId.set`; the stickers page's strip needs a cover (`CollectionMetadata.cover`, or the pack's first item). Descriptors carry the clip's proportions (`ContentDescriptor.size`), which the GIF page's rows are justified by. | Fill a pack with GIFs for the stickers page or the reverse: the pages file a pick under the cell's own kind. |
| For a cold mount: `EmojiPage.deferChrome` and `PanelShell.deferSearchField` set together while the panel opens with an animation, and left off when it replaces the keyboard. | Defer over content already on screen, or the chrome pops in. |
| One `PanelEvent` handler on the shell that inserts picked content and records recents. | Expect the page to insert content or write recents. |
| Strings: `PanelStrings` titles for recents, favourite stickers, search results and empty search. | Pass raw ids as titles; the page does not own language. |

## Not in this package

The shell (pager, tabs, bottom bar, search field), the catalogue viewport and
its layout maths, asset fetch and decode, the glyph atlas itself (this package
plans and keeps one; `glyph_atlas` bakes it), the emoji catalogue, its
keywords and the glyph-support probe (the emoji data layer: this package never
depends on it or on a payload), and every data source.

## The emoji page

- **Loading.** An atlas has to be planned for every emoji before the first glyph
  is drawn, since a glyph attached while none exists is drawn as text. So the
  page asks every collection to load as soon as it is listed (and pages to the
  end). The emoji source answers within one microtask, before the next frame;
  a slow source shows its first leaves as text.
- **Unfiltered plan.** A glyph the glyph-support probe hides leaves the
  collections, and with them the plan, so the cache key would change once the
  probe finishes. The atlas keeps a glyph it planned (a plan that only lost
  glyphs changes nothing), but the next launch plans from the filtered
  collections: a host that wants the unfiltered plan passes a `planner` that
  adds the catalogue's glyphs.
- **Search focus.** Dragging the catalogue releases the search field's focus
  and keeps search open; the field is the shell's.
- **Sizes.** Emoji are baked for `EmojiPagePolicy.glyphBoxExtent` (the glyph box
  of a 45 px cell, one size per atlas, capped at 72 px); wider cells upscale.
