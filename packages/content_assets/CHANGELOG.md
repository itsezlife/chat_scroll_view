# Changelog

## Unreleased

- `MediaItemMedia.mediaDescriptor` maps a media item to the core: a voice
  message and an audio file to its audio kind, a round video to video.
- `ContentAssetPresets.keyboardCell` takes `loop`: false is the same decode,
  which ends the pass under way and rests on the first frame.

### Changed (no blurred preview under stickers and emoji)

- The sticker and emoji presets (`keyboardCell`, `inlineMessage`,
  `inlineFontSize`, `emojiOnly`, `emojiSticker`) show no raster preview
  (mpx_core's `AssetProfile.rasterPreview` false): content of theirs that
  has a stored preview (a WebP or WebM sticker shown before, a GIF in a
  cell) rises over its outline or its placeholder with the stage fade,
  never over a blurred square. Before, such content faded in over a
  blurred copy of itself that showed through its transparent parts. Each
  takes `rasterPreview` for a host that wants it back.
  `ContentAssetPresets.panelRasterPreviews` names the kinds a panel cell
  shows it for: a GIF. The media message presets (`messagePicture`,
  `roundVideo`) show it as before.

### Changed (change signals are Flutter foundation's)

- **Breaking:** `listen` is no longer a dependency. `InlineEmbed` is a
  Flutter foundation `Listenable` (`FakeInlineEmbed` mixes in foundation's
  `ChangeNotifier`), `ContentEmbed` and `ContentEmbedResolver` take `held` and
  `stages` as foundation `ValueListenable`s, and `GlyphBinding` is a
  foundation `ChangeNotifier`, as mpx_core's `AssetBinding` now is. A host
  that passed `listen` notifiers passes foundation ones.

- `ContentAssetPresets.messagePicture`: a media message's picture decoded
  only as large as its cell draws it (covering it, on the core's size
  ladder, at most 1280 px), not at the photo's own size.
- `ContentAssetPresets.chatBudgets`: the chat's cache budgets scaled to the
  memory the device grants the app (a quarter for stills, 24 to 128 MiB; an
  eighth for animations, 32 to 64 MiB; the floors on a low-memory device;
  `unreadChatBudgets`, 48 and 32 MiB, where the device tells nothing, as on
  the web).
- `ContentAssetScope.withMedia(tracked:)`: the host's `TrackedTransfers`,
  handed to its media scope, so surfaces with a status control download in
  tracked jobs and show an upload of the content they draw.
- `SvgDocumentPreview`: when an SVG sent as a document shows a preview of
  its drawing, and how. It is SVG by type, else by name; its preview
  descriptor is the document as a vector image, capped at 1 MiB; it is drawn
  at the thumbnail's pixels, up to 960; and `localOnly(policy)` makes its
  download tag never download, so a preview draws only from bytes already
  here.
- `InlineEmbedPaintContext.screen`: the screen in the paint's coordinates.
  A `ContentEmbed`'s outline shimmer crosses it, so embeds side by side draw
  one band.
- `MediaForm.vectorImage` maps to the core's `MediaKind.vectorImage`, so
  `ContentAssetView` draws SVG content by its key through the host's SVG
  decoder.
- Loading stages: `ContentAssetView` forwards every parameter of the core's
  view (`status`, `badge`, `onPlay`, `statusBuilder`, `placeholderUntil`,
  `visibleFraction`, `loadingStyle`, `downloadContext`, `requestsDownload`,
  `underlay`); `loadingRadius` is gone: `status: MediaStatusMode.arc(radius)`.
- `ContentEmbed.stages` (and `ContentEmbedResolver.stages`): an outline
  preview is drawn in the style's fill (a template asset in the text colour)
  and swept by its shimmer; `stages` is a listenable, so an embed follows a
  change of the loading style. `ContentEmbed.binding` exposes the attach,
  over which `mpx_core`'s `ContentStatusOverlay` lays the status control
  and the badge of an embed a body paints on its canvas.
- `ContentAssetScope.withMedia(autoDownload:)` and `autoDownload`;
  `attach`, `ContentEmbed` and `ContentEmbedResolver` take a
  `downloadContext`. A glyph binding has no transfer and nothing to
  download.
- `ContentDescriptorMedia.mediaDescriptor` maps the byte size, duration,
  streaming flag and preview (the byte size and duration were dropped).
- `ContentAssetPresets.roundVideo`: a round, filled, playing clip.
- `ContentEmbed` composites a texture through `mpx_core`'s
  `AssetTextureLayer`; the package's own copy is gone.
- A glyph binding answers `visibleFraction` (a still: it only reads back).

## 0.1.0

- What stayed in the chat when `catalog_assets` moved to `mpx_core`: inline
  embeds and the chat presets (now `ContentAssetPresets`), over the core's
  asset cache.
- `ContentAssetScope`: attaches content by `ContentKey`, media to the core's
  scope under its `MediaKey`, glyphs to the glyph atlas. Glyphs no longer go
  through the cache or a producer: without a source they are drawn as text
  by their binding (`TextGlyphProducer` is gone).
- `ContentAssetView` and `ContentAssetProvider` in place of the cache's
  `ContentView` and `AssetCacheProvider` for content keyed by `ContentKey`.
- `ContentKeyMedia`, `ContentDescriptorMedia`, `ContentMediaResolver`: the
  mapping to the core's identity and resolver seam.
