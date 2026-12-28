# ADR 020: Package topology and dependency direction

The catalog, panel and composer code is split into a directed graph of small
packages. Two pure leaves (`content_model`, `chrome_foundation`) depend on
nothing; a third leaf, `composer_editable`, depends on the SDK only. The asset
cache, data layer, panel shell, pages, presentation and composer sit above
them. `chat_chrome` is dissolved and no package re-exports another package's
API.

**Status**: Accepted  
**Date**: 2026-10-16  
**Amended**: 2026-10-16 — change notification is `package:listen`, an external package every package that names its types declares for itself; it is not a workspace edge and is never re-exported ([ADR 023](023-data-layering-and-persistence.md) Amendment)  
**Amended**: 2026-10-18 — a `composer_editable` leaf (the composer's editable, [ADR 038](038-composer-editable-fork.md)), depended on by `chat_composer` only; the root `chat_scroll_view` package depends on `catalog_assets` and `content_model` (rows added and changed below; rule 6 added)  
**Amended**: 2026-10-31 — a `chat_wallpaper` leaf ([ADR 040](040-chat-wallpaper.md)); it depends on no workspace package and nothing in the workspace depends on it but the example  
**Amended**: 2026-11-05 — a `golden_baseline` leaf: test support for golden tests ([ADR 030](030-testing-policy.md) Amendment), declared by any member under `dev_dependencies:` only; such a dev dependency does not make a leaf stop being one (rule 7)  
**Amended**: 2026-11-06 — `lottie_native`, `lottie_decoder`, `video_native` and `video_decoder` ([ADR 042](042-native-media-decoding.md)); the native packages are leaves, rule 8 added  
**Amended**: 2026-11-08 — `frame_texture` ([ADR 043](043-platform-texture-frames.md))  
**Amended**: 2026-11-09 — a `swipe_pager` leaf: the horizontal pager with the reference mobile client's swipe rules, depended on by `panel_shell`; held by convention (the dependency lint is not extended for it)  
**Amended**: 2026-11-09 — `content_model` gains the `PackSource`, `ContentLibrary` and `LibraryStorage` seams; `panel_pages` holds the content preview and the pack sheets ([ADR 044](044-content-library-packs-and-preview.md)); no edge changes  
**Amended**: 2026-11-09 — a `bulletins` package: transient notices over a surface ([ADR 045](045-bulletins.md)), depending on `chrome_foundation` only; held by convention (the dependency lint is not extended for it)  
**Amended**: 2026-11-12 (native-media tickets 218, 220) — a `viewport_scroll` leaf: the scroll physics (value, fling runner, edge-effect seam and strategies, formerly the root package's `ChatScrollPhysics` family, renamed `ViewportScrollPhysics`) and the keyboard scroll keys, depended on by the root package and `panel_catalog` (the panel catalogue scrolls as the chat does) and by `panel_pages` (its keys); held by convention (the dependency lint is not extended for it)
**Amended**: 2026-11-13 (media-pipeline ticket 08) — the media packages moved to mpx (github.com/itsezlife/mpx), consumed by git dependencies pinned to one commit: `catalog_assets`' core, `image_decoder` and `frame_texture` are `mpx_core`; `lottie_native` + `lottie_decoder` are `mpx_lottie`; `video_native` + `video_decoder` are `mpx_video_decoder`. What stayed in the chat is two packages: `glyph_atlas` (over `mpx_core`) and `content_assets` (content by `ContentKey` over `mpx_core`'s cache: the glyph route, embeds, chat presets, the `ContentKey` / `MediaKey` mapping). Rule 8 is retired here: native code and its rules are mpx's (mpx ADR 0001). Rows changed below  
**Amended**: 2026-11-29 (feedback ticket M14) — rule 15 holds for every Flutter package, not only `chat_ui`; `chrome_foundation` holds the one adapter from a pure-Dart seam's `listen` signal to Flutter foundation, and is the only Flutter package that declares `listen` in `dependencies:`, the example host aside (see the amendment at the end)  
**Amended**: 2026-12-01 (offline-first ticket O7) — a `message_cache_drift` package, the drift-backed `MessageCache` ([ADR 051](051-local-message-cache.md)); see the amendment at the end  
**Amended**: 2026-12-07 (account-sync ticket S0) — `content_model` gains the sync domain, seams, engine and headless chat list; `message_cache_drift` is to be renamed `account_cache_drift` and holds the sync tables; the chat list skin lands in `chat_ui` ([ADR 053](053-account-sync.md)); see the amendment at the end  
**Amended**: 2026-12-09 (chat-preview ticket P0) — `chrome_foundation` gains the peek core, `panel_pages`' content preview runs on it, `chat_ui` gains the chat preview ([ADR 056](056-peek.md)); see the amendment at the end  
**Amended**: 2026-12-11 (chat-list-next ticket L11) — `chat_ui` depends on the `swipe_pager` leaf for the chat list's folder pager ([ADR 059](059-chat-list-next.md)); held by convention, as `panel_shell`'s edge  
**Amended**: 2026-12-25 (message-reactions ticket 08) — `chat_ui` depends on `panel_shell`, `panel_pages` and `panel_catalog` for the reaction picker ([ADR 061](061-message-reactions.md)); see the amendment at the end  
**Amended**: 2026-12-26 (audio, proposed) — audio lands in the packages that own each concern, with no new package and no new edge; the record control in `chat_ui` reads a contract in `mpx_core` ([ADR 063](063-audio-in-the-chat.md), [ADR 064](064-header-panel-stack-and-floating-media-host.md)); see the amendment at the end  
**Relates to**: [ADR 006](006-panel-catalog-viewport.md) (package list in its Decided table is replaced by this one), [ADR 007](007-keyboard-panel-controller.md), [ADR 012](012-cross-platform-selection-policies.md)

## Decided

| Package | Role | Depends on |
| ------- | ---- | ---------- |
| `content_model` | Pure-Dart leaf (its only non-SDK dependencies are `meta` and `listen`, which are not workspace packages). Content identity, collections, data seams (`CollectionSource`, `SearchSource`, `RecentsStore`, `PreferenceStore`, `KeywordSource`, `GlyphSupport`, `KeyValueStore`, `ContentResolver`, `RichClipboard`, `PackSource`, `ContentLibrary`, `LibraryStorage`), reference stores, fakes and contract suites, the inline content ref and the rich-text value, opt-in `markdown.dart` | none |
| `chrome_foundation` | Leaf. Palette, token groups, theme scope, motion roles, strings scope, icon registry, glass. Nothing chat-specific | none |
| `glyph_atlas` | The baked glyph atlas: plan, bake, pages, residency, disk cache, the glyph sources | `mpx_core` (git) |
| `content_assets` | Content by `ContentKey` over `mpx_core`'s asset cache: `ContentAssetScope` (media to the cache, glyphs to the atlas), `ContentAssetView`, inline embeds, chat presets, the `ContentKey` / `MediaKey` mapping and `ContentMediaResolver` | `content_model`, `glyph_atlas`, `mpx_core` (git) |
| `viewport_scroll` | Leaf. A viewport's user-driven scroll: the scroll physics (fling and edge effect, a preset per platform family), their runtime for a viewport that runs them (`engine.dart`), the keyboard scroll keys, and the fast scrollbar (a thumb over any scrollable's controller, a host-labelled section bubble, the host's colours). Nothing chat or panel specific | none (`flutter` only) |
| `panel_catalog` | Catalog viewport. Public seams per [ADR 024](024-panel-catalog-seams.md) | `content_model`, `content_assets`, `mpx_core` (git), `viewport_scroll` |
| `emoji_data` | Emoji-specific logic only: structure and keyword loaders, emoji `CollectionSource`, merged search, variants, pure-Dart glyph probe. No assets, no native code | `content_model` |
| `emoji_catalog_pack` | Catalog structure and per-locale keyword pack assets, plus the pinned generator under `tool/` | `content_model` |
| `kv_shared_preferences` | `shared_preferences`-backed `KeyValueStore` adapter | `content_model` |
| `chat_wallpaper` | Leaf. The chat wallpaper: value model and codec, freeform renderer and keyframes, motion, view, warm-up, service fills ([ADR 040](040-chat-wallpaper.md)). Pattern artwork is the host's | none (`flutter`, `vector_graphics`) |
| `rich_clipboard` | `RichClipboard` adapter: the HTML codec and the platform clipboard code, the workspace's one Flutter plugin package ([ADR 032](032-rich-clipboard.md)) | `content_model` |
| `swipe_pager` | Leaf. A horizontal pager whose swipe is claimed past a slop and a direction rule so page scrollables keep their drags; controller, settle physics, keep-alive policy, right-to-left, semantics and keyboard paging. Nothing panel-specific | none (`flutter` only) |
| `panel_shell` | Host-independent panel: page registry, shell controller, pager, type tabs, bottom bar, search field, panel events, page scroll activity, focus and shortcuts | `chrome_foundation`, `content_model`, `swipe_pager` |
| `panel_pages` | Catalog page scaffold and per-kind policies (emoji, sticker and GIF pages), the content preview and the pack sheets ([ADR 044](044-content-library-packs-and-preview.md)) | `panel_shell`, `panel_catalog`, `content_assets`, `glyph_atlas`, `mpx_core` (git), `content_model`, `chrome_foundation` |
| `panel_presentation` | Sealed presentation kinds, the `$Mobile` / `$Desktop` policy, the presentation controller, occupancy, IME arbitration | `panel_shell`, `chrome_foundation` |
| `composer_editable` | Leaf. The composer's one editable: a renamed, patched copy of the Flutter framework's text field, editable text and selection overlay, with the touch gesture matrix, handle and magnifier motion and the toolbar fade ([ADR 038](038-composer-editable-fork.md)). Nothing chat-specific | none (`flutter` and `characters` only) |
| `chat_composer` | Slot-based composer, input-only controller, entity-aware text controller with formatting commands, selection menu, input query; renders through `composer_editable` | `chrome_foundation`, `content_model`, `content_assets`, `composer_editable` |
| `bulletins` | Bulletins: the bulletin value, the per-surface controller with commit on leave, the host mount with the bottom obstruction seam, the per-platform presentation policy and the stock builders ([ADR 045](045-bulletins.md)). Nothing chat, panel or content specific | `chrome_foundation` |
| `golden_baseline` | Leaf, test support only. `useGoldenBaselines` and the comparator that holds golden baselines to the CI runner | none (`flutter`, `flutter_test`) |
| `chat_scroll_view` (repo root) | The anchor viewport and its markdown bodies: message and text selection, inline hits, the embed adapter, spoiler wiring, `ChatEmojiBody`. Consumes the markdown engine fork by git ref ([ADR 035](035-markdown-engine-fork.md)), which is not a workspace package | `content_assets`, `content_model`, `mpx_core` (git), `viewport_scroll` |

Decoders, the bytes cache and its fetch adapter are mpx's (`mpx_core`'s
image codecs, `mpx_lottie`, `mpx_video_decoder`, `http_bytes_cache`, `mpx`);
the host wires them. Every mpx dependency is a git dependency pinned to the
same full commit sha in every pubspec, moved together.

Rules, enforced by the dependency lint in `scripts/check` ([ADR 030](030-testing-policy.md)):

1. The graph is a DAG. `content_model`, `chrome_foundation` and `composer_editable` depend on no workspace package.
2. No package re-exports another package's API. A host imports what it uses.
3. `panel_shell`, `panel_pages` and `panel_presentation` never depend on data payloads (`emoji_catalog_pack`), codecs or fetchers.
4. Fakes are exported only from a package's `testing.dart` and never used by production code.
5. `panel_catalog` does not depend on `chrome_foundation`. Pages adapt tokens.
6. `composer_editable` is a leaf with `chat_composer` as its only dependent. A host reaches the field through the composer view, never the raw editable.
7. `golden_baseline` is test support: any member may declare it, under `dev_dependencies:` only, and a leaf that does stays a leaf. No library ships it.
8. Retired with the move to mpx (native code and its rules are mpx's). `panel_shell`, `panel_pages` and `panel_presentation` still depend on no decoder; only the host wires a decoder into a `DecoderRegistry`. `content_model` takes no mpx dependency.

`chat_chrome` has no successor and there is no umbrella package. The inset
arbiter is not a shared leaf: it is a property of the keyboard-replacement
presentation ([ADR 028](028-panel-presentation.md)).

## Why

- Telegram splits a host-independent content widget from per-platform hosts. Desktop has `TabbedSelector` (content) with `TabbedPanel` (anchored popup) and `TabbedSection` (docked) as hosts; iOS has `EntityKeyboardComponent` and `ChatInputNode`. Only the mobile hosts arbitrate insets.
- The old `chat_chrome` fused content and the mobile host, bundled six separable layers, re-exported `emoji_data`, and had a composer and panel file cycle.
- Glass, theme and motion import nothing from composer, panel or data code, so they stand alone as a leaf.
- Message bodies that show inline custom emoji need identity and an asset binding only. `content_model` keeps them off the panel and data packages.
- A forked framework editable (about 15 000 lines with its own tests and an SDK re-vendor chore) needs its own boundary; folding it into the composer would put framework internals in a package whose job is slots and entities.
- Heavy payload and native dependencies (catalog assets, codecs) must not reach consumers that only need seams.

## Rejected

| Alternative | Why not |
| ----------- | ------- |
| Inset arbiter as a shared leaf under composer and panel | It is a mobile presentation concern; desktop and web have no equivalent |
| One package per presentation (`panel_mobile`, `panel_desktop`) | Web and narrow desktop must choose one at run time; strategies in one package match [ADR 012](012-cross-platform-selection-policies.md) |
| Pages inside the shell, or one package per page kind | The shell loses its host and kind independence, or each page package repeats the catalog viewport glue |
| Keeping `emoji_data` whole, or all codecs inside the asset package | Payload and native dependencies reach every consumer |
| `chat_chrome` as a thin umbrella | Re-exports hide the graph and defeat the dependency lint |

## Related

- Glossary: [Content and assets](../content/CONTEXT.md), [Chat chrome](../chrome/CONTEXT.md), [Panel Catalog](../panel-catalog/CONTEXT.md)
- Context map: [CONTEXT-MAP.md](../../CONTEXT-MAP.md)
- Lint rules and conventions: [scripts/README.md](../../scripts/README.md)

## Amendment (2026-11-26, accepted): `message_media` and `chat_capabilities`

Two packages join the graph ([ADR 047](047-message-media.md),
[ADR 049](049-chat-capabilities.md)); a third, `chat_outbox`, comes with
[ADR 048](048-outgoing-messages.md) (Accepted 2026-11-26, maintainer;
acceptance-2) and its row below is accepted with it. Held by convention: the dependency lint is not extended
for them.

| Package | Role | Depends on |
| ------- | ---- | ---------- |
| `chat_capabilities` | Chat capabilities: the per-chat value of outcomes and denial reasons, its groups (sending, write access, slow mode, protection, limits), the bit-flag sets, the denial feedback hooks, its own `capabilities` diagnostics events; fakes in `testing.dart`. Nothing about a backend's protocol | `content_model` (for `ChatDiagnostics`, [ADR 050](050-diagnostics-events.md)); `meta` and `listen` |
| `chat_outbox` (ADR 048) | The outbox: outgoing messages over mpx publish jobs, their status, the provisional tail's id strategies (`allocate` / `rebase`, sequential server ids and local ids), the `chat.send` publisher over the host's sender, cancel, retry, the restart query, the send origin hand-off, the row appearance policy, `debugSnapshot`; fakes in `testing.dart`. No store of its own | `mpx_transfer` (git), `mpx_core` (git), `attach_model`, `content_model`, `chat_capabilities`, `chat_scroll_view` (root, for `rebaseTail`); `listen` and `meta` |
| `message_media` | Message media display: the message media policy, media layouts and their interpolation, cells and chrome slots, the file stack, the link preview card, the optional bubble layout helper, the per-chat media state, item semantics. No transfers, no outbox, no saving | `content_model`, `content_assets`, `chat_capabilities`, `chrome_foundation`, `mpx_core` (git), `chat_scroll_view` (root) |

Edges into `chat_capabilities`: `chat_composer` (message length and the input row
panel from the capabilities), `attach_sheet` (it builds `AttachLimits` from
the capabilities itself) and, with ADR 048, `chat_outbox`. `attach_model`
takes no edge: [ADR 046](046-media-picker.md) rule 1 stands (`attach_model`
depends on `content_model` only). The root `chat_scroll_view` (its
`canCopy(messageId)` selection hook) and `panel_shell` (page availability)
take none either: the host sets both from the capabilities. (`chat_ui` takes
one since the amendment of 2026-12-25, for the message menu's policy.)

Rules added:

9. `chat_capabilities` imports no Flutter and depends on one workspace
   package, `content_model`, for the diagnostics contract only
   ([ADR 050](050-diagnostics-events.md); amended 2026-11-26, maintainer,
   so it emits its own events). It takes no content identity types into its
   value.
10. `message_media` never depends on `mpx_transfer` (a display-only host must
    not inherit a transfer plugin) or on `chat_composer`; `chat_composer`
    never depends on `message_media`.

11. `message_media` may depend on the root `chat_scroll_view` package, the
    first workspace package to do so: message media is a chat body and
    registers with the viewport's non-text body seam and inline hits. A host
    without a chat shows media through mpx's `AssetView` or `mpx_ui`. The
    root never depends on `message_media`, so the graph stays a DAG.
12. (Accepted with ADR 048.) `chat_outbox` may depend on the root
    `chat_scroll_view` package (for `rebaseTail`) and on `mpx_core`, as
    rule 11 allows for `message_media`. `message_media` never depends on
    `chat_outbox` (rule 10 would be broken through it), and the root
    `chat_scroll_view` never depends on it: the engine gains only
    `rebaseTail` and knows no outbox. No cycle.

`content_model` gains the media item values (`MediaItem`, `MediaItemId`,
`MediaItemKind`), so the outbox and the picker name items without
`message_media`; no edge changes for it. `message_media` takes
`content_assets` because its cells draw through `ContentAssetView`.

## Amendment (2026-11-29, maintainer): `chat_ui`, and UI packages converge into one

The chat's UI keeps landing as one more single-purpose package, or as
headless behaviour left in the example host. The maintainer's direction
(example-restructure proposal, decisions Q4 and Q5): **the chat's UI
packages converge into one package, mpx-like** (as `mpx_ui` holds mpx's
viewer, feed, library grid and picker). `chat_ui` starts it, with the
chat-wide media viewer. The headless behaviour the example still holds (the
message menu's row catalogue, the scroll-to-bottom control, the unread
boundary, the outbox binding, the history scan) moves into it as its tickets
come. Existing packages are not merged into it now; that is a later spec,
with its own amendment here.

| Package | Role | Depends on |
| ------- | ---- | ---------- |
| `chat_ui` | The chat's own UI over its packages, by mechanism (`src/media_viewer/` first): the chat's media lists (`ChatMediaHistory`, `ScanningChatMediaHistory` over a `ChatMessageArchive`), the gallery the viewer pages (`ChatMediaGallery`), its bridge to the chat's cells, its chrome and the one entry a cell calls (`ChatMediaViewer.open`); fakes in `testing.dart` | `chat_scroll_view` (root), `chat_capabilities` (amendment 2026-12-25), `message_media`, `content_model`, `content_assets`, `chrome_foundation`, `mpx_ui`, `mpx_player`, `mpx_core` (git); `flutter_md` (git tag, ADR 035; the chat list's preview line, ADR 055); `swipe_pager` (the folder pager, ADR 059); `control`, `equatable`, `meta` |

Rules added, held by convention (the dependency lint is not extended):

13. `chat_ui` sits above the display packages: it may depend on the root
    `chat_scroll_view` and on `message_media`, and nothing in the workspace
    depends on it but the example. No package that `chat_ui` depends on
    ever depends back.
14. A new piece of chat UI, or headless chat behaviour a host would want,
    lands in `chat_ui` unless it needs a boundary of its own (a native
    plugin, a fork, a pure-Dart leaf); a new single-purpose UI package
    needs an amendment here saying why.
15. `chat_ui` is a Flutter package: its change signals are Flutter
    foundation's (`Listenable`, `ValueListenable`, `ChangeNotifier`,
    `ValueNotifier`), and it never depends on `listen`. `listen` (the
    2026-10-16 amendment, [ADR 023](023-data-layering-and-persistence.md)) is
    for the pure-Dart packages (`content_model`, `chat_capabilities`). A
    `listen` signal crossing into `chat_ui` is adapted at that boundary, by
    the host or by one private adapter, and no `chat_ui` type names it.

## Amendment (2026-11-29, feedback ticket M14): `listen` stays in the pure-Dart packages

Rule 15 is widened to every Flutter package in the workspace, and in mpx
(`mpx_core` dropped `listen` with it): a Flutter package's own signals, in its
API and inside it, are Flutter foundation's. `listen` stays for the pure-Dart
packages (`content_model`, `chat_capabilities`, `attach_model`, `emoji_data`).

A Flutter package that consumes a pure-Dart seam's signal calls it as it is
(`addListener`, `value`, `select`) without importing `listen`, and adapts it
where it needs a foundation one (a builder, `Listenable.merge`, its own API)
through one shared adapter in `chrome_foundation`: `ListenableBridge` and
`ValueListenableBridge<T>`, a `listen` signal seen as a foundation
`Listenable` / `ValueListenable`, forwarding listeners, equal per source.

Why there: the adapter needs both Flutter and `listen`, so no pure-Dart
package can hold it; it had three copies already (the example's
`ListenableBridge`, `attach_sheet`'s `SelectionListenable` and the panel's
builders), and every consumer (`chat_composer`, `attach_sheet`,
`panel_pages`, the example) already depends on `chrome_foundation`, so no
edge is added. A package of its own was considered and declined by the
maintainer (no more small single-purpose packages). `chrome_foundation` stays
a leaf: `listen` is an external package, not a workspace edge. Its surface is
two types, no library-scope functions, and it exports nothing of `listen`'s:
a caller hands it a seam's signal without naming the type.

Rules added, held by convention (the dependency lint is not extended):

16. A Flutter package declares `listen` under `dev_dependencies:` only, and
    only for a test that implements a pure-Dart seam (whose signal type it
    must name). Under `dependencies:`, `chrome_foundation` (for the bridge
    only) and the example host
    (which builds pure-Dart seams' values, a chat's capabilities) are the
    exceptions.
17. A pure-Dart seam whose signal is itself the seam (a chat's capabilities)
    names it in its own package (`ChatCapabilitiesSource`), so a Flutter
    consumer takes it without importing `listen`.

## Amendment (2026-12-01, offline-first ticket O7): `message_cache_drift`

| Package | Role | Depends on |
| ------- | ---- | ---------- |
| `message_cache_drift` (renamed `account_cache_drift` by S4, 2026-12-07; see the account-sync amendment) | The drift-backed `MessageCache` ([ADR 051](051-local-message-cache.md)): messages, tombstones, complete spans and chat bounds in SQLite, stepwise migrations with schema snapshots, dropped and made anew when a migration cannot run. Pure Dart; the host opens the executor | `content_model`; `drift` |

Held by convention (the dependency lint is not extended). Like
`kv_shared_preferences` for `shared_preferences`, an adapter with a native
database dependency keeps its own boundary (rule 14), so no consumer of the
seam inherits SQLite. Nothing in the workspace depends on it but the example.
`content_model` gains the `MessageCache` seam and `chat_scroll_view` the
`CachedChatHistory` mixin over it (moved from `chat_ui`, 2026-12-02); no other edge changes.

## Amendment (2026-12-07, account-sync ticket S0): account sync

[ADR 053](053-account-sync.md) places the account sync without a new
package (decision D1).

| Package | Change |
| ------- | ------ |
| `content_model` | Gains `src/sync/`: the sync domain (`SyncState`, `SyncUpdate`, `UpdateBatch`, `Difference`, `ChatSummary`, `ChatOrder`), the `SyncSource` and `SyncStore` seams with their fakes and contracts, then the `SyncEngine` (S3) and the headless `ChatList` (S5). Still a leaf: `meta` and `listen` only |
| `message_cache_drift` → `account_cache_drift` | Renamed by ticket S4 (decision D6), which adds the `sync_state` and `chat_summaries` tables and the drift `SyncStore` beside `DriftMessageCache`. Every table in it is the one disposable **account cache**. Its dependencies do not change (`content_model`, `drift`); nothing in the workspace depends on it but the example |
| `chat_ui` | Gains the chat list skin and its `ChatListController` (S7, decision D7) under rule 14 |

No edge is added. S4 landed the rename (2026-12-07): the package is
`packages/account_cache_drift`, its tables' file `account_cache.drift`,
with `DriftSyncStore` beside `DriftMessageCache` and
`AccountCacheMigration` / `AccountCacheDropped` in place of the
`MessageCache*` names. The dependency lint names no package of it, so it
needed no change.

## Amendment (2026-12-09, chat-preview ticket P0): the peek

[ADR 056](056-peek.md) places the peek without a new package (the UI
packages converge).

| Package | Change |
| ------- | ------ |
| `chrome_foundation` | Gains `src/peek/`: the pure `PeekPolicy` (phases, triggers, effects, presets), the `PeekSession` runtime and `PeekController`, `PeekFrame` and the `PeekCardFrame` with its `PeekCardLayout`; `PeekTiming` and `PeekMotion` in `src/motion/`; `ChromeScrimPreset.peekCard` and the still's wash; the embeddable menu body (`ChromeMenuBody`) in `src/menu/`; `ChromeOverlayScopes`, moved from `panel_pages`. Still a leaf |
| `panel_pages` | `ContentPreviewSession` is the content site of the core (its frame, menu and items stay here); `ContentPreviewController` extends `PeekController` |
| `chat_ui` | Gains the chat preview (P4, P6, P7): `ChatPreviewScope`, the chat list's avatar hit, menu rows and expand |

No edge is added: `panel_pages` and `chat_ui` already depend on
`chrome_foundation`.

## Amendment (2026-12-25, production-host ticket 20): the message menu's policy

| Package | Change |
| ------- | ------ |
| `chat_scroll_view` (root) | Gains `MessageMenuPolicy` beside the selection policy: which gestures open the message menu and which entries it offers, per message state, press, right and platform. Pure Dart; labels, icons and commands stay the host's |

Superseded the same day by the next amendment: the policy is in `chat_ui`.

One edge is added: the root depends on `chat_capabilities`, for the
`WriteAccess` and `ProtectionFlags` the policy reads. No cycle:
`chat_capabilities` depends on `content_model` only (rule 9). The selection
facade still reads no capabilities value.

## Amendment (2026-12-25, proposed): one chat's headless parts leave the example

| Package | Change |
| ------- | ------ |
| `chat_outbox` | Gains `OutboxChatBinding`, one chat's data source bound to the outbox, with its seams `OutboxRowAdapter`, `OutboxNumbering`, `OutboxHistory` and `OutboxIdStore` |
| `chat_ui` | Gains, under rule 14, the rules of an open chat with no widget: `ChatReadTracker`, `PageDownController`, `ChatBackLadder`, `ChatHeaderController`, `EmojiInteractionBatcher`, `UnreadBoundaryController` and `ChatReadingPositionKeeper` |

No edge is added by these.

**The message menu's policy goes to `chat_ui`** (maintainer, 2026-12-25). This
replaces the previous amendment: `MessageMenuPolicy` leaves the root package,
and the root's dependency on `chat_capabilities` is removed with it, so the
root is again free of capabilities values as the amendment of 2026-11-26 says.
The policy reads `WriteAccess` and `ProtectionFlags`, so `chat_ui` gains the
edge to `chat_capabilities`. There is no cycle: `chat_capabilities` depends on
`content_model` only (rule 9).

## Amendment (2026-12-25, message-reactions ticket 08): the reaction picker

| Package | Change |
| ------- | ------ |
| `chat_ui` | Gains the `ReactionPicker`; depends on `panel_shell`, `panel_pages` and `panel_catalog` |

The picker is a catalogue page: the panel's grid, sections, search field and
keyboard behaviour, in the message menu's place. A second grid in `chat_ui`
would be a second implementation of all of it. The edges point down: no
panel package depends on `chat_ui` or on the root package (rule 13 stands).
They are held by convention, as the `swipe_pager` edge.

## Amendment (2026-12-26, audio, proposed): where audio lands

[ADR 063](063-audio-in-the-chat.md) and
[ADR 064](064-header-panel-stack-and-floating-media-host.md) place audio
without a new package (rule 14). The headless parts (the sound arbiter,
engines, the shared player and queue, the recorders and the record session, the
codec, the sample player) are mpx's.

| Package | Change |
| ------- | ------ |
| `content_model` | Gains the `voice`, `audio` and `round` kinds, the audio details and the waveform value, the view-once lifetime, content opened with its sync update and its report seam, the transcription seam, and the notification sound choice with the tone catalog seam ([ADR 058](058-message-notifications.md) amendment); fakes and contracts. Still a leaf |
| `content_assets` | Maps `voice` and `audio` to mpx's audio media kind, `round` to video. No new edge |
| `account_cache_drift` | The content opened column and its migration step ([ADR 051](051-local-message-cache.md) amendment) |
| `message_media` | Gains the voice row, the audio form of the file row, the round's playing state, the item playback seam in its scope, the new body part hits ([ADR 047](047-message-media.md) amendment). No new edge: it takes no `mpx_player` |
| `chat_scroll_view` (root) | A message may register a second text body ([ADR 013](013-viewport-owns-markdown-text-selection.md) amendment); a body part may claim a horizontal drag ([ADR 015](015-per-body-scope-owns-continuous-text-gestures.md) amendment). No queue source: the root has no edge to `mpx_player` |
| `chat_composer` | Gains a raw pointer action ([ADR 026](026-composer-model.md) amendment). No new slot and no new edge (its `mpx_core` one is for inline content) |
| `chat_outbox` | Accepts a recorded take as one job, and knows the shape of a job whose file is still growing ([ADR 048](048-outgoing-messages.md) amendment). No new edge |
| `chat_ui` | Gains the record control, the player bar row and its controller, the floating media host and the round float, the full player for music and its controller, the view-once surface, the notification sound picker, and two adapters to the shared player: item playback, and the queue source over the root package's history source. No new edge: the record control reads the record session's contract in `mpx_core`, the adapters use `mpx_player`, both edges it already has |
| `chrome_foundation` | Gains the cue door and the header panel stack. Still a leaf: no mpx dependency, the sink is the host's to bind |

Rules added:

18. No chat package depends on the cue player's package or on the codec
    package (mpx's `mpx_cues` and `mpx_opus`, working names). The host binds
    the cue door's sink and hands the codec to the recorder and the player.
19. `message_media` never depends on `mpx_player`: rows read the item
    playback seam, which `chat_ui`'s adapter binds.
20. `chat_ui` and `chat_composer` never depend on `mpx_capture`; `attach_sheet`
    stays the only chat package that does, for its camera and for preparing
    picked media ([ADR 046](046-media-picker.md)). The record control is
    `chat_ui`'s, reads the record session's contract in `mpx_core` and is put
    into the composer's panel slot by the host. A host that records adds
    `mpx_capture` and gives its session to the control; a host that gives none
    has no record control, and neither of the two packages links camera or
    microphone code into it.

Declarations stay with the part that needs them, and are the host's: the
microphone string and service type with the recorder, the audio background
mode and playback service type with the background player, the vibrate
permission with the cues.

`chat_ui` already depends on `chat_capabilities` (amendment of 2026-12-25), so
the record control and the full player read the rights themselves. It has no
edge to `chat_outbox`: a recorded take reaches the outbox through a callback
the host feeds.

## Amendment (2026-12-28, veil-performance): the veil of a hidden picture

`chrome_foundation` gains the veil drawn over a hidden picture (the baked blur,
the particles, their looks and budget). No edge changes: `message_media` and
`attach_sheet` both depend on it already, and it stays a leaf, so the clock is a
seam (`MediaSpoilerClock`) that each binds to its asset scope's clock.

`attach_sheet` does not take the veil from `message_media`: the picker would
then depend on the chat viewport. A second implementation in `attach_sheet`, or
a re-export, is not allowed (rules above).
