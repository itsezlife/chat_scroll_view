# Host integration guide

How a host app assembles the chat chrome packages: which to depend on, what to
create in which order, who owns and disposes each object, and what the host
wires itself. It follows [ADR 029](adr/029-host-integration.md): there is no
facade package and no service locator, every package has plain constructors and
a scope widget, and the host builds one composition root.

Each package README ends its contract in a **Host contract** table (what the
host provides, what it must not do). This guide is the order those tables
apply in. The app under `example/` is the working host.
[Section 13](#13-host-map) maps each step to its file, and
[section 14](#14-taking-this-host-into-an-app) says what an app that starts
from that code implements, keeps and replaces.

Terms: [Chat chrome](chrome/CONTEXT.md), [Content and Assets](content/CONTEXT.md),
[Panel Catalog](panel-catalog/CONTEXT.md).

## 1. Packages for an emoji-only host

```yaml
dependencies:
  chrome_foundation:      # theme, motion, strings, icons, glass
  content_model:          # keys, collections, stores, RichText
  listen:                 # Listenable, ValueListenable, ChangeNotifier, ValueNotifier (pub.dev)
  content_assets:         # content by ContentKey over the media cache, embeds, presets
  glyph_atlas:            # baked emoji pages
  mpx_core:               # asset cache, pipeline, clock (git: github.com/itsezlife/mpx, pinned sha)
  emoji_data:             # emoji sources, glyph probe
  emoji_catalog_pack:     # bundled emoji assets (declare it so Flutter bundles them)
  kv_shared_preferences:  # KeyValueStore over shared_preferences
  panel_shell:            # pages, shell controller, pager, tabs, search
  panel_pages:            # CatalogPage, EmojiPage
  panel_presentation:     # keyboard replacement, popup, dock, occupancy
  chat_composer:          # composer view and controllers
```

`listen` is the pure-Dart package behind every change signal in the seams and
controllers (the same `Listenable` family as `package:flutter/foundation`,
standalone). Depend on it to name its types or to own a notifier; no package
re-exports it.

`panel_catalog` arrives through `panel_pages`; depend on it directly only to
name its types (the controller's events, `CatalogSnapshot`). Nothing re-exports
another package, so import what you use.

Dependency direction is enforced by `scripts/check`
([ADR 020](adr/020-package-topology.md)): `panel_shell`, `panel_pages` and
`panel_presentation` never reach `emoji_catalog_pack`, a codec or a fetcher, so
the host (not a panel package) reads payloads and hands data in.

| Add this | When |
| --- | --- |
| A fetcher and decoder adapter package of your own | Stickers, GIFs, custom emoji or any content that is not a unicode glyph |
| `flutter_md` and the `content_model/markdown.dart` helper | Sending and loading composer text as a markdown body |
| Your own `CollectionSource` / `SearchSource` | A kind of content other than emoji |

## 2. Composition root

Create these once, in this order. Each step needs only what the steps above it
made. Whoever creates an object disposes it, in the reverse order.

0. **Listener errors.** Before anything notifies, set `Listenable.onError`
   from `package:listen` (see below). The packages never set it.
1. **Key-value adapter.** `await SharedPreferencesKeyValueStore.open()`.
2. **Stores, loaded.** `KeyValueRecentsStore.load` and
   `KeyValuePreferenceStore.load` (one namespace per package, each awaited once
   at startup), `KeyboardHeightStore.open`, and, with stickers or GIFs, the
   content library: `StoredContentLibrary.load` over a
   `KeyValueLibraryStorage`, with the host's `LibraryLimits` (ADR 044). A
   store never exists unloaded.
3. **Asset cache.** `ContentAssetScope.withMedia(memoryPressure: SystemMemoryPressure())`.
   Add a `producer:` (an `AssetPipeline` over your fetcher and decoders) when
   content is more than unicode glyphs. Feed the clock your pause layers
   (section 8).
4. **Data sources.** `EmojiCatalogLoader(rootBundle.loadString)`, `EmojiCatalog`,
   `BundledKeywordSource`, `EmojiCollectionSource` and `EmojiSearchSource`
   over the stores. Pass the language set with the app language first.
5. **Optional bake parts.** The glyph probe, the glyph cache and the art
   version (section 7).

```dart
final storage = await SharedPreferencesKeyValueStore.open();
final (recents, preferences, keyboardHeights) = await (
  KeyValueRecentsStore.load(storage, namespace: 'recents'),
  KeyValuePreferenceStore.load(storage, namespace: 'preferences'),
  KeyboardHeightStore.open(storage),
).wait;

final memoryPressure = SystemMemoryPressure();
final assets = ContentAssetScope.withMedia(memoryPressure: memoryPressure);

final loader = EmojiCatalogLoader(rootBundle.loadString);
final catalog = EmojiCatalog(await loader.structure());
final emojiSource = EmojiCollectionSource(
  catalog: catalog,
  recents: recents,
  preferences: preferences,
);
final emojiSearch = EmojiSearchSource(
  catalog: catalog,
  keywords: BundledKeywordSource(loader),
  languages: const ['en'],
  recents: recents,
  preferences: preferences,
);
```

**`Listenable.onError` is yours to set.** A listener that throws during a
notification is reported to this one static hook, whose default rethrows: the
notification stops at that listener, the others are never called, and the
notifier is left mid-dispatch. Set it once at startup to report and not
rethrow, so one faulty listener cannot starve the rest or interrupt the code
that changed the state. The demo host routes it to
`FlutterError.reportError` (`ListenerErrors.install`, installed by an
initialization step of the app's start).
The same hook receives the debug assertions `package:listen` adds for a
notifier used after `dispose`. Typed events (the panel event, scroll events)
are `Stream`s instead, where a throwing listener is reported to the zone and
the others still run.

Other differences from the homemade primitive this repository used to have,
all in the seams' and controllers' dartdoc and in
[ADR 023](adr/023-data-layering-and-persistence.md):

- A listener added twice is called twice and must be removed twice.
- After `dispose`, `addListener` and a signal assert in debug builds
  (`removeListener` is always allowed). Dispose an owner once, outside its own
  listeners.
- A `package:listen` `Listenable` is not Flutter's: `ListenableBuilder`, a
  `Listenable.merge` of Flutter and `AnimatedBuilder` do not accept it. Read
  one in the widget tree with a small builder over `addListener` (the
  demo host has `ListenValueBuilder`) or adapt it (`ListenableBridge`).
  A file that imports Flutter imports `package:listen/listen.dart as listen`.
- There is no batching: a mutation that changes several things assigns the
  final value once.

The package set has no content resolver consumer in an emoji-only host: unicode
keys resolve to glyphs without one. Supply a `ContentResolver` (to the
`AssetPipeline`) when bare `document` or `external` keys can occur.

## 3. App-level scopes

Above every chrome widget, once. Order does not matter except that each scope
sits above what reads it.

```dart
ChromeThemeScope(
  palette: const ChromePalette.dark(),
  child: ChromeStringsScope(
    strings: myChromeStrings,                      // from your localisation
    child: ChromeMotionScope(
      speed: MediaQuery.disableAnimationsOf(context)
          ? ChromeMotionSpeed.instant
          : ChromeMotionSpeed.normal,
      child: GlassQualityScope(                    // liteMode: your low-power flag
        child: EmojiTabIconScope(
          child: AssetCacheProvider(scope: assets, child: app),
        ),
      ),
    ),
  ),
)
```

| Scope | Required | Notes |
| --- | --- | --- |
| `ChromeThemeScope` | Yes | A lookup with no scope throws in debug. Pick a palette (`light`, `dark`, high-contrast) or supply token groups |
| `ChromeStringsScope` | Yes | No default language. `ChromeStringsPresets` in `chrome_foundation/testing.dart` is for tests and demos |
| `ChromeMotionScope` | No | Without it, roles run at normal speed. Reduce motion is only this scope's `speed` (section 6) |
| `GlassQualityScope` | No | Default is the best strategy the device supports |
| `EmojiTabIconScope` | With `EmojiCategoryStrip` | Registers the strip's icon painters |
| `AssetCacheProvider` | With `AssetView`, `ContentViewSpans.builder()` without a `scope:`, inline embeds | Hands the host-created scope down; never disposes it |

The chat screen adds `GlassSourceScope` over its content and glass surfaces,
with a `GlassSource` around the message list, when sampled glass is wanted.

Material localisations must be available above the composer (its text field
reads them); the composer's menus do not: every label of the selection menu and
of the pointer menu comes from `ChromeStrings`, so an app that has no Material
delegate for its own language still shows its language in them. `PanelShell`
builds on `EditableText` and needs no Material ancestor.

Every text field asks the platform for its text processing actions; on
Android the query blocks the UI thread (tens of milliseconds warm, more
cold). The composer's field asks once per app run, and
`ComposerView.prefetchTextActions` makes that query at an idle moment (after
the first frame). The stock `EditableText` of `PanelSearchField` asks on every
mount, after every page switch: a host's binding whose `createBinaryMessenger`
returns `ComposerView.shareTextActions(super.createBinaryMessenger())` answers
every field from the first reply. Made in place of
`WidgetsFlutterBinding.ensureInitialized`, first thing in `main`.

### Loading stages

A media item is drawn in stages from the first frame it is on screen: nothing
(the scope's default placeholder paints nothing), a preview, a thumbnail, the
content. Each rise is a fade or a swap set per platform. A status control and a
badge over it show the transfer, and a host policy decides which content
downloads by itself. A leaf that fails keeps the best picture stage it reached
(preview, thumbnail or first frame); there is no failed picture. A surface that
shows a status control turns it back to download, which is the retry. A leaf
without a control (glyphs, panel cells, embeds in text) shows nothing more.

What the host fills and wires:

1. **Descriptor facts.** A data source fills what its data has on each
   `ContentDescriptor`: `byteSize` (the size label, the progress when the
   transfer announces no total, and the policy's limits: a clip of unknown
   size waits for a tap), `duration` (the badge), `streamable` (a video that
   plays while it downloads) and `preview`
   (`ContentPreview.raster(bytes)` for a tiny image, or
   `ContentPreview.outline(pathData, viewBox)` for the shape of a sticker or
   emoji). Expand any compact wire form before building the descriptor.
   `content_assets` maps every fact onto the media descriptor.
2. **Policy.** Pass an `AutoDownloadPolicy` to
   `ContentAssetScope.withMedia(autoDownload: ...)` (or to the
   `AssetCacheScope` the scope wraps). The media stack's default,
   `NetworkAutoDownloadPolicy` over the device's signals with
   `AutoDownloadPresets.forPlatform`, weighs the media kind, the byte size and
   the network class (unmetered, metered, roaming). Without one, everything
   downloads.
3. **Download context.** Each surface attaches with the class of the
   conversation it shows (`AutoDownloadContext.privateChats`, `.groups`,
   `.channels`, or the host's own tags): `ContentAssetView.downloadContext`,
   `ContentEmbed` / `ContentEmbedResolver(downloadContext: ...)`,
   `ContentAssetScope.attach(..., downloadContext: ...)`. An entry downloads
   when any attached surface's context allows it; the tag never splits the
   cache.
4. **Preview store.** Give the pipeline a `PreviewStore`
   (`AssetPipeline(previews: ...)`; the stack's default keeps them in the
   bytes store under its `previews` quota). Content whose descriptor carries
   no preview then gets one derived from its first load, drawn at once on
   every later show, in this launch and the next.
5. **Style.** Mount a `MediaLoadingStyleScope` under the chrome theme and
   restyle the platform's `MediaLoadingStyle` with `copyWith`: the badge's
   text style and colours, and the outline fill, from your theme tokens.
   Geometry and timings stay the platform's.
6. **Controls.** A surface asks for the control per view:
   `ContentAssetView(status: MediaStatusMode.control(), badge: true,
   onPlay: ...)`, a bare arc with `MediaStatusMode.arc(radius)` (a grid cell),
   or none (an embed). A round video takes
   `ContentAssetPresets.roundVideo` and the bubble colour as `underlay`.

### Stills and animated images

A sticker is a semantic kind, not a media form: a static sticker is a
`MediaForm.still` and an animated emoji a `MediaForm.animatedImage`, and the
engine's image codecs decode both. Register `ImageCodecDecoder` under each form
the host shows, in the same `DecoderRegistry` as the others. It needs no native
library, so it is registered whether or not the vector-animation decoder below
started.

### The video decoder: targets

mpx's `mpx_video_decoder` ships its native library on macOS arm64, iOS arm64 (device and
Apple-silicon simulator) and Android arm64-v8a. On any other target (Android
x86_64 and armv7, the x86_64 iOS simulator, Windows, Linux) the
hook bundles nothing and warns, and the probe (`NativeVideoBinding.probe()`,
or starting the engine) reports `missingLibrary`: a host registers the video
decoder only when that works, so video keeps its placeholder. A build without
the recipe's prefix behaves the same; the warning names the command that makes
it. Android needs the NDK at build time, and the library is aligned for 16 KiB
pages.

**On the web** the browser decodes: `WebVideoEngine(createPort:
JsVideoElementPort.create)` from `package:video_decoder/web.dart` plays each
clip in a hidden, muted `<video>` element fed a Blob URL, and the same
scheduler and frame pool run over it (`VideoPlayback.startPixel` in the
example takes the engine factory; the web file supplies it). No file is served
beside the page. What degrades, by contract:

- **Alpha** is whatever the browser decodes: a browser without WebM alpha
  draws the clip opaque and `VideoInfo.hasAlpha` reads false (it is decided by
  looking at the first frame, so a clip whose first frame is opaque reads the
  same).
- **Real-time frames.** The browser decides when a frame is presented;
  `nextFrame` waits for it, so a slow page skips frames. `VideoInfo.frameRate`
  is 0. An element nobody asks frames from is paused after 300 ms.
- **An element cap** (16 by default, `maxElements`): past it `open` answers
  `VideoRejection.limitExceeded` and the clip keeps its placeholder.
- **GIF** is not a `<video>` source: it is refused (`unsupported`) and keeps
  its placeholder. A file the browser cannot play at all is the same.
- A hidden tab presents no frames; `dispose` is bounded (2 s) and fails what
  is still waiting.

**Run in a headless Chrome**, not in the other browsers: the video stickers of
the example draw with their transparency and loop, with no console error
(Safari and Firefox untried).

### The vector-animation decoder

A host that shows Lottie content registers one `Decoder` under
`MediaKind.vectorAnimation` (mpx's `mpx_lottie`). The native
library is not on every target, so the host **probes by starting the render
engine** and registers the decoder only when that works; where it does not,
vector animations keep their placeholder and nothing else changes.

Create, in this order:

1. The `PlaybackClock`, and pass it to the scope (`clock:`). The frame
   scheduler follows the same clock as every binding, so it is gated by the
   same pause layers, and it must exist before the scope does. A scope handed a
   clock does not own it: the host disposes it, after the scope.
2. The engine: `IsolateLottieEngine.spawn()` (a `LottieSlotEngine`: it renders
   into native memory by address) inside a guard that catches
   every failure, since the probe means "the engine could not start". A
   `LottieUnavailable` (a `StateError` carrying the `LottieAvailability`) means
   the library is missing or speaks another version; any other error is the
   isolate failing to start. Log once through the host's diagnostics with the
   error's type, create nothing more and do not register.
3. One `NativeFramePageMemory` (the render isolate writes it; it takes no
   size, each page is made at the side of its slot: twice the size class's
   edge by default, `FrameAtlas.pageSideFor`), a `FrameCache`
   (`directoryPath:` the folder the host keeps rendered frames in between
   launches, null for memory only; the byte budgets are its own parameters),
   a `FrameAtlas` over the memory (its `budgetBytes`, default 48 MiB, is what
   the open pages may cost together) with a `LottieFrameRenderer(engine:,
   memory:, cache:)` and the memory-pressure `Listenable` the scope shares, and a
   `LottieFrameScheduler` on the clock, which owns the atlas.
4. `decoders.register(MediaForm.vectorAnimation, LottieDecoder(engine:,
   scheduler:, cache:))`, before the `AssetPipeline` is built. Tell the pipeline the
   descriptors up front (`pipeline.know`); a fetcher serves the file bytes.

The cache is optional and only skips renders. The renderer stores each frame it
draws and, on a later play (this run or the next launch), restores it instead
of rendering; a frame it cannot restore is rendered after all and its
animation is dropped from the cache. The decoder names an animation in the
cache by the SHA-256 of the file, the pixel size it renders at and
`LottieNativeVersion.engine`. Pick the folder from the platform's user cache
location (the example, which does not depend on `path_provider`, asks its
activity for `Context.getCacheDir` on Android, takes the app container's
`Library/Caches` on iOS and reads the environment on a desktop; a host that
does depend on it passes `getApplicationCacheDirectory()`), and give it to one
cache at a time. A host whose bytes store (`http_bytes_cache`) keeps one
disk budget, as the example's does, gives the cache `diskBudgetBytes: null`
and registers its folder as the store's `lottie_frames` quota
(`registerQuota(BytesQuota.lottieFrames, onEvict: cache.evict)`, reporting
`cache.diskBytes` and calling `cache.scan()` once), so the store alone decides
what goes; a file it frees is rendered again. A host may turn every disk tier off at once, as the example's
`DISK_CACHE=false` does for tests and measured runs: the frames are then kept
in memory only.

Dispose in this order: the scope and the pipeline (dropping an entry frees the
animation it holds, through the engine), then the scheduler (which disposes the
atlas), then `cache.dispose()` (it finishes the writes under way; a render still
in flight then stores nothing), then `engine.close()`, then the memory, then the
clock. The engine closes before the memory because its isolate writes into it; `close()` lets the
requests already sent finish (for ten seconds at most, `closeTimeout`), and a use after it throws `LottieEngineClosed`
(the one error a handle's disposal may ignore). The example holds the
steps in `LottiePlayback`, a class with the `decoder` and a `close()` that runs
them in that order, once, and never skips one because another failed; the host
reports a failing close instead of leaving an unhandled future.

`LottieEngine` is the neutral interface (`load`, `renderPixels`, `dispose`,
`close`); the decoder, the scheduler, the paintables and the cache depend on it
only, and `package:mpx_lottie/mpx_lottie.dart` compiles for the web.
The address-based methods (`renderBatch`, `renderCapturing`, `restore`) are
`LottieSlotEngine`, with `IsolateLottieEngine`, `InProcessLottieEngine`,
`NativeFramePageMemory` and `LottieFrameRenderer`; the barrel exports them only
where `dart:ffi` exists, so a host that names them keeps that code behind a
conditional import (as the example's `lottie_playback_vm.dart` does). A
web host has an engine over the worker, a `ListFramePageMemory`, a
`PixelCopyFrameRenderer(engine)` in place of `LottieFrameRenderer`, and a
`FrameCache(directoryPath: null)`: memory only, a path there is an
`ArgumentError`. A `FetchedFile` fails the decode there (no file system).

### Web

The composition on the web is the native one with two substitutions:

1. The engine is `JsLottieWorker.spawnFromUrls(workerUrl:, wasmUrl:,
   wasmNoSimdUrl:)` from `package:mpx_lottie/web.dart` (a web build
   imports it; `WebWorkerLottieEngine` over a module `Worker`); relative urls
   resolve against the page. It is the probe: with the files missing it
   throws `LottieUnavailable`, the host logs once and registers no decoder.
2. The pages are a `ListFramePageMemory` and the renderer is
   `PixelCopyFrameRenderer(engine)`; there is no `FrameCache`, so the frames
   are kept in memory only and nothing survives a reload.

The example splits this in two: `LottiePlayback.startPixel` (no
`dart:js_interop`, takes an `engineFactory`, runs on the VM in tests) does the
composition and the shutdown order (scheduler, then engine); the web file
(`lottie_playback_js.dart`, chosen by `dart.library.js_interop`) supplies only
the factory. The worker, `chat_lottie_core.mjs` beside it and the two wasm
builds come from `mpx_lottie`'s `dart native/tool/build_web.dart --out
<dir>`; the host serves them beside the page.

When the files are not served, or the worker is not ready in ten seconds, the
page works as on a platform without the native library: vector animations keep
their placeholder, everything else plays. `flutter build web` succeeds with or
without the files, and `--wasm` compiles.

**Not run.** The Dart side of the protocol runs on the VM against a scripted
worker, and `flutter build web` (also `--wasm`) compiles. No browser has run
the browser port, the real worker and the wasm together.

## 4. Per-chat controller set

A chat screen creates these when it opens and disposes them when it closes.
Creation order:

1. `ImeInput` (the keyboard port) and a `ValueNotifier<PanelWindow>` (from
   `package:listen`).
2. `ComposerTextController(inlineContentBuilder: ContentViewSpans.builder(scope: assets))`
   and `ComposerController(text: ...)`.
3. The strategies: `KeyboardReplacementStrategy(ime:, heights:, window:)`,
   `AnchoredPopupStrategy(style:, composerFocus:)`,
   `DockedStrategy(style:, composerFocus:)`. Register the kinds your policy can
   pick on your platforms; a kind with no strategy takes no space and draws
   nothing.
4. `PanelShellController(pages: [...], preferences:)`. One page per kind of
   content, in tab order.
5. `PanelPresentationController(shell:, strategies:, window:, preferences:)`.

```dart
final page = PanelPage(
  id: 'emoji',
  tab: const PanelTab(icon: ChromeIconId.emoji, labelKey: 'emoji'),
  capabilities: EmojiPagePolicy.pageCapabilities,
  builder: (context, host) => EmojiPage(
    host: host,
    source: emojiSource,
    searchSource: emojiSearch,
    preferences: preferences,
    entryOf: emojiSource.entryOf,
    assets: assets,
    deferChrome: pacedMount,        // section 7
  ),
);
final shell = PanelShellController(pages: [page], preferences: preferences);
```

`PanelStrings.tabLabel` must answer the `labelKey`. Dispose in reverse:
presentation, strategies, shell (it disposes the page controllers it holds,
among them the emoji page's atlas host), the IME port and window value, the
composer and its text controller. Nothing here disposes the app-level objects
from section 2.

### The one panel event handler

`PanelShellController.events` is the single outward effect. The panel inserts
nothing and writes no recents; the host does both.

```dart
void onPanelEvent(PanelEvent event) {
  switch (event) {
    case ContentPicked(:final key, :final kind, :final source):
      if (key is ContentKey$Unicode && kind == SemanticKind.unicodeEmoji) {
        composer.insertContent(
          InlineContentRef(key: key, alternativeText: key.sequence),
        );
      }
      unawaited(recents.record(key, kind: kind, source: source));
    case BackspaceRequested():
      composer.backspace();
    case ClearRecentsRequested(:final kind):
      unawaited(confirmThenClear(kind));
    case ContentCopyRequested(:final key):
      if (key is ContentKey$Unicode) {
        unawaited(Clipboard.setData(ClipboardData(text: key.sequence)));
      }
    case RecentRemoveRequested(:final key, :final kind):
      unawaited(recents.remove(key, kind: kind));
    case LibraryEditRequested(:final edit):
      library.apply(edit); // and the host's own feedback, if any
    case PackRequested(:final id):
      openPackSheet(id);
    case SearchOpened() || SearchClosed() || ActionInvoked() || PageChanged():
      break;
  }
}

final panelEvents = shell.events.listen(onPanelEvent); // cancel with the screen
```

`events` is a synchronous broadcast `Stream`. A handler may answer an event by
calling the shell (selecting a page, closing search): the events that causes
are delivered after the one being handled has reached every listener, before
the call returns. Cancel the subscription when the chat screen goes away.

`record` ignores `PickSource.search`; the host decides that a pick counts.

A right click on a recent (the pointer arrangement of a popup or a docked
section) opens a menu whose items arrive as `ContentCopyRequested`,
`RecentRemoveRequested` and `ClearRecentsRequested`. The panel copies nothing
and removes nothing: the host does, and asks the user before clearing. The menu
labels are `PanelStrings.copyAction`, `removeRecentAction` and
`clearRecentAction`, supplied with the rest of the strings. A finger's long
press on a recent asks the same (`ClearRecentsRequested`), and the recents
header has no button. Which emoji have variants, and
whether the user has chosen one, is the page's business; the host only
supplies the `PreferenceStore` the page remembers it in (choosing the emoji as
it is is remembered as the base itself).
A page given a `ContentPreviewController` (`StickersPage`, `GifPage` and
`EmojiPage` take one as `previews`) previews a held sticker, GIF or custom
emoji. The preview's items are the same events: send is `ContentPicked`, copy
`ContentCopyRequested`, a custom emoji's "Remove from recent"
`RecentRemoveRequested`, favourites, saved GIFs and a recent sticker's removal
`LibraryEditRequested`, and "View pack" `PackRequested`. The host creates one
controller over its `ContentLibrary` (the menus read it to say "Add to" or
"Delete from Favorites"), disposes it after the pages, and calls
`controller.dismiss()` first in its back handling: the preview stands in an
overlay outside any route, so back reaches the host, not the preview.
The blur under a preview's menu is a still of the window, taken as the
preview opens from the `BackdropSnapshotSource` (chrome_foundation) the host
places once above its navigator (in the app's `builder`, around the
navigator's child); without one the menu is over the dim alone, as it is with
`controller.blursBackground` off.
A tap on a pack's title (the stickers page, a pack of custom emoji on the
emoji page) is `PackRequested` too. The host answers it with a pack sheet
(`StickerPackSheet` or `EmojiPackSheet` by the pack's kind, shown with
`PackSheet.show`: a bottom sheet on touch, a centred box under a pointer).
The sheet edits nothing itself: its button asks for the edits
(`PackEditsRequested`), which the host applies, a removal or an archiving
inside an undo window that its bulletin's Undo can take back (the bulletin
holds it 2750 ms), and confirms with `PackSheetStrings`' words. It sends or
inserts only through the `onPick` the host gives when a composer can take
it, and closes itself before it calls it (the host does not pop it), and a sticker sheet given the `ContentPreviewController` previews its
stickers (Send only with `onPick`, no "View pack"). A `LibraryEditRequested`
that removes or archives a pack goes through the same bulletin.
The chat opens the same sheets with no change to the viewport: on a tapped
`ChatStickerActivated` that is no interaction (a sticker, a custom emoji
without an effect) and on a tapped `ChatEmbedActivated` (a custom emoji in
text) the host reads the content's descriptor, through its `ContentResolver`,
and opens the sheet of its pack reference (`ContentDescriptor.pack`), an
emoji sheet opened from a custom emoji in text given that emoji as its
`previewEmoji` (drawn large above the card); content of no pack (a GIF, a unicode emoji) opens nothing, and a lone emoji with an
effect keeps its replay. The message menu's "This message contains emoji
from N packs" is the host's too: the packs of the message's custom emoji,
each once in the order the text names them, under the action card (a
`ChatMessageMenu.show` `menuBuilder` that keeps `ChatMessageMenuColumn`),
opening one `EmojiPackSheet` of them all.
A host that lists the recents through a `DeferredRecentsStore` view (so a pick
does not reorder the grid under the pointer) routes `remove` and `clear` through
the view: the emoji leaves the list at once and nothing else in it moves.

## 5. Layout and the keyboard

### Occupancy and extent into the viewport

The host owns aggregation ([host insets](architecture/14-host-chrome-insets.md)):

```text
bottomPadding = composer.extent + max(safeBottom, presentation.occupancy.bottom)
inlineEnd     = presentation.occupancy.inlineEnd   // layout, mirrored in RTL
```

`composer.extent` leaves out the composer's bottom safe-area pad: the host adds
the bottom band itself, as the larger of the safe area and the occupancy. A
keyboard presentation's `occupancy.bottom` already holds the live keyboard,
safe area included, so the keyboard is not added twice. Computing the band
from the occupancy matters: the extent is measured after layout and arrives a
frame late, so a sum that relied on the composer's own pad to grow as the slot
shrinks dipped by up to the band at the end of every close. Until the
composer publishes its first extent (zero), reserve a seed so the first frame
is not empty.

Mount `PanelPresentationView(controller: presentation)` in the box the host
reserves. Where the panel replaces the keyboard that box is
`SizedBox(height: occupancy.bottom)` under the composer. Where it is a popup or
dock, fill the area it floats over; apply `inlineEnd` as end padding on the
chat region (a dock takes width, it does not cover the chat).

### IME port

The presentation package reads no platform channel. The host feeds one port,
`ImeInput`, frame by frame:

```dart
ime.report(ImeSample(
  height: keyboardHeight,        // with the bottom safe area counted in; zero when hidden
  animating: keyboardIsMoving,   // honest: a settled reading ends the hand-off
  safeAreaBottom: viewPadding.bottom,
));
```

**The height counts the bottom safe area.** The slot measures the keyboard as
the space it takes at the bottom of the window. iOS reports it that way (the
distance from the keyboard's top edge to the screen's bottom); the Android
inset plugin reports the IME without the system bars. A host whose platform
leaves the band out adds it back while the keyboard shows any height, and
leaves zero as zero. Skipped, the composer sinks behind a keyboard that is the
band taller than the slot believes. The example's `SoftKeyboardPort` states
which kind of platform it is on (`heightsIncludeSafeArea`).

Report `animating` truthfully. The hand-off to the keyboard waits for a
settled reading (`animating` false, height up) to stand for a short
confirmation (`KeyboardReplacementTuning.settleConfirmation`) and closes cold
after one second. Do not filter or smooth the samples; the slot discounts the
lone settled spike a crossing hide and show report.

The panel button acts on what the previous press asked for, not on how far
its motion has come. A press while the panel leaves for the keyboard (search
still shrinking, or the keyboard still rising) keeps or brings back the panel
and lowers the keyboard again; the toggle's glyph follows the press at once.

While a keyboard-replacement panel is on screen, give the composer
`setSoftKeyboard(SoftKeyboardMode.suppressed)`; every other time `auto`. The
field then keeps focus and caret without raising the keyboard. To return to the
keyboard, in this order: set `auto` and call `composer.requestKeyboard()`; if
search is open, wait until the composer holds focus, close search and wait for
the slot to stop moving (`KeyboardReplacementStrategy.animating`); then call
`presentation.hide(waitForIme: true)`. Search collapses to the panel's height
first and the keyboard takes the slot from there; done at once, the panel
vanishes from its expanded height and the keyboard drops while focus moves.
For a tap on the field, lift the suppression on the press
(`ComposerView.onFieldPointerDown`) and put it back if the press ends without
a tap, so the tap's focus attaches with the keyboard allowed.

Android keeps the input type a field attached with, so a composer that took
focus while suppressed holds a connection with no keyboard type. Changing the
mode alone raises nothing: a panel closed with back leaves focus in the field
and the keyboard down. `composer.requestKeyboard()`, the first step above, is
what raises it: the field focuses, or attaches again with the current type,
after the frame. A tap on the field does the same by itself.

Declaring no soft keyboard does not lower one that is already showing. When the
panel opens over a raised keyboard, ask the platform to hide it once after the
frame (focus stays in the field); the slot's replace hand-off keeps the space
meanwhile.

### Recents while the panel is open

The panel lists the recents first, so a pick that updated them at once would
reorder the grid under the finger that is picking from it. Give the panel's
sources a `DeferredRecentsStore` over the real store, record picks in the real
store, and `commit()` the view when the panel opens and when search ends. A
clear commits at once. The content library's lists (recent and favourite
stickers, saved GIFs) want the same: the example's `DeferredLibraryView`
shows them as of its last `commit()` and drops a key that leaves the library
at once. Which library edits wait is the verb the host uses on the view: the
record of a send (`record`) waits for the next `commit()`; an edit the user
asked for (`apply`: favourite, unfavourite, save or unsave a GIF, forget a
recent) shows at once, its key first and nothing else moving, as the
lists reload for those and not for a send.

### Composer wiring

Build a `ComposerSpec` from chat state whenever it changes (header, actions,
busy). Every `ActionDescriptor` needs a `semanticLabel`; mark the action that
submits `primary`. Pass the spec to `ComposerView`, and pass
`safeAreaBottom: keyboard.composerSafeInset.value` while a keyboard presentation
owns the bottom band (null otherwise keeps the default pad).

Set `ComposerSpec.messageLengthLimit` from the server's `message_length_max`
(4096 until it publishes one): the composer counts code points of the plain
text, shows the remaining count at 100 or fewer and refuses the `primary`
action while it is negative. To send, apply the host's own trim (skip it for an
emoji-only text), encode `composer.sendableText` (not `richText`: it downgrades
the mentions this draft did not resolve; ask your server about the pasted ones
and call `trustMention` for each user it confirms, or pass `confirmMention`
where the device knows its users) with `RichTextMarkdown.encode`, and `clear()`.
A draft is the markdown of `richText`, written to the `KeyValueStore` under the
chat id (and the edited message's id) debounced on change, removed on send, and
loaded with `restore(RichTextMarkdown.decode(...))`.

### Pointer menu (desktop)

On macOS, Windows, Linux and the web a secondary click in the composer field
opens the desktop context menu at the pointer instead of the
floating card (`ComposerMenuPolicy`, chosen by platform; pass
`ComposerView.menuPolicy` to override; touch keeps the card). Nothing needs
wiring beyond what the selection menu already has, plus:

- `ChromeStrings.editMenu` (`EditMenuStrings`): the row labels. A label may
  carry a Qt-style `&` mnemonic, which the menu underlines.
- A `ChromeThemeScope` (it supplies `PointerMenuTokens`, derived from the
  palette; pass `PointerMenuTokens.day` or `PointerMenuTokens.night` to the
  scope's `pointerMenu` for the exact desktop colours).
- Optionally `ComposerSpec.spellChecker`: a `ComposerSpellChecker` over the
  platform's checker (the composer ships none). Without one there is no
  Spelling row.

The menu opens through the root overlay, so it needs an `Overlay` above the
field, and it closes when the window loses focus or its metrics change. In a
browser the host turns the browser's own context menu off for the page
(`BrowserContextMenu.disableContextMenu`), or both menus show.

### Formatting menu, shortcuts and suggestions

The selection menu is the composer's own; the host chooses what it offers and
supplies the rest through `ComposerSpec`:

- `formatting` is the set of items (`ComposerFormattingOption.all` offers every
  one; the list items still wait for `ComposerTextController(lists: true)`, and
  an item whose command cannot apply to the selection is greyed on the More
  page, not hidden; Quote is left out over a selection that is quoted).
  Labels come from `ChromeStrings.formatting`, and the clipboard rows (Cut,
  Copy, Paste, Select all) from `ChromeStrings.editMenu`, the pointer menu's
  group, with its `&` access marks removed. The page is as wide as its widest
  label, so a long translation widens it instead of being cut; only a label
  wider than the screen less 32 dp is ellipsized.
- `linkPrompt` is your dialog for Create and Edit Link. It gets the composer's
  `BuildContext` and the current target (null when creating) and completes with
  the URL, or null to cancel. The shortcut for links asks the same prompt.
- `backPriority` takes the system Back ahead of the soft keyboard while the menu
  is open. Back then closes the overflow page, then the menu, and only after
  that anything below. Route it into the host's own back-claim stack and return
  the function that gives the claim back.

The default key map follows the platform (`ComposerShortcutPolicy`); Ctrl or
Cmd with B, I, U and K format, with Shift also X, M, P, `.`, N, 7 and 8. A host
that wants other keys passes a map to `ComposerView.shortcuts`; there is no
merging, so start from the policy's map and change what differs:

```dart
final defaults = ComposerShortcutPolicy.forPlatform(defaultTargetPlatform);
final shortcuts = {
  for (final MapEntry(:key, :value) in defaults.shortcuts.entries)
    // Bold on Ctrl+Shift+B instead of Ctrl/Cmd+B.
    if (value is! ToggleStyleIntent || value.style != EntityStyle.bold)
      key: value,
  const SingleActivator(LogicalKeyboardKey.keyB, control: true, shift: true):
      const ToggleStyleIntent(EntityStyle.bold),
};
```

A chat leaves lists off; a form field that wants them builds its controller
with `lists: true` (the demo host's notes field does).

### The field in a form

A host that is not a chat (a profile, a description, a note) puts the same
field in its form with `ComposerFormField`, a `FormField<RichText>` like
`TextFormField`: the host's `InputDecoration` draws around it, `validator`,
`onSaved`, `autovalidateMode` and `reset` are Flutter's, and the menu, the
lists and the formatting keys are the island's. It takes the same seams as the
spec (`formatting`, `linkPrompt`, `backPriority`, `spellChecker`) as its own
parameters, and `maxLength` in code points of the plain text: the decoration
counts `length/maxLength` and turns to the error colour past it, but nothing is
trimmed, so a form that must not save over the budget says so in its
validator. Focus is the controller's `focusNode`; Enter is a newline (the
policy's submit and header keys are left out).

```dart
final description = ComposerController(
  text: ComposerTextController(lists: true),
);

ComposerFormField(
  controller: description,
  decoration: const InputDecoration(labelText: 'Description'),
  minLines: 3,
  maxLines: 10,
  maxLength: 5000,
  formatting: const {
    ComposerFormattingOption.bold,
    ComposerFormattingOption.italic,
    ComposerFormattingOption.underline,
    ComposerFormattingOption.bulletList,
    ComposerFormattingOption.numberedList,
    ComposerFormattingOption.clearFormatting,
  },
  linkPrompt: showLinkDialog,
  backPriority: (onBack) => backClaims.push(onBack).pop,
  validator: (value) =>
      description.length > 5000 ? 'Too long' : null,
);
```

Store the value as `RichTextMarkdown.encode(description.richText)` and load it
with `restore(RichTextMarkdown.decode(stored))`, as a draft.

Three things stay the host's, because they are feedback or data:

- **Apply formatting.** `ComposerController.onPaste` reports each paste. For a
  plain paste (`wasRich` false) whose `RichTextMarkdown.decode(text)` differs
  from `RichText.plain(text)`, offer to apply it (the desktop toast,
  nine seconds): applying replaces the reported range with the
  decoded text through `ComposerTextController.replaceRange`. Any edit
  withdraws the offer, and it never holds the paste back.
- **Suggestions.** Register `ComposerQueryKind`s (`@`, `#`), build the panel from
  `composer.query` (the demo host puts it in the header strip with
  `ComposerHeader.suggestion`), and on a pick call `replaceQuery` with a real
  mention atom or hashtag. The members are the server's to list: ask as the
  user types, after a pause, and drop an answer to an earlier token. A pasted
  mention survives the send once the host confirmed it, through `trustMention`
  as the server answers or `confirmMention` where the device knows.
- **Link preview.** Listen to the composer's text, wait one second after the
  last keystroke (none when the text jumped by more than two characters or the
  caret follows a space), detect with `DetectionPolicy.urlsOnly` on a copy and
  show the first URL in the header strip. The listener writes nothing into the
  composer.

### Popup anchor

For an anchored popup, tell the controller where the composer is, in the
coordinates of the box the presentation view fills, whenever it moves: read it
after every frame and report a change (an equal rectangle is ignored). A
composer extent change and a rebuild are not enough: a dock that comes or goes
moves a composer held at its greatest width without either, and a popup opened
later would anchor where it had been.

```dart
presentation.anchor(composerRect);
presentation.updateWindow(PanelWindow(width: size.width, height: size.height)); // resize, rotation
```

Wrap the composer in `AnchoredPopupActions(controller: presentation, ...)` under
`Shortcuts(shortcuts: AnchoredPopupShortcuts.standard)` so Escape and the toggle
shortcut work while focus is in the composer. A popup that holds the shell
must bind Escape itself (the shell forwards `DismissIntent` outward only after
it has closed search).

**The toggle and the composer.** Two wrappers connect the popup to the
composer, neither of which the composer package knows about:

1. The panel button in `AnchoredPopupToggleRegion(strategy:, controller:)`, put
   there through `ActionDescriptor.wrap` (a widget the composer builds around
   the rendered button). A mouse over it opens the popup at once; its press is
   never an outside press; and the popup's hover area reaches down to its top
   edge, so place the toggle under the popup (at the composer's end edge, where
   the popup anchors) and the pointer crosses without leaving both.
2. The composer in `AnchoredPopupExemptRegion(strategy:)`: a press inside it
   does not dismiss the popup, so a click back into the input to keep typing
   leaves it open. Every other outside press dismisses at once.

The button's click is the host's: `popup` shown and the window can dock ->
`presentation.dock()`; docked -> `undock()`; shown and cannot dock -> `hide()`;
else `show()`. Give the descriptor `active: true` while docked and keep the one
glyph in every state of a desktop kind.

**Holds.** Anything that must keep the popup open while the pointer is
elsewhere takes `presentation.holdAutoHide()` and releases the hold when it
closes. Search focus is not one. The panel's own menu and variant picker stand
outside its box, and pages and the shell cannot reach the presentation, so the
host forwards them: listen to `shell.autoHideHolds` (a count of the pages'
holds) and keep one presentation hold while it is above zero.

```dart
PanelAutoHideHold? hold;
void onPageHolds() {
  if (shell.autoHideHolds.value > 0) {
    hold ??= presentation.holdAutoHide();
  } else {
    hold?.release();
    hold = null;
  }
}
shell.autoHideHolds.addListener(onPageHolds); // release the hold on dispose
```

### Back

Route the system back press to `presentation.handleBack()`: search closes first,
then the panel. A host that raises the keyboard over an open search field may
hide the keyboard before calling it.

## 6. Accessibility, text and motion

**Reduce motion.** No chrome package reads the platform flag. Map
`MediaQuery.disableAnimationsOf(context)` to `ChromeMotionSpeed.instant` in
`ChromeMotionScope`; every role then runs at zero duration. Also pass your
low-power flag to `GlassQualityScope(liteMode:)` and to the `PlaybackActivity`
(section 8, "Pause layers"), which sets the clock's
`PlaybackPauseLayer.lowPower`. The same flag, as the activity's
`reducedMotion` input, sets `PlaybackPauseLayer.reducedMotion`: reported, and
not stopping playback unless the clock's policy adds the layer.

**Refresh rate (Android).** An idle display drops to a low refresh rate (24
Hz on a current flagship). A touch raises it at once, but an animation no
finger started (the jump to a new message, a panel opening from a key) runs
its first quarter second at the low rate while the system notices the frames.
No package asks the platform for a rate: the host votes the display's top rate
on Flutter's surface (`Surface.setFrameRate`) while tickers ask for frames, and
withdraws the vote a moment after they stop, so an idle display still saves
power. The example's `FrameRateBoost` and `MainActivity.voteFrameRate` do this.

**Text scale.** The shell's search field and bottom bar clamp the platform text
scale at 1.3x (their pill heights are fixed). The composer field and the
strings follow the platform scale; cap it with
`MediaQuery.withClampedTextScaling` above the composer if the island must not
grow past a limit. Catalog section headers are fixed-extent and unscaled on
purpose: the grid's layout reserves one header height, and the viewport paints
the title at that size whatever the platform scale. Nothing is lost for a
reader who needs larger text or a screen reader: every leaf and every header
carries its spoken name in the semantics tree, and the search field scales as
above.

**Strings and directions.** Every user-visible string comes from
`ChromeStrings` (required constructor parameters, so a missing one is a compile
error; run `ChromeStringsSnapshot.of` in a test to catch empty ones). Directional
primitives mirror the layout under a right-to-left `Directionality`; content
(glyphs, stickers, GIFs) is never mirrored.

**Screen readers.** Leaves expose windowed semantics labelled by the
descriptor's spoken name. The shipped emoji sources set none, so a screen
reader reads the glyph itself; a host that wants CLDR spoken names reads them
from the keyword pack (`EmojiKeywordPack`) and puts them on its descriptors.

## 7. Emoji specifics

**Baked glyphs.** On platforms that bake, pass `EmojiPage.atlasHostFactory`: a
function that builds a `GlyphAtlasHost` from the parts only the host has (a
`BakeFrameSource` such as `SchedulerBakeFrameSource(view:)`, the page's
`devicePixelRatio`, `glyphBoxExtent`, `visible`, `opening` and `shown`
listenables, memory pressure, optional `GlyphAtlasPersistence` and glyph probe
observer). Pass `shown` on as `glyphsShown:` and the host's app-wide scrolling
signal as `scrolling:`, so the bake holds while another page is shown and
while any surface scrolls; `pacing:` tunes how many glyphs one bake step
draws ([ADR 022](adr/022-asset-cache-and-media-pipeline.md), *Amendment:
glyph bake holds*). The page plans the atlas from its collections, registers it on the shared
`assets` scope while mounted, and clears it after. Without a factory (the web)
glyphs draw as text: `ContentAssetScope` draws them so without a source.

**Glyph probe.** To hide emoji the system cannot draw, build a
`MissingGlyphProbe`, pass it as `glyphSupport:` to both sources, plan the
atlas over the unfiltered catalogue (`EmojiPage.planner`) so a verdict never
changes the cache key, and bridge the bake to the probe with
`CallbackGlyphBakeObserver`. `emoji_data` and `glyph_atlas` never import
each other, so this composition is the host's. See the `emoji_data` README.

**Paced mount.** A panel that grows into free space mounts its page over a few
frames: pass `deferChrome: true` to `EmojiPage` and `deferSearchField: true` to
`PanelShell` while the panel opens with an animation, and leave both off when
the panel replaces a keyboard already on screen (`KeyboardReplacementStrategy.keyboardIsUp`).

## 8. Message bodies, connectivity and pause layers

### `RichText` and markdown

Bodies stay markdown ([ADR 034](adr/034-rich-text-wire-and-persistence.md)). The
composer produces a `RichText`; the host converts it at two moments with
`RichTextMarkdown` from `package:content_model/markdown.dart`:

- **Send or save an edit:** `RichTextMarkdown.encode(composer.richText)`, after
  detection (next section) and after rewriting every mention the host did not
  resolve in this draft to a `Username`.
- **Load a message into the composer:** `composer.restore(RichTextMarkdown.decode(body))`,
  after stripping detected entities.

Inline content travels as `![alt](document:5368)` (`ContentKey.encoded`
spelling; `unicode:1F44D` is legal, but a host sends a unicode emoji as its
characters, [Emoji-only messages](#emoji-only-messages)); mentions as `[@name](mention:id)`, usernames as
`[@name](username:name)`, hashtags as `[#tag](hashtag:tag)`. `RichText` shares
its name with Flutter's widget: `import 'package:flutter/widgets.dart' hide RichText;`.

The viewport paints inline embeds ([ADR 029](adr/029-host-integration.md)),
spoilers and mentions ([Inline embeds, spoilers and mentions](#inline-embeds-spoilers-and-mentions)).
Neither `RichTextMarkdown` nor the viewport detects bare URLs, names or tags;
detection is a separate host step.

The length budget is a code-point count of `RichText.plain`, not of the
markdown source: set `ComposerSpec.messageLengthLimit` from the server
configuration and let the composer count. A server guard on raw source and its
scheme and mention checks are described in the wire ADR; after every send or
edit, replace the optimistic message with the body the server returns.

### Detection

Detection ([ADR 017](adr/017-body-linkify-host-invoked.md)) turns bare URLs,
emails, `@name` and `#tag` in a `RichText` into link, `Username` and `Hashtag`
entities. It is a pure `content_model` transform,
`EntityDetection.apply(richText, policy)`, that the host calls at four moments
and the viewport never calls:

| Moment | Step |
| ------ | ---- |
| Send | Rewrite unresolved mentions, **convert typed markers** (`TypedMarkdown.apply`, below), **detect**, then encode. The stored body carries the links every other viewer receives. |
| Receive | When you build the message model, decode the body. If it has no link-class entity (link, mention, username, hashtag), detect once and keep the result with the model. A body that has any such entity is trusted and not detected again. Never detect in a build or paint method. |
| Edit | Decode, strip the detected entities back to text (the inverse operation in `content_model`), restore into the composer. Saving detects again, so a stored body round-trips. |
| Link preview | Optional. Listen to the composer text, debounce, detect with `urls` only to pick the URL to preview, and show the result in the composer's header slot. Fetching and caching the preview is yours. |

Policy is yours: a `DetectionPolicy` chooses the families (urls, usernames,
hashtags) and the URL schemes. A host that resolves usernames only on its own
terms leaves `usernames` off and gets plain text for `@name`. Taps arrive as
inline hits (`mention`, `hashtag`, `link`); the hit says whether a mention is a
resolved user or a typed username, and what a tap means is the host's. The
composer does not detect while typing; offer `@` and `#` suggestions through
input queries and insert a real mention or hashtag on pick.

If your server detects on ingest, nothing changes in the client: it already
reconciles with the stored body.

**Typed markers.** A user who types `` `a` ``, ```` ```a``` ````, `**a**`,
`__a__`, `~~a~~` or `||a||` gets code, a code block, bold, italic, strike or a
spoiler. `TypedMarkdown.apply(richText)` is the
same kind of pure, host-invoked transform: call it on send before detection,
so a URL typed inside code stays code. Markers inside code, a code block, a
link, a mention, a username, a hashtag or inline content stay text. Underline
and quote have no typed form.

It reads the markers with no word boundary:
`foo__bar__baz` has an italic `bar`, `2**3 * 4**5` a bold `3 * 4`, and
`a || b || c` hides ` b `. There is no escape either: a user who wants the
characters types them inside code. A host that would rather leave a pair alone
filters on the text before calling it. What the transform made survives
`RichTextMarkdown.encode` and `decode`, so a draft restores as it was sent.

### Inline embeds, spoilers and mentions

What the host wires so a markdown body paints and reports the inline layer
([ADR 029](adr/029-host-integration.md), [ADR 037](adr/037-spoiler-and-mention-inline-styles.md)):

1. **Embeds.** Create one `ContentEmbedResolver(scope: assets)` per chat screen
   and pass it as `ChatMarkdownBody.embedResolver`. Keep the instance: a
   different one disposes and re-resolves every embed of the body. A `document:`
   key the cache cannot produce keeps the best picture stage it reached
   (preview, thumbnail or first frame), else its placeholder; there is no
   failed picture, and an embed in text has no status control, so it shows
   nothing more. A target no resolver knows (a scheme that is not content)
   paints its alt text. Pass the chat's download context
   (`ContentEmbedResolver(downloadContext: ...)`, see *Loading stages*) so its
   embeds download by the conversation's class. Do not filter image spans out of the markdown theme: that hid them
   before the viewport painted embeds.
2. **Embed taps.** Pass `ChatSelectionController(handlesEmbedHits: true)` when
   `ChatEmbedActivated` means something to the host (a pack sheet). Without it
   an embed is only part of the text.
3. **Spoilers.** The facade holds which messages are revealed, so it survives a
   row leaving and re-entering the viewport. Pass `spoilerClock: assets.clock`
   so the dust moves on the cache's frames and pause layers. Markdown the host
   draws outside the viewport (a chat list preview) gets the same motion from
   a `ChatSpoilerDust` over its own `MarkdownSpoilerController` and that clock,
   one per controller, disposed before the controller. A host that
   follows reduce-motion creates the `MarkdownSpoilerController` itself
   (`spoilers:`) and sets `animate` from `SpoilerTokens.particles.tickAt(speed)`;
   the particle colour follows the hidden text, and the engine takes no other.
   While a message selection is live a tap toggles the row and the spoiler
   stays hidden (the facade drives `spoilers.tapReveals`; do not write it). A
   press held past `spoilers.tapTimeout` (500 ms) is a long press and reveals
   nothing; a desktop host with a mouse sets `tapTimeout = null`. A text
   selection over a hidden spoiler leaves it hidden; its copy hands the
   `copyWriter` the `spoiler` style bit, which the host puts on the rich
   clipboard so a paste into the composer is a spoiler again. The plain text
   carries the characters (ADR 037).
4. **Mentions, usernames and hashtags.** Colour them with
   `MarkdownThemeData.mentionColor` (they follow the link colour otherwise).
   Taps are `ChatResolvedMentionActivated` (with the user's `id`) or
   `ChatUsernameMentionActivated` (no id), both a `ChatMentionActivated`,
   and `ChatHashtagActivated`; a link inside a hidden spoiler reveals it and
   reports nothing, and a tap that reveals a spoiler is not an idle message tap
   (`onIdleMessageTap` stays silent for it; the next tap is).

5. **Painters from a theme `builder`.** The body disposes the table and code
   painters it makes. A `MarkdownThemeData.builder` you set makes painters the
   body does not dispose on update unless the theme sets
   `disposeBuiltPainters: true`; set it when the builder returns a new painter
   per call, and leave it off when it keeps one and returns it again. With it
   off, a replaced painter is left to the garbage collector, and the table and
   code painters the body makes in that theme are too.

### Copying selected messages

Copy of a **message selection** is the host's: the viewport hands a host that
sets `copyWriter` the text selection's copy, and gives the host the selected
ids. What the host wires:

1. **The copy key.** The platform's copy shortcut (Cmd+C on macOS and iOS,
   Ctrl+C elsewhere) is a `CopySelectionTextIntent`. The viewport answers it for
   a **text selection** (it binds the key in each body to
   `ChatSelectionController.copyTextSelection`, so the copy goes through
   `copyWriter`, the rich clipboard and `ChatCopied`). For a message selection
   the host binds the intent in an `Actions` above the viewport *and* the
   composer, enabled only while `isSelectionMode`: a focused composer with a
   selection of its own answers first (its action is enabled), and with none
   its action is disabled and the intent reaches the host's.
2. **Focus.** `ChatKeyboardShortcuts` takes the focus when a message selection
   starts, also when the host lets go of its composer's focus in a listener of
   its own. A host without that wrapper must hold the focus somewhere inside
   the `Actions` above, or the key reaches no one.
3. **Format.** Per selection policy: under
   `$Desktop` one message is its text and several are `[time] Name: text` lines
   a newline apart; under
   `$Mobile` messages are a blank line apart with a `Name:` line before the
   first and wherever the sender changes; a single message
   is its text alone in both. The time is the system locale's short date and
   time on desktop, so the host supplies its own formatter. The
   demo's `ChatMessagesCopyFormat` is one implementation; the rich form
   (entities) of each body is kept behind the headers.
4. **Confirmation and selection after the copy.** Per policy, whatever made the
   copy ([ADR 012](adr/012-cross-platform-selection-policies.md#copy-confirmation-and-what-a-copy-leaves-selected-both-strategies)):
   a mobile copy toasts and ends the selection, a desktop copy of text or
   messages is silent and keeps it (only code toasts). The viewport applies this
   to its own copy; after the host's own clipboard write it calls
   `selectionPolicy.applyCopySuccess(clearTextSelection: …, clearMessageSelection: …)`
   and decides the toast from `ChatCopied.origin` or its own call site. The
   demo's `ChatCopyFeedback` is one implementation.

### Emoji-only messages

A message of nothing but emoji is shown without a bubble, large
([ADR 038](adr/036-emoji-only-message-presentation.md)). The viewport lays out
`ChatEmojiBody`; the host decides when:

1. **Classify once**, when the message model is made:
   `EmojiOnlyText.of(RichTextMarkdown.decode(body))` gives the emoji and the
   line breaks between them, or null. The viewport never re-detects, and a body
   is not classified in a build method. Unicode emoji travel as characters, not
   as `unicode:` inline content, which would disqualify the message.
2. **Pick the platform's policy once**, `ChatEmojiPolicy.forPlatform()`
   (`$Android`, `$Ios`, `$Desktop`; web is desktop), and use that one policy for
   the body and for the chrome around it. The three differ almost completely
   (sizes, inset, where the time and the reply sit, what a right-to-left chat
   mirrors), so the platform is a strategy, not a flag.
3. **Weigh the host's facts**: the **large-emoji setting** (on until the user
   turns it off, kept in the `KeyValueStore`), the message having no media (a
   link preview counts as media), and what the policy says: on Android the
   chat's permission gates the feature (stickers allowed in the chat, or the
   user is an admin; `gatesOnStickerPermission`), on desktop an enlarged run
   holds at most three regular emoji (`admits`; more is an ordinary bubble). Fold
   them into one decision and listen to it, so the setting applies while a chat
   is open.
4. **Mount `ChatEmojiBody`** instead of the bubble with:
   - `embedFactory: (content, preset) => ContentEmbed(scope: assets, content:
     content, preset: preset)`, stable for the screen. It is not an
     `InlineEmbedResolver`: the body sizes by count with presets of its own;
   - `sticker`: for a lone emoji, the document it is shown as, from the host's
     own `unicode` to `document` map (an animated-emoji pack's) or the custom
     emoji's own document; none gives the text layout;
   - `media` and `mediaSizes`: for a message that is one sticker or GIF of its
     own, what it is (`ChatMediaItem`: the kind and the source size the host's
     descriptor holds, null when unknown) and the host's
     `ChatMediaSizePolicy`, one per platform family, which answers the art's
     size from the screen and the chat's width and caps the decode. Without
     them the document is drawn as a lone emoji's sticker. Pass the same pair to
     `geometryFor`;
   - `playback` (`ChatStickerPlayback`): how the sticker plays, from the asset
     kind and the user's animation settings. Null is the default (a
     lone unicode emoji plays once and rests on the first frame, a custom emoji
     loops). The body reads no setting;
   - `playLedger` (`ChatStickerPlayLedger`): the played-once memory, **per open
     chat** (not in the cache or the body, not persisted). The body asks it
     when it mounts, keeps the answer for that mount and records the play when
     the animation is playing, so a recycled row mounts again and rests. A
     tap replays through the body;
   - `isActive`: the one visibility input, row visibility combined with app
     lifecycle, route focus and the power policy;
   - `tapPolicy`: only to change the replay tap slop (zero: a tap must land on
     the drawn sticker) or the mobile long press;
   - `policy`: the one picked above;
   - `hasHeader` when a reply or forward header is shown with the text layout:
     the text then wraps by the policy's rule (Android 65 % of the parent width,
     iOS 45 pt less, desktop unchanged);
   - `parentWidth` when the chat is not the whole window (the width that share is
     of; the viewport's by default);
   - `bottomReserve`: the strip the chrome needs under the items.
5. **Place the chrome** from the body's geometry, per platform. Ask
   `ChatEmojiBody.geometryFor` (the same code the body lays out with, so a host
   places chrome before the body is built) for the box, the text rectangle and
   its trailing edge, the last line, the sticker's art rectangle (inside the
   policy's inset: none on Android and desktop, 10 pt on iOS) and the reserved
   strip. The pill, header and reactions then go where the platform puts them:

   | | Android | iOS | Desktop |
   | --- | --- | --- | --- |
   | Time | always; a strip under the text (3 dp gap, 17 dp pill, 3 dp), over the sticker's bottom | always; 4 pt inside the frame's end and bottom | beside the content (incoming) or under or over it (outgoing); while the pointer is on the message's row, last own, sending, failed; an outgoing large emoji always |
   | Pill | 17 dp, radius 12, 6 dp padding, 12 dp text | fully rounded, 11 pt | radius about 6, 8 x 2 padding, 13 px |
   | Ticks and edited | 12 dp checks 4.8 dp apart, clock, error; `edited 09:05` is one string | 11 x 9 pt vector checks 6 pt apart; one string | Android's glyphs; one string |
   | Reply | above the text, beside the sticker | beside both, at the screen edge away from the message | beside when it fits, else above |
   | RTL | no mirror | no mirror | mirrors wholly |
   | Selection | the viewport's row tint | checkbox only | glyphs recoloured |

   The service colour behind pill and headers is derived from the chat's
   wallpaper, a **host input** (its average colour; none gives a documented
   default). The example's `EmojiChrome` is a working, tested implementation; it
   is host code, not a package, and its divergences are the table in the ADR.
6. **Do not trim on send** a draft that is emoji-only (`EmojiOnlyText.of` over
   the text once unicode inline content is dropped to characters): the blank
   lines and spaces around the emoji are the sender's arrangement.
7. **Taps** are `ChatEmbedActivated` for a custom emoji and `ChatStickerActivated`
   for the lone sticker; what they mean is the host's (an interaction, or the
   pack sheet of the content's pack, section 4).

#### Sticker interaction seams

A tap on the sticker is a replay (the body's, never rewinding a running pass)
and an interaction (the host's). The viewport ships the seams, not the effect:

- **The event**: `ChatStickerActivated` carries the emoji (`content`,
  `isCustomEmoji`), the message id, the drawn `stickerRect` in global
  coordinates and `tapTime` on the facade's injected `monotonicClock`, for every
  tap on a hit, playing or not. A long press is told too and carries no effect.
  Whether the message is the user's, the chat kind and the gates (a private
  chat, not Saved Messages, not secret, sent) are the host's facts.
- **Where to draw**: `ChatSelectionController.stickerRectOf(messageId)` is the
  live rectangle, null for a row that shows no sticker; read it while the
  effect plays, since the row scrolls. The effect is three times the sticker
  and crosses neighbouring rows, so the host draws it above the list.
- **A peer's interaction**: `playRemoteInteraction(messageId)` restarts the
  sticker and returns the rectangle, or null (not mounted, scrolled out,
  inactive) so the host drops it and sends no acknowledgement.
- **Batching and the wire** are the host's: a debounce after the last tap
  (500 ms) bounded by a window from the first (1.0 s), offsets in seconds from
  the first tap, a random effect index from an injected source, and the JSON
  `{"v":1,"a":[{"i":n,"t":seconds}]}` carried with the emoji and message id.
  Keep the window at 1.0 s so every offset is within `[0, 1]` and increasing,
  which the strictest receiving client requires. `chat_ui`'s
  `EmojiInteractionBatcher` does this over an `EmojiInteractionSink`; the
  example's sink sends nothing and says the effects are not built.

Surfaces that share one cache entry (the same content at the same size) share
one playback and replay together; two identical emoji-only messages visible at
once play in step.

### Drafts

A draft is markdown in the wire's dialect, kept in the host's
`KeyValueStore`:

- **Key:** derived from the chat id, with the id of the message being edited
  stored beside it when an edit is in progress.
- **Write:** debounced on composer change, from
  `RichTextMarkdown.encode(composer.richText)` (no detection: a draft is what
  the user typed).
- **Restore:** when the chat opens, `composer.restore(RichTextMarkdown.decode(draft))`;
  restore into edit mode when an edited message id is stored.
- **Clear:** on send, and when an edit is cancelled or saved.

Do not store `RichText.toJson` as a draft; it is the rich clipboard's payload.
A later server draft sync carries the same string.

### Outgoing messages

A host that sends adds `chat_outbox` ([ADR 048](adr/048-outgoing-messages.md);
the package README has every duty). In order:

1. Open one `Transfers` (mpx's engine) with its journal in a folder that
   survives restarts, and wrap it with `OutboxTransfers.of`. The system
   envelope's strings, `Info.plist` entries, Android permissions and the Play
   declaration are `mpx_transfer`'s. On Android 13 and later the envelope's
   notification shows only once the host asked for the notification
   permission (`TransferEnvelope.requestNotificationAccess`); nothing asks
   by itself. The example asks when its first screen shows and, after a
   refusal, explains and waits 1, 3, 7, then 30 days (`NotificationPrompt`
   over a `NotificationAccessPort`: the same permission covers the message
   notifications; iOS and macOS ask once, a browser only from a click).
2. Make one `ChatOutbox<M>` with the host's `OutgoingPayloadCodec<M>`, its
   item resolver, the chat's id strategy (`SequentialServerIds` or
   `LocalIds`; only `LocalIds` keeps a failed message in place for good, and
   then pass `positions: OutgoingPositionStore(keyValueStore)` so it stays
   there across a restart) and row builder, and the chat's capabilities. Register the
   `OutgoingMessageSender` once with `registerSender`.
3. Per chat: set `identityOf` on the chat's `ChatDataSource` (it answers a
   provisional row's client message id), `await pendingFor(chatId)` before
   the chat's first send of the run, hand incoming messages to
   `idStrategy(chatId).incoming`, skip a server echo that `byClientMessageId`
   holds, hand fetched history it holds to `settleFromHistory`, give the
   chat its own denial feedback (`feedbackOf`), and fold
   `sendInFlight(chatId)` into the capabilities' `slowMode.pending`.
4. In the chat's rows: settle a published row in `onSent` (required, and in
   the call; a row that left the tail is placed at the server's id), follow
   `onCancelled` and `onItemDropped`, draw the time pill and the error badge
   (the mark `DeliveryMark.of` gives, the same for every kind of message)
   from `onStatusChanged`, animate a fresh row with `appearanceOf` (on the
   web with the policy the live width and input class pick), close an
   open message menu through `ChatDataSource.rowPresence`, and wire
   `MessageMediaState(sendOrigin: outbox.takeSendOrigin)`. Put a
   `SendFlightScope` around the list and give it the policy's `follow` as its
   `selfInsertFollow`.

The outbox keeps no store, so its lifetime is the app's; the jobs run on in
the engine after `dispose()`. A chat's data source outlives its screen while a
publish can still settle a row.

An edit may bring media (`ChatEdits.edit(items: ...)`, from `outbox.edits`):
the edit's own job prepares and uploads it. The edit's codec then carries the
message's whole media, so a revert is exact; the server applies text and media
in one call, idempotent by the request's id; and files go only once `onLetGo`
says so. Ask the edit policy and `acceptsEditItem` first.

The entries are the host's: the strip's buttons (`ComposerHeader.edit`), the
viewer's (`ChatViewerChrome.actionsFor(onEdit:)`), a picker held to one item
(`AttachLimits.singleSelect`) and what is pasted or dropped while a message is
edited (`DropZonePolicy.edit`; several files at once are the host's to refuse). Ask `MessageEditPolicy` as each shows and again at Done; hold the
message's file from the entry until its job has ended; keep the attach draft of
an ordinary send out of it. On a desktop give the strip a
`ComposerEditBarStyle` and the picture, and let the editor's Done open the
confirm box with the result (`isReplacing`): its Save makes the edit, and
`saveDenial` says there why it cannot. "Send as new" is a send, so it asks `sending` and
slow mode, not `editing`.

### Files dragged to a chat

One `PlatformIntake.dropSource(directory:)` per region (the chat, each chat
list): pictures without a file are written into `directory`, so give the attach
work folder, whose sweep deletes them. Over a chat list wrap the rows in
`AttachDropTargets`; open the chat at `onRelease` and hand it the files of
`onDrop` when it can show its confirm box, as a promised file may come seconds
later. Tell every `onRefused`, on the surface on top: once a drop has opened the
chat, in the chat. The web preset takes no drops on rows, as a browser tells its
drags to the whole page.

### Editing picked photos and videos

A host whose attach sheet edits media ([ADR 060](adr/060-media-editor-wiring.md))
depends on `mpx_editor` itself, or its shaders are not bundled, and wires:

1. **A folder that outlives the app**, holding nothing else, as mpx's
   `EditFiles.directory`. One `AttachEditFiles` over it for the app; its `sent`
   answers every file a publish job or a message still reads, and throws when
   it cannot tell.
2. **The pictures**: `EditedFetcher(files)` in the pipeline's fetcher chain,
   for the keys `EditedFetcher.handles` accepts.
3. **The preparation**: `AttachPreparation.withPreparer(edits: files)`, for
   the attach host and for the publish jobs alike.
4. **An outgoing row** reads `AttachItem.derived.localKey` before the item's
   source, the `effective*` getters, and `AttachPreparation.fileNameOf`.
5. **Each open of the picker**: read the `AttachDraftSession` with `remake`
   (`AttachSentEdits.makeOf`) and `onEditsLost`, restore the selection, make
   the `AttachEditor`, then `follow`. Its `skin` has labels in your language
   over `EditorLook.forEnvironment`, which picks the platform's form (no skin:
   the editor picks it itself); your stickers go through `slots.pickEntity` and
   `entityPicture`, the lost count through `lostEdits`, which the picker tells.
   After the close `discard`, or, once every message is journaled, `handOver`;
   then dispose the editor.
6. **At start**, `AttachEditFiles.sweep` with the files of every chat's draft.
   A key-value store lists no keys: keep the chats that have drafts yourself.
7. **Videos**, optionally: `AttachEditor(video: AttachVideoEditing(...))` over
   the pool the viewer plays on, its sources wrapped by
   `AttachVideoFiles.route`, and a transcoder's `probe`. A publish job applies
   the edit: give the engine an `AttachMediaPreparation` and send every item
   that is not among `AttachOutcome$Send.prepared` with
   `AttachPreparation.inputOf` and `intentOf`. Until the job is done the row
   shows `derived.thumbnailKey`; its content is the file the job made, never
   the source. `sent` names every file of a job, not only the cover.
   `allowsCover` says whether this chat takes covers.
   With `excerpts` (mpx's `CaptureVideoExcerpts` on the same transcoder, in a
   folder of the cache; Android, iOS and macOS) a chosen quality is shown.
   Sweep that folder at start: `AttachWorkFiles(folder).sweep()`.
   The folder the preparation writes to is swept the same way, with every path
   a draft (`AttachDraftStore.pathsOf`), a job or a message names; fail when one
   cannot be read, and nothing is deleted. Give both the moment before the
   transfer engine opened as `startedAt`.
8. **A photo's file that goes missing**: one `AttachSentEdits` for the app.
   `keep` each edited item as its message goes in, `drop` its files once its job
   is over, add `filesOf` to what `sent` answers while it runs, and give `make`
   to the preparation as `remakeEdited`. On a retry of a lost source call `make`
   first; only for `lost` ask for another photo, saying that the edit is gone,
   and put it in place with `replace`.
9. **Content that moves**: `entityPicture` answers `HostPicture.animated` for
   it, drawn by renderers of the editor's own: the chat's playback drops frames
   that come late, an export needs each. Count the pictures given out and end
   the renderers when the last one is back, which may be after the editor
   (`AttachEditor.onDisposed`). A photo it lies over goes as a muted video, an
   animation in every rule; in the outgoing row it is a video in the form of a
   GIF (`AttachEditResults.isMadeAsVideo`).
10. **The emoji of a text**: your panel as `EditSlots.textPanel`, one for each
    editor, over the same keyboard replacement as under the composer
    (`KeyboardPanelDock` with the text as its field).

The confirm box of a desktop or the web draws what was picked through the same
pipeline: one `IntakeItems` for the app, its `route` in the fetcher chain and
itself in every `ConfirmBoxController`.
Give the controller `readFacts` (`AttachFactsReader(probe: transcoder.probe).read`):
files come without a size or a length, and with it no picture moves as the box
opens and a video shows how long it is.

#### On a desktop: what a host changes, and where

| To change | Where |
| --- | --- |
| The drop cards | `DropZoneStyle`, and which zones there are in `DropZonePolicy` |
| The send box: sizes, motion | `ConfirmBoxStyle.$Desktop.copyWith(...)` from your `AttachSheetPolicy.confirmBox`, part by part (`single`, `group`, `pill`, `field`, `buttons`, `edit`, ...) |
| Its colours | `ConfirmBoxStyle.colors`, over `ConfirmBoxColors.desktop` |
| The footer as an island, an album in your own layout, particles on a spoiler | `ConfirmBoxStyle.footer`, `ConfirmBoxSlots.groupLayout`, `ConfirmBoxSlots.spoiler` |
| The list scrolling under a held picture | `ConfirmBoxGroupStyle.scrollEdge`, `scrollSpeed` (0 is off) |
| The strip of an edited message | `ComposerEditBarStyle` |
| The editor's window: bars, signs, colours | `EditorLook.$Desktop.copyWith(tokens: ...)` in the skin |
| Its keys, menus and behaviour | `EditPolicy.$Desktop.copyWith(...)` |
| Another button beside Done | `EditorEndSlot` |
| Pasting a picture into the editor | `EditSlots.paste`: read your clipboard, answer `EntityPick.photo` |
| Your stickers beside their button | `EditSlots.pickEntity`: `request.anchor` is the button on the screen; null, open a sheet |

Not there: keys held during a drop that change how the files go; more than one
sticker or text selected at once in the editor; folders and several files sent
as one archive; the caption above the picture; the editing of videos on Windows
and Linux, where mpx has neither a player nor an encoder (`mpx_player` and
`mpx_capture` have Android, iOS and macOS): `VideoEditPolicy.forEnvironment` is
null there, a video opens no editor and goes as it is.

A picture edited for the app itself (a profile picture, a wallpaper, a sticker)
goes through `MediaEditor.open` with its `EditScenario`. Give it a hold of the
same folder (`AttachEditFiles.hold`), store the result's `stillFile` in a record
of yours, dispose the hold after that, and let `sent` answer the record's files
too. As a wallpaper it is a `ChatWallpaper.picture`, whose image
`ChatWallpaperPictures` holds. A sticker that moves needs an
`animationEncoder`: read `EditResult.kind`, keep `animationFile` beside the
still, which is its thumbnail, and show `EditResult.motionLoss` yourself, as the
editor is closed by then.

### Saving media

A host that saves photos, videos, GIFs and files to the device adds mpx's
`mpx_library` (`MediaSaver`; its README lists every declaration per
platform). In order:

1. Make one `PlatformMediaSaver(transfers: ...)` in the composition root, with
   the `TrackedTransfers` of the host's transfer engine, so content that is not
   downloaded yet is fetched first. Without it every `saveContent` item fails
   `unavailable`. A test passes a `FakeMediaSaver`.
2. Declare what the platforms need: the write permission with
   `maxSdkVersion="28"` on Android; on iOS and macOS the add-only usage string
   and the `MPX_LIBRARY_SAVE` Swift condition (without it the gallery
   destination is unavailable); the sandbox entitlements on macOS (Photos,
   Downloads and, for the save panel, user-selected files); on iOS
   `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` to show
   Downloads in Files (without both it goes to the export picker). Nothing on
   Windows, Linux and the web.
3. Name the Downloads sub-folder, and choose one entry per item kind and
   platform: the destination and its label. A named gallery album needs read
   and write access on Apple, so pass none there.
4. Offer an entry from the item the menu request points at (a `MediaHitPart`,
   also for an item inside a link preview card; a card's own area offers
   none). Build a `SaveRequest` (key, file name, MIME type and kind) from
   the item and its descriptor: the saver guesses nothing. The saved copy is
   dated by the save, so the gallery lists it with the newest items. A batch
   (an album, a selection) is one job.
   The user's own items are not in the engine's cache: lend them to the saver
   from the file each one went out as (`PublishItemSnapshot.sent`, kept past
   its job), then from its source. The source is the original pick, with its
   capture date in its EXIF or its creation time, which the gallery reads: a
   copy of it lands beside the original. A save asked while the item is still
   being prepared waits for the prepared file.
5. Check protection before offering an entry and again when the save starts,
   with `protection.forMessage(messageProtected: ...)`; the saver knows no
   rights. Refresh the entries when protection changes, and report a save
   that is attempted anyway through `onDenied(CapabilityAction.save, reason)`.
6. Guard the entry against a burst of taps: the same items to the same
   destination within a short window start one job.
7. Show the feedback. `SaveJob` reports progress and a result per item; the
   dialog and bulletins are the host's. The default: a progress dialog with
   cancel when a job runs past 250 ms, a "saved to" bulletin per destination,
   kind and count, a failure bulletin with the reason, none on cancel, and
   nothing for a save through the system dialog.

The `save` diagnostics events of the chat (`ChatDiagnostics`) and mpx's
(`MpxDiagnostics`, joined by the job's id) are listed in
[ADR 050](adr/050-diagnostics-events.md) and the `mpx_library` README.

### Connectivity

The cache never touches the network. When the connection returns, call
`assets.connectivityRestored()` from your connectivity listener: attempts that
failed for a transient reason are retried for entries still attached, when
auto-download allows them (a download the user cancelled waits for a tap). A
failure keeps the picture; a surface with a status control shows download, and
a tap on it is the retry. A host
with no fetcher (unicode glyphs only) has nothing to retry.

### Pause layers

Create one `PlaybackActivity` per asset cache scope and dispose it with the
shell. It is the one seam through which the app's state reaches the clock the
chat's animated emoji, the panel, the spoiler dust and the covers of hidden
media all share; no widget takes a pause flag of its own.

```dart
final lifecycle = WidgetsPlaybackLifecycleSource();   // the platform's state
final activity = PlaybackActivity(
  clock: assets.clock,
  lifecycle: lifecycle,
  lowPower: lowPower,           // your ValueListenable<bool>, or null
  reducedMotion: reducedMotion, // your ValueListenable<bool>, or null
);
// A dialog, a sheet or a full-screen route over the chat:
final hold = activity.holdOverlay();   // ... hold.release() when it closes
```

| Input | Layer | Notes |
| --- | --- | --- |
| Lifecycle `inactive` | `appInactive` on desktop and the web | Window or app lost focus: another app took it (macOS, Windows, Linux) or a blurred tab (web); pauses at once, and `PlaybackActivityPolicy` adds a grace if you want one. On Android and iOS it is a call or system sheet over the visible app (the notification shade) and pauses nothing by default; `PlaybackActivityPolicy.pausesOnFocusLoss` chooses otherwise |
| Lifecycle `hidden`, `paused`, `detached` | `appInactive` and `surfaceHidden` | Minimised, hidden, on another desktop; on macOS also fully covered. The framework stops frames itself on these; the layers also freeze the clock's `now` |
| `lowPower` | `lowPower` | **Yours to detect.** The SDK reports no battery state. Desktop turns everything off on macOS Low Power Mode (or a critical thermal state, or a low charge on battery), Windows Battery Saver and the Linux power-saver profile, with a user override. `battery_plus` documents `isInBatterySaveMode` for Android, iOS, macOS and Windows (no Linux); no package here depends on it |
| `reducedMotion` | `reducedMotion` | Not in the default pausing set. The engine reports `PlatformDispatcher.accessibilityFeatures.disableAnimations` on Linux and the phones; on macOS and Windows it reports nothing at this Flutter revision, so a host that wants the setting reads it over a platform channel and feeds the same notifier. Chrome motion and the spoiler stillness follow `MediaQuery.disableAnimations` regardless. Add the layer to `PlaybackPolicy.pausingLayers` to stop playback on it |
| `holdOverlay()` | `overlayShown` | One hold per overlay; the layer stays set until every hold is released. Flutter's `TickerMode` does not reach a non-opaque route, so a dialog leaves the chat animating unless you hold. The example does it from a `NavigatorObserver` for every modal route above the first |

What an unknown lifecycle state does: nothing (a `null` state, or a first
`detached`, pauses nothing). `routeMoving` and `fastScroll` stay yours: set them
directly with `assets.clock.setPaused(layer, paused: ...)`; `dispose` on the
activity clears only the five layers it owns.

Resuming continues; it never rewinds and never jumps to the live position. The
clock's `now` stands still while paused and jumps once on the first frame
after; the frame-sequence paintable shows its next frame at once and restarts
its timing, a pass is never ended early, and the spoiler dust cuts the pause
out of the time it is told. A custom `AssetPaintable` that derives its frame
from the time alone must do the same. Revealed spoilers are not touched by any
pause.

Not replicated from the desktop policy ([ADR 022](adr/022-asset-cache-and-media-pipeline.md),
amendment *pause policies*): the six-level reason hierarchy (an open emoji panel
does not pause the chat behind it; feed `ChatEmojiBody.isActive` per row if you
want that), the round-video exemption, the per-feature power flags, and the
re-hide of spoilers on a jump within a chat. Real-desktop focus behaviour is
covered by tests that drive fake lifecycle sources; it has not been run on a
desktop.

## 9. Ownership and lifetime

| Object | Created by | Lifetime | Disposed by |
| --- | --- | --- | --- |
| `KeyValueStore` adapter, stores, fetcher, decoders, resolver | Host | App or account | Host |
| `AssetCacheScope` | Host | App-wide | Host (scopes and `AssetCacheProvider` never dispose it) |
| `PlaybackClock` handed to the scope, the Lottie engine, its page memory and frame scheduler | Host | App | Host (scope and pipeline first, then scheduler, engine, memory, clock) |
| `PlaybackActivity` and its lifecycle source; the `lowPower` and `reducedMotion` notifiers it follows | Host | App | Host (dispose the activity first: it clears the layers it set) |
| `routeMoving` / `fastScroll` layers, connectivity signal | Host, fed into the cache | App | Host |
| Emoji and other data sources | Host | Account | Host |
| `ChromeThemeScope`, strings, motion, glass quality | Host | App, plus nested per-chat scopes | Host |
| `GlassSourceScope` | Chat screen | Chat screen | Chat screen |
| `ComposerController` (and the focus node, scroll controller and text controller it was handed) | Chat screen | Chat screen | Chat screen |
| `PanelShellController`, `PanelPresentationController`, the strategies, `ImeInput` | Chat screen | Chat screen | Chat screen |
| Page controllers (catalogue offset, atlas host) | The shell's registry | Chat screen | The shell controller |
| `Transfers`, `OutboxTransfers`, `ChatOutbox`, the sender and payload codec | Host | App | Host (the outbox first; its jobs run on in the engine) |
| A chat's `ChatDataSource` while it can hold outgoing rows | Host | App, or until the chat's jobs settle | Host |
| `ComposerSpec`, the page list | Host, rebuilt from chat state | Chat screen | Host |
| Panel event handler (a subscription to the shell's `events`), inset aggregation | Host | Chat screen | Host (cancel the subscription) |
| `Listenable.onError` | Host | App | Never reset |

The creator disposes. A package never disposes what it was handed; where a
class creates a part itself (the composer's default focus node, the shell's
default registry) its dartdoc says so.

## 10. What changes for a sticker, GIF or custom emoji host

Everything above stays. Add:

1. **Fetcher and decoders.** A `ContentFetcher` that owns network, file refs and
   the disk tier, and one `Decoder` per `MediaForm` it shows (still, vector
   animation, video), registered in a `DecoderRegistry`. Build
   `AssetPipeline(fetcher:, decoders:, resolver:)` and pass it as the scope's
   `producer:`. Run the `AssetFetcherContract.run` and `DecoderContract.run`
   suites against your adapters.
2. **Sources.** A `CollectionSource` (sets, trending, recents) and a
   `SearchSource` for each kind. Failure is a state on the collection, never an
   exception. Hand descriptors over eagerly where known (`pipeline.know`).
3. **A page.** `CatalogPage` with a `CatalogPagePolicy` subclass: layout
   (`SectionLayout.grid(spanCount:, cellAspect:)`), what a tap picks, long-press
   preview, header actions, a top strip. The shell gets one more `PanelPage`
   with its `PanelTab` (a `ChromeIconId`, and a `PanelStrings.tabLabel` answer).
4. **Events.** Handle `ContentPicked` for the new `SemanticKind` (send a
   sticker, insert a GIF) and record it under its own kind.
5. **Presets.** `AssetPresets` for stickers in the panel and inline content;
   animated content gets the shared playback clock and its pause layers.
6. **Connectivity.** Wire `connectivityRestored()`.

The atlas stays an emoji concern: stickers and GIFs bind through the cache's
fetch and decode path and never touch it.

### The stickers and GIF pages

`panel_pages` ships both: `StickersPage` (a strip of packs over a catalogue of
stickers) and `GifPage` (the clips in justified rows). A host registers each as
a `PanelPage` (ids and tab icons of its choosing) and gives each one
`CollectionSource`:

- the **personal lists first**, loaded from the start (a collection a page
  hides is never asked to load, so a list that is hidden while it loads would
  stay hidden): on the stickers page the favourite stickers as
  `CollectionId.faved` and then the recent stickers as `CollectionId.recent`
  (a favourite is listed once, among the favourites, and 20
  recents), on the GIF page the saved GIFs as `CollectionId.recent`; all of
  them the content library's lists (ADR 044). Then the packs as
  `CollectionId.set`, each with a title and a cover (`CollectionMetadata.cover`
  or its first item) for the strip;
- descriptors that carry the content's kind (`sticker` or `gif`) and its
  proportions (`ContentDescriptor.size`; the GIF page justifies rows by them).

A tap is a `ContentPicked` with the content's own kind and recents kind, so the
host's one handler sends it: **the panel stays open and the composer keeps its
text**, as `onStickerSelected` and `onGifSelected` leave
them, the sent item goes first in the content library (a sticker by
`LibraryEdit.addRecentSticker`, a GIF by `LibraryEdit.saveGif`, wherever it
was found, search too; shown on the next open through a deferred view of the
library's lists so the list does not move under the finger), and the message goes out through the host's own send path (the
chat also scrolls to it, `onMessageSend`; that is the
chat's, not the panel's). The sticker page's clear button on the recents header is a `ClearRecentsRequested` the host
confirms.

**Search, failure and attribution (GIF page).** Give `GifPage` a `searchSource`
(a `SearchSource`) and declare `PageCapabilities(search: true)` on its
`PanelPage`: the page follows the shell's search, debounces it, lists the
results in place of the collections and pages them. A collection or search
that failed shows `PanelStrings.gifsFailed` with `retryAction` (a failed
collection is retried by `CollectionSource.load`); a search that found nothing
shows `gifsEmpty`. `attribution` is a line the page heads its list with, for a
provider whose terms ask for one. Content that is fetched rather than bundled
reaches the pipeline through a `ContentFetcher` and a `ContentResolver` of the
host's (the demo host's Giphy and local-corpus ones sit in front of the ones
of the account's server and hand on any key that is not theirs), and a message that
references it carries the key (`![alt](document:<id>)`), so the resolver must
be able to describe it again after a restart.

A sent sticker or GIF has no text to edit. Every way into edit mode (the
message menu, the selection bar, a shortcut, a restored draft) asks one rule by
what the message is, so none can forget it (`MessageEditability` in the
demo host).

## 11. Verifying your host

- `scripts/check` is the gate this repo runs; a host app runs `dart analyze`
  and its own tests.
- Use the fakes (`content_model/testing.dart`, `panel_shell/testing.dart`,
  `panel_presentation/testing.dart`, `content_assets/testing.dart`, `mpx_core/testing.dart`) in host
  tests; production code never imports a `testing.dart`.
- For each seam you implement, run the matching `run...Contract` suite from the
  package that defines the seam.
- Device-only checks (keyboard hand-off frame budget, glass fallback matrix,
  bake cost) are in [qa-keyboard-handoff](panel-presentation/qa-keyboard-handoff.md),
  [glass-device-checklist](chrome/glass-device-checklist.md) and
  [qa-glyph-cache](panel-catalog/qa-glyph-cache.md); none has a measured result
  yet.

## 12. Migrating a host from a pre-ADR 020 pin

A host that pins a commit from before the package split ([ADR 020](adr/020-package-topology.md):
one chrome package plus the root package) usually also vendors a markdown
renderer, a markdown text editor and a forked editable. Move in four steps, each
shippable alone. Do not combine them: the riskiest round trip (lists in stored
text) must not ride with the chat send path.

| Step | Lands | Gate |
| ---- | ----- | ---- |
| 0. Chrome | The host moves off the old chrome package onto the packages of sections 1 to 11 (composition root, scopes, composer spec, panel presentation, theme tokens). The composer renders its stock field and sends plain text. | The chat renders and sends |
| 1. Dependencies | The markdown engine comes from its fork by git ref ([ADR 035](adr/035-markdown-engine-fork.md)); the vendored renderer is deleted. The vendored markdown editor and the forked editable are frozen into one legacy package of the host's own, because a form field still uses them. The composer, `composer_editable` and `content_model` come by git ref. No `dependency_overrides` outside this repository's workspace root. | Analyze is clean; existing markdown renders unchanged (goldens) |
| 2. Chat rich text | The chat composer runs on `ComposerTextController`. Send is detect then encode; edit-load is decode, strip detected entities, restore; the budget counts plain code points ([ADR 034](adr/034-rich-text-wire-and-persistence.md)); every raw-length cut on the send and edit paths and the host's bare-URL rewrite helper are deleted; bodies decode their links and entity-less bodies get the receive-time fallback ([Detection](#detection)); the selection menu is on; drafts, if adopted, are markdown in the `KeyValueStore`. | Send round trip; edit-load (stored `[url](url)` decodes, strips and re-detects to the same body); receive fallback on a stored bare-URL body; length (the budget sends with heavy formatting, one over is refused, nothing truncates) |
| 3. Form fields | A form field that formats text moves to `ComposerTextController(lists: true)` with the selection menu; its limit counts plain code points; the legacy package is deleted. Stored text in the old editor's dialect is repaired on edit-load by a client-side, idempotent step run before `decode` (it splits styles that cross line breaks, re-pairs overlapping-style sequences, drops marks the dialect has no spelling for); the repaired string is stored on the next save, and rows nobody edits keep their bytes. Remove the repair one release later. | Round trip over every shape the old encoder stored, lists and repair cases included; a device row for the menu and handles |

Steps 2 and 3 are independent. Doing step 2 first lets a server contract change
([ADR 034](adr/034-rich-text-wire-and-persistence.md)) ship with it.

Decisions a migrating host makes once:

- **Custom emoji by configuration.** A host with no custom emoji registers no
  `document` resolver and offers no custom emoji page. A `document:` key can then
  arrive only from foreign HTML, which the rich clipboard's trust rule strips
  ([ADR 032](adr/032-rich-clipboard.md)), and an escaped key paints its alt text.
- **No rewrite of stored chat bodies.** The receive-time fallback is the
  migration; bodies with raw URLs and bodies with edited `[url](url)` links both
  decode.
- **Copy in non-chat surfaces.** Selection hosts built on the markdown engine
  alone get its default copy formatter, which writes the codec's dialect back;
  they change nothing.

## 13. Host map

The app under `example/` is the working host. It registers the emoji page, the
stickers page and the GIF page, and does not use the hover-open toggle region.
A name with no folder is in the folder named before it.

| Step | File |
| --- | --- |
| Process start: the log, the guarded zone, the binding, the failure screen | `example/lib/bootstrap.dart`, `example/lib/src/feature/initialization/data/app_binding.dart`, `example/lib/src/feature/initialization/widget/app_error.dart` |
| Initialization: `$initializeApp`, the steps timed, the transient context, the environment a test replaces, the controller observer | `example/lib/src/feature/initialization/data/` (`initialization.dart`, `initialization_context.dart`, `initialization_environment.dart`, `initialization_metrics.dart`, `controller_observer.dart`) |
| Composition root, disposal: the container, the steps in order, the teardowns freed in reverse | `example/lib/src/feature/initialization/model/dependencies.dart`, `example/lib/src/feature/initialization/data/initialize_dependencies.dart`, `example/lib/src/common/util/teardown_stack.dart` |
| The backend: the bundle of seams one server answers (session, update log, presence, history, senders, account commands, notification settings, push, uploads, link, the chats, the mention directory, the reactions, the packs with their files), the in-process server's and Supabase's; one is built in the step "Connect the backend" and nothing else reads the choice | `example/lib/src/backend/backend.dart`, `example/lib/src/backend/account_commands.dart`, `example/lib/src/backend/fake/` (`AccountBackend$Fake`), `example/lib/src/backend/supabase/account_backend_supabase.dart` |
| Step helpers, one per owner: the stores; the diagnostics journal; the bytes store, decoders, auto-download, asset cache and glyph probe; the asset pipeline, the device library and its route; the outbox and its engine; the connection status, account sync and presence; the notifications; the emoji sources, the corpus, Giphy and the panel's page sources | `example/lib/src/feature/app/data/app_stores.dart`, `example/lib/src/feature/diagnostics/data/diagnostics_composition.dart`, `example/lib/src/feature/media_stack/data/media_stack_composition.dart`, `media_pipeline_composition.dart`, `example/lib/src/feature/outbox/data/outbox_composition.dart`, `example/lib/src/feature/account/data/account_composition.dart`, `example/lib/src/feature/notifications/data/notifications_composition.dart`, `example/lib/src/feature/packs/data/packs_composition.dart` |
| Video decoder probe and start (VM and web forks) | `example/lib/src/feature/media_stack/data/video_playback.dart`, `example/lib/src/feature/media_stack/platform/` (`video_playback.dart`, `video_playback_vm.dart`, `video_playback_js.dart`) |
| Lottie decoder probe and start, the frame cache and its folder (VM and web forks) | `example/lib/src/feature/media_stack/data/lottie_playback.dart`, `example/lib/src/feature/media_stack/platform/` (`lottie_playback.dart`, `lottie_playback_vm.dart`, `lottie_playback_js.dart`), `example/lib/src/common/platform/` (`cache_directory.dart`, `cache_directory_vm.dart`, `cache_directory_js.dart`) |
| The account's packs: the server's seams, the app's requests with their loading and failed states, the copy kept on the device, what is known of a key, the files downloaded by range into the bytes store, the demo packs the in-process server starts with | `example/lib/src/backend/account_library.dart`, `example/lib/src/feature/packs/data/` (`account_packs.dart`, `held_content.dart`, `known_content.dart`, `library_files.dart`), `example/lib/src/backend/fake/fixtures/bundled_packs.dart` |
| `Listenable.onError` policy, installed at boot | `example/lib/src/feature/initialization/data/listener_errors.dart`, `example/lib/src/feature/initialization/data/initialize_dependencies.dart` |
| App scopes | `example/lib/src/feature/app/widget/app_chrome.dart` |
| A chat's page before the chat is there: its header and its composer, live from the tap and kept as the chat lands (a draft, the panel, a send with `ahead`), and what stands for the messages (`ChatOpeningPolicy`) | `example/lib/src/feature/chat/controller/chat_page_chrome.dart`, `example/lib/src/feature/chat/controller/session/chat_lead.dart`, `example/lib/src/feature/chat/widget/` (`chat_opening_page.dart`, `chat_page_header.dart`, `chat_page_frame.dart`, `chat_page_composer.dart`, `chat_opening_forms.dart`, `chat_open_failed_card.dart`) |
| Opening a chat: the open as a process (its states, retry, what the outbox tells before the chat shows); its source, read mark, open position, draft and what it offers, as one value; the steps every repository shares; the account's chats, and a harness's own | `example/lib/src/feature/chat/controller/` (`chat_open_controller.dart`, `chat_open_state.dart`), `example/lib/src/feature/outbox/model/outbox_notice.dart`, `example/lib/src/feature/chat/data/` (`chat_repository.dart`, `chat_opening.dart`, `chat_open_position_resolver.dart`, `chat_composition.dart`), `example/lib/src/feature/chat/model/` (`opened_chat.dart`, `chat_open_position.dart`), `example/lib/src/feature/lab/data/chat_repository_lab.dart` |
| Per-chat controller set, event handler, back, hand-off | `example/lib/src/feature/composer/controller/composer_session.dart` |
| Emoji page composition (atlas host factory, planner) | `example/lib/src/feature/composer/data/emoji_panel_page.dart` |
| Stickers and GIF pages (sources of the library's lists, the local sticker corpus and Giphy; sending on a pick, editability) | `example/lib/src/feature/composer/data/media_panel_pages.dart`, `example/lib/src/feature/packs/data/` (`library_content_source.dart`, `deferred_library_view.dart`, `corpus_sticker_pack.dart`, `giphy_gif_source.dart`), `example/lib/src/feature/message/model/` (`sticker_message_body.dart`, `message_editability.dart`) |
| Composer spec | `example/lib/src/feature/composer/widget/chat_composer_spec.dart` |
| Inset aggregation | `example/lib/src/feature/chat/controller/chat_viewport_insets.dart` |
| IME readings and keyboard commands | `example/lib/src/common/util/soft_keyboard_port.dart` |
| Glyph probe and atlas wiring | `example/lib/src/feature/media_stack/data/emoji_glyph_probe.dart` |
| `RichText`, markdown and detection | `example/lib/src/common/model/chat_body_markdown.dart` |
| Embed seams, sticker lookup, playback policy, played-once ledger | `example/lib/src/feature/message/model/message_body_context.dart`, `sticker_play_memory.dart` |
| Stand-in for the peer broadcast of a sticker tap | `example/lib/src/feature/chat/controller/session/chat_session_bodies.dart` (the sink of `chat_ui`'s `EmojiInteractionBatcher`) |
| One-value settings kept on the device, each a declaration in its feature; the records kept per chat | `example/lib/src/common/storage/` (`stored_setting.dart`, `setting_codecs.dart`, `chat_records.dart`), `example/lib/src/feature/message/data/message_settings.dart`, `example/lib/src/feature/chat_list/data/chat_list_settings.dart`, `example/lib/src/common/model/last_seen_privacy.dart` |
| Large-emoji setting and gate | `example/lib/src/feature/message/data/message_settings.dart`, `example/lib/src/feature/message/model/large_emoji_policy.dart` |
| Emoji-only message chrome | `example/lib/src/feature/message/widget/emoji_message.dart` and `emoji_message/` (placement per platform: `emoji_chrome.dart`) |
| One open chat: everything that lives from its open to its close, by group, made and freed in one stated order; its scope in the tree; what it asks the screen to show | `example/lib/src/feature/chat/controller/chat_session.dart` and `session/`, `example/lib/src/feature/chat/widget/chat_scope.dart`, `example/lib/src/feature/chat/controller/chat_surfaces.dart` |
| Reading a chat: whether it is seen, its read marks and where they go; the page-down, the header and the back of the open chat, each over `chat_ui`'s own controller; the search | `example/lib/src/feature/chat/controller/` (`chat_reader.dart`, `chat_read_sink_account.dart`, `session/chat_session_reading.dart`, `session/chat_session_header.dart`, `chat_search_controller.dart`, `chat_search_state.dart`), `example/lib/src/feature/chat/widget/` (`scroll_to_bottom_button.dart`, `chat_header.dart`, `chat_back_surfaces_screen.dart`) |
| Message bodies, interaction handlers | `example/lib/src/feature/message/widget/message_bubble.dart`, `example/lib/src/feature/chat/controller/session/chat_session_commands.dart` |
| The chat-wide media viewer: a cell's tap opens `chat_ui`'s `ChatMediaViewer` over the chat's lists (`ScanningChatMediaHistory` per open chat), the chat's messages read as entries, and the archive search and the media lists share; the flight is cut to the list's visible band (`ChatMediaViewerContext.visibleBand`: the list's box less its top and bottom reserves, as drawn), and the list alone is the viewer's `ViewerBackdropZoom` content layer, inside the screen's surface one | `example/lib/src/feature/chat/controller/session/chat_session_media.dart`, `example/lib/src/feature/chat/widget/chat_viewer_stage_scope.dart`, `example/lib/src/feature/media_viewer/data/chat_media_entries.dart`, `example/lib/src/feature/chat/data/chat_message_search.dart`; the media host the bodies take stays in `example/lib/src/feature/message/model/message_media_binding.dart` |
| Showcase conversation (`--dart-define=CHAT_SOURCE=showcase`) | `example/lib/src/backend/fake/fixtures/showcase_bodies.dart` |
| Popup anchor, composer view, apply-formatting toast | `example/lib/src/feature/composer/widget/chat_composer.dart` |
| Link prompt dialog, notes field with lists | `example/lib/src/feature/composer/widget/link_url_dialog.dart`, `example/lib/src/feature/settings/widget/notes_dialog.dart` |
| Which reactions there are: the server's answer, the last one kept on the device | `example/lib/src/feature/message/` (`controller/available_reactions_controller.dart`, `data/available_reactions_setting.dart`, `data/reactions_composition.dart`), `example/lib/src/common/content/app_reaction_set.dart` |
| What a chat's rights, member count and slow mode are: its summary's, else the answer asked for as it opens | `example/lib/src/feature/account/controller/` (`account_chat_rights.dart`, `account_chat_facts.dart`), `example/lib/src/feature/capabilities/controller/chat_capabilities_binding.dart` |
| Suggestion panels, link preview, apply-formatting offer | `example/lib/src/feature/composer/widget/chat_suggestion_bar.dart`, `example/lib/src/backend/mention_directory.dart`, `example/lib/src/feature/composer/controller/chat_link_preview.dart`, `example/lib/src/feature/composer/controller/chat_format_offer.dart` |
| Media save: the saver wiring, the per-kind entries, the saves of a menu, selection and viewer, the feedback and the debug panel | `example/lib/src/feature/media_save/` (`data/chat_save_wiring.dart`, `model/chat_save_entries.dart`, `controller/chat_media_saves.dart`, `controller/chat_save_feedback.dart`, `model/chat_save_strings.dart`, `widget/save_progress_dialog.dart`), `example/lib/src/feature/lab/widget/save_debug_panel.dart`; launch needs the declarations in `example/README.md` |
| Outgoing messages: the engine, the outbox, the in-process server that answers it, the time pill and its motion, the error badge, the debug panel | `example/lib/src/feature/outbox/` (`data/app_transfers.dart`, `controller/app_outbox.dart` and `outbox_chat.dart`, `data/outbox_row_adapter.dart`), `example/lib/src/backend/fake/` (`ChatServer$Fake`), `example/lib/src/feature/message/` (`model/message_delivery.dart`, `widget/delivery_mark_motion.dart`, `widget/failed_badge.dart`), `example/lib/src/feature/lab/widget/outbox_debug_panel.dart`; launch flags in `example/README.md` |
| Panel box and shortcuts | `example/lib/src/feature/composer/widget/chat_bottom_chrome.dart` |
| Account sync and the account's cache: the engine over the update log, the chat list, the receipts; whose log filled the cache | `example/lib/src/feature/account/controller/account_sync.dart`, `example/lib/src/feature/account/data/account_cache_owner.dart`, `example/lib/src/feature/account/model/account.dart`, `example/lib/src/common/storage/database.dart` |
| The connection status and what the headers show of it | `example/lib/src/feature/account/controller/account_connection.dart` |
| Presence: who types and who is online, the device's own status, who sees the last seen time | `example/lib/src/feature/account/controller/account_presence.dart`, `example/lib/src/feature/account/data/last_seen_privacy_publisher.dart`, `example/lib/src/feature/chat/controller/chat_presence_feed.dart` |
| Chat list: its session, the commands and their outcomes, the folder writes, what the screen is handed, the screen | `example/lib/src/feature/chat_list/controller/` (`chat_list_session.dart`, `chat_list_actions.dart`), `example/lib/src/feature/chat_list/data/` (`chat_list_action_log.dart`, `chat_list_filter_writes.dart`), `example/lib/src/feature/chat_list/model/` (`chat_list_dependencies.dart`, `chat_list_outcome.dart`), `example/lib/src/feature/chat_list/widget/chat_list_screen.dart` |
| Folders | `example/lib/src/feature/chat_list/controller/chat_folders_controller.dart`, `example/lib/src/feature/chat_list/widget/chat_folders_page.dart` |
| Contacts | `example/lib/src/feature/contacts/controller/contacts_controller.dart`, `example/lib/src/feature/contacts/widget/contacts_page.dart` |
| The user's commands on an open chat's messages, each with its outcome; the commands on the library's packs and content; the header's | `example/lib/src/feature/chat/controller/chat_actions.dart`, `example/lib/src/feature/chat/model/chat_action_outcome.dart`, `example/lib/src/feature/packs/controller/library_actions.dart`, `example/lib/src/feature/chat/controller/chat_header_commands.dart` |
| The chats' wallpaper: which one, its artwork, the scopes above the navigator and a chat's layer | `example/lib/src/feature/wallpaper/data/app_wallpaper.dart`, `example/lib/src/feature/wallpaper/widget/app_wallpaper_scope.dart` |
| The message menu over `chat_ui`'s `MessageMenuPolicy`: the session, the labels and icons, the look | `example/lib/src/feature/message_menu/` (`controller/message_menu_session.dart`, `model/message_menu_catalog.dart`, `widget/message_menu_presenter.dart`) |
| Sound: the one arbiter and the cue door; the one player with its bar, full player and floating round video, and what a chat gives it; the recorder, what a chat answers it, its layer around the chat and its place in the composer; what is played once | `example/lib/src/feature/audio/data/` (`sound_ports.dart`, `audio_composition.dart`, `playback_composition.dart`, `recording_composition.dart`), `example/lib/src/feature/audio/controller/` (`app_audio.dart`, `app_playback.dart`, `chat_playback.dart`, `app_recording.dart`, `chat_recording.dart`), `example/lib/src/feature/audio/widget/` (`sound_layer.dart`, `sound_bars.dart`, `chat_sound_bars.dart`, `chat_record_layer.dart`, `composer_record_slot.dart`, `once_opening.dart`) |
| Settings: the page, and the groups it shows | `example/lib/src/feature/settings/widget/settings_page.dart`, `example/lib/src/feature/settings/model/settings_groups.dart` |
| Notifications: the app's sink over the platform's, the permission, the settings, a tapped notice's chat | `example/lib/src/feature/notifications/` (`controller/app_notification_sink.dart`, `controller/notification_access_port.dart`, `data/platform_notifications.dart`, `data/notification_settings_store.dart`), `example/lib/src/feature/app/controller/chat_open_router.dart` |
| Pages, sheets and alerts, one per tap | `example/lib/src/common/router/` (`app_navigator.dart`, `app_page_route.dart`, `app_sheet.dart`) |
| Launch flags, the app's strings, the message tokens | `example/lib/src/common/config/app_config.dart`, `example/lib/src/common/l10n/` (`app_en.arb`, `app_ru.arb`), `example/lib/src/feature/message/model/message_tokens.dart` |
| The lab: its one entry, what it fills, the seams' do-nothing defaults | `example/lib/src/feature/lab/data/lab_composition.dart`, `example/lib/src/feature/app/model/app_lab.dart`, `example/lib/src/feature/media_stack/model/` (`playback_tuning.dart`, `media_trace.dart`), `example/lib/src/feature/chat/model/debug_tools.dart` |

## 14. Taking this host into an app

The host under `example/` is written so that an app can start from its code:
implement the interfaces below and keep the features as they are
([ADR 029](adr/029-host-integration.md), amendment of 2026-12-25). Its
[README](../example/README.md#layout) lists what each feature owns.

### The interfaces, in the order to implement them

One object, `AccountBackend`, holds everything asked of the server. Each step
below makes one more part of the app work. "Can wait" names the value to
return until the real one exists.

| # | Implement | Needed for | Can wait |
| --- | --- | --- | --- |
| 1 | `link`: a `TransportLink` on the app's `ConnectionMonitor` | the connection status; it is made before the calls that report to it | no |
| 2 | `session`: `AccountSession` | everything. `signIn` runs before any chat opens, and `account` names the cache, which is dropped when the account changes | no |
| 3 | `chats`: `AccountChats` | `facts`: the member count, the slow mode, the documents its messages name, and the user's rights where the chat's summary has none. Asked as a chat opens, at most once a minute | an empty `ChatFacts` |
| 4 | `history`: `ChatHistoryRemote` | reading a chat, from the device's cache first | `changes` null: a cached chat then does not catch up by itself after a log too long to list |
| 5 | `messages`: `AccountMessages` | sending, editing, deleting, read marks | `openChat` null when account sync brings the chat's changes |
| 6 | `sync`: `SyncSource`, with `feed` | the chat list, unread counts, live changes, notifications | `feed` null when it drops together with `reachable` |
| 7 | `commands`: `AccountCommands` | the chat list's commands, folders, contacts | answer `refused` |
| 8 | `uploads`: an mpx `UploadTransport` | sending media | deny media in the message sender, so that the chat says so |
| 9 | `presence`: `PresenceRemote` | typing, online, last seen | no: the bundle always has one, and the app starts it with sync |
| 10 | `notifySettings`: `NotifySettingsServer` | the settings per kind of chat on every device | throw `NotifySettingsUnreachable`: the device keeps what the user sets, and sends it once the server takes it |
| 11 | `mentions`: `MentionDirectory` | `@` and `#` suggestions of one chat, and whom a paste may mention there | `MentionDirectory.none()` |
| 12 | `reactions`: `AccountReactions` | `available`: which reactions there are, asked at each launch. `rightsIn`: what the user may react with in a chat. `reactors` and `unread`: who reacted, and the oldest reaction not seen | `AvailableReactions.none`; `rightsIn` null where `chats.facts` says it; `reactors` and `unread` throw `ReactionsUnreachable` |
| 13 | `library`: `AccountLibrary` | the packs of stickers and custom emoji, their search, what a bare key is, and `file`: the bytes of every key the chats show, a pack's or a message's | `AccountLibrary.none()`: no packs, and the pictures and files of messages stay at their previews |
| 14 | `push`: `AccountPush` | nothing yet: push is not wired | `PushRegistry$None` and `NoPushTokens` |

Rules the interfaces do not show in their signatures:

- **Row numbers.** `AccountMessages.numbering` is `OutboxNumbering.server()`
  for a server that answers a send with the message's id. `history` and `sync`
  must then name a message by that same id. `OutboxNumbering.local` is for a
  server whose sent rows the device numbers; `history` must leave those
  messages out.
- **Failures.** `history` throws `ChatHistoryUnreachable` when asking again may
  work, and anything else for a refusal. `sync`, `presence`, `chats`,
  `notifySettings`, `mentions`, `reactions` and `library` do the same, each
  with an exception of its own. The senders and `commands` never throw for
  either: they answer `unreachable`, or `rejected` / `refused` with a code.
  The outbox sends an `unreachable` message again, and the device a
  notification setting, so a refusal reported as `unreachable` is retried
  without end.
- **Whose message.** Every message carries its sender's id, and
  `session.user` says which id is the user's. Alignment, unread counts and
  following the tail all read that one comparison.
- **Drafts.** The composer's draft goes to `commands.draft` for every chat of
  the account's list. The draft of any other chat stays on the device.
- **Rights.** Send what the user may do in a chat with its summary
  (`ChatSummary.rights`, the text of `ChatRightsCodec`) when the server knows
  it: the chat list then asks nothing, and a change reaches an open chat at
  once. A server that cannot leaves the field out and answers it in
  `chats.facts`; an open chat then hears of a change within a minute.
  Where neither says anything, all is allowed that the chat's kind allows. A
  chat the user was removed from is `chatRemoved` in the log.
- **The saved chat** is the one whose summary has `saved` set.
- **Files.** `library.file` answers a range of the bytes of any key the chats
  show, a pack's or a message's: null for a file the server does not have,
  which is not asked for again, and a failure for one that could not be
  answered now, which is. Each answer names the whole file's length.

Test `sync` and `presence` with `SyncSourceContract` and
`PresenceSourceContract` from `content_model/testing.dart`. For `messages`,
`commands` and `history`, add the new class to the contract tests in
`example/test/backend/`, which run once per server.

### A backend with no update log

A server that only pushes events over a socket and answers the account as it is
now, with no numbered log to read from a cursor, still goes behind `SyncSource`.
Write an `AccountFeed` (`example/lib/src/backend/feed/account_feed.dart`) for it
and give account sync a `SyncSource$Feed` over that; nothing above the seam
changes. The feed says each event as the `SyncUpdate`s it means, whether the
socket is up (find a dead one with the socket's own heartbeat), and answers a
page of the chat list, chats by id and the filters. An event that names a chat
but not what changed in it is `SyncUpdate.chatTooLong`.

After every drop and at every launch the app starts over: one request for the
first page of chats, one for each hundred chats the device lists past it, one
for the filters, and for an open chat its end and the rows it has loaded. Leave
`ChatHistoryRemote.changes` null, or every cached chat is asked for too.

What such a server cannot give: a notification for a message that came while
the socket was down, other than by push; the messages missed in a chat not
opened since, when offline; and a read on another device, a change of the
notification settings or the outcome of an unanswered send, when the event was
missed. A log per account, however short, gives all of them back.

### The interfaces beside the server

| Interface | Shipped implementation | Replace it when |
| --- | --- | --- |
| `DraftStore` | `DraftStore$Stored`, over the `KeyValueStore` | drafts live somewhere else. The composer and the chat's opening take the interface; `ChatStores` and account sync name the stored class, whose write listener they use |
| `PlatformNotifications`, which gives the `NotificationSink` and the `NotificationAccessPort` | the device's plugin and the browser's, picked by a conditional import | the app has its own notification plugin. Pass a starter as `InitializationEnvironment.notifications`, and test the sink with `NotificationSinkContract` |
| `PlaybackTuning`, `MediaTrace`, `DebugTools` | `PlaybackTuning.standard`, `MediaTrace.none`, no tools | never for a shipped build: `AppLab.none` is all of them at their defaults |
| `KeyValueStore`, `MediaSaver`, `FileOpener`, `MediaLibrary` | the platform's | the app already has one; each is a parameter of `InitializationEnvironment` |

### Folders to keep, adapt and leave behind

| What to do | Folders under `example/lib/src/` | Why |
| --- | --- | --- |
| Keep | `feature/account/`, `feature/chat/`, `feature/chat_list/`, `feature/composer/`, `feature/message/`, `feature/message_menu/`, `feature/outbox/`, `feature/capabilities/`, `feature/contacts/`, `feature/diagnostics/`, `feature/media_save/`, `feature/media_viewer/`, `feature/notifications/`, `feature/settings/`, `common/` | they import no server and no lab. They import each other, so take them together |
| Keep the code, replace the content | `feature/packs/`, `feature/media_stack/`, `feature/wallpaper/`, `common/l10n/`, `common/theme/` | the packs, clips, photos and pictures are bundled samples; the words and colours are this app's |
| Edit | `feature/initialization/`, `feature/app/`, `common/config/` | the start names both servers and the lab; `AppConfig` has flags an app will not want |
| Replace | `backend/supabase/` | another server's client. `backend/backend.dart` and `backend/account_commands.dart` stay: they are the interfaces |
| Keep for tests and offline work, or delete | `backend/fake/` | only the initialization, the lab and the tests import it |
| Delete for a build without debug tools | `feature/lab/` | only the step "Compose the lab" imports it. `LAB=false` already leaves its code out of a build |

What the shipped account holds (its user, people, chats, rights, member counts,
documents, photos and the histories the chats start with) is one value, an
`AccountSeed` (`example/lib/src/backend/fake/chat_server_seed.dart`). The fixtures
in `example/lib/src/backend/fake/fixtures/` only build it
(`BundledAccount.seed`); the in-process server is made with it
(`BundledAccount.serve`, which `InitializationEnvironment.startChatServer`
names) and keeps it to itself: every part of that backend asks the server. No
other code reads it.

To remove the in-process server, take out its case in "Connect the backend"
and the parts of `InitializationContext` and
`InitializationEnvironment` that name it. The initialization and backend tests
then need another server to run on.
