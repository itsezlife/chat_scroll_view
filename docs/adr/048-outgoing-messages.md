# ADR 048: Outgoing messages

A message the user sends is an **outgoing message** until the server
confirms it. A new portable package, `chat_outbox`, turns a planned send or
a text into one mpx publish job, shows the message at once as a row after
the newest server message, and reports its status to the bubble and the
host's time pill. The row's id is a position in the **provisional tail**,
not the message's identity; when an incoming message takes that position,
one engine operation, `rebaseTail`, moves the tail in a single frame with
its row state. The outbox keeps no store: the publish job's journal is the
truth, so a restart, a cancel, a failure and a retry all read from it.

**Status**: Accepted (2026-11-26, maintainer; decided in the
message-media-transfers map, tickets 10, 11, 12 and 18, revised by ticket
24, the first acceptance pass, ticket 25 and the second acceptance pass)  
**Date**: 2026-11-26  
**Amended**: 2026-12-26 (audio, proposed) — a recorded take goes out as one job; the input knows the shape of a file that is still growing, and nothing produces one yet ([ADR 063](063-audio-in-the-chat.md)); see the amendment at the end  
**Relates to**: [ADR 001](001-message-id-scheme.md) (amended: provisional tail positions),
[ADR 020](020-package-topology.md) (amended: `chat_outbox`),
[ADR 039](039-streaming-message-body.md) (host-owned identity of a row),
[ADR 046](046-media-picker.md) (the send plan),
[ADR 047](047-message-media.md) (upload state in cells, appearance policy, send origin),
[ADR 049](049-chat-capabilities.md) (slow mode, limits, server denials),
mpx ADR 0012 (transfers and publish jobs)

Spec: `.scratch/chat-outbox/spec.md`, with research and per-value
provenance in `.scratch/message-media-transfers/research/` (04, 05, 16, 17,
18).

## Context

The chat could draw message media and mpx could run a durable publish job,
but nothing put a sent message in the list, kept it there while it
uploaded, or survived a restart. The engine's scroll ids are sequential per
conversation (ADR 001), so an outgoing row cannot take a temporary negative
id or be renamed when the server answers. Sending at the next id and asking
the server to accept it only if it is still next works until a peer's
message lands on that id first: then the user's bubble is overwritten in
place. Moving the outgoing rows with the data source's public calls costs a
staged-removal dance, pulls a reader who scrolled up down to the tail,
cancels a pinned scroll animation, can be overwritten by a range fetch, and
leaves selection on the wrong message.

## Decided

### Package

| Area | Decision |
| ---- | -------- |
| Home | `chat_outbox`, depending on `mpx_transfer`, `mpx_core`, `attach_model`, `content_model`, `chat_capabilities` and the root `chat_scroll_view` (for `rebaseTail`). The root never depends on it. |
| Does | Accepts a planned send or text and issues its media item ids (client message id plus item index, unless the host issues its own); checks slow mode and limits before creating a job (a refusal reaches `onDenied` and creates no job) and marks slow mode pending while a send is in flight; creates one publish job per planned send; allocates and rebases row ids; exposes status, cancel, retry, delete, the restart query, a lookup by client message id and a one-shot "fresh outgoing" flag; registers the host's `OutgoingMessageSender` as publisher `chat.send`; forwards the send origin. Payloads are bytes through a host codec. The chat does not use the job's hold and commit. |
| Not in | `message_media` (a display-only host must not inherit the transfer plugin), the engine (it gains only `rebaseTail`), `attach_model` (a pure model), hosts (each would re-solve rebase, restart and conflict). |

### Ids

| Area | Decision |
| ---- | -------- |
| Provisional tail | Outgoing rows sit after the newest server message at `tip+1 … tip+k`. Their ids are positions. Sending rows keep creation order among themselves; failed rows sink to the bottom, so a failed message always sits at the bottom of the chat. |
| Identity | The host's `clientMessageId`, as for a streamed reply (ADR 039). The host matches a server echo through the outbox's lookup by it and inserts no twin. |
| Strategies | Behind an `allocate` / `rebase` seam, both shipped: `SequentialServerIds` (accept-if-next, with `rebaseTail` when an incoming message takes `tip+1`) and `LocalIds` (host-local sequential ids, the server id kept in the host's model). Under both, an incoming message lands above the sending rows; a host flag may append it at the end under `LocalIds`. A host may supply its own. |
| Proposed id | Sent only at publish, after the uploads: the next server id, `tip+1`, not the row's position. On publish `rebaseTail` puts the publishing row at `tip+1` and moves failed rows above it to below it. |
| Sender | The host's sender returns `OutgoingSendResult(serverMessageId, serverKeys, payloadAsStored)`, `reuploadItems(ids)` (an expired server reference: the engine re-uploads those items once), a conflict, or a rejection; the outbox always uses the `wholeJob` failure policy (an album fails as a unit) and does not expose `perItem`; `payloadAsStored` feeds the rich-text reconcile ([ADR 034](034-rich-text-wire-and-persistence.md)). |
| Conflict | Handled inside the `chat.send` publisher: on "conflict, next id" it rebases and repeats the send within the same publish call, at most 3 times. Only `published` or a retryable rejection leaves it; nothing is re-uploaded. The engine's publish outcome stays generic. |
| Replay | An idempotent replay answered with another id: the outbox trusts the server and rebases the row to that id. |
| Idempotency | The job's idempotency key is the `clientMessageId`, created before the job (it is part of the tag) and passed in the request's optional key field. |
| Never reused | Applies to server-confirmed ids and to local ids. A provisional position under sequential server ids is a position the next message may take. |

### Engine: `rebaseTail`

One atomic data-source operation, media-agnostic:
`rebaseTail({required List<Object> order, List<IChatMessage> insert = const []})`.
`order` is the new order of the provisional rows' local identities (the
client message id keys), matched to rows through a host-supplied
`identityOf(message)`; `insert` are confirmed messages placed before the
tail.

| Guarantee | Meaning |
| --------- | ------- |
| Atomic | One write, one notification, one layout |
| Staging | No freed or reused id is left in removal staging |
| New order | Takes a new order of the provisional rows plus insertions: a reorder, not only a shift; inserted messages take the positions before them |
| Boundaries | Newest known id extends; the shifted range counts as the unconfirmed tail |
| Own mutation | Neither a self insert nor a removal: no pull to the tail for a reader scrolled up, no cancel of a pinned animation |
| Row state | Selection membership, the highlight and a running change transition follow the moved message; the host needs no global key |
| Text selection, menu | A moved row's text selection is cleared; an open message menu on it closes |
| Fetch | A range fetch never overwrites a provisional slot: rows it returns inside the tail go through `rebaseTail` (server rows before the tail, the tail shifted), never refused |

ADR 001 is amended: provisional tail slots are positions, not identity, and
`rebaseTail` is the only sanctioned move.

### States

| Area | Decision |
| ---- | -------- |
| Status | `preparing → uploading → publishing → sent`, or `failed(reason)`, or `cancelled`: a projection of the publish job plus the rebase step. `cancelled` is the outbox's own status, since the engine removes a cancelled job. Waiting for a publisher and every pause show as `uploading` or `publishing` by stage, so a system interruption keeps the stage it was in. A cancel after the server accepted is too late: the message stays sent. |
| Cells | Read upload state by the item's local key. The asset transfer state gains `sent` (upload finished, publish pending), reported until the alias to the server key applies; `message_media` draws the per-item check on it. |
| Time pill | The host's; reads the status: clock, then one check on sent. The second (read) check is server message status, drawn by the host. |
| Failed | Closed reasons: `network`, `rejected(reason)`, `denied(action)`, `sourceLost`, `tooLarge`, `unknown`. No media control, an error badge by the time, Retry and Delete in the message menu; a tap (a click on desktop) on the badge opens that menu as a `menu` interaction through the selection facade. Retry repeats only what failed. Failed rows keep creation order among themselves. |
| Semantics | Labels "sending", "sent", "not sent"; progress announced at start and end only; a failed message carries a retry action and hint. |
| Text | A text message is a job with no items, through the same outbox. |
| Denial | A server denial is `failed(reason: denied(action))` and reaches the host's `onDenied`. |

### Jobs, restart and ordering

| Area | Decision |
| ---- | -------- |
| No own store | The outbox projects the engine's publish jobs: tag `chat:<chatId>:<clientMessageId>`, payload the host's message model, ordering group the chat id. It watches a chat's jobs by the tag prefix `chat:<chatId>:`. |
| Restart | `pendingFor(chatId)` returns the chat's outgoing messages with status; each gets a fresh tail position; sending ones continue, failed ones wait for the user. |
| Ordering | A failed job does not hold its group. On retry it joins the end of the group and its message moves after the other sending rows. |
| Durability | Uploads are `system` by default; the OS envelope rules are mpx's. |

### Cancel and interruption

| Event | Effect |
| ----- | ------ |
| Cancel the message, or the cross on its only item | The job is cancelled; the row becomes Absent |
| The cross on one album item | That item drops; the rest publish (the cross is the owner's call) |
| The last item cancelled, no text | The outbox cancels the job and deletes the message (the job only reports that it has no items) |
| The system ends the envelope | The message stays sending and resumes in the foreground; the setting `deleteOnSystemInterruption` deletes instead |
| Cancel all from the transfer notification | Every outgoing message in the envelope is deleted |

### Appearance and send origin

| Area | Decision |
| ---- | -------- |
| Appearance | Per platform: Android slides the new row up from below at the tail (fade and scale elsewhere), iOS flies the media from the picker (without a send origin it uses the Android slide), desktop shows none. The whole-row animation is the host's, since it owns the row: the outbox's one-shot `isFreshOutgoing(id)` tells it a row is new. `message_media` flies media only and never moves the row. A text-only message appears as media does on its platform, with no flight. |
| Send origin | `attach_sheet` hands `MediaItemId → global thumbnail rect` with the planned send; the outbox keeps the origins and exposes a one-shot `takeSendOrigin(MediaItemId) → Rect?`, which `MessageMediaState(sendOrigin: outbox.takeSendOrigin)` takes as a function type declared in `message_media` (no edge either way; the host wires one line); the cell flies once in an overlay from that rect to its current rect, re-read every frame, so a tail rebase mid-flight does not break it. Without an origin the platform default applies. |

## Why

- Sequential scroll ids are the engine's adjacency and chunk model; reading
  the outgoing ids as positions keeps that model and still lets a peer's
  message take its rightful id.
- One engine operation fixes every defect of the public calls in one place;
  each host doing the same dance with remove, finalise and insert would
  repeat the known failures.
- The publish job already journals items, uploads and the idempotency key;
  a second store in the outbox would be a second truth after a restart.
- Keeping the outbox out of `message_media` keeps the transfer plugin off
  hosts that only display media.
- Keeping an interrupted message sending, rather than deleting it, does not
  lose the user's message because the OS ended a background window; the
  deleting behaviour stays one setting away.

## Rejected

| Alternative | Why not |
| ----------- | ------- |
| Temporary negative ids | Land in the wrong chunk; adjacency is `id ± 1` |
| Renaming the row to the server id | ADR 001 forbids renumbering a message |
| A reserved high id range for outgoing rows | Breaks sequential adjacency to the newest message |
| Proposing the row's own position, with failed rows left in place | A failed row at the next id makes every later proposal conflict |
| A conflict outcome in the engine's publish answer | The answer stays generic; the conflict is the chat's and is retried inside its publisher |
| Accept-if-next with remove and re-insert on conflict, no engine change | Keeps the in-place overwrite by a peer message, the staged-id skip and the pull to the tail |
| A subclass writing silently | Loses the unconfirmed-tail protection and still lets a fetch overwrite a provisional row |
| An outbox store beside the job journal | Two truths after a restart |
| The outbox in `message_media` | Display-only hosts would inherit the transfer plugin |
| The outbox in each host | Every host re-solves rebase, restart and conflict |
| Deleting a message the system interrupted, by default | Loses the user's message for a reason outside their control; kept as a setting |

## Consequences

- `chat_outbox` joins the root `workspace:` list; ADR 020 gains its row
  and its edges to the root package and `mpx_core` (amendment). It depends
  on `chat_capabilities` (ADR 049).
- mpx's transfer engine gains an optional idempotency key on the publish
  request and a tag-prefix job filter; `mpx_core`'s asset transfer gains
  `sent` (mpx ADR 0012).
- The root package gains `ChatDataSource.rebaseTail`, its mutation and the
  fetch protection of provisional slots; nothing else in the viewport
  changes.
- ADR 001 gains an amendment: provisional tail positions.
- `message_media`'s reserved pieces (ADR 047) are wired: upload state in
  cells, the per-item check, the appearance policy, the send origin in
  `MessageMediaState`.
- Hosts supply `identityOf`, an `OutgoingPayloadCodec<M>` and the sender,
  register `OutgoingMessageSender` at app start, match the server's echo of
  their own messages through the outbox's lookup, draw the time pill and
  the error badge, and animate a fresh outgoing row.
- Unverified reference behaviours (failed messages at the bottom; a re-sent
  message moving to the bottom) are checked in implementation issues.
- Glossary: *Outgoing message*, *Outbox*, *Provisional tail*, *Tail
  rebase*, *Send origin* in the Chat Scroll glossary.

## Amendment (2026-11-28, accepted): what the implementation settled

Decided with the maintainer while slicing the spec (acceptance-3 §5) and
confirmed against the landed code. Nothing above is reversed.

| Area | Decision |
| ---- | -------- |
| Leaving the tail | `rebaseTail`'s `order` may omit a provisional identity: the row leaves in the same atomic write and the rows after it shift. Cancel, delete, the envelope's cancel of all and a replay at an id the row cannot reach all use it, so the outbox never removes a provisional row through the data source's ordinary calls. The data source computes the tail at call time from `identityOf` (a settable field on `ChatDataSource`, not a constructor argument) and pins the tail's chunks against eviction. |
| Rows and menus | A moved row keeps its widget state, so the host needs no global key. The engine cannot see menus: a host closes an open one through `ChatDataSource.rowPresence(id)`, which a move of that slot ends. |
| Send origin keying | `attach_sheet` hands the thumbnail rectangles by the planned send's item order (`AttachOutcome.originsOf(plannedSend)`), because the outbox issues the `MediaItemId`s only when it accepts the send. `send(..., origins:)` takes that list and re-keys it by the items' ids, whether the outbox or the host issued them. A list whose length differs from the items is refused before any job. An origin lives until its message is sent, cancelled or made Absent, or `ChatOutbox.sendOriginLifetime` (5 s) after the accept. |
| Send in flight | `ChatOutbox.sendInFlight(chatId)` is a listenable that is on while one of the chat's messages is sending. The host folds it into its capabilities value as `slowMode.pending`; the outbox does not write the host's value. The outbox's own slow-mode check also reads it, so a second send is refused before the host's value catches up. |
| Restart | `pendingFor(chatId)` runs once per chat and reads the chat's jobs by the tag prefix. A payload the host's codec cannot read makes the message `failed(unknown)`, reported as `payloadDecodeFailed`; its row comes from the host's `undecodableRowOf`, and without that builder the message is left out. Only Delete helps it, and `retry` answers `undecodable`. A job under the prefix whose tag or item ids the outbox did not make is left alone with a `foreignJob` warning. A job of an earlier run that reaches `chat.send` before its chat is restored waits for the restore instead of failing. The job's payload is read through the engine's `PublishJob.payload`. |
| Appearance | `OutgoingAppearancePolicy` lives in `chat_outbox`: pure values per platform (`android()`, `ios()`, `desktop()`, `platform()`) and the resolver that answers `slideUp`, `fadeScale`, `flight` or `none`. `ChatOutbox.appearanceOf` shares `isFreshOutgoing`'s one-shot. The animation stays the host's. `platform()` follows the operating system, so a web build takes its system's preset: a web preset is open. |
| Seam additions | `OutgoingIdStrategy.proposedId` (null under `LocalIds`) and `removeAll`, so a cancel of all leaves in one `rebaseTail`; `OutgoingTailTarget.positionOf`, so a strategy reads its tail's first position back from the rows and rows a range fetch put before the tail move its tip. A host's own strategy implements them. |
| Rejection codes | The outbox owns the `chat.` prefix of a job's rejection code: a server denial is journaled as `chat.denied:<action>`, a spent conflict loop as `chat.conflict`. A sender's own code with that prefix is refused. A replay at another id places the answer's `missing` messages before the row and confirms it there. |
| Retry of a denial | A denied job fails with `retryable: false`, yet `retry` still republishes it, since the engine's retry does not read that flag. Whether Retry is offered after a denial is the host's per-platform menu. |
| Failed rows sink | Kept as decided. No reference client moves a failed message to the bottom; the sink keeps `tip+1` free of failed rows, which the rejected alternative cannot. |
| Cancel waits | A cancel while the sender call is in flight waits for the answer (`pending`): an accept leaves the message sent, any other answer cancels it. |
| Diagnostics | `tailRebased` reasons are `incoming`, `publishStart`, `failedSink`, `retry`, `restart`, `removed` and `fetch`. A conflict's or a replay's `missing` messages move the tail through `incoming`, right after `publishConflict` or `replayRebased` for the same message. The engine's own events are `rebase` operations (`rebaseTail`, `orderRejected`, `stagingFinalised`, `followSuppressed`, `animationKept`, `rowStateCarried`, `fetchInsideTail`). |

## Amendment (2026-11-28, review): what the code review settled

Found by the chat-outbox code review and fixed with tests; replaces the rows it names in the amendment above.

| Area | Decision |
| ---- | -------- |
| Confirm at the server's id | An accept confirms the row only where it sits at the server's id. A peer's message delivered, or a range fetch's rows, while the sender call is out may move the tail past it; the row then leaves in the same way as for a replay it cannot reach, and `onSent` (`rowAt` null) has the host place the confirmed message at the server's id. `onSent` is required, and replaces the row inside the call. |
| Restored rows | A row placed again after a restart is inserted with `followSelf: false` (`ChatDataSource.insertMessage`, `InsertMutation.followSelf`): a reader scrolled up is not pulled to it. |
| History after a restart | `settleFromHistory(chatId, clientMessageId, serverId:)`: a message the server stored before the app went, met in fetched history, is sent at that id; its restored row leaves and the replay's answer moves nothing. The host hands such history rows to it once `pendingFor` answered. |
| Retry and slow mode | A retry is one more send unit: slow mode (countdown, a send in flight) refuses it as it refuses a send, `refused`, with `onDenied(sendNow)`. |
| Rejection codes | Replaces the row above: every code the chat publisher journals carries `chat.` (`chat.rejected:<code>`, `chat.denied:<action>`, `chat.conflict`); a server's code is kept whatever it spells and the sender may give any code. Bare codes are the engine's: `network` and `sourceLost` as theirs, the rest unknown. |
| A recording's send origin | `sendTake(..., origin:)` takes one rectangle, where the record control lets the recording go. The media's own flight leaves voice messages and round videos alone: the landing place in their row (`ChatRecordLanding` of `chat_ui`) takes the origin, and the record control flies the circle or the picture there, following the row as it appears. |
| Appearance on the web | Replaces "a web preset is open": `OutgoingAppearancePolicy.web(compactTouch:)` (a compact window used by touch moves as Android, never a flight; any other is still); `platform()` gives it on the web whatever the system; the host passes the live one to `appearanceOf(policy:)`, read from the width class and the input class. A policy's own row motions are `OutgoingRowMotion`s, so a flight comes from a send origin only. |
| Identifiers and feedback | Chats and messages are `ChatId` and `ClientMessageId` (nominal strings). Denial feedback is per chat (`feedbackOf(chatId)`). A send may carry its own `itemOf`. |
| Strategy reads | `OutgoingIdStrategy` gains `sync()`: its getters only read, and the outbox brings each strategy up to its rows at its entry points; every move syncs first. |

## Amendment (2026-11-29, accepted): failed messages stay in place

Decided by the maintainer (feedback round of 2026-11-28, F20): the
reference behaviour, on local ids. The reference clients order a chat by
date and a local id (an iOS message index sorts by timestamp, then id
namespace, then id; desktop keeps local ids in a range of their own; Android
keeps a failed message in place and puts newer ones below it by date), so a
failed message stays where it is for good. Here the order is the scroll id:
under `LocalIds` that id is the host's own and a failed row can keep it
between confirmed rows (ADR 001 amendment "held rows"); under
`SequentialServerIds` it is the server's id, and a row the server never
numbered cannot sit between two numbered ones. Replaces the Ids rows
*Provisional tail* and *Proposed id*, the first amendment's row *Failed rows
sink*, its `tailRebased` reasons in *Diagnostics*, and the Jobs row
*Ordering* where it says where a retried row goes.

| Area | `LocalIds` (full behaviour) | `SequentialServerIds` (interim) |
| ---- | --------------------------- | ------------------------------- |
| Failure | The row stays where it is for good: the strategy holds it (`holdRow`), and every outgoing row above it, so the moving tail starts below it. | The row stays where it is; nothing is held. |
| New send | Goes at the end, below the held rows, in one insert. | Goes at the end, in one insert. |
| Incoming message | Lands below the held rows and above the moving rows (O23). | Lands above every outgoing row (O23). |
| Accept | Confirmed in place, never moved: the host replaces the row at its local id; a held row is released. Rows above a row confirmed below them are held. | Confirmed at the server's id: while the tail starts there, the row moves to `tip+1`, the failed rows passing below it (one `rebaseTail`, reason `confirm`); otherwise it leaves and the host places the message. |
| Retry | A held row is removed (`removeMessages`, its id stays a hole) and a new row of the message goes at the end (reason `retry`). | The row moves to the end (one `rebaseTail`, reason `retry`). |
| Delete | A held row is removed (`removeMessages`), nothing shifts. | The row leaves in one `rebaseTail`, the rows after it move down. |
| Proposed id | None. | `tip+1`, wherever the row sits: failed rows above it ask for no id. |
| Restart | With an `OutgoingPositionStore` (on a `KeyValueStore`), a held row comes back at the id it was held at, held, when that slot is free; every other row takes a fresh position at the end, in creation order. Without a store, every row goes at the end, in creation order. The host restores its history (with its local ids) before `pendingFor`. | Every row takes a fresh position at the end, in creation order. |
| Fetch | A fetch never writes a held slot; the chunk is never evicted. | As before. |
| Echo | Matched by client message id (no twin); the host maps the server id to the row's local id. | As before. |

- An `allocate` reads the rows at call time: a new row goes at
  `nextInsertId`, past every row, so an allocation never asks `rebaseTail`
  for a reorder (the device report F27, an allocation's order refused as
  `notProvisional`, cannot recur). The strategy's own walk of the tail skips
  rows pending removal, which a stale walk had stopped at.
- `OutgoingIdStrategy` keeps `fail` (holds under `LocalIds`, nothing under
  `SequentialServerIds`), loses `publishStart` and `allocate`'s `failed`;
  `retry` takes the row builder, since a held row comes back as a new row.
  `OutgoingTailTarget` gains `holdRow`, `releaseRow` and `removeRow`.
- `tailRebased` reasons are `incoming`, `confirm`, `retry`, `removed` and
  `fetch`. New `outbox` events: `rowHeld` (debug, a failure held rows),
  `tailSettled` (warning, rows were put after the moving rows without the
  strategy, so they were held and the tail started over at the new row),
  `positionsWriteFailed` and `positionsReadFailed` (error).
- The example host uses `LocalIds` and keeps the server-to-local id map.

## Amendment (2026-11-30, proposed): confirmed rows the host placed, after eviction

Found on device feedback N1. The engine keeps only the chunks of the
provisional tail and of held rows; every other chunk may be evicted and is
refetched through `fetchRange`. A confirmed row the host writes through the
engine (a sent message's confirm, a delivery, the history put back after a
restart) must therefore be served back by the host's source, as a server
serves it. The example's bundled sources did not: they lost those rows at
the first eviction.

| Area | Decision |
| ---- | -------- |
| Host | The source serves every confirmed row the host placed. The example's sources keep them (`PlacedRows`); a backend's server already does. |
| Unconfirmed tail | A fetch that went out before rows were written may omit them: they stay unloaded. A fetch that asked for them after they were written is final: what it does not return is absent, and the unconfirmed mark clears. Before, the mark spared them from every answer and they were refetched on every poll. |
| Empty tip | A fetch that confirms the newest position absent moves `newestKnownId` back to the last position not confirmed absent, as a removal does. |
| Flight to the newest | A flight whose target ends up past the known newest lands on the known newest (the clamp a jump gets). |
| Rejected | Keeping every chunk with an engine-written row from eviction: it papers over a source that does not serve its rows, grows with every chunk a session writes into, and still loses the rows once a refetch has confirmed them. |

## Amendment (2026-11-30, proposed): send order and delivery marks

Found on device feedback R1 and R2 (`.scratch/feedback-2026-11-28/`), with
the reference traced in `.scratch/delivery-ticks/table.md`. Replaces the
Jobs row *Ordering* and the job tag row's "ordering group the chat id", and
the States row *Time pill*.

**Send order.** In every reference client a text sent after a media message
that is still uploading goes to the server at once; nothing waits for an
upload but the media message itself. Android and desktop also send a
sticker, a GIF from the server or an emoji at once (iOS holds any media,
those included, until earlier media in the chat stop uploading, and sends
text at once). The final send requests of a chat are chained so the server
receives them in the order they are ready (Android's invoke-after flag,
iOS's request dependency on in-flight sends, desktop's `afterRequest`).
When the media message completes after a later text the server gives it
the next id, after the text's. Its row stays above the text on Android
(updated in place until the chat is reopened, then sorted by date and id)
and on desktop (history blocks keep insertion order); iOS re-sorts it below
the text at once (the message index sorts by the server's timestamp).

| Area | Decision |
| ---- | -------- |
| Jobs | A publish job has no ordering group: a message publishes once it is ready (a text, an emoji, content the server holds at once; a media message once its uploads are done). |
| Sender calls | The chat publisher runs one sender call per chat at a time, in the order the engine hands the messages over, so the server stores a chat's messages in ready order and two calls never propose the same `tip+1`. A message cancelled while it waits for its turn is answered as cancelled and never sent. A first attempt that waited reports `publishAttempt` with `waitedForTurn`. |
| Rows | Already as the reference: under `LocalIds` a message confirmed below a row still sending holds that row, which stays above for good (Android, desktop); under `SequentialServerIds` the confirmed row moves to `tip+1`, the sending rows passing below it, so the rows follow the server's order (iOS). |
| Retry, commit | A retried job, or one committed after its last item was cancelled, publishes once ready; its row still moves to the end of the tail. |
| Not taken | iOS's hold of a media send until earlier media stop uploading: Android and desktop do not have it, and it is upload scheduling, the engine's. mpx is unchanged: the group stays an engine option the chat no longer sets. |

**Delivery marks.** All three clients compute one outgoing status per
message and draw it with the same flags for every kind of message (a text
bubble, media, a sticker, a GIF, an emoji-only or round message); only the
drawable and its place differ. Read means the chat's one outbox read point
(`read_outbox_max_id`) reached the message: in a group, any member read up
to it.

| Area | Decision |
| ---- | -------- |
| Policy | `DeliveryMark.of(status, chat:, isRead:)` in `chat_outbox`, with `DeliveryChat` (`peer`, `group`, `self`, `bot`, `channel`): `none`, `clock`, `sent`, `read`, `failed`. It takes no message kind. |
| Rules | Sending: `clock` in every chat. Failed: `failed`. Cancelled: `none`. Sent: `read` once `isRead` in a `peer` or `group` chat, else `sent`; `read` at once in `self` (Android and desktop force it; iOS leaves it to the server's read point) and `bot`; `none` on a channel post (views stand there). |
| Host | `isRead` is the server's read point, owned by the host; a message the chat holds from the server is `sent`. Scheduled messages (one check, never read) are out of scope until the chat has them. |
| Demo | The example's chat kinds map to `DeliveryChat` (a Saved Messages chat added); its server reads what the user sent after `ChatServer$Fake.peerReadDelay`. Before, an emoji-only, sticker or GIF message always showed two checks and every other message one. |

## Amendment (2026-12-01, proposed): a send the network loses keeps sending

Offline-first spec, tickets O2 and O3 (`.scratch/offline-first/spec.md`,
research `telegram-research.md` sections 0, A.1 and E). Every reference
client separates a transport failure from a server's rejection: a send
that cannot reach the server is held and resent with the same random id,
in the chat's order (Android `RequestFlagInvokeAfter`,
`Telegram/TMessagesProj/src/main/java/org/telegram/messenger/SendMessagesHelper.java:8585`;
iOS's request dependency per peer, `TelegramCore/Sources/State/PendingMessageManager.swift:198-203`;
desktop's `afterRequest`, `tdesktop/Telegram/SourceFiles/data/data_histories.cpp:1150-1172`),
keeps the clock until the server answers, and only a rejection shows the
failed mark (Android `SendMessagesHelper.java:8556-8578`, iOS
`PendingMessageManager.swift:2245-2268`). The engine side is mpx ADR 0012's
amendment of the same date (`PublishOutcome.unreachable`, the
`awaitingNetwork` / `awaitingRetry` holds, `TransientBackoff`).

| Sender's answer | Offline | Online |
| --- | --- | --- |
| `OutgoingSendAnswer.unreachable(retryAfter?)` | `publishing` (clock); sent again when connectivity comes back | `publishing` (clock); sent again after the engine's backoff (1 s doubling to 60 s, no limit) or `retryAfter` |
| a throw | as `unreachable` | `failed(unknown)` (an error the sender did not classify) |
| `rejected` / `denied` | `failed(rejected / denied)` | the same |

| Area | Decision |
| ---- | -------- |
| Contract | `OutgoingSendAnswer.unreachable({Duration? retryAfter})` joins the sealed answer; the chat publisher answers the engine `PublishOutcome.unreachable` and reports `OutboxOp.unreachable` (with `retryAfter` in ms, no content). A sender classifies its client's errors: a timeout, no connection, a 5xx, a rate limit are unreachable; only the server's refusal is `rejected`. |
| Status | A held job reads `paused(awaitingNetwork / awaitingRetry)`, which `JobProjection` already maps to its stage (`publishing`): the clock, never failed. `OutgoingFailure.network` is no longer produced by a publish or an upload that may pass. |
| Order | Chats publish without an ordering group (amendment of 2026-11-30), so the engine's holds alone would let a later text overtake a message backing off. The chat publisher keeps, per chat, the messages it saw held in the order held; a later message of the chat waits in the publisher, with no sender call, until each held one is sent, failed or gone (`OutboxProjection.nextChange`). Offline every message of the chat is held and released together, in order. Three texts sent offline reach the server 1, 2, 3, once each. |
| Restart | The hold is the run's; the job is journaled as any job, so a restart reads the message back as sending (`pendingFor`) and publishes again at once with the same client message id. |
| Fake | `FakeOutboxTransfers` holds a job answered `unreachable` `paused(awaitingRetry)` until the test moves it. |
| Example (O3) | The backend chat sends through the outbox like the demo chats: the screen binds every source to its `OutboxChat`; the chat's history (`ChatHistory`) reads the backend's rows at the backend's ids (`SequentialServerIds`) and the backend's sender (`AccountBackend.messages`) maps the backend's error slugs (transient `internal_error`, `service_unavailable`, `database_error`, `rate_limited` with `retry_after_ms`, a timeout, the client's transport errors) to unreachable and every other slug to a rejection. The realtime echo of a message still on its way is not inserted (`isPendingSend`); once sent it upserts in place. The direct `sendMessage` path is gone. The backend keeps no edit or delete yet: those stay local to the client, as before. Attach-sheet media in a backend chat still go as texts (the backend takes text alone). |
| Backend | `send_message` takes `client_message_id` (1–64 characters) and answers a repeat with the message stored the first time; migration `20261201000000_message_client_id.sql` adds `messages.client_message_id` and the partial unique index `messages_client_message_id_key` on `(chat_id, sender_id, client_message_id)`, which also settles two racing attempts (the loser reads the winner's row). Documented in `example/supabase/README.md`; not applied to any hosted project by this change. |

**Not taken.** A quick-ack check before the server's answer (Android and
iOS turn the clock into one check on the transport's ack): our transport
has no ack apart from the answer. A typed exception for the sender beside
the answer (two ways to say one thing).

## Amendment (2026-12-01, proposed): pending edits

Offline-first spec, ticket O4 (`.scratch/offline-first/spec.md`, research
`telegram-research.md` A.3). Android applies an edit at once, persists the
message with `send_state = MESSAGE_SEND_STATE_EDITING` and shows the clock
and "edited" for the whole round trip
(`Telegram/TMessagesProj/src/main/java/org/telegram/messenger/SendMessagesHelper.java:3058-3297`,
`ui/Cells/ChatMessageTransitionParams.java:1021-1024`), resends it at
launch (`MessagesStorage.java:8778`), and on a refusal shows an alert and
reverts the text, media and entities (`SendMessagesHelper.java:1511-1547`,
`:8305`); its menu offers "Cancel sending" for an editing message, which
reverts (`ui/ChatActivity.java:19686`, `:34939-34947`, `:46488-46496`). iOS
shows the clock and "edited" from an in-memory pending update, offers
"Cancel Editing" in place of Delete
(`TelegramUI/Sources/ChatInterfaceStateContextMenus.swift:2046-2084`) and
reverts with an alert on failure, but does not persist the edit. Desktop
and web apply a text edit only on the server's answer. No client edits a
message still sending. Android keeps the version to revert to in memory
only, so a failure after a restart has nothing to revert to.

**State × trigger** (one policy, `ChatEdits`; table test
`packages/chat_outbox/test/edits/chat_edits_test.dart`, the demo's
`example/test/feature/outbox/controller/pending_edits_test.dart`):

| The message | Trigger | Effect |
| --- | --- | --- |
| on its way, no send call made yet | edit | the send carries it (`ChatOutbox.rewrite`, mpx `setPayload` before the first call): `folded`, nothing pending, not marked edited |
| sent, or on its way after a call | edit | shown at once, edited, the clock; a pending edit whose base is the version the server holds; one of a message on its way waits for its send |
| an edit queued, no call out | edit | latest wins (`replaced`): the queued job is cancelled, the base kept |
| an edit's call out | edit | queued behind it (one ordering group per message); once the first is applied it becomes the base |
| an edit pending | the server applies it | clock off (`applied`) |
| an edit pending | offline, timeout, 5xx, rate limit | still pending; sent again with the same `EditId` once online or after the engine's backoff |
| an edit pending | the server refuses it | back to the base (`rejected`); the host's notice on the top surface |
| an edit pending, no call out | Cancel editing | back to the base at once (`cancelled`), nothing reaches the server |
| an edit's call out | Cancel editing | waits for the answer: `applied` if the server applied it (too late), else `cancelled` |
| an edit pending | restart | `pendingFor` reads it back with its base; the host shows it again over the row the source gives |
| an edit of the user's message pending | the message is cancelled or deleted first | `dropped` |
| an edit pending | the message is deleted | the host cancels the edit first; it never reaches the server |

**Menu × platform** (`MessageMenuPolicy`, cells C12–C15 and P1–P5):

| | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- |
| sent, an edit on its way | Copy?, Cancel sending (the reference's label), no reactions | the sent menu, Cancel Editing in place of Delete | the sent menu, Cancel editing in place of Delete (no reference) | the same |
| on its way | Copy?, Cancel sending | Copy?, Cancel Sending, Select | Copy?, Delete / Cancel upload | Copy? |

| Area | Decision |
| --- | --- |
| Home | `chat_outbox`: `ChatOutbox.edits<E>(codec:, fold:, onSettled:)` makes `ChatEdits<E>`; the host's `OutgoingEditSender<E>` registers as publisher `chat.edit`. `E` is the host's edit model (text, entities, media), bytes through its codec. |
| Store | The engine's publish journal, as for sends: one job per edit (no items), tag `chat.action:<chatId>:<editId>`, idempotency key the `EditId`, payload a `PendingActionRecord` (strict versioned JSON: kind, chat, target, id, the edit's bytes and the base's). Never in the disposable message cache (O7). Keeping the base in the record lets a restart revert, which Android cannot. |
| Order | An ordering group per message (`chat.action:<chatId>:<target>`): edits of one message reach the server in the order made, a held one holding the next; edits of different messages do not wait for each other. An edit of the user's own message (`EditTarget.outgoing`) waits in its publisher until the send is sent (then goes by client message id) or gone (dropped); a failed send is waited for, since a retry may send it. |
| Answers | `OutgoingEditAnswer.applied`, `rejected(code)`, `unreachable(retryAfter)`, as the send's: a throw offline is held, online it is a refusal (the engine fails the job; the edits' watch settles it). |
| Fold | `ChatOutbox.rewrite` replaces a job's payload only while no sender call carried it: after a call the server may hold the old payload under the client message id and would answer a later call with it. mpx ADR 0012 amendment of the same date widens `setPayload` to any job before its first call. |
| Message cache (O7, ADR 051) | A row under a pending edit shows what the server does not hold: `CachedChatHistory.showsUnconfirmed` keeps the chat's own update of it out of the cache, so the cache keeps the confirmed version a refusal or a cancel goes back to; on `applied` the host hands the row to `rememberMessages`. Server fetches and refreshes are written as before (the host shows the pending edit over the refetched row). `ChatDataSource.holdRow` is not it: it is the provisional tail's and ignores a confirmed row. |
| Mark | `DeliveryMark.of(editPending: true)` is the clock for a sent message, in every chat (spec rule 3; desktop and web show none in the reference). |
| Example | Edit any sent message (a deliberate deviation); a message not sent yet (sending, uploading, publishing or failed) is not editable on any platform (user decision 2026-12-01: the example never reaches `ChatOutbox.rewrite`, which stays a capability of the package). The in-process server answers after `AppOutbox.editLatency` (700 ms) and not at all while the debug panel cuts the network (sends too); its script `rejectEdit` refuses the next edit. The backend chat edits through `edit_message` (migration `20261202000000_message_edit_id.sql`, `last_edit_id`; not applied). Removing one item of an album stays a direct change: the reference removes an album item as a delete of its message, O5's ground. |
| Diagnostics | `rewritten`, `editQueued`, `editAttempt`, `editApplied`, `editRejected`, `editUnreachable`, `editCancelled`, `editDropped`, `editsRestored`, `editRecordUnreadable`; none carries the edit or its base. The spec has no Diagnostics row for O4. |
| For O5 | The record's `kind`, the per-target ordering group and the coalescing (a queued action of a target replaced, one in its call queued behind) are the pending action log O5 needs; deletes, reactions and read marks join as kinds with their own publishers. |

**Rejected.** A small action queue in `chat_outbox` with its own journal
over a `KeyValueStore`: it would repeat the engine's durable journal,
network holds, backoff, idempotency key and restart, which O1 built and
tested once. A held edit job committed when the send is answered (two
states to restore, and a send killed during its call could not tell
whether to fold). Folding after a send's call (the idempotent replay would
silently drop the edit).

## Amendment (2026-12-02, proposed): the action log

Offline-first spec, ticket O5 (`.scratch/offline-first/spec.md`, research
`telegram-research.md` A.4, gap 5 / T5). Android and iOS keep the small
state changes (delete, clear history, archive, pin chat; iOS also
reactions, read state, mute, drafts) as durable coalescing operations that
apply locally at once and drop a server error silently; iOS reverts a
reaction (`TelegramCore/Sources/State/MessageReactions.swift:686-715`).
Android debounces the read mark 5 s and desktop 3 s, coalesced to the
highest id (`MessagesController.java:14840-14858`,
`data/data_histories.cpp:40,302-329`); desktop holds a draft 1 s.

**Kind × trigger** (one policy, `ChatActionPolicy`; table tests
`packages/chat_outbox/test/actions/chat_action_policy_test.dart` and
`chat_actions_test.dart` over the real engine; the demo's
`example/test/feature/outbox/controller/action_log_test.dart`):

| Kind (target) | Online | Offline | Restart | Server refuses | Newer one of the kind and target |
| --- | --- | --- | --- | --- | --- |
| delete (message) | row gone at once; sent; `applied` | pending, sent once online with the same key | read back; the host hides the row again | dropped silently (row stays gone until reread) | queued: replaced; in call: behind |
| read mark (chat) | held 3 s, then one call with the highest | held, then pending; sent once online | a held one is journaled at dispose; read back, counted over the server's mark | dropped silently | not above the pending one: ignored; else as delete |
| reaction (message) | sent | pending | read back | reverted to the base | the whole set, latest wins, the first base kept |
| clear history, mute, archive, pin chat (chat) | sent | pending | read back | dropped silently | latest wins |
| draft (chat) | held 1 s | pending | read back | dropped silently | latest wins |

An action on the user's own message still on its way (`c:` target)
waits for its send, and is `dropped` with no call when the send is
cancelled. A delete drops the queued actions of other kinds on its
message.

| Area | Decision |
| --- | --- |
| Home | `chat_outbox`: `ChatOutbox.actions(onSettled:, policy:)` makes `ChatActions` beside `ChatEdits`, over the same engine (no second queue); the host's `ChatActionSender` registers as publisher `chat.action`. |
| Record | `PendingActionRecord` version 2 holds the new kinds (`delete`, `readMark`, `reaction`, `clearHistory`, `mute`, `archive`, `pinChat`, `draft`); an edit is still written as version 1. Target `s:<id>` / `c:<clientMessageId>` for a message, `chat` for the chat. A delete's payload is one byte (for everyone or not), a read mark's the id as 8 bytes, the other kinds' the host's bytes (`ChatAction.state`). Amended 2026-12-09 (the chat list's commands, ADR 055): version 3 adds `markUnread` and `deleteChat`; `mute` (8 bytes, the Unix second it ends, 0 unmuted), `pinChat`, `archive`, `markUnread` (one flag byte) and `deleteChat` (the `ChatDeletion` index) have typed forms, no longer host bytes; each record is written at its kind's version. |
| Order | Group `chat.action:<chat>:<target>`: a message's actions share its edits' line, so a delete waits for an edit in its call. The host cancels a pending edit of a message it deletes (O4). |
| Delay | A held action is in memory until its window ends (from the first of a burst), `flush`, or `dispose`: a kill inside the window loses it, as Android's in-memory read task does; iOS persists at once. |
| Not an action | A delete of a message still on its way cancels its send (`ChatOutbox.delete`); only when its answer is out does a delete also go in the log, which waits for the send and is dropped if the cancel wins. |
| Example | The demo and the backend chat delete through the log (the demo's server after `editLatency`, unreachable while cut, script `rejectDelete`); the backend chat's read mark goes through the log (the screen's own 500 ms debounce removed; a pending mark counts over the stored one at open). Backend: Edge Function `delete_message` (soft delete, the DELETED flag; idempotent; own messages only, `forbidden` otherwise) and migration `20261204000000_message_soft_delete.sql` (the chat list preview leaves a deleted newest message); not applied. The demo sources' T7 history changes are recorded when the server applies the delete. Reactions, clear history, mute, archive, pin chat and drafts sync do not exist in the example: their kinds and rules are ready, no host wiring. |
| Message cache | A removal through `removeMessages` tombstones the row in the cache at once (local first); a refused delete is corrected by the next refresh of its span. |
| Diagnostics | `actionQueued`, `actionAttempt`, `actionApplied`, `actionRejected`, `actionUnreachable`, `actionDiscarded`, `actionsRestored`, `actionRecordUnreadable`; none carries an action's bytes. |

## Amendment (2026-12-02, proposed): the time an outgoing row shows

Offline-first spec, ticket O9 (`.scratch/offline-first/spec.md`, research
`telegram-research.md` A.1 "Timestamp", E gap 8 / T9). Every reference
client dates a sending message by a server-corrected clock and swaps in
the server's date once the message is stored: Android
`getConnectionsManager().getCurrentTime()` then `newMsgObj.date = res.date`
(`SendMessagesHelper.java:5052`, `:8326`); iOS `globalTime()` raised to at
least the chat's newest cloud message (`EnqueueMessage.swift:753-760`), the
server date replacing it and later pending ones shifting up
(`ApplyUpdateMessage.swift:200-228`); desktop `base::unixtime::now()`;
web `getServerTime()`. Before, the demo stamped a row `DateTime.now()` at
each build (a restored row took the restart's time) and kept that time
when confirmed.

**One policy, `OutgoingClock`** (`chat_outbox`, pure; table test
`packages/chat_outbox/test/send/outgoing_clock_test.dart`; the demo's
`example/test/feature/outbox/controller/outgoing_time_test.dart`):

| Clock | Heard | `now()` |
| --- | --- | --- |
| unsynced | nothing | the device's wall clock |
| unsynced | an answer dated `d`, asked at `r`, heard at `h` (`observeServerTime(d, requestedAt: r)`) | `d + (h − r) / 2`, up or down |
| synced | time passes, the wall clock jumps | moves by the monotonic time only (`Stopwatch`) |
| any | a server date after `now()` (an answer, a fetched or delivered message: `observeMessage`) | raised to it |
| synced | an answer dated before its asking (a replay), an older date | unchanged |

| The row | Shows |
| --- | --- |
| sending | `stamp(chat)`: `now()`, never before the chat's newest server message nor its previous stamp; kept in the host's payload, so a restart shows it again |
| sent | `confirm(chat, stamped:, serverDate:)`: the server's date (`OutgoingSendAnswer.sent(serverDate:)` → `OutgoingSent.serverDate`), else the stamp; a row stamped before midnight and stored after it moves under the next day (the viewport derives day headers from `createdAt` at each layout) |
| still sending below a row just confirmed | `shown(chat, stamp)`: raised to the confirmed date |

| Area | Decision |
| --- | --- |
| Home | `chat_outbox`, host-fed: the host owns one clock per app, feeds it the answers and dates it sees, stamps its payload, and dates the confirmed row. The outbox only carries `serverDate` from the sender's answer to `onSent`; it never dates a row (the row and its time are the host's model). |
| Offset learning | Only the first answer may lower the clock (a device ahead of the server); after it, monotonic time plus valid lower bounds (no server date is after the server's now), so a replay's old date cannot drag it back. A real resync after a long sleep is the next raise. |
| Retry | Keeps the stamp (Android re-dates a retry unless `resendAsIs`; not ported: the row's place does not move on a retry here). |
| Example | `AppOutbox(clock:)`; the payload's `sentAt` (codec key `at`, optional, v1 unchanged); both senders (in-process server, backend `send_message`) answer `serverDate` and teach the clock; `_stamp` feeds the tip row's date before stamping. |

## Amendment (2026-12-02, proposed): pending work keeps the app running

Offline-first spec, ticket O10 (research D). The reference: iOS counts
pending messages, edits and uploads as important tasks and holds a
background task (`beginBackgroundTask`, up to `min(30 s, remaining − 5 s)`)
while any is pending (`SharedWakeupManager.swift:1043-1098`); Android uses
a foreground service only for video conversion and upload
(`VideoEncodingService.java:121-145`), no WorkManager for messages, and
resumes everything unsent at the next launch. Before, mpx's envelope held
only transfer jobs: a text, an edit, and a publish call after its uploads
drained ran with nothing holding the process.

| Pending | iOS (rule `always`) | Android (rule `long`) |
| --- | --- | --- |
| a text or an edit (its call out, held for the network or its backoff) | the background task holds the process until the answer; no Live Activity | nothing (the process lives while it may) |
| a long upload, then its publish call | the background task, and on iOS 26 the continued-processing task with its progress | the foreground service and its notification, kept until the publish answers |
| a kill | the next start publishes again with the same key | the same |

Home: mpx `mpx_transfer` (ADR 0012 amendment 2026-12-02, branch
`feat/background-publish`), `PublishJobs.hasBackgroundWork`; the outbox
and the edits need nothing new, their jobs being `system` publish jobs.
Tests: `packages/chat_outbox/test/transfers/outbox_background_test.dart`
(the envelope per pending kind and rule, a kill with a text's or an edit's
call out). No WorkManager or `BGProcessingTask` (no reference client
schedules message sends).

## Amendment (2026-12-09, proposed): a cancel while the sender call is out

Replaces the row *Cancel waits* of the first amendment. Found on a device:
with the server's answer held 20 s, Cancel sending did nothing visible for
those 20 s, and the accept then kept the message sent. The reference
cancels the request and deletes the message locally at once
(`SendMessagesHelper.cancelSendingMessage`: `cancelRequest(reqId, true)`,
then `deleteMessages`); a copy the server stored anyway is not taken back
there.

| Case | Decision |
| --- | --- |
| Cancel, delete or the system's cancel of all, the sender call out | `cancelled` at once: the job is cancelled, the row leaves the tail, `onCancelled` fires. `OutgoingCancelOutcome.pending` is gone. |
| Its answer, not an accept | Read for nothing more. |
| Its answer, an accept | The server holds a copy the user cancelled: `onStoredAfterCancel` hands the host `OutgoingStoredAfterCancel` (the message, the server id). The host deletes it for everyone and keeps it out of the chat if its own delivery brings it first. Op `storedAfterCancel`. Nothing returns to the tail. |
| The accept came, the job not completed | Too late, as before (`tooLate`). |
| Example | `AppOutbox` puts a delete of the copy in the action log and hides its row while the delete is pending, so a held answer leaves no row and no duplicate. |

## Amendment (2026-12-24, proposed): edits that carry media

Media editor spec, decision 22 and ticket 47; what the reference clients do
is in the 2026-12-24 amendment of ADR 049 (*What happens meanwhile*).

mpx's publish jobs were read for it first: a job's items, their
preparation, upload, journal, progress and cancel know nothing of what the
publisher does with them, so an edit's job carries items as it is. Nothing
changes in mpx.

**Step × event** (`ChatEdits`; table test
`packages/chat_outbox/test/edits/chat_media_edits_test.dart`). *Preparing*
and *uploading* are the engine's steps before the edit's first server call;
*waiting* is an edit whose call the server could not hear.

| Event | preparing | uploading | in its call | waiting |
| --- | --- | --- | --- | --- |
| the preparation or upload fails for good | `rejected`, back to the base | `rejected`, back to the base | cannot happen, everything is uploaded | cannot happen, as in the call |
| the server applies it | cannot happen, no call was made | cannot happen, no call was made | `applied` | cannot happen until it goes again |
| the server refuses it | cannot happen, as above | cannot happen, as above | `rejected`, back to the base | cannot happen until it goes again |
| the server lost its uploads | cannot happen, as above | cannot happen, as above | the named items upload again, once; a second time is a refusal | cannot happen until it goes again |
| Cancel editing | `cancelled` at once | `cancelled` at once | the answer decides, as for a text edit | `cancelled` at once |
| the item is cancelled on its cell | as Cancel editing | as Cancel editing | cannot happen, the cell shows no upload | cannot happen, as in the call |
| another edit with media | `replaced` | `replaced` | queued behind it, uploading meanwhile | `replaced` |
| a text edit | the same job goes on with the new text (`replaced`) | the same job goes on with the new text (`replaced`) | queued behind it, depending on it | queued behind it, depending on it |
| offline, or the app is killed | prepared again at the next start | resumed | goes again with the same `EditId`, applied once | goes again with the same `EditId`, applied once |

| Area | Decision |
| --- | --- |
| API | `ChatEdits.edit(…, items:)`, a `Map<MediaItemId, OutgoingSendItem>`: the media the edit brings, a `remote` source for what the server has. Empty is a text edit. The sender reads the uploads in `OutgoingEditRequest.items`; empty means the message's media stays. |
| One job | Body and media travel in one job and one server call, so they are applied or refused together. |
| Text over media | A text edit made while a media edit is on its way must not lose the media. Before the first call the job's payload is replaced (`setPayload`) and the upload goes on. After it the server may hold the old payload under the `EditId`, so the text waits behind as an edit of its own. It shows media the server may still refuse, so it *depends* on the edit before it: that one refused, both go, told once. The record names it in `after` (record version 5). |
| Base | When an edit is applied, the base of the one behind it is written to that one's record at once. Before, only memory had it, and a refusal after a restart went back one version too far. |
| Cancel | Takes every edit of the message that has no call out. Before, an edit held behind the newest one stayed and was applied later. |
| Unsent message | An edit with media is never folded into a send: it waits for it. The edit rule refuses one before the send is done (ADR 049, row 1); the job asks nothing. |
| File size | `ChatOutbox.acceptsEditItem` holds an item against the chat's limits by the rule of a send (`SendCheck`), without slow mode: an edit is no send unit. The host asks it before the edit. |
| Files | The outbox deletes none. `onLetGo` gives the host each content no longer needed (a replaced, refused or cancelled edit; the old base once an edit is applied) with the contents still in use, after `onSettled` and once no job on its way names it. Until then both sides are the host's to keep; the host's sweep at start covers an app that went in between. |
| Failed while the chat was closed | An edit with media whose upload failed before its chat was restored is settled `rejected` at the restore. A text edit is still cleared silently: only the server refuses one, and that run told it. |

**Rejected.** Uploading in a job of its own and editing in a second one (two
records to keep in step over a restart, and an upload with no message once
the edit is cancelled). Cancelling the media edit for a text edit and
starting its upload again (a caption fixed twice would start a long upload
three times).

## Amendment: the files of edited media (2026-12-24)

- **A retry of an edited item makes its file again**, from the recipe and the
  original. It is never replaced by a picked file, which would go out without
  the edits (mpx ADR 0012). One that cannot be made again is told as lost.
- **"Send as new" owns its file**: the message's file is copied before the send,
  so what ends with the original message, or with its edit, does not take it. It
  is kept through a failed send and goes with the new message.

## Amendment (2026-12-25, proposed): each backend's own senders

Replaces the row *Example (O3)* of the amendment of 2026-12-01, and what
earlier amendments say the example's outbox sends through.

| Case | Decision |
| --- | --- |
| Senders | Each backend brings its three senders and its `OutboxNumbering` as one bundle member (`AccountMessages`). The outbox registers them as they are and asks neither which server is behind them nor what kind of source a chat has. |
| Around the message sender | The outbox alone dates its rows, so it wraps the sender: it adds the previews made since the send and teaches the outgoing clock from the answer's `serverDate`. A backend's sender knows no clock. |
| Failures | The backend's sender reads its own: what may pass (a timeout, no connection, a transient slug, a cut network) is unreachable, anything else a rejection with its code. |
| Media on a server that takes text alone | Denied by that server's sender, by the first item's kind. The chat shows the denial and the row stays failed. It is no longer sent as text. |
| A read mark | An action of the log on every backend. Whether a read came from another device is the outbox's to know, as it sent this device's marks. |
| What the server says of an open chat beside its messages | `AccountMessages.openChat`: deliveries and the peers' read point where no account sync runs, kept deletes, an item taken out. None for a server whose source and sync hear it. |
| The in-process server | Still `OutboxNumbering.local`: its messages are placed by the outbox, read through `OutboxHistory`. |

## Amendment (2026-12-25, proposed): the example on the binding

| Case | Decision |
| --- | --- |
| The per-chat duties | `OutboxChatBinding` does them. The example's `AppOutbox` composes the outbox, the edits, the actions and the clock, and hands each engine callback to the chat's binding; one of a chat not opened this run is ignored. `OutboxChat` keeps the chat's source for the app's run and adds what is the app's: words and picked items as messages, and what the open chat's server is told. |
| What an open screen hears | Typed listeners on the binding, taken away when the screen goes; `sendInTurn`'s `atBottom` answers null once no list is open. |
| The kind of chat | `OutboxChatBinding.delivery` is set at each open, since the binding outlives the screen. |
| A delivery outside account sync | Placed as it comes, or after a restore still under way. |
| The rows and the message menu | Read `MessageDelivery`, never the outbox. |
| The chat list and the presence line | Read `UnsentMessages`, one object the outbox's statuses feed. |

## Amendment (2026-12-26, proposed): unsent messages outside their chat

A text starts at `publishing` and keeps it while the network is out, so
`onStatusChanged`, which hears changes alone, never told the chat list of a
text sent offline; a cancel was not told either.

| Topic | Decision |
| --- | --- |
| Source | `ChatOutbox.watchOutgoing()`: the outgoing messages of every chat, read from the publish jobs, from the send on. The chat list and the presence of uploads follow it, not `onStatusChanged`. |
| Before a restore | A message of an earlier run is told at position 0, without its items; `pendingFor` alone places it. |
| Sending after a restart | The example opens each chat with a message still sending after the first frame, one at a time, with no screen (`UnsentChats`), so its jobs publish; a chat that cannot be read is tried again once online. A failed message waits for the user. |
| Where a chat opens | The user's own messages right after the server's read mark count as read: with nothing else after it the chat opens at the tail, and a reading position left among them is restored. |

## Amendment (2026-12-26, audio, proposed): a recorded take

| Area | Decision |
| ---- | -------- |
| Input | Send hands the record session's take to the outbox as one job: file, duration, waveform, view once. The take maps to a media item by `content_model`'s types (kind `voice` or `round`, the audio details, the view-once lifetime), so the provisional row draws as the sent one will. |
| Row | The provisional row appears as for any media. The row's control shows upload progress and cancel, then failed and retry, by the outbox's status ([ADR 047](047-message-media.md) amendment). |
| Before the job | Entry was asked of `chat_capabilities` before the record session started (voice or round denied, slow mode); the outbox's own checks before creating a job are unchanged. |
| A growing file | The outbox's input knows a growing output: "written up to byte N", then "finished". In this spec no recorder writes one (the round recorder reports only "finished", mpx ADR 0007 and 0017), so every job the chat makes has a finished file; the growing shape is covered by the fake sender. |
| Later, with a writer | Where the platform's policy says so (the phones, round video) the record session will offer the growing output to the send seam from the start of the recording. The early upload is then the host sender's; the outbox does not own it. A trim or a cancel after the start discards what was uploaded. |
| Who calls the outbox | The record control in `chat_ui`, through a host-fed callback: `chat_ui` has no edge to this package. |

Ids, the provisional tail, `rebaseTail`, states, cancel, retry and restart hold
for a recording as for any media. The row appears at send; nothing is shown in
the list during the recording.

### What it changes above

| Where | Before | Now |
| --- | --- | --- |
| Summary, and the "Does" row | "turns a planned send or a text into one mpx publish job"; "Accepts a planned send or text" | also accepts a recorded take |
| "Does" row | every item's file exists when the job is made | the job's input knows a file that is still growing ("written up to byte N", then "finished"); nothing produces one yet |

### Settled while building

- The input is `OutgoingTake` with an `OutgoingTakeFile`: `finished` (path,
  size) or `growing` (path and a listenable: written up to byte N, then
  finished). The payload is built from the take's media item, after the ids
  exist, so the item in the host's model, the job and the row are one.
- A growing file is a job item with nothing to upload (`remote`): the engine
  cannot upload a file that is not whole, and the early upload is the host
  sender's. The sender gets the file with the request
  (`OutgoingSendRequest.growing`) and answers when all of it is sent. The
  outbox keeps the file in memory until the message is sent or gone; a retry
  gets it again, a restart does not.
- While such a sender call is out the chat's later messages wait, as behind
  any call. A writer that starts uploads before the send makes that short;
  it is part of the open point on status below.

### Open

Deferred with the writer (resolution R1); none blocks this amendment, since
no job has a growing file until a writer exists:

- **Hold and commit.** The *Does* row ends "The chat does not use the job's
  hold and commit". An upload that starts while a round is still
  recording has bytes on their way before the user has sent anything;
  whether that is a held job the send commits, or an upload outside any job
  that the later job adopts, is not stated by a ticket.
- Status while growing: this ADR's `preparing → uploading → publishing`
  has no stage for "uploading a file that is not finished".
- Restart: a job whose growing file never finished. The record session's
  take store decides what survives (a policy value, mpx ADR 0017); how the
  outbox's restart query meets it is not stated.

## Amendment (2026-12-27): a send from above the list's end

| Area | Decision |
| ---- | -------- |
| The list | A send goes to the end in a time of its own, not one that grows with the way: `OutgoingAppearancePolicy.follow` (Android 250 ms on the list-item curve, iOS 180 ms, desktop at once, web travel-scaled), given to `ChatScrollView.selfInsertFollow`. On Android the row has no fade of its own there: it comes up with the list, as the reference moves every row new on screen by their summed height. The fade it had belongs to a reference path where the end of the history is not loaded. |
| What flies | One policy for every kind, `SendFlightPolicy` in `message_media` (next to the flights, below `chat_ui`), read through a `SendFlightScope` the host puts around the list. Android: a voice message while its row has under three of its heights to come, a text under one list height, a round video and media always. iOS: at the end only, media always. Desktop: text and media always, recordings never. Web: at the end only, a voice message never. |
| Where to | A voice message on Android follows the row as it is drawn; everything else goes to where the row comes to rest, which is its place now less what the list still has to go. |
| Not flown | The row shows itself and the control goes at once. |
| Deviations | Rows that leave the screen go with the list (Android's reference fades them in place). A flown media send on iOS keeps the 180 ms list. Text has a rule but no stock flight. |
