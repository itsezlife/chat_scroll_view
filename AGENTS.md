# AGENTS.md

High-signal orientation for agents in **chat_scroll_view**. Read this first.
Deep detail stays behind pointers — do not treat this file as the constitution.

Monorepo: anchor-based **chat scroll** viewport (repo-root package) plus
portable libs under `packages/`. Example app is `example/` only.

## Commands

```shell
# Every gate CI runs: workspace lints, then analyze + tests per package,
# packages side by side, reported in dependency order (resolves the workspace
# first). --jobs N caps how many packages run at once.
scripts/check

# One package's whole suite: its single test entrypoint (dart test for the
# pure-Dart packages)
flutter test test/unit_test.dart
dart analyze --fatal-infos
```

Prefer package-local tests for the package you changed. Full-repo suites are
for integration claims, not every edit.

Each package's `test/unit_test.dart` imports every `*_test.dart` and runs each
`main` in a group of its own, in one process; `scripts/check` runs only that
file. A new test file is imported and grouped there (`TestEntrypointLint` fails
otherwise). The files share the process, so a test restores any global state
it changes, and a golden test calls `useGoldenBaselines('<its path>')` from
`golden_baseline`. Golden baselines are the CI runner's: on a Mac they are
skipped, never failed; compare or regenerate them with `scripts/goldens
[--update]`.
Details: [scripts/README.md](scripts/README.md).

The repo is one **pub workspace** (one `pubspec.lock`, at the root); package-local
`flutter test` / `dart analyze` still work. Append a new package to the root
`workspace:` list (literal paths, no globs). `dependency_overrides` (local
`flutter_md` at `../md`) only works at the root.

Lint rules, the fake / adapter naming conventions they read, the per-package
`tool/check` hook and the legacy baseline: [scripts/README.md](scripts/README.md).

## Package map

| Path                                     | Role                                                                      | Reach when…                                                                      |
| ---------------------------------------- | ------------------------------------------------------------------------- | -------------------------------------------------------------------------------- |
| `lib/` (`chat_scroll_view`)              | Anchor viewport; **message selection** + **text selection**; span gesture; the provisional tail's atomic move; `CachedChatHistory` (a source served from the message cache first); the chat list engine: `ChatListDataSource` (`SyncChatListDataSource`), `ChatListController` (typed listeners: open, select, folder, scroll), the widget-free `ChatListRow`, `ChatListMotion` ([ADR 055](docs/adr/055-chat-list-engine.md)); reaction chip rules: `ReactionChipForm`, `ReactionChipLayout`, `ReactionChipPolicy` ([ADR 061](docs/adr/061-message-reactions.md)); presence line rules: `ChatActivityLine`, `StatusLine` (+ `nextChange`), `GroupStatusLine`, `SendActionIndicatorKind`, `PresenceWording` ([ADR 057](docs/adr/057-presence.md)) | scroll, layout, selection membership, text subject/range, span, `rebaseTail`, cache-first history, chat list data / controller / row rules, typing / last seen / members online line forms |
| `packages/content_model`                 | Pure-Dart leaf: content key / descriptor / collection, data seams (the `MessageCache` among them), fakes + contracts; account sync's domain and seams (`SyncState`, `SyncUpdate`, `UpdateBatch`, `Difference`, `ChatSummary` + `ChatOrder`, `ChatFilters`, `SyncSource`, `SyncStore`; [ADR 053](docs/adr/053-account-sync.md)); presence: `Presence` (send actions, user statuses, own heartbeat, group online counts), `PresenceSource`, `PresencePolicy` per platform ([ADR 057](docs/adr/057-presence.md)); message notifications: `MessageNotifications` (the notice board over the sync's commits), `NotificationSink`, `PushRegistry`, `NotificationPolicy` per platform, `NoticePayloadCodec` (sealed push data) ([ADR 058](docs/adr/058-message-notifications.md)); message reactions: `Reaction`, `MessageReactions`, the overlay, tap and order policies, codecs, `ReactionSet` / `ReactorsSource` / `UnreadReactionsSource` ([ADR 061](docs/adr/061-message-reactions.md)); change signals are `package:listen` (see [ADR 023](docs/adr/023-data-layering-and-persistence.md)) | content identity, sources, stores, rich text, the update log / difference / chat list summaries, typing / online / last seen, notifications / push / badge |
| `packages/message_media`                 | Message media display: message media policy, media layouts and their transitions, cells, chrome slots, file stack, link preview card, optional bubble layout, per-chat media state, item semantics ([ADR 047](docs/adr/047-message-media.md)) | mosaic / box geometry, media cells, spoiler, status control, body part hits, link preview card |
| `packages/chat_capabilities`              | Pure-Dart leaf: what the user may do in one chat (outcomes, denial reasons, bit-flag sets), `MessageEditPolicy` (what may be edited or replaced in a sent message), the denial feedback hooks, its `capabilities` diagnostics ([ADR 049](docs/adr/049-chat-capabilities.md)) | rights, slow mode, protection, limits, the edit right and window, denied forms, `CapabilityFeedback` |
| `packages/chat_outbox`                    | Outgoing messages over mpx publish jobs: status, the provisional tail's id strategies, the `chat.send` publisher over the host's sender, cancel / retry / delete, edits of sent messages (`ChatEdits`, with media too), restart, send origin, row appearance policy, `OutboxChatBinding` (one chat's data source bound to the outbox; seams `OutboxRowAdapter`, `OutboxNumbering`, `OutboxHistory`, `OutboxIdStore`), `debugSnapshot`; fakes in `testing.dart` ([ADR 048](docs/adr/048-outgoing-messages.md)) | sending, failed / retry, the provisional tail and `rebaseTail` callers, echo matching, placing the server's messages, row numbering, restart, send origin |
| `packages/chat_ui`                       | The chat's own UI, one package for all of it (ADR 020 amendment 2026-11-29): first the chat-wide media viewer (media lists, gallery, origins, chrome, `ChatMediaViewer.open`); `HeldOpen` (a page pushed at the tap whose transition waits for its first frame), `ChatOpeningPolicy` / `ChatOpeningController` / `ChatOpeningArea` (its page until the chat is there); the chat list skin (`ChatListController` over the headless `ChatList`, `ChatListView`, `ChatListCell` presets); the in-app notice banner (`InAppNoticeController`, `InAppNoticeHost`, `InAppNoticeBanner`); a message's reaction chips (`ReactionChips`, [ADR 061](docs/adr/061-message-reactions.md)); the message menu's policy (`MessageMenuPolicy`: which entries, per state, right and platform); an open chat's rules without widgets: `ChatReadTracker`, `PageDownController`, `ChatBackLadder`, `ChatHeaderController`, `EmojiInteractionBatcher`, `UnreadBoundaryController`, `ChatReadingPositionKeeper`; the player bar (`PlayerBarController`, its row `PlayerBarRow`, [ADR 064](docs/adr/064-header-panel-stack-and-floating-media-host.md)); the ready transcription (`ClipTranscription`, `TranscriptionRoutePolicy`, `TranscriptStore`, [ADR 065](docs/adr/065-speech-in-the-chat.md)); the settings of speech (`SpeechSettingsController`, `SpeechSettingsSections`, `SpeechPrivacySurface`) | transcripts of voice messages (route, access, kept texts), the player bar, viewer paging the whole chat, media history scan, opening a chat with its rows, chat list rows / badges / reorder motion, reaction chips, message menu entries, read marks, page-down, back order, header mode, unread separator, reading position, new chat UI or headless chat behaviour |
| `packages/chrome_foundation`             | Leaf: palette, token groups, theme scope, motion, strings, icons, glass, chrome scrim, width / input class; the listenable bridge (a pure-Dart `package:listen` signal seen as Flutter foundation's, [ADR 020](docs/adr/020-package-topology.md) M14 amendment); the chrome menu family: one menu core (entries, gesture policy, anchored fit) under the glass and classic looks, embeddable as `ChromeMenuBody` ([ADR 054](docs/adr/054-chrome-menu-family.md)); the peek core: `PeekPolicy` table, `PeekSession` runtime, `PeekCardFrame` ([ADR 056](docs/adr/056-peek.md)); the counter roll: `ChromeCounterRoll` (headless), `ChromeCounterMotion` presets (row, tab, side control), `ChromeCounterBadge` ([ADR 059](docs/adr/059-chat-list-next.md)); the cue door: `ChromeCues`, a named moment to a haptic and a sound per platform, the only way to a haptic from a package ([ADR 063](docs/adr/063-audio-in-the-chat.md)); the header panel stack: `HeaderPanelController`, `HeaderPanelPolicy`, `HeaderPanelStack` ([ADR 064](docs/adr/064-header-panel-stack-and-floating-media-host.md)) | haptics or a short sound, rows under a screen's header and the list's inset, theme, glass, scrim, width / input class, motion, strings, a pure-Dart seam's signal in a Flutter package, a control's menu (tap or hold-and-slide), any popup or overflow menu, an anchored overlay's fit, a press-and-hold preview (chat, sticker) with its menu, any counter pill that rolls |
| `packages/content_assets`                | Chat content on mpx's asset cache by `ContentKey`: `ContentAssetScope` (media to mpx, glyphs to the atlas), `ContentAssetView`, inline embeds, chat presets, key / descriptor / resolver mapping | attaching content, embeds in text, panel / chat presets |
| `packages/glyph_atlas`                   | Baked glyph atlas of colour emoji over `mpx_core`'s `AtlasSprite`: bake, pages, residency, disk cache | atlas / bake, glyph pages                                                        |
| mpx (git, [github.com/itsezlife/mpx](https://github.com/itsezlife/mpx)) | Media set the chat consumes: `mpx_core` (asset cache, pipeline, clock, textures, image codecs), `mpx_lottie`, `mpx_video_decoder`, `http_bytes_cache`, `mpx` (fetch adapter); pinned to one commit in every pubspec | paintables, readiness, budgets, decoders, bytes cache — change them in mpx |
| `packages/chat_wallpaper`                | Leaf: chat wallpaper model, codec, freeform renderer, motion, view, service fills | wallpaper fills, patterns, pictures, motion, resize behaviour ([ADR 040](docs/adr/040-chat-wallpaper.md)) |
| `packages/panel_catalog`                 | Panel catalog viewport                                                    | emoji/sticker/GIF grid, section layout, leaf hit, snapshot                       |
| `packages/emoji_data` / `emoji_catalog_pack` | Emoji logic and glyph probe / generated catalog and keyword packs     | emoji search, variants, probe, generator                                         |
| `packages/kv_shared_preferences`         | `shared_preferences`-backed `KeyValueStore`                               | persistence adapter only                                                         |
| `packages/account_cache_drift`           | The account cache in drift: `DriftMessageCache` and `DriftSyncStore` (sync state, chat summaries, messages; one transaction per apply) over tables a host's own database includes (`account_cache.drift`, modular generation), `AccountCacheMigration` (a failed or missing step drops the whole group, never the host's tables), `trim`; the host owns the database ([ADR 051](docs/adr/051-local-message-cache.md), [ADR 053](docs/adr/053-account-sync.md)) | the device's copy of the account (messages, chat list, sync cursor), the cache's DDL, host tables beside it |
| `packages/swipe_pager`                   | Leaf: horizontal pager with the reference's swipe slop / direction rule, settle, keep-alive policy | swipeable pages anywhere (the panel's type pages first)                         |
| `packages/panel_shell` / `panel_pages` / `panel_presentation` | Panel shell + page registry / catalog pages / presentation kinds and policy | panel tabs, search, pages, popup / docked / keyboard replacement, occupancy |
| `packages/chat_composer`                 | Slot-based composer, input controller, entity text, formatting commands, selection menu | composer slots, input, queries, formatting                          |
| `packages/composer_editable`             | Leaf: the composer's one editable (patched Flutter text field)            | field gestures, handles, magnifier, re-vendor                                    |
| `packages/attach_model`                  | Pure-Dart leaf: the attach selection, limits, send options, the send plan, the edited item (an editor's opaque result and its derived output), per-platform attach policy ([ADR 046](docs/adr/046-media-picker.md)) | picked items, send options, album grouping, edited items, attach drafts |
| `packages/attach_sheet`                  | The attach UI: the mobile sheet and its pages, the caption panel, the desktop / web confirm box, the camera's review, the media editor's wiring ([ADR 046](docs/adr/046-media-picker.md), [ADR 060](docs/adr/060-media-editor-wiring.md)) | attach sheet, gallery / files pages, confirm box, sending picked media, opening the editor |
| `packages/bulletins`                     | Bulletins: per-surface controller (commit on leave), host mount, platform policy, builders | transient notices, Undo feedback ([ADR 045](docs/adr/045-bulletins.md))           |
| `packages/golden_baseline`              | Test support: golden baselines held to the CI runner (`useGoldenBaselines`) | adding or regenerating a golden test                                              |
| `packages/viewport_scroll`               | Leaf: scroll physics (fling, edge effect) and their runtime, keyboard scroll keys; shared by the chat and the panel catalogue | fling, overscroll edge effect, arrow / page / Home / End scrolling |
| `packages/attach_model` / `attach_sheet` | Pure-Dart attach selection, limits, send options and send plan / the sheet a user picks media and files from ([ADR 046](docs/adr/046-media-picker.md)) | picking and grouping media, caption placement, the attach sheet and its pages |
| `packages/rich_clipboard`                | `RichClipboard` adapter: rich text on the system clipboard as plain text and HTML | copy / paste with entities |
| `example/`                               | The working host, written to be taken into an app: `lib/src/feature/` (the app's own code, names no server), `lib/src/backend/` (`AccountBackend` and its in-process and Supabase servers), `feature/lab/` (debug tools). Not the portable contract; layout in [example/README.md](example/README.md) | host wiring, a server behind the seams, app screens, launch flags, debug tools |
| `scripts/`                               | `scripts/check` entry + the workspace lints (`workspace_check` package)   | CI gates, dependency direction, re-export / fakes rules                          |
| `tdesktop/`                              | Read-only Telegram Desktop checkout (full, with `Telegram/lib_*`)         | desktop selection parity analysis                                                |
| `telegram-ios/`                          | Read-only Telegram-iOS checkout (full, every submodule)                   | iOS chat / selection / media parity analysis                                     |
| `Telegram/`                              | Read-only Telegram Android checkout                                       | Android parity analysis (TMessagesProj)                                          |
| `tweb/`                                  | Read-only Telegram Web (tweb) checkout                                    | web parity analysis — read it here, not from GitHub                              |

## Selection (load-bearing)

**Selection policy** chooses mobile vs desktop/web entry, nesting, dismiss, and
Copy — not a universal “message-then-text” law. The viewport owns markdown
**text selection** ([ADR 013](docs/adr/013-viewport-owns-markdown-text-selection.md)).

| Branch                                                                                                                     | Doc                                                                 |
| -------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| Glossary (_Message selection_, _Text selection_, _Text selection subject_, _Selection policy_, _Selection interaction_, _Span yield_, _Inline hit_, _Body part hit_, _Link preview_, _Spoiler state_, _Emoji-only body_, _Tap highlight_, _Smooth text contour_, _Fenced code block header_; _Body linkify_ and _Linkify policy_ are retired, see _Entity detection_ in the Content glossary) | [CONTEXT.md](CONTEXT.md)                                            |
| Fenced code blocks, cursors & press / tap highlight                                        | [ADR 014](docs/adr/014-fenced-code-interaction-and-smooth-contour-highlight.md)    |
| Engine-owned markdown text selection (supersedes optional bridge)                                                          | [ADR 013](docs/adr/013-viewport-owns-markdown-text-selection.md)    |
| Per-body scope owns continuous text gestures (yield after gate)                                                            | [ADR 015](docs/adr/015-per-body-scope-owns-continuous-text-gestures.md) |
| Entity detection host-invoked (not viewport paint); mention / hashtag inline hits                                           | [ADR 017](docs/adr/017-body-linkify-host-invoked.md)                |
| Spoiler and mention inline styles                                                                                          | [ADR 037](docs/adr/037-spoiler-and-mention-inline-styles.md)        |
| Emoji-only message presentation                                                                                            | [ADR 036](docs/adr/036-emoji-only-message-presentation.md)          |
| Cross-platform policy (supersedes mobile-only ADR 010)                                                                     | [ADR 012](docs/adr/012-cross-platform-selection-policies.md)        |
| Mobile message-then-text path (historical; mobile strategy)                                                                | [ADR 010](docs/adr/010-message-then-text-selection.md)              |
| Span gesture (viewport-owned long-press)                                                                                   | [ADR 003](docs/adr/003-viewport-owned-span-gesture.md)              |
| Feature scratch (spec + issues)                                                                                            | [`.scratch/chat-md-selection/`](.scratch/chat-md-selection/spec.md) |
| Desktop reference behavior                                                                                                 | [tdesktop/REFERENCE.md](tdesktop/REFERENCE.md)                      |
| iOS reference behavior                                                                                                     | [telegram-ios/REFERENCE.md](telegram-ios/REFERENCE.md)              |

## Package architecture (load-bearing)

The package set and dependency direction are fixed by
[ADR 020](docs/adr/020-package-topology.md); a package it lists that is absent
from `packages/` has not landed yet. `scripts/check` enforces the rules.

| Branch                                                                                   | Doc                                                                   |
| ---------------------------------------------------------------------------------------- | --------------------------------------------------------------------- |
| Glossaries                                                                               | [Content and Assets](docs/content/CONTEXT.md), [Chat Chrome](docs/chrome/CONTEXT.md), [Panel Catalog](docs/panel-catalog/CONTEXT.md), [Attach](docs/attach/CONTEXT.md) |
| Content identity, collections                                                            | [ADR 021](docs/adr/021-content-identity-and-collections.md)           |
| Asset cache, media pipeline, glyph atlas (cache and pipeline now in mpx)                 | [ADR 022](docs/adr/022-asset-cache-and-media-pipeline.md), mpx ADRs 0002 / 0003 |
| Data seams, catalog shipping, persistence                                                | [ADR 023](docs/adr/023-data-layering-and-persistence.md)              |
| Panel catalog public seams (amends ADR 006)                                              | [ADR 024](docs/adr/024-panel-catalog-seams.md)                        |
| Panel shell, pages, state ownership (supersedes parts of ADR 007)                        | [ADR 025](docs/adr/025-panel-shell-and-pages.md)                      |
| Composer (commands, selection menu, lists)                                               | [ADR 026](docs/adr/026-composer-model.md)                             |
| Composer editable: the Flutter fork, divergences, re-vendor                              | [ADR 038](docs/adr/038-composer-editable-fork.md)                     |
| Rich-text wire, length budget, mention trust, drafts                                     | [ADR 034](docs/adr/034-rich-text-wire-and-persistence.md)             |
| Markdown engine fork (`itsezlife/md`), git ref, conformance                              | [ADR 035](docs/adr/035-markdown-engine-fork.md)                       |
| Theme tokens, glass, motion                                                              | [ADR 027](docs/adr/027-foundation-theme-glass-motion.md)              |
| Panel presentation, occupancy, IME (supersedes the inset parts of ADR 007)               | [ADR 028](docs/adr/028-panel-presentation.md)                         |
| Host composition root, inline embeds; the host as code to take into an app (`AccountBackend`, `ChatSession`, import direction) | [ADR 029](docs/adr/029-host-integration.md)                           |
| Fakes, contracts, gates                                                                  | [ADR 030](docs/adr/030-testing-policy.md)                             |
| Strings, RTL, semantics, shortcuts                                                       | [ADR 031](docs/adr/031-localization-accessibility-and-input.md)       |
| Outgoing messages, provisional tail, `rebaseTail`, send origin                           | [ADR 048](docs/adr/048-outgoing-messages.md)                          |
| Local message cache: complete spans, cache first then refresh, disposable cache          | [ADR 051](docs/adr/051-local-message-cache.md)                        |
| Account sync: update log, gap rule, difference, chat summaries, the account cache      | [ADR 053](docs/adr/053-account-sync.md)                               |
| Chrome menu family: one core, glass and classic looks, per-platform motion (supersedes ADR 052) | [ADR 054](docs/adr/054-chrome-menu-family.md)                         |
| Chat list engine: data source, typed-listener controller, row rules in the root package; `MessagePreview`; skin in `chat_ui` | [ADR 055](docs/adr/055-chat-list-engine.md)                         |
| Chat list next: swipe actions, archive (row, page, pull), folders as chat filters (`ChatListScope`), counter roll, reaction badge | [ADR 059](docs/adr/059-chat-list-next.md)                         |
| Media picker: attach sheet and pages, confirm box, attach selection, send plan; the Files page hosting the media set's file browser | [ADR 046](docs/adr/046-media-picker.md), [ADR 062](docs/adr/062-file-browser-on-the-files-page.md) |
| Message reactions: whole picture and overlay, tap policy and limits, reaction set and roles, chips, flight, picker, reactors, unread reactions | [ADR 061](docs/adr/061-message-reactions.md)                     |
| Peek: one press-and-hold preview core (policy table, session, card frame, embeddable menu); content preview and chat preview on it | [ADR 056](docs/adr/056-peek.md)                                       |
| Presence: send actions, user status, own heartbeat, per-platform presets, privacy buckets, group online | [ADR 057](docs/adr/057-presence.md)                                   |
| Message notifications: notice board projection, sink and push seams, per-platform presets, sealed push wire, settings split, in-app banner | [ADR 058](docs/adr/058-message-notifications.md)                      |
| Media editor wiring: the editor's result in `attach_model`, entries, host slots, replacing sent media (the editor itself: mpx ADR 0014) | [ADR 060](docs/adr/060-media-editor-wiring.md) |
| Audio in the chat (proposed): voice, audio and round items, waveform, content opened, view once, transcription, rows over an item playback seam, the record control, the full player, the cue door (the headless parts: mpx ADR 0015 to 0018) | [ADR 063](docs/adr/063-audio-in-the-chat.md) |
| Header panel stack (built) and floating media host (proposed): the player bar as one row, a tap as a navigation intent, the round's float | [ADR 064](docs/adr/064-header-panel-stack-and-floating-media-host.md) |
| Speech in the chat (built; not checked on a phone): model and language states of a transcript, the route between the device and a server, kept transcripts, the field of live text over a recording, the words of a chat that was left, the settings rows and the privacy text; the engine and its models are mpx ADR 0019 and 0020 | [ADR 065](docs/adr/065-speech-in-the-chat.md) |
| Native media decoding (moved to mpx: `mpx_lottie`, `mpx_video_decoder`; mpx ADR 0003)    | [ADR 042](docs/adr/042-native-media-decoding.md)                      |
| Platform texture frames (moved to mpx: `mpx_core`; mpx ADR 0003)                         | [ADR 043](docs/adr/043-platform-texture-frames.md) |

**Package invariants**

- No package re-exports another package's API; hosts import what they use.
- `content_model`, `chrome_foundation` and `composer_editable` depend on no
  workspace package (`listen`, which `content_model` and `chrome_foundation`
  declare, is an external one); `chat_composer` is `composer_editable`'s only
  dependent.
- `panel_shell`, `panel_pages` and `panel_presentation` never depend on data
  payloads, codecs or fetchers; `panel_catalog` never depends on
  `chrome_foundation` and never imports atlas types.
- Fakes are exported only from `testing.dart`; production code never
  downcasts to a fake or a concrete cache.
- A leaf that fails keeps the best picture stage it reached (preview, thumbnail or first frame); there is no failed picture. A surface that shows a status control turns it back to download, which is the retry. A leaf without a control (glyphs, panel cells, embeds in text) shows nothing more.
- Every route, overlay and popup a package pushes puts a `ChromeTextRoot`
  (or `ChromeSheetRoot`) at its page's root, and text styles start from
  `ChromeTypography.of(context)`, never a bare `TextStyle`; surface tests
  call `expectChromeText` (`chrome_foundation/testing.dart`).

**Invariants agents must not silently reverse**

- Character-range text stays **one message** in the chat list (no article-style
  multi-message ranges).
- Viewport owns markdown **text selection** (ADR 013); new work lands on the
  public selection facade in `chat_scroll_view`.
- Policy strategies are pure Dart (`$Mobile` / `$Desktop` shape) — not
  `_vm`/`_js` forks unless a real native/web spirit differs.
- Copy **feedback UI** is app-side; the facade exposes **selection
  interactions** (`ChatSelectionInteraction` via `onInteraction` /
  listeners), not Material toasts.
- **Entity detection** (the former body linkify) is host-invoked at send and as
  a receive-time fallback; the viewport never auto-detects bare URLs, usernames
  or hashtags on paint ([ADR 017](docs/adr/017-body-linkify-host-invoked.md)).

## Domain and architecture

| Branch                                         | Doc                                                            |
| ---------------------------------------------- | -------------------------------------------------------------- |
| Contexts and relationships                     | [CONTEXT-MAP.md](CONTEXT-MAP.md)                               |
| Chat Scroll glossary                           | [CONTEXT.md](CONTEXT.md)                                       |
| Panel Catalog glossary                         | [docs/panel-catalog/CONTEXT.md](docs/panel-catalog/CONTEXT.md) |
| Content and Assets glossary                    | [docs/content/CONTEXT.md](docs/content/CONTEXT.md)             |
| Chat Chrome glossary                           | [docs/chrome/CONTEXT.md](docs/chrome/CONTEXT.md)               |
| Runtime constitution (scroll/layout/animation) | [docs/architecture/index.md](docs/architecture/index.md)       |
| How to consume domain docs                     | [docs/agents/domain.md](docs/agents/domain.md)                 |
| ADRs (policy)                                  | [docs/adr/](docs/adr/)                                         |
| Host integration guide (packages, order, lifetimes) | [docs/host-integration.md](docs/host-integration.md)      |

Read the architecture bundle **before** changing scroll, layout, day headers,
or animations. Read ADR 012 and ADR 013 **before** changing selection
entry/exit/Copy or text-selection ownership.

## Portable surface

Package APIs and shipped docs name **glossary** terms and **roles** (host,
scope, policy, subject). Contracts only — no product screen inventories.

- [docs/agents/portable-surface.md](docs/agents/portable-surface.md)
- [docs/agents/agnostic-documentation.md](docs/agents/agnostic-documentation.md)

## Porting from the reference

An animation, a gesture or a surface the reference draws per frame is ported
as its draw code, line by line, and accepted by a recording beside the
reference; never rebuilt from extracted constants.

- [docs/agents/reference-ports.md](docs/agents/reference-ports.md)

## Issue tracker and triage

| Branch                                        | Doc                                                          |
| --------------------------------------------- | ------------------------------------------------------------ |
| `.scratch/<feature>/` specs + numbered issues | [docs/agents/issue-tracker.md](docs/agents/issue-tracker.md) |
| Status strings (`needs-triage` … `wontfix`)   | [docs/agents/triage-labels.md](docs/agents/triage-labels.md) |

## Agent skills (this repo)

| Skill                                      | When                                                            |
| ------------------------------------------ | --------------------------------------------------------------- |
| `think` (global: `~/.agents/skills/think/`) | Design / structure / Dart-Flutter canon before non-trivial code |
| `control` (global: `~/.agents/skills/control/`) | Controller state (sealed phase, no new Freezed), `handle`, scopes, `select` / `StateConsumer`; rule in `.claude/rules/state-management.md` |
| `.claude/skills/telegram-java-to-flutter/` | Porting from Telegram Android Java                              |

Think map: `~/.agents/skills/think/index.md`
(`foundation` + `patterns` always; `dart-flutter` when editing Dart).
Shared Agent Skills path — visible to Cursor, OpenCode, and other clients that load `~/.agents/skills/`.
