# Changelog

All notable changes to `chat_outbox` are documented in this file. The
format is loosely based on [Keep a Changelog](https://keepachangelog.com/);
this package is pre-1.0.

## [Unreleased]

### Added (a send while the chat opens)

- `ahead` on `ChatOutbox.send` and `sendTake`, and on `OutboxChatBinding.send`,
  `sendTake` and `sendInTurn`: a message sent before its chat is restored. Its
  row and its sender call follow at the restore, after an earlier run's.

### Changed (a send from above the end)

- `OutgoingAppearancePolicy.follow`: how the list goes to its end, for
  `ChatScrollView.selfInsertFollow`. On Android a row sent from there comes with
  the list, without a fade of its own.

### Changed (content that stays for some seconds)

- **Breaking**: `OutboxOpenedListener` is told when each message was opened.

### Added (content opened)

- `OutboxChatBinding.addOpenedListener`: the messages, by server id, whose
  content account sync says was opened, on this device or another.

### Added (recordings)

- `ChatOutbox.sendTake` and `OutboxChatBinding.sendTake`: a recorded voice
  message or round video (`OutgoingTake`) as one job and one row. The host's
  payload is built around the take's `MediaItem`. `origin` is its send origin.
- `OutgoingTakeFile.growing`: a file still being written goes to the sender in
  `OutgoingSendRequest.growing`. `RecordingOutgoingSender` reads one in tests.

### Added (every chat's outgoing messages)

- `ChatOutbox.watchOutgoing()`: the outgoing messages of every chat from the
  send on, restored or not, for a chat list's previews.

### Changed (edited items)

- A send of an edited item is held against the chat's file size limit by the
  size the edit gives it, and refused as the kind it is sent as (a muted video
  is an animation).

### Added (edits that carry media)

- `ChatEdits.edit(items:)`: an edit brings new media, prepared and uploaded in
  its own job and applied together with the text. The sender reads the uploads
  in `OutgoingEditRequest.items`, and may answer
  `OutgoingEditAnswer.applied(serverKeys:)` or the new
  `OutgoingEditAnswer.reuploadItems`. **Breaking**: a `switch` over the answers
  gains that case.
- `ChatOutbox.edits(onLetGo:)` with `EditLetGo`: which version of a message
  nothing needs any more, so the host deletes its files.
- `ChatOutbox.acceptsEditItem`: the chat's file size limit for an item an
  edit brings, by the rule of a send.
- A text edit made behind an edit with media whose call went out depends on
  it (`PendingActionRecord.after`, record version 5): refused, both go.

### Fixed (edits)

- A refused edit after a restart goes back to the last version the server
  applied, not to the one before it.
- Cancel editing takes every edit of the message with no call out. An earlier
  one waiting for the network used to stay and be applied later.

### Added (one chat's binding)

- `OutboxChatBinding<M, E>`: one chat's `ChatDataSource` bound to the
  outbox, its edits, its action log, its receipts and its clock. It builds
  and settles the outgoing rows, shows pending edits and hides rows under a
  pending delete, places the server's messages without a twin, restores the
  chat after a restart, and answers what a row shows (`deliveryOf`,
  `isSendingAt`, `isFailedAt`, `appearanceAt`). Headless; an open screen
  listens (`addSendPhaseListener`, `addDeniedListener`,
  `addEditSettledListener`, `addReadElsewhereListener`,
  `addHistoryStaleListener`) and gives its capabilities through
  `followCapabilities`.
- Its seams: `OutboxRowAdapter`, `OutboxNumbering` (`server`, `local`),
  `OutboxHistory` with `OutboxStoredMessage`, and `OutboxIdStore`; and
  `OutboxStagedSend` for `sendInTurn`.
- `OutboxChatBinding.delivery` can be set, for a host that learns the kind
  of chat after it made the binding; `sendInTurn`'s `atBottom` may answer
  null when no list is open by a message's turn; `deliver` places a message
  at once when no restore is under way.
- `OutboxOp.storedPlaced`, `historyReadFailed`, `idsReadFailed` and
  `idsWriteFailed`.
- Edits that carry media, on the binding: `edit(items:)`, `pendingEditAt`,
  `acceptsEditItem`, and `whenSettled`, which tells when nothing on its way
  reads a file any more. `OutboxRowAdapter.showing` gets the `base` of the
  edit, so a row keeps what the edit does not change.
- `retry` and `retryAt` take `sourcesFor`, one call for the bytes of all lost
  items (`OutboxLostSources`), in place of one question for each item.
- `testing.dart`: `OutboxHistory$Fake` and `OutboxIdStore$Fake`.

### Added (message reactions in the action log)

- `ChatAction.reactions(message, reactions)`: the user's whole set on a
  message, `ReactionSetCodec`'s bytes. The rule is unchanged: latest wins,
  waits for its send, a refusal goes back to the base. **Breaking**:
  `ChatAction.state` of `reaction` throws (no host wrote one).
- `ChatAction.readReactions(messages)` and `ChatAction.readAllReactions()`
  (`PendingActionKind.readReactions`, `readAllReactions`), chat-level,
  dropped when refused. Queued `readReactions` of a chat go out as one, the
  union of their messages (`ActionCoalescing.union`,
  `ChatActionPolicy.replacing`); `readAllReactions` drops them. A record of
  either is version 6 (`PendingActionRecordCodec.reactionsReadVersion`).
- `OutboxChatBinding.addReactedListener`: the messages whose reactions account
  sync changed, by server id, once they are placed; `rowOfServer`, a server
  message's row; `replaceRow`, a row the host changed shown as the same
  message.
- `ChatActions.reactionReadsOf(chatId)`: the reads of a chat's reactions not
  confirmed yet (`PendingReactionReads`), of every call; `pendingOf` answers
  the newest alone. A message read again while its read is out goes again: a
  new reaction may have come after that call.

### Added (a folder's pinned order)

- `PendingActionKind.pinnedOrder` and `ChatAction.pinnedOrder(folder,
  chats)`: chat-level (put under the host's id for the folder), latest
  wins, dropped when refused; payload UTF-8 JSON `{"folder", "chats"}`. A
  record of it is version 4 (`PendingActionRecordCodec.pinnedOrderVersion`);
  a build that reads up to version 3 refuses it by its version.

### Added (the chat list's commands in the action log)

- `PendingActionKind.markUnread` and `deleteChat`, chat-level, latest wins,
  dropped when refused. A record of them is version 3
  (`PendingActionRecordCodec.chatListVersion`); every kind is written at the
  version that added it (`PendingActionKind.since`), so a build that knew
  version 2 refuses them by their version. Version 2 records read as before.
- Typed forms for the chat list's commands: `ChatAction.markUnread`,
  `ChatAction.mute` (a `ChatMute`, 8 bytes of Unix seconds, 0 unmuted),
  `ChatAction.pinChat`, `ChatAction.archive` (one flag byte each) and
  `ChatAction.deleteChat` (a `ChatDeletion`). **Breaking**: `mute`,
  `archive` and `pinChat` are no longer `ChatAction.state` kinds (no host
  wrote them); `ChatAction.state` of them throws.
- A `deleteChat` put drops the chat's other chat-level actions that have no
  call out (`ActionSettlement.dropped`); its messages' actions stay.

### Added (account sync receipts)

- `OutgoingReceipts`, over a `ChatOutbox`: the server's receipts of the
  user's messages from account sync. `matchEcho(chatId, id, serverId:)`
  answers an `EchoMatch`: `none` (the outbox holds no such message: show
  the server's as any other), `own` (sent, or still on its way: its row is
  the echo, no twin), `settled` (it had failed though the server stored
  it: settled as sent, the host shows the server's row in its place). A
  message on its way is never settled by its echo, so the echo and the
  send's answer racing do not swap the row the user watches.
  `readPointOf(chatId)` / `isRead(chatId, serverId)` / `moveReadPoint`
  are the others' read mark per chat (the second check of
  `DeliveryMark.of`), moving only up. `follow(engine)` feeds both from a
  `SyncEngine`: its echoes, its read outbox updates and the summaries it
  stores.

### Changed (a cancel while the sender call is out)

- A cancel (or a delete, or the system's cancel of all) of a message
  whose sender call is out no longer waits for the server's answer: the
  message is cancelled at once and its row leaves the tail, as for any
  other message on its way. Before, the cancel answered `pending` and did
  nothing visible until the answer came, after which an accept kept the
  message sent; a slow server made Cancel look broken. A host that
  matched `OutgoingCancelOutcome.pending` drops that case: the value is
  gone, and such a cancel answers `cancelled`.
- New `ChatOutbox(onStoredAfterCancel:)` hears of a message so cancelled
  that the server stored all the same (`OutgoingStoredAfterCancel`, with
  the server id the accept gave): the host deletes that copy and keeps it
  out of the chat. New `outbox` op `storedAfterCancel`; `envelopeCancelAll`
  loses its `pending` field. The debug snapshot's `cancelsTooLate` counts
  only cancels after the accept came.

### Added (the action log)

- `ChatOutbox.actions(onSettled:, policy:)` makes `ChatActions`: the
  user's small changes (delete, read mark, reaction, clear history, mute,
  archive, pin chat, draft) as durable, coalescing pending actions over
  the same publish engine as the sends and the edits (publisher
  `chat.action`, `registerSender(ChatActionSender)`). Latest wins per
  kind, chat and target (a read mark: the highest); a read mark is held
  3 s and a draft 1 s so a burst makes one call; a refusal drops an action
  silently, or reverts a reaction (`ActionSettlement.rejected(revert:)`);
  `pendingFor` reads them back after a restart; `readMarkOf`, `flush`.
  `ChatAction` (`delete`, `readMark`, `state`), `ActionTarget`,
  `PendingAction`, `ActionSettlement`, `ChatActionPolicy` / `ChatActionRule`
  / `ActionPut`. New `outbox` ops `actionQueued`, `actionAttempt`,
  `actionApplied`, `actionRejected`, `actionUnreachable`,
  `actionDiscarded`, `actionsRestored`, `actionRecordUnreadable`.
- `PendingActionKind` gains `delete`, `readMark`, `reaction`,
  `clearHistory`, `mute`, `archive`, `pinChat`, `draft`; their records are
  version 2 (an edit's stays version 1).

### Added (the time an outgoing row shows)

- `OutgoingClock`: the time an outgoing message shows, host-fed. It reads
  the server's clock as the answers taught it (`observeServerTime`, the
  first answer syncing it to the middle of its round trip, then monotonic
  time, raised by any later server date, `observeMessage`); `stamp(chat)`
  dates a send, never before the chat's newest server message nor its
  previous stamp; `confirm(chat, stamped:, serverDate:)` is the date of the
  confirmed row; `shown(chat, stamp)` raises a row still sending to a date
  confirmed above it.
- `OutgoingSendAnswer.sent(serverDate:)` and `OutgoingSent.serverDate`:
  the date the server stored the message at, for the confirmed row.

### Changed (pending work keeps the app running)

- Needs mpx with publish work holding the OS envelope: a text or an edit
  pending (its call out, or held for the network) keeps the app running in
  the background where the platform starts an envelope for every job (an
  iOS background task), and an envelope a long upload started stays until
  its publish answers.

### Added (pending edits)

- `ChatOutbox.edits<E>(codec:, fold:, onSettled:)` makes `ChatEdits<E>`:
  the user's edits of messages until the server confirms them. The host
  shows an edit at once (with the "edited" mark and, while
  `isPending`, the clock) and calls `edit(chatId, target, edit:, base:)`;
  each edit is a publish job of its own (publisher `chat.edit`, registered
  with `registerSender(OutgoingEditSender)`), so it survives a restart
  (`pendingFor` reads it back, base and all), goes again with the same
  `EditId` after a lost connection, and only a refusal ends it as
  `EditSettlement.rejected`, which the host reverts to the base and tells
  the user about. `cancel` is the menu's Cancel editing: the base at once,
  or, with the edit's call out, once it is answered. A second edit of a
  message still queued replaces it (latest wins, the base kept); edits of
  one message reach the server in the order made. An edit of the user's
  own message waits for its send, and is dropped if the send is cancelled.
  Before, an edit lived only in the host's row and was lost with the
  connection or the app.
- `ChatOutbox.rewrite(chatId, clientMessageId, change)`: a message on its
  way that no send call has carried yet is rewritten in its job (an edit
  then needs no request of its own: `PendingEditOutcome.folded`). Needs mpx
  with `PublishJob.setPayload` for any job before its first call.
- `PendingActionRecord` and its strict, versioned
  `PendingActionRecordCodec`: the journal record of a pending action (kind
  `edit` for now; deletes, reactions and read marks can join as kinds).
- `DeliveryMark.of(editPending:)`: a sent message with an edit pending shows
  the clock.
- `OutboxTransfers.setPayload`; `FakeOutboxTransfers` implements it and
  publishes the jobs of an ordering group one at a time, as the engine
  does. A host's own `OutboxTransfers` gains the method.
- `OutboxOp` gains `rewritten`, `editQueued`, `editAttempt`, `editApplied`,
  `editRejected`, `editUnreachable`, `editCancelled`, `editDropped`,
  `editsRestored` and `editRecordUnreadable`.

### Changed (a send the network loses keeps sending)

- `OutgoingSendAnswer.unreachable({retryAfter})`: the sender's answer when
  it could not reach the server or heard no answer (no connection, a
  timeout, a server error, a rate limit). The message keeps sending (the
  clock, `publishing`) and goes again with the same client message id once
  the network is back, or after the engine's backoff, or after
  `retryAfter`; it survives a restart and keeps its place in its chat's
  order. Only `rejected` and `denied` fail a message. A sender that throws
  while the device is offline is held the same way; online a throw still
  fails it as `unknown`. Before, every failure to send showed the failed
  mark at once and waited for the user's Retry. A switch over
  `OutgoingSendAnswer` gains a case; `OutboxOp.unreachable` reports it.
- `FakeOutboxTransfers` holds a job whose publisher answers `unreachable`
  `paused(awaitingRetry)` until the test moves it.

### Changed (change signals are Flutter foundation's)

- **Breaking:** `listen` is no longer a dependency. `sendInFlight` is a
  Flutter foundation `ValueListenable<bool>`, and `capabilitiesOf` returns a
  `ChatCapabilitiesSource` (the same value as before). A host that kept the
  in-flight flag as a `listen` type keeps it as foundation's.

### Added

- `OutgoingFailure.unreadable()` (name `unreadable`): a media item whose
  source is there but this device could not read or prepare. A job that
  failed with a preparer's `unreadable` or `unsupported` code reads as it;
  before, it read as `unknown`. **Breaking** for a host with an exhaustive
  `switch` on `OutgoingFailure`: it adds the case.
- `DeliveryMark.of(status, chat:, isRead:)`, the mark by the time of the
  user's own message, and `DeliveryChat`, the kind of chat it weighs
  (`peer`, `group`, `self`, `bot`, `channel`): a clock while sending, one
  check once sent, two once read, the failed mark, or none. It takes no
  message kind, so a text, a media message, a sticker, a GIF and an
  emoji-only message show the same mark in the same state. A host that
  drew one check on `sent` and its own second check draws the mark
  instead; in the chat with oneself or a bot a sent message now shows two
  checks at once, and a sent channel post none.

### Changed

- A message publishes once it is ready, not after the chat's earlier
  messages: the publish jobs have no ordering group, so a text, an emoji
  or a sticker sent while a media message uploads is sent at once and the
  server numbers it first; the media message is sent when its uploads are
  done. Its row stays where it was under `LocalIds` and moves below the
  later message, to its server id, under `SequentialServerIds`. The chat
  publisher sends a chat's messages one at a time, in the order they are
  ready (a message cancelled while it waits is never sent), and a first
  attempt that waited reports `publishAttempt` with `waitedForTurn`.
  Before, every message waited for the uploads of every earlier one. A
  retried or committed job no longer joins the end of a group; its row
  still moves to the end of the tail.
- A pick split into several messages has a pace:
  `OutgoingAppearancePolicy.batchPace`, an `OutgoingBatchPace` whose `run`
  sends each message once the work it waits for is done (the host's: its
  items' previews read). `each` (Android, the desktop, the web) sends one
  after another, so each row appears and slides on its own; `together`
  (iOS) sends all in one pass once every one is ready. There is no delay
  of its own between the rows. Before, the policy documented the messages
  of a pick as appearing in one frame, sliding as one block by their
  summed height; a host that sends them all at once still gets that.
- A failed message stays in place (ADR 048, amendment of 2026-11-29). Under
  `LocalIds` for good: the row is held (`ChatDataSource.holdRow`), later
  sends are confirmed below it in place, a retry removes it and adds it
  again at the end, a delete removes it, and `ChatOutbox(positions:)` with
  an `OutgoingPositionStore` puts it back at its id after a restart.
  `OutgoingIdStrategy` gains `fail`, `held`, `allocate(at:)` and a `retry`
  that takes the row builder; `OutgoingTailTarget` gains `isFree`,
  `holdRow`, `releaseRow` and `removeRows`. An allocation always takes the
  next free id and never asks for a reorder. Under `SequentialServerIds`
  (a row the server never numbered cannot sit between two it did) the row
  stays only until a later send is accepted, which moves to `tip+1` above
  it (one `rebaseTail`, reason `confirm`). Before, under both, the row sank
  below every sending row and a new send appeared above it. Restored rows
  take positions in creation order. `OutgoingIdStrategy` loses
  `publishStart` and `allocate`'s `failed`; the `tailRebased` reasons
  `publishStart`, `failedSink` and `restart` become `confirm`. A host's own
  strategy follows the new seam.

### Added

The package ([ADR 048](../../docs/adr/048-outgoing-messages.md)): outgoing
messages over mpx publish jobs. It depends on `attach_model`,
`chat_capabilities`, the root `chat_scroll_view` (for `rebaseTail`),
`content_model`, `listen`, `meta`, `mpx_core` and `mpx_transfer`; `flutter_test`
is for `testing.dart` only.

**Messages and status**

- `ChatId` and `ClientMessageId`, nominal strings (extension types), name a
  chat and an outgoing message across the API, so the two never swap.
- `OutgoingMessage` (chat id, `clientMessageId`, position in the
  provisional tail, `OutgoingItem`s, status, payload bytes) and
  `OutgoingStatus` (`preparing`, `uploading`, `publishing`, `sent`,
  `failed`, `cancelled`), equal by value. `OutgoingFailure` is closed:
  `network`, `rejected`, `denied`, `sourceLost`, `tooLarge`, `unknown`.
- `OutgoingPayloadCodec<M>`, the host's model to payload bytes, a
  `dart:convert` `Codec`.
- The status is projected from the chat's jobs (`watchJobs` by the tag
  prefix `chat:<chatId>:`). A paused job and one waiting for its publisher
  read as `uploading` or `publishing` by how far its items got.
  `ChatOutbox(onStatusChanged:)` hands the host each change after the send,
  so a time pill and an error badge redraw when the row does not move.

**Sending**

- `ChatOutbox<M>.send` and `sendText`: one publish job per planned send or
  text (tag `chat:<chatId>:<clientMessageId>`, publisher `chat.send`, the
  client message id as the idempotency key, the chat as the ordering group,
  `system` durability, `wholeJob`). Media item ids are the client message
  id plus the item index unless the host gives its own. Slow mode and the
  chat's limits are checked first; a refusal reaches `onDenied` (consumer
  `outbox`) and makes no job.
- `sendInFlight(chatId)`, for the host to fold into `slowMode.pending`.
- `OutgoingSendItem`, the host's keys and source for an attach item
  (`itemOf`, with `localKeyOf` for a restart); `send(..., itemOf:)` answers
  for one send's items with what the host knows of that send alone.
- `ChatOutbox(feedbackOf:)` gives each chat's denial feedback, so a refusal
  or a server's denial reaches the chat it happened in.
- A row builder that throws cancels the job made for the send, so no job
  waits for a row that never comes and holds the chat's ordering group.
- `OutboxTransfers`, the seam over mpx's `Transfers`
  (`OutboxTransfers.of`), and `FakeOutboxTransfers` in `testing.dart`.

**The publisher**

- `OutgoingMessageSender<M>`, `OutgoingSendRequest`, `OutgoingSendAnswer`
  (`sent` as `OutgoingSendResult`, `reuploadItems`, `conflict`, `rejected`,
  `denied`) and `OutgoingSent`. `ChatOutbox.registerSender` registers the
  host's sender as `chat.send`; each attempt moves the row to `tip+1` and
  proposes it. A conflict sends again within the call, at most three
  conflicts, then `rejected(chat.conflict, retryable)`. A replay at another
  id moves the row there. An accept confirms the row only where it sits at
  the server's id: when a peer's message or a fetch moved the tail past it
  while the call was out, the row leaves and `onSent` (`rowAt` null) has the
  host place the message at that id. A denial fails the message as `denied`
  with one `onDenied`. The host settles a published row in `onSent`, a
  required argument.
- Every code the chat publisher journals carries the `chat.` prefix
  (`chat.rejected:<code>`, `chat.denied:<action>`, `chat.conflict`), apart
  from the engine's own reasons: a server's rejection code reads back as
  `rejected(code)` whatever it spells, and `rejected` takes any code.
- `RecordingOutgoingSender` in `testing.dart`.

**Id strategies**

- `OutgoingIdStrategy` (`allocate`, `incoming`, `retry`, `remove`,
  `removeAll`, `confirm`, `proposedId`, `positionOf`) over
  `OutgoingTailTarget` (`OutgoingTailTarget.of` a `ChatDataSource`), with
  `SequentialServerIds` and `LocalIds` (`nextIncomingId`, `appendIncoming`).
  Each move is one `rebaseTail`. Its getters only read; `sync()` reads the
  tail's first position back from the rows, so rows a range fetch put
  before the tail move it, and every move and outbox entry point runs it.
  `OutgoingTailTarget.insertMessage` takes `followSelf`.
- `ChatOutbox.idStrategy(chatId)`; an accepted send places its row through
  it, and lookups and the snapshot read the row's current position.
- `OutgoingIdStrategyContract`, `FakeOutgoingTail` and
  `FakeOutgoingIdStrategy` in `testing.dart`.

**Lookups**

- `byClientMessageId` matches the server's echo of the host's own message;
  `isFreshOutgoing` answers true once per message the user just sent.

**Cancel, failed, retry, delete**

- `cancel(chatId, id)` cancels the job and makes the message Absent, its
  row leaving the tail; `cancelItem(chatId, id, itemId)` drops one item (the
  rest publish), cancels a message whose last item goes with no text, and
  publishes the text alone when it has some. A cell's status control cancel
  reaches the outbox through the jobs and applies the same rules. A cancel
  waits while the server's answer is in flight, and one the server's accept
  beat is too late. Both answer an `OutgoingCancelOutcome`; the host hears
  `onCancelled` and `onItemDropped`. A burst cancels once, and a cancelled
  client message id is never issued again.
- A job that fails leaves its row where it is; a later send goes below it.
  `retry(chatId, id, {sources})` repeats only what failed (journaled
  uploads kept; a publish failure publishes again only), and the row moves
  to the end of the tail; `sources` gives a lost source's
  bytes again. It answers `OutgoingRetryOutcome`; a burst retries once
  until the message fails again, and slow mode holds it as it holds a send
  (`refused`, with `onDenied(sendNow)`). `delete(chatId, id)` cancels as
  `cancel`.
- `OutboxTransfers.cancel`, `removeItem`, `commit`, `retry` and `retryItem`.

**Restart and the system envelope**

- `pendingFor(chatId)` reads the chat's outgoing messages back from its jobs
  at fresh tail positions (sending ones, then failed ones, each in creation
  order), each row built again from the decoded payload
  (`ChatOutbox(localKeyOf:, undecodableRowOf:)`). A payload the codec cannot
  read is failed (unknown); a job under the prefix that is not a message's
  is left alone. A job of an earlier run waits at its publish stage until
  its chat is restored. `OutboxTransfers.payloadOf` reads the job's payload.
  Restored rows go in without the self-insert follow: a reader scrolled up
  stays put.
- `settleFromHistory(chatId, id, serverId:)` settles a message the server
  stored before the app went, met in fetched history: its restored row
  leaves, so it does not show twice until the job's replay answers.
- A job the system's end of the envelope paused (`paused(systemInterrupted)`)
  keeps its message sending and resumes;
  `ChatOutbox(deleteOnSystemInterruption: true)` deletes the message
  instead. A cancel of all from the envelope's notification deletes every
  outgoing message among its jobs, each chat's rows in one `rebaseTail`.

**Send origin and appearance**

- `send(..., origins:)` takes the picker's thumbnail rectangles by item
  order and keys them by the items' `MediaItemId`s; `takeSendOrigin(id)`
  answers each once. An untaken origin goes when its message is sent or
  cancelled, or after `ChatOutbox.sendOriginLifetime`.
- `OutgoingAppearancePolicy` (`android()`, `ios()`, `desktop()`,
  `web(compactTouch:)`, `platform()`) and the sealed `OutgoingAppearance` it
  resolves to (`slideUp`, `fadeScale` with `delayAt`, `flight`, `none`),
  reduce motion answering `none`; a policy's own row motions are
  `OutgoingRowMotion`s, a flight coming from a send origin only. The web is
  not the desktop: `platform()` gives the web's form there whatever the
  system, and the host passes the live one. `ChatOutbox(appearance:)` and
  `appearanceOf(chatId, id, atBottom:, reduceMotion:, policy:)`, which
  answers once per fresh message and reads its items and held send
  origins.

**Diagnostics**

- `OutboxOp`, the `outbox` operations (see the README), and
  `debugSnapshot(chatId)`: `OutboxDebugSnapshot` with the strategy, the tip,
  the tail row by row with its items and job, the publisher registration,
  the send in flight and counters, and a JSON-encodable `toMap()`. No user
  content.
