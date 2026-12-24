# panel_catalog

The catalog viewport: an extent-scroll body with recycled paint leaves, for
panel surfaces that show emoji, stickers and GIFs in sections. It draws
`CatalogLeaf` values through the host's asset cache, reports taps and scroll
facts, and owns the pointer, semantics and focus of its cells. It depends on
`content_model`, `content_assets` and `mpx_core` only, never on `chrome_foundation` and
never on the atlas types: it sees an `AssetPaintable` and its optional sprite.

Entry points: `panel_catalog.dart` (viewport, controller, snapshot, section and
leaf values, theme), `panel_catalog_diagnostics.dart` (counters a perf harness
reads) and `testing.dart` (`FakeCatalogSnapshotSource`,
`FakeCatalogScrollPosition`, `CatalogScrollPositionContract.run`). Constructor
requirements: `PanelCatalogViewport` takes `snapshots`, `assets` and
`controller`; everything else is optional.

## Contract

- **Viewport** — `PanelCatalogViewport` (`LeafRenderObjectWidget`) +
  package-private `RenderPanelCatalog` engine
- **Extent scroll** — absolute `PanelCatalogController.offset` against known
  content height; layout fills parent constraints; drag-end ballistic fling;
  pointer-down while flinging cancels coast and suppresses leaf pick for that
  pointer
- **Fast scroll** — `PanelCatalogFastScrollTarget` hands the controller to
  `viewport_scroll`'s `FastScrollbar` as a fraction of the catalogue
- **Controller** — scroll-controller style: the viewport attaches one
  `CatalogScrollPosition` (offset, extents, `jumpTo`, `animateTo`, `scrollBy`,
  `jumpToSection`) and the controller forwards commands to it. With no
  viewport attached, commands commit a target and the viewport that attaches
  starts from it ([ADR 007](../../docs/adr/007-keyboard-panel-controller.md)
  semantics); `jumpToSection` stays pending until a viewport is laid out. One
  typed `controller.events` stream (a synchronous broadcast `Stream`) carries drag, fling, programmatic jump,
  animate, section jump and offset events, plus two derived activity facts:
  `PanelCatalogScrollingChanged` (at once when the catalogue starts moving,
  after one quiet frame when it stops) and `PanelCatalogScrollSettled` (the
  visible `ContentKey`s, top first) so a page can pace background work
- **Section layout** — each `CatalogSection` may carry a sealed
  `SectionLayout` (`SectionLayout.grid`: columns, cell extent or cell aspect,
  header extent, insets). The viewport's `spanCount`, `cellExtent` and
  `headerExtent` are the defaults a section inherits; sections of different
  spans and cell sizes stack in one catalog. The visible window stays a binary
  search over one ascending slot list, so its cost follows the visible band,
  not the catalogue or the mix of layouts
- **Grid direction** — cells fill each row start to end, so a right-to-left
  grid begins at the right edge. The viewport follows the `Directionality` it
  sits in; `SectionLayout.grid(textDirection:)` states a section's own. Only x
  changes: rows, extents, section-jump landing offsets and leaf order are the
  same in both directions, and content (glyph, sticker, GIF) is never mirrored.
  A right-to-left header starts its title at the right edge and puts the header
  action at the left. `padding` and section `insets` stay physical (left is
  left); resolve a directional inset before passing it
- **Windowed semantics** — with assistive technology running the viewport
  describes the window it binds (the visible band plus one cell of overscan),
  never the catalogue: a button per leaf labelled by
  `CatalogLeaf.semanticLabel` (the spoken name, else the glyph of a unicode
  emoji, else nothing), a header node per section, a button for the header
  action (`CatalogSectionAction.semanticLabel`, else its label) and the empty
  message. A leaf node taps through `onLeafTap`, long-presses through
  `onLeafLongPressStart` (the start only: nothing releases it; offered where
  `leafLongPressEligible` allows), takes roving focus on `focus` and scrolls its
  cell in on `showOnScreen`. The viewport node scrolls on `scrollUp` and
  `scrollDown`. No node reads a binding, so describing a leaf never asks an
  atlas for a sprite; skeleton cells have no node
- **Roving focus** — one cell holds focus, owned by the attached viewport and
  driven through the controller: `focusedLeaf`, `focusLeaf(sectionId, index)`,
  `moveFocus(CatalogFocusMove)`, `activateFocusedLeaf()`, `clearFocus()`, and a
  `PanelCatalogFocusChanged` event. The four arrows are physical (right in a
  right-to-left section is the previous leaf), `next` / `previous` follow
  reading order, `first` / `last` go to the ends. Moves cross rows and sections,
  step over sections with no leaves and keep the screen column across sections
  of other spans and directions; with no focus a move enters at the first leaf in
  view. The cell is scrolled in under the landing inset, with its header when it
  is in the section's first row. Activating calls `onLeafTap` with the hit a tap
  gives. Focus ends when the viewport leaves the tree or the cell leaves the
  snapshot. The viewport binds no keys: a page maps its shortcuts to these calls
- **Focus highlight** — the focused cell is painted with the press highlight at
  full alpha, under its content (a baked sprite is flushed after it).
  `PanelCatalogThemeData.leafFocusHighlightColor` styles it on its own (null
  follows the press highlight, which a host may have switched off)
- **Hover highlight** — with `PanelCatalogThemeData.leafHoverHighlightColor`
  set (null paints none), a mouse over a leaf paints a rounded wash on its cell
  (`leafHoverHighlightRadius`, `leafHoverHighlightInset`), under the content,
  instantly; the cell is found again at every paint, so a wheel step under a
  still mouse moves it. A finger never hovers
- **Mouse seams** — `onLeafSecondaryTap(hit, globalPosition)` reports a mouse
  right click (button up; never a tap, a press animation or a long press);
  `leafLongPressDelay(hit, kind)` sets a long-press delay per cell and pointer
  kind (`Duration.zero` opens at once, a click that lifts sooner stays a tap);
  `pinnedLeaf` keeps one cell's hover wash and stops the wheel while a host
  surface is open over it; `PanelCatalogController.leafBoundsOf` and
  `viewportBounds` give the global rectangles to place that surface by, and
  `leafAt` the cell under a global point for a surface that follows a finger
  from cell to cell
- **Cursor** — the viewport asks for the click cursor over a leaf the shell can
  tap or long-press and over a header action it listens to, and defers
  elsewhere
- **Section jump** — `PanelCatalogController.jumpToSection` with near-path
  smooth scroll when the far-path distance gate passes (`≤ 9` flat rows, each
  section's rows counted at its own column count; `spanCount × 9` in per-cell
  adapter space); `isSectionJumpActive` for host strip-sync gating.
  `CatalogSectionNavigation.scrollOffsetForSectionHeader` is the landing
  offset of a section as painted
- **Section states** — `CatalogSection.state` (loading, failed, loaded)
  mirrors the collection: loading and failed paint skeleton leaves (a count
  after the section's leaves, in its placeholder style, no error UI, nothing
  attached to the asset cache, not hit targets); loaded paints the leaves or,
  with none, the section's `emptyMessage` in a row of its own
- **Header action** — an optional trailing `CatalogSectionAction` (id, label
  and / or icon) painted at the header's end by the viewport, which owns its
  hit area (the band tall, at least 48 px wide) and reports a tap through
  `onSectionAction(sectionId, actionId)`
- **Near-viewport events** — `PanelCatalogSectionNearViewport(sectionId,
  edge)` on `controller.events` when a section's leading or trailing edge comes
  within `sectionNearExtent` of the viewport (one viewport height by default),
  once per approach; the trailing edge is announced again when the section
  published with more leaves so a page can paginate. A teleporting jump
  announces only its landing. It carries no motion: the bake's scrolling and
  settled facts are unchanged
- **Paint leaves** — no per-cell `StatefulWidget` default; visible-band asset
  bind/recycle
- **Leaf** — `CatalogLeaf` is a value: content key, descriptor paint facts
  (semantic kind, media form, animated, tintable, size hint) and an opaque
  host `tag` that equality and painting ignore. It holds no readiness, paint
  mode or sprite
- **Hit-test** — viewport-owned pointer → `CatalogLeafHit(sectionId, index,
  leaf)`; the cell is the identity, so the same key in two sections is two
  hits. Shell callbacks for tap and long-press start/move/end; optional
  `leafLongPressEligible` per cell (plain glyphs stay tap-only)
- **Theme** — `PanelCatalogTheme` scopes `PanelCatalogThemeData`, a small
  token class the viewport owns: placeholder colours (circle, thumb, wash and
  its sweep period and highlight), skeleton colour, press highlight and
  selector radius, section header style; `PanelCatalogThemeData.lerp` for
  transitions. The package depends on no chrome or design-system package: a
  page that has foundation tokens maps them onto this class in one place
- **Data** — an immutable `CatalogSnapshot` (sections) published through a
  Flutter foundation `ValueListenable<CatalogSnapshot>`, one notification per
  logical mutation (assign the final snapshot once); fetch stays in the
  owner. `package:panel_catalog/testing.dart` has `FakeCatalogSnapshotSource`
  and `FakeCatalogScrollPosition`
- **Assets** — the viewport attaches each visible leaf through the host's
  `AssetCacheScope` as `attach(key, spec, profile)` and paints the
  `AssetPaintable` of the binding. The spec is the leaf's glyph box in physical
  pixels at the density of the view the viewport sits in (a template decode for
  a tintable leaf); the profile animates only for an animated leaf, and such a
  leaf plays only while it is in the painted window and no fling runs. Leaves
  outside the window plus one cell of overscan detach. The cache comes from the
  host; the viewport names no cache implementation, no atlas and no
  `cacheType`
- **Content box** — a leaf is asked for, and drawn in, a centred square of its
  cell: the glyph box (`CatalogContentBox.glyphBoxFraction` of the shorter
  side) for
  emoji, the whole cell for a sticker, mask or GIF (`CatalogLeaf.contentBox`).
  A `CatalogSection` may override it (`contentBox`) and the placeholder style
  (`placeholderStyle`) for all its leaves
- **Painting what a binding has reached** — a paintable with a sprite is
  queued and drawn in one batched atlas draw per page image; any other paints
  itself. An animated paintable is advanced (`advancePlayback`) before its
  sprite is read, so its frame is batched too; the sprite is fitted by
  contain into the leaf's box and fades in with the content. Content that was not there at attach fades in over its placeholder
  (150 ms); content that was (a memory hit) does not. A preview stage is drawn
  like a thumbnail. A leaf that fails or hangs keeps the best stage it reached
  (its preview or thumbnail, else its placeholder): there is no failed
  stand-in and no failed token, and a leaf has no status control
- **Baked glyphs** — a scope whose glyph source is an atlas gives every unicode
  leaf a sprite once its page is baked, and the circle until then, however long
  that takes. A scope with no glyph source draws the
  glyph as text (the web), through the same paintable seam. The viewport holds
  an atlas page only through its binding (a count, never pixels) and never
  keeps a sprite beyond one paint. `panel_catalog_diagnostics.dart` counts
  glyphs drawn as text: `0` where emoji are baked
- **Largest glyph box** — a glyph is drawn in
  `CatalogContentBox.glyphBoxFraction` of its cell's shorter side. An atlas
  bakes one size, so the host sizes it with
  `PanelCatalogViewport.largestGlyphBox` over the layouts it serves: larger
  cells are never
  upscaled, smaller ones scale the same sprites down, and there is no second
  atlas
- **Placeholders** — derived from the leaf's facts (`placeholderStyle`): circle
  (glyph, until baked), shaped wash (sticker: one gradient per paint pass
  sweeps every wash on screen together, and stops while the scope's clock is
  paused), thumb-first (other media: the binding's own thumbnail once it has
  one); a GIF leaf's sprite and thumbnail cover the cell (cropped through the
  source rectangle, still one draw per page)

## Host contract

| The host provides | The host must not |
| --- | --- |
| The three required inputs of `PanelCatalogViewport`: a foundation `ValueListenable<CatalogSnapshot>` (`snapshots`), an `AssetCacheScope` (`assets`) and a `PanelCatalogController`. | Mount two viewports on one controller: it holds one position and a second attach replaces the first without telling it. |
| A `ValueListenable<CatalogSnapshot>` and a `PanelCatalogController` (the host creates and disposes both) | Mutate a published snapshot or notify once per leaf: publish a new snapshot per logical mutation |
| Listeners on `controller.events` for chrome that follows scrolling, and `PanelCatalogCurrentSectionChanged` / `controller.currentSection` for a strip that shows the section the user is in | Call the controller's `attach` / `detach` / `publish`: they belong to the viewport |
| A `ContentAssetScope` (host-created and disposed) whose `glyphSource` is an atlas planning every glyph the data source shows, baked at `PanelCatalogViewport.largestGlyphBox` of the layouts it serves; on the web no source (glyphs drawn as text) | Expect a glyph outside the atlas to draw as text: it stays a placeholder; build a second atlas for a section with other cell sizes |
| Listeners on `controller.events` that load a section (or the next page of it) on `PanelCatalogSectionNearViewport`, publish `loading` / `failed` / `loaded` section states and the empty message copy | Paint a loading or error state of its own over the viewport, or poll the controller's offset to decide what to load |
| An `onSectionAction` callback for the header actions the sections carry, and the label / icon of each | Overlay widgets on the header to host an action |
| The language of the labels: `CatalogLeaf.spokenName` from the descriptor, `CatalogSectionAction.semanticLabel` and section titles in the active language | Ship strings of its own, or expect a label for a leaf with no spoken name (a unicode emoji reads as its glyph, other content as nothing) |
| A `Directionality` above the viewport (or a section `textDirection`), and padding / insets resolved to physical sides | Mirror glyphs, stickers or GIFs, or flip the viewport with a transform instead |
| Key bindings that call `moveFocus` / `activateFocusedLeaf` / `clearFocus` (and the focus handling around the viewport: when it takes keyboard focus, where focus goes on leaving) | Expect the viewport to take keyboard focus or bind keys itself, or mirror the focused cell in state of its own: listen to `PanelCatalogFocusChanged` |
| Stable section ids and, where the host needs to recognise a cell, a `tag` on the leaf | Identify a cell by its content key alone (the same key can be in several sections), or key a side map by leaf instance |
| The bake's three signals, and a listener on `controller.events` that calls the atlas (`reportScrolling` on `PanelCatalogScrollingChanged`, `prioritise` on `PanelCatalogScrollSettled`): the viewport tells no atlas anything | Start a bake on the web, or run one beside the open animation |
| A new atlas (and cache) when the planned glyphs change, built from the old one's `retire()` so the cells do not blank | Dispose the atlas while a viewport still draws from it and expect the last frame to survive: the cells show placeholders |
| An `overscrollSink` when the viewport sits in something a pull should move (a sheet), whose receiver passes `CatalogOverscrollSinkContract` | Wrap the viewport in a vertical drag detector of its own: the grid's recognizer wins those drags |

A grid that comes in cell by cell has a `CatalogLeafScale` (`leafScale`): how
large the host draws each cell, by where it is.

Shell chrome (strip, search, tabs, pickers) lives outside this package.

Decisions: [ADR 006](../../docs/adr/006-panel-catalog-viewport.md) (the
catalog viewport and its amendment on baked glyphs),
[ADR 024](../../docs/adr/024-panel-catalog-seams.md) (per-section layout, the
leaf value and its hit, snapshot data and the attach-and-position controller),
[ADR 031](../../docs/adr/031-localization-accessibility-and-input.md) (grid
direction, windowed semantics with spoken names, roving focus, cursor).
Glossary: [Panel Catalog](../../docs/panel-catalog/CONTEXT.md). Pages that
compose the viewport: [`panel_pages`](../panel_pages/README.md).

## Theme

Wrap the catalog subtree in `PanelCatalogTheme` with `PanelCatalogThemeData`:

```dart
PanelCatalogTheme(
  data: PanelCatalogThemeData.light, // or .dark / copyWith
  child: PanelCatalogViewport(/* … */),
)
```

`PanelCatalogViewport` resolves `PanelCatalogTheme.of` into
a density-resolved paint snapshot once per build and passes it to the engine.

Pick preset from shell brightness:

```dart
data: PanelCatalogThemeData.forBrightness(brightness),
```

Animate light ↔ dark by rebuilding with `PanelCatalogThemeData.lerp`:

```dart
data: PanelCatalogThemeData.lerp(PanelCatalogThemeData.light, PanelCatalogThemeData.dark, t),
```

Disable press highlight only: `copyWith(leafPressHighlightColor: Color(0))`.

## Layout

```text
lib/
  panel_catalog.dart          # public barrel (no RenderObject export)
  testing.dart                # opt-in fakes
  src/
    model/                    # leaf, leaf hit, section, section layout
    data/                     # CatalogSnapshot
    testing/                  # fakes, exported by lib/testing.dart only
    theme/                    # PanelCatalogTheme + PanelCatalogThemeData
    viewport/                 # controller, widget, RO, paint/bind/slots
```
