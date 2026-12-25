# ADR 029: Host integration and wiring

There is no facade package and no service locator. Every package exposes plain
constructors and a scope widget. The host builds one composition root that
creates long-lived services in dependency order, and each package README
carries a Host contract table. Message bodies paint inline content through a
generic painter-based embed seam.

**Status**: Accepted  
**Date**: 2026-10-16  
**Amended**: 2026-10-18 — the scope boundary is lifted: inline embeds are implemented in the markdown fork and the root viewport; size rule `1.2 × (ascent + descent)`; alt text atomic for selection; `ChatInlineHit.embed`; unresolved targets paint their alt text (rows changed below: Message bodies, Scope boundary; triggers: [ADR 035](035-markdown-engine-fork.md), [ADR 037](037-spoiler-and-mention-inline-styles.md)); 2026-12-25 (proposed) — the host is code to take into an app: three kinds of code, one `AccountBackend`, `ChatSession` as the per-chat composition root, dependencies grouped by owner (amendment at the end)  
**Relates to**: [ADR 013](013-viewport-owns-markdown-text-selection.md), [ADR 017](017-body-linkify-host-invoked.md), [ADR 020](020-package-topology.md), [ADR 022](022-asset-cache-and-media-pipeline.md), [ADR 025](025-panel-shell-and-pages.md), [ADR 028](028-panel-presentation.md), [ADR 035](035-markdown-engine-fork.md), [ADR 037](037-spoiler-and-mention-inline-styles.md)

## Decided

| Area | Decision |
| ---- | -------- |
| Composition | Each package exposes plain constructors and a scope widget (`ChromeThemeScope`, `ChromeStringsScope`, `AssetCacheProvider` around a host-created `AssetCacheScope`, ...). The host builds one composition root creating long-lived services in dependency order: `KeyValueStore` adapter, stores (async factories that arrive loaded), asset cache (fetcher, decoders, spec and profile presets, budgets), data sources (collection, search, recents, keyword), content resolver. Per-chat controllers are created per chat screen. The reference host is the demo app under `example/`. Each package README has a Host contract table: what the host provides and what it must not do. |
| Message bodies | A generic painter-based **inline embed** seam in the markdown library and root viewport. The markdown library owns the contract and has no asset dependency: `MarkdownInlineEmbedResolver` maps an embed target (scheme, id, alt) and the paragraph's text metrics (font size, ascent, descent, device pixel ratio) to a `MarkdownInlineEmbed` with a size, a `paint(canvas, rect, context)` callback, a `visible` switch and an invalidation listener. The root package ships one adapter over `catalog_assets`' `InlineEmbedResolver`, and `catalog_assets` ships `ContentEmbed` (attaches a key with a preset, paints the `AssetPaintable`, detaches on dispose) and `ContentEmbedResolver` (reads targets spelled as `ContentKey.encoded`). The host registers a resolver per scheme on the body widget; the painter owns every embed it resolved and disposes them with the model. The host converts between the rich-text value and markdown (`![alt](unicode:1F44D)` is the `ContentKey.encoded` spelling; `RichTextMarkdown` in `content_model` is that helper). Bodies stay markdown ([ADR 017](017-body-linkify-host-invoked.md)); there are no parallel entity offsets. |
| Embed layout | One fork-owned placeholder per embed in the paragraph, aligned to the middle of the line, so layout and baseline come from the text engine. The placeholder is one code unit while the alt text may be several, so selection mixins keep an offset map between painter text and rendered text. Size: a square of `1.2 × (ascent + descent)` of the paragraph font, rounded to device pixels, computed once per paragraph style so every embed of a paragraph shares one `AssetSpec` and one cache entry per key; centred on the line, line height untouched (the overflow is not clipped). A bare emoji character in a body is a glyph, never an embed; the `unicode:` spelling is legal and resolves through the same resolver, but no host must emit it. |
| Embed paint | A live pass after the glyph picture and after every selection highlight, the last pass; the glyph picture is never re-recorded for an embed frame. Embed signals coalesce into one repaint per render object. `visible` follows whether the block intersects the painted viewport; global pause layers stay the asset cache's ([ADR 022](022-asset-cache-and-media-pipeline.md)). No selection tint is ever painted over an embed (amended: the highlight is one rectangle per line behind glyphs, emoji and embeds, as Telegram's, so a selected embed reads as selected by the highlight round it and nothing about a hidden spoiler's emoji leaks; the fork's `docs/rendering.md` *Selection highlight* lists the reference rules and divergences). |
| Embed text and hits | The alt text is the rendered text of the embed and is atomic for selection: a boundary inside an embed snaps outward to cover it. Copy yields the alt; semantics stay paragraph-level, with no node per embed. A tap is `ChatInlineHit.embed` (message id, target, alt, contour, touch origin); image spans are no longer reported as links, and the host decides what an embed tap means. An unresolved target (no resolver for the scheme, or a resolver that returns nothing) paints its alt text in the surrounding style: no broken mark, no box ([ADR 022](022-asset-cache-and-media-pipeline.md), no visible failed stage). |
| Scope boundary | The root `chat_scroll_view` package depends on `catalog_assets` and `content_model` (the embed adapter and the emoji-only body's input, [ADR 036](036-emoji-only-message-presentation.md)); the markdown library stays free of both. The earlier "no asset dependency" was always about the library. |

### Ownership and lifetime

| Object | Created by | Lifetime | Disposed by |
| ------ | ---------- | -------- | ----------- |
| `KeyValueStore` adapter, stores, content resolver, fetcher, decoder registration | Host | App or account | Host |
| Asset cache (`AssetCacheScope`; widgets read it through `AssetCacheProvider`) | Host | App-wide | Host |
| Pause layers, connectivity-restored signal | Host, fed into the cache | App | Host |
| Emoji data sources (payload, keyword source); sticker and GIF sources | Host | Account | Host |
| `ChromeThemeScope`, `GlassQuality`, speed scale | Host | App, plus per-chat nested scope | Host |
| `GlassSourceScope` | Chat screen, over chat content | Chat screen | Chat screen |
| `ComposerController`, `PanelShellController`, `PanelPresentationController`, per-page controllers | Chat screen | Chat screen | Chat screen |
| `ComposerSpec`, panel page list | Host, rebuilt from chat state, permissions and draft | Chat screen | Host |
| `bottomPadding` aggregation; `PanelEvent` handler (insert, `RecentsStore.record`) | Host | Chat screen | Host |
| Inline embed resolvers | Host, registered per scheme | Body setup | Host |

The creator disposes. A scope never disposes what it was handed; a scope that
constructs something says so.

A minimal host for an emoji-only keyboard uses `chrome_foundation`,
`content_model`, `catalog_assets`, `emoji_data` with `emoji_catalog_pack`, a
KV adapter, `panel_catalog`, `panel_shell`, `panel_pages`, `panel_presentation`
and `chat_composer`. Sticker and GIF pages add host-implemented sources;
animated media adds fetcher and decoder adapters.

## Why

- Wiring the old chrome meant constructing seven objects by hand, six dispose calls, a duplicated data-source creation and panel state in four places.
- The host owns aggregation of occluding chrome into the viewport ([host insets](../architecture/14-host-chrome-insets.md)), and package APIs name roles rather than screens ([portable surface](../agents/portable-surface.md)).
- Bodies are markdown and the viewport owns text selection ([ADR 013](013-viewport-owns-markdown-text-selection.md)), so embeds must go through body layout, not widgets or parallel offsets.

## Rejected

| Alternative | Why not |
| ----------- | ------- |
| A kit or builder package; a global service locator | The umbrella topology was rejected ([ADR 020](020-package-topology.md)); hidden dependencies |
| `WidgetSpan` embeds; `ImageProvider`-based embeds | They bypass budgets, the shared clock, pause layers and vector or animated paintables |
| An embed contract owned by `catalog_assets` and implemented by the markdown library; a micro-package for the contract | It ties the cache to one renderer; three abstract classes do not earn a package |
| Painting the alt glyphs transparent and drawing over their box | The size is uncontrollable and breaks the size rule |

## Related

- Host contract tables: each package README
- Walkthrough of the composition order and the reference host: [Host integration guide](../host-integration.md)

## Amendment (2026-12-25, proposed): the host as code to take into an app

### Context

The host under `example/` was a demo, and its code could not be lifted. The
chat screen's `State` created about 45 objects and carried the open process,
the commands and the layout. Which server the app ran on was compared as a
string at 6 sites and tested by type at 11. The outbox read message bodies
from the in-process server, so an app that implemented the sync interface
still could not replace that server. The spec is
`.scratch/production-host/spec.md`; its tickets' Comments record what was
built.

### Decision

| Area | Decision |
| ---- | -------- |
| Three kinds of code | The app's own (`feature/`, `common/`), the servers (`backend/fake/`, `backend/supabase/`), and the lab (`feature/lab/`). The app's own code names no server and no lab type. Only `feature/initialization/` and the lab import a server, and only the initialization imports the lab. `common/` imports no feature and no server, and a server imports no feature. A test reads the import lines and has no exceptions |
| The interfaces | `backend/backend.dart` declares them. It imports no feature: what the interfaces speak lies beside them or in `common/`. `backend/` is still a folder and not a package, since `common/` is the app's; it becomes one once a second real server has held to the interface |
| One backend | `AccountBackend` bundles everything asked of a server: `session`, `sync`, `feed`, `presence`, `history`, `messages`, `commands`, `notifySettings`, `push`, `uploads`, `link`, `chats`, `mentions`. One initialization step reads the build's choice and builds it. What a server cannot do is that member's answer (a refusal, a denial, a null the member documents), never a type test in a feature |
| One history | Every chat opens through one `ChatHistory` over the backend's `history` and the message cache ([ADR 051](051-local-message-cache.md)) |
| Opening a chat | `ChatRepository.open` returns an `OpenedChat`: the source, the read mark, the position, the draft. `ChatOpenController` holds the open as a sealed state and keeps what the outbox reports meanwhile |
| Per-chat composition root | `ChatSession` replaces "per-chat controllers are created per chat screen" above. It is built whole from an `OpenedChat`, in the order of `ChatSessionGroup`: feedback, viewport, rights, messages, files, actions, media, composer, bodies, debug tools, commands, search, header, reading. A group reads only earlier groups. Disposal is the reverse, and a group that fails frees the ones before it. The order is a contract, held by a test that fails each group in turn. `ChatScope` mounts the session; the screen's `State` keeps keys, focus and layout |
| Commands | A feature's commands are one headless object that returns sealed outcomes (`ChatActions`, `ChatListActions`). One place per surface shows an outcome |
| Dependencies | `Dependencies` holds process infrastructure and one typed group per owner. No field is nullable: an account without sync is `Account$Unsynced`. Only the app widget reads the container; a screen is handed its group. A test holds both rules |
| Initialization | The steps are an ordered map and hold no feature logic. A feature composes itself in `data/<feature>_composition.dart`, taking a teardown stack and what it reads, never the container |
| The lab | It fills interfaces that have do-nothing defaults (`PlaybackTuning`, `MediaTrace`, `DebugTools`), gathered in `AppLab`. One constant, `AppConfig.labBuilt`, decides whether a build carries it |

### Consequences

- An app writes one `AccountBackend` and edits the initialization; the features
  stay. The order of the members, and which folders to keep, are in the
  [Host integration guide](../host-integration.md), section 14.
- The features import each other, so they are taken together, not one by one.
- Both servers run one contract test each for `messages`, `commands` and
  `history`. A third server joins those tests.
- The composer, its panel and the media host used to be made while the chat
  loaded. They are now made in the frame the chat opens. That frame has not
  been measured.
- Every chat's rows now come from the cache, decoded on the UI isolate. That
  has not been measured on a device either.

### Decided after the review

The maintainer decided these on 2026-12-25. The code follows them.

| Point | Decision |
| ----- | -------- |
| The in-process server's row numbers | It stays on `OutboxNumbering.local`. A failed row keeps its place, nothing stored is migrated, and the outbox goes on reading `OutboxHistory` when it restores a chat. The code already does this; the plan to move the server to its own ids is dropped. Under server numbering a failed row goes below later sends ([ADR 048](048-outgoing-messages.md)), so the two servers differ here on purpose |
| Where `MessageMenuPolicy` lives | In `chat_ui`, moved from the root package; see the amendment of the same date in [ADR 020](020-package-topology.md) |
| The fakes lint and the in-process server | The lint takes any `*_fake.dart` for a test fake and flags the app's imports of the in-process server, which is production code of this host. The files of `backend/fake/` have no suffix, since the folder says it. The types keep `Parent$Fake`, and the lint does not change |
| The remaining `Demo*` and `Example*` type names | They have role names (`ChatServer*`, `SyncChatSeed`, `SeedChatHistory`, `BundledPhotos`, `AppWallpaper`, `ChatWidthThemes`). Where a package had the name already, the app's type says so: `AppMediaLoadingStyle` beside mpx's `MediaLoadingStyle` |

### Still open

- **Push.** The registry, the token source and the payload codec are declared;
  nothing registers a device or shows a push ([ADR 058](058-message-notifications.md)).
  Wiring it is a spec of its own.
- **Text styles.** The rows, separators, side counter, suggestion bar and
  confirm box do not start from `ChromeTypography`. They inherit the
  scaffold's Material style, and changing the base moves pixels.
- **The light theme.** The light presets of the bubble, markdown and
  placeholder tokens have had no design review. The app shows dark only.
- **Device checks.** None has been made on a phone or a desktop for the
  history, the open controller, the session, the reading and page-down
  controllers, the chat list and the notifications (tickets 12, 16, 17, 18, 22
  and 24, whose Comments list the steps). Time to first frame has not been
  compared with the old build.

### Rejected

| Alternative | Why not |
| ----------- | ------- |
| A package for the backend interfaces now | One real server has implemented them. The boundary would settle on a guess, and the interfaces still name the features' models |
| Asking the source's type for what a server can do | Each server added a branch in the screen and the outbox. A member's answer keeps it in the server |
| Per-chat controllers created in the screen's `State` | Their creation order was implicit, and a test of the order or of a failure halfway needed the whole screen |
| Dropping the in-process server | It is the offline mode, and the double the app's tests run on |
