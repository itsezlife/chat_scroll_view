# ADR 050: Diagnostics events

Every chat package reports what it does as structured **diagnostics
events**: a level, a category, a closed operation, correlation ids and a few
numeric or short fields. One contract, `ChatDiagnostics` / `ChatEvent`, lives
in `content_model`, so chat packages emit through the shared leaf (only
`chat_capabilities` takes a new edge to it). The
policy is the one the bytes cache already uses: `silent` by default,
`developer` for `dart:developer` logging, `onEvent` for host routing. No
package logs user content. The example keeps the events in an on-disk ring
buffer with a Logs screen and an export, and device checks attach an
exported log.

**Status**: Accepted (2026-11-26, maintainer; decided in the
message-media-transfers map, ticket 27)  
**Date**: 2026-11-26  
**Relates to**: [ADR 020](020-package-topology.md) (rule 9 amended: `chat_capabilities` → `content_model`),
[ADR 023](023-data-layering-and-persistence.md) (`content_model` as the shared leaf),
[ADR 030](030-testing-policy.md) (fakes in `testing.dart`),
[ADR 041](041-engine-trace-seam.md) (timeline traces),
[ADR 047](047-message-media.md), [ADR 048](048-outgoing-messages.md),
[ADR 049](049-chat-capabilities.md) (the emitting packages),
mpx ADR 0012 (`MpxDiagnostics`, the media side of the same model)

Specs: the Diagnostics sections of `.scratch/chat-capabilities/spec.md` and
`.scratch/message-media-display/spec.md`; the other chat specs add theirs.

## Context

Outgoing messages, uploads, rebases, capabilities and media layout run mostly
out of sight: across restarts, in background envelopes, between the engine
and the host. Device checks of those paths need to show what happened, in
which order, for which message, and where it went wrong. The packages had no
shared way to say so; the bytes cache had its own `BytesDiagnostics` with a
policy and a typed event, and the media side's example had a log journal.
Diagnostics added after the fact miss the paths that matter.

## Decided

### Event

| Area | Decision |
| ---- | -------- |
| Shape | `ChatEvent`: `time`, `level`, `category`, `op`, correlation ids, `fields`, optional `error` and `stackTrace`. |
| Levels | `trace`, `debug`, `info`, `warning`, `error`. |
| Categories | A closed set: `capabilities`, `media`, `linkPreview`, `outbox`, `rebase`, `save`, and the others the chat specs add. A category is added by amending this ADR. |
| Operations | `content_model` declares only the operation contract, a `DiagnosticOp` interface (a stable `name`). Each emitting package keeps its own closed enum implementing it (for example `denied`, `layoutComputed`, `resolveCancelled`, `rebaseTail`), so the shared leaf knows no package's operations. An operation is what happened, never a free-form message. |
| Correlation ids | Optional strings: `chatId`, scroll id (the engine's message id), `clientMessageId`, `MediaItemId` (its string form), `MediaKey` (its stable string). They let one message or one item be followed through every package and into mpx's events. |
| Fields | Numbers, booleans, enum names and short strings: sizes, counts, durations, attempts, reasons, codes. |
| No user content | Never message text, captions, file names, URL paths, queries or fragments, tokens or credentials. A URL is reported by its host only. |

### Policy and sinks

| Area | Decision |
| ---- | -------- |
| Policy | `ChatDiagnostics`, in the shape of the bytes cache's `BytesDiagnostics`: `silent()` (the default), `developer()` (`dart:developer` log, one name per category), `onEvent(callback)` (the host routes events). |
| Reach | Process-wide: `ChatDiagnostics.current`, set once by the host at start, as `BytesDiagnostics.current` is; packages read it at the call site and take no diagnostics parameter. Tests that change it restore it (the packages' tests share one process). |
| Cost | `silent` costs one level check per call site; fields are built only after the check passes. |
| Host callback | Must not throw; a throw is caught inside the report so diagnostics never fail the path they describe. |
| Release | Packages send nothing anywhere themselves. A release host may keep `warning` and `error` through `onEvent`, for example into a crash reporter. |
| Testing | `RecordingDiagnostics` in `content_model`'s `testing.dart` records every event; a test installs it as `ChatDiagnostics.current` and restores the previous policy in its tear-down. Every issue tests the events of its paths through it. |
| Bridge | The host bridges mpx's `MpxDiagnostics` and the bytes cache's `BytesDiagnostics` into the same journal, so one log holds a message from the composer to the upload. |

### Inspection and traces

| Area | Decision |
| ---- | -------- |
| Snapshots | Stateful packages expose a debug description without user content: `capabilities.debugDescribe()` for chat capabilities, `outbox.debugSnapshot(chatId)` for the outbox (ADR 048). |
| Traces | Timeline sections follow [ADR 041](041-engine-trace-seam.md): compiled in only by `--dart-define=chat_scroll_view.trace=…`, enum names under `chat_scroll_view.<section>`, empty in the default build. Each package keeps its own internal section enum under that namespace. |

### On device (the example)

| Area | Decision |
| ---- | -------- |
| Journal | A ring buffer on disk (default 20 MiB), written in batches and flushed at once on `warning` and `error`, so the minutes before a kill survive. |
| Logs screen | Filters by category, level and correlation id, including "logs of this message" opened from a message; export of a file through the share sheet. |
| Device checks | A device check result attaches an exported log; a scenario without a log is not checked. |

### How specs and issues absorb it

Every code path emits the events of its category; an error without an event
is a defect. Each chat spec carries a Diagnostics table (category, operation,
level, fields, correlation ids). Each issue's acceptance includes its events,
tested with `RecordingDiagnostics`.

## Why

- One contract in the shared leaf lets every chat package emit with one new
  edge at most, and one vocabulary lets one log follow a message across
  packages.
- Closed operations and correlation ids make logs filterable and testable;
  free-form strings are neither.
- The bytes cache's policy shape is already understood by hosts and costs one
  check when off.
- A ring buffer on disk is the only record of what happened before a kill or
  a background expiry.
- Keeping user content out makes a log safe to export and share.

## Rejected

| Alternative | Why not |
| ----------- | ------- |
| A diagnostics package of its own | A new edge into every chat package for a handful of types; `content_model` is already the shared leaf |
| A diagnostics parameter on every controller | Threads one value through every constructor for no gain; the host sets one policy per process |
| Every category's operations in `content_model` | The shared leaf would change with every package's paths |
| Free-form log strings (`print`, a logger per package) | Not filterable by message, not testable, easy to leak content |
| Packages writing to a crash reporter or a file | Routing is the host's; packages stay free of sinks |
| Diagnostics added after the features | The paths that need them most would be the last to get them |
| Logging URLs or text for context | Leaks user content into exported files |

## Consequences

- `content_model` gains `ChatDiagnostics` (with `current`), `ChatEvent`,
  the category set, the `DiagnosticOp` interface and the correlation ids,
  with `RecordingDiagnostics` in `testing.dart`.
- `chat_capabilities`, `message_media`, `chat_outbox`, `chat_composer`,
  `attach_sheet`, `panel_shell` and the root engine emit their categories'
  events. `chat_capabilities` takes a `content_model` edge for it
  ([ADR 020](020-package-topology.md) rule 9, amended); no other edge
  changes.
- The example gains the on-disk journal, the Logs screen with correlation
  filters and export, and the bridges from `MpxDiagnostics` and
  `BytesDiagnostics`.
- Every chat spec gains a Diagnostics table; every issue tests its events;
  device checks attach a log.

## Amendment (2026-11-26, accepted): `jobId` and the `overlay` category

Decided with the maintainer while slicing the chat-outbox,
draft-options-overlay and media-save specs (acceptance-3 §5 in the
message-media-transfers map).

| Area | Decision |
| ---- | -------- |
| Correlation ids | `ChatCorrelation` gains an optional `jobId`: the publish job's id for the outbox, the save job's id for a save. Chat events for a job then join mpx's events for the same job, which carry `jobId` too. |
| Categories | `overlay` joins the set, for the draft options overlay and the chrome scrim. The scrim's operations are `overlay` operations prefixed `scrim`, not a category of their own. |
| The leaf | `chrome_foundation` stays a leaf and emits nothing: `ChromeScrim` reports its phases (captured, still ready, still skipped, dismissed, cancelled, disposed, capture failed) through a callback its owner passes, and the owner emits the `scrim…` events with an `owner` field. |

Checked against the code (2026-11-28): `overlay` is in `ChatEventCategory`;
`ChromeScrim` reports its seven phases through `onPhase` (`ValueChanged<ChromeScrimPhase>`),
and the two stills' phases carry `glassSource`; `chat_composer` and
`panel_pages` emit them with owners `draftOptions` and `contentPreview`.
`panel_presentation` also emits `overlay` / `occupancyHold`, which the
amendment's wording does not name.

Checked against the outbox (2026-11-28): its events carry `jobId`, the publish job's id as a string, wherever a job exists, and its `chatId`, `clientMessageId`, scroll id, `MediaItemId` and `MediaKey` as the spec's table says. mpx's events for the same job carry the same `jobId`.

## Amendment (2026-11-27, accepted): the `diagnostics` category

Found implementing the example's log journal (chat-capabilities ticket 17):
the journal reports its own steps (opened, restored with a count, exported,
a store that failed) and is tested through `RecordingDiagnostics`, so they
need a category, and none of the set fits.

| Area | Decision |
| ---- | -------- |
| Categories | `diagnostics` joins the set, for the host's diagnostics pipeline itself: a journal opening, restoring what a previous run kept, exporting, a store failing. |
| Loops | A journal never reports from the path that records an event: a store failure is reported once, after the store is switched off, so the report cannot fail and report again. |

## Amendment (2026-11-29, proposed): the chat-wide viewer's `media` events

`chat_ui` emits through the shared leaf under the existing `media` category,
with its own closed enum `ChatMediaViewerOp` (example-restructure tickets 02
and 03). No category is added.

| Operation | Level | Fields | Correlation |
| --------- | ----- | ------ | ----------- |
| `viewerWindow` | debug | `load` (`around`, `older`, `newer`, `refresh`), `filter` (`pictures`, `animations`), `skippedBefore` and `skippedAfter` (each left out while the history does not know it yet), `loaded` | `chatId`, scroll id and `MediaItemId` of the entry the load was asked around |
| `viewerAlone` | debug | `why` (`failed`, `noList`), `items` (the message's pictures) | `chatId`, scroll id and `MediaItemId` of the entry opened |

## Amendment (2026-11-30, proposed): the `navigation` category

Found on device feedback N1 (placeholder rows at the chat's end after a
scrollbar jump through many chunks): the journal had no record of fetches,
evictions, placeholders or the scroll to the bottom, so it could not show the
cause. The root engine emits them under a new category with its own closed
enum `ChatNavigationOp`. Ids, chunk indices, counts and durations only.

| Operation | Level | Fields | Correlation |
| --------- | ----- | ------ | ----------- |
| `chunkRequested` | debug | `fromId`, `toId`, `chunks`, `attempt`, `unconfirmedThrough` | none |
| `chunkServed` | debug | `fromId`, `toId`, `rows`, `absent`, `durationMs` | none |
| `rowsUnserved` | warning | `chunk`, `returned`, `heldBeforeEviction`, `unconfirmedMissing`, `unconfirmedThrough` | scroll id of the first missing unconfirmed row |
| `chunkFailed` | warning | `fromId`, `toId`, `attempt`, `retryInMs`, `error` (type only) | none |
| `chunkEvicted` | debug | `chunk`, `rows`, `pass` (`outsideLayout`, `overBudget`), `layout`, `budget` | none |
| `placeholdersShown` | debug | `rows`, `firstId`, `lastId`, tail fields | none |
| `placeholdersStuck` | warning | `rows`, `firstId`, `lastId`, `durationMs`, `chunks` (index:status), `fetchInFlight`, tail fields | scroll id of the first placeholder |
| `placeholdersCleared` | debug | `durationMs`, `peak` | none |
| `navigateRequested` | debug | `toNewest`, `atTail`, `loadPolicy` | target scroll id |
| `navigateSettled` | debug; warning when `toNewest` and not `atTail` | `path`, `durationMs`, `toNewest`, `atTail`, `anchorId`, `lastVisibleId` | target scroll id |
| `scrollbarGrab` | debug | `phase` (`start`, `end`), `press` (start), `anchorId`, `jumps` and tail fields (end) | none |

Tail fields: `newestId`, `newestLoaded`, `chunksHeld`, `provisional`,
`firstProvisionalId`, `held`, `unconfirmedThrough`.

## Amendment (2026-11-30, proposed): the `attach` category

Found on device feedback P7 (a camera shot sent from the attach sheet's
camera viewer did nothing, and closing the sheet then showed a failed message
with no media): nothing recorded the sheet's way from a capture to a send, so
a journal could not show where it stopped. `attach_sheet` emits it under a new
category with its own closed enum `AttachSendOp`. Kinds, counts and outcomes
only; a capture is correlated by its local key (a random id), never a path or
a library id. What follows an accepted send stays the outbox's (`accepted`,
`jobCreated`, `failed`) and the transfer engine's (`itemStage`).

| Operation | Level | Fields | Correlation |
| --------- | ----- | ------ | ----------- |
| `captureStored` | debug | `kind` (`photo`, `video`), `poster`, `captures` | the capture's media key |
| `captureSelected` | debug | `result` (`selected`, `deselected`, `refused`), `reason`, `selected` | the capture's media key |
| `captureReleased` | debug | `why` (`takenBack`, `removed`, `unsent`, `afterClose`) | the capture's media key |
| `sendPressed` | info | `result` (`accepted`, `alreadySent`, `empty`, `captionTooLong`, `denied`, `oneSend`, `waiting`), `items`, `captures` | none |
| `sheetClosing` | debug | `outcome` (`send`, `cancelled`, `custom`), `covered` (surfaces over the sheet closed first) | none |
| `sourceResolved` | debug; warning when the source is gone or would not download | `source` (`library`, `capture`, `edited`, `other`), `result` (`leased`, `missing`, `downloadFailed`, `noLibrary`, `asIs`) | a capture's media key |

The attach editor and the draft session emit under the same category with
their own closed enum `AttachEditOp` (2026-12-24,
[ADR 060](060-media-editor-wiring.md)). Never a file name, a path or a recipe:

| Event | Level | Fields |
| ----- | ----- | ------ |
| `itemEdited` | debug | `result` (`edited`, `untouched`), `selected` |
| `filesSwept` | debug | `files` |
| `fileNotDeleted` | warning | the error |
| `draftNotKept` | warning | the error |
| `draftRestored` | debug | `lost`, `unedited` |

`attach_model`'s draft store emits under the same category with its own closed
enum `AttachDraftOp` (2026-12-24, [ADR 060](060-media-editor-wiring.md)), all
warnings, correlated by the draft's chat key: `draftDecodeFailed` (`reason`,
the field at fault; the record stays until it is discarded),
`recipeMissing`, `fileNotReleased` (the error).

## Amendment (2026-11-30, proposed): the `presentation` category

Found on iOS simulator feedback S6 (the emoji, GIF and sticker panel opened
over the whole screen): the journal had no record of which kind the panel was
shown as, what height it took or where that height came from. The cause was a
keyboard height of 922 remembered from a reading of the whole window (see
[ADR 028](028-panel-presentation.md), amendment of the same date).
`panel_presentation` emits under a new category with its existing closed enum
`PanelPresentationOp`. Kinds, window classes, sources and heights in logical
pixels only. `occupancyHold` stays under `overlay`.

| Operation | Level | Fields | Correlation |
| --------- | ----- | ------ | ----------- |
| `kindChosen` | debug | `kind` (`keyboardReplacement`, `anchoredPopup`, `docked`), `chosenBy` (`policy`, `host`), `windowClass`, `windowWidthPx`, `windowHeightPx` | none |
| `slotHeight` | debug | `heightPx` (content, without the safe area), `safePx`, `source` (`stored`, `keyboard`, `fallback`), `refusedPx` (a stored height passed over), `windowHeightPx` | none |
| `keyboardRefused` | warning, once per distinct reading | `heightPx`, `ceilingPx`, `windowHeightPx` | none |

## Amendment (2026-12-09): the `startup` category

The host's start no longer waits for work the first frame does not need
(see [ADR 053](053-account-sync.md), amendment of the same date, for the
connection side). Such work (the message cache's shrink and vacuum, the
journal's store, the panel's collections, warm-ups) runs behind the first
frame; when it fails the app runs on without it, and the failure must still
be kept. The example emits it under a new category with its closed enum
`InitializationOp`. No content: the work's name is a fixed string of the
host's start.

| Operation | Level | Fields | Correlation |
| --------- | ----- | ------ | ----------- |
| `startedWorkFailed` | warning | `work` (the started work's fixed name), the error and its stack | none |

## Amendment (2026-12-11): the `presence` category

Presence ([ADR 057](057-presence.md)) sends the device's own status
heartbeat and send actions; a device check must see the throttle work
(how many actions left, of which kinds) without a server log. The example
emits them under a new category with its closed enum `PresenceOp`. No
content: kinds and counts only, never a name or text.

| Operation | Level | Fields | Correlation |
| --------- | ----- | ------ | ----------- |
| `sendAction` | debug | `kind` (the wire kind, or `cancel`) | chat |
| `heartbeat` | debug | `online` (`true`, `false`) | none |

## Amendment (2026-12-11): the `notifications` category

Message notifications ([ADR 058](058-message-notifications.md)) decide in
a model what a platform draws; a device check must see why a notice showed,
alerted or did not, without reading any message. The model emits under a
new category with its closed enum `NotificationOp`. No content: chat ids,
counts, kinds and reasons, never a message's words or a sender's name.

| Operation | Level | Fields | Correlation |
| --------- | ----- | ------ | ----------- |
| `posted` | debug | `chat`, `notices`, `alert` (`none`, `system`, `inApp`, `banner`, `inChat`) | none |
| `removed` | debug | `chat` | none |
| `alerted` | debug | `chat`, `alert` | none |
| `suppressed` | trace | `chat`, `reason` (`muted`, `kindOff`, `read`, `dismissed`) | none |
| `pushed` | debug | `kind` (`msg`, `read`, `del`, `unread`), `pts` | none |
| `responded` | debug | `kind` (`opened`, `replied`, `markedRead`, `swiped`), `chat`, `repeated` when the guard dropped it | none |
| `failed` | warning | `call` (the sink call), the error and its stack | none |

## Amendment (2026-12-12): the `chatList` category

The chat list's archive pull ([ADR 059](059-chat-list-next.md)) misbehaved
on a device in ways a screen recording could not explain (a reveal that
folded back). `chat_ui` emits the pull's decisions under a new category
with its closed enum `ChatListArchivePullOp`. Offsets and states only,
never a chat's title.

| Operation | Level | Fields | Correlation |
| --------- | ----- | ------ | ----------- |
| `pullArmed` | debug | `shown`, `extent` | none |
| `pullDisarmed` | debug | `shown`, `extent` | none |
| `pullReleased` | debug | `outcome` (`reveal`, `conceal`), `offset`, `extent` | none |
| `pullSettled` | debug | `offset`, `row` (`pinned`, `hidden`, `shown`) | none |
| `rowState` | debug | `from`, `to`, `offset` | none |
