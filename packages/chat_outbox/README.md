# chat_outbox

The **outbox**: a message the user sends is an **outgoing message**, shown at
once as a row after the newest server message, until the server confirms
it. The outbox keeps no store of its own; it projects the publish jobs, so a
restart reads the same messages back.

Decision: [ADR 048](../../docs/adr/048-outgoing-messages.md). Diagnostics:
[ADR 050](../../docs/adr/050-diagnostics-events.md).
The example app is a working host: [its README](../../example/README.md#outgoing-messages-and-the-outbox-debug-panel)
and `example/lib/src/feature/outbox/`.

## Types

| Type | Role |
| --- | --- |
| `ChatOutbox<M>` | The facade. `send(chatId, plannedSend, payload:)` and `sendText` make one publish job per send, after slow mode and the chat's limits let it through (a refusal reaches `onDenied` and makes no job); `idStrategy(chatId)` is the chat's id strategy, which places each accepted message's row; `sendInFlight(chatId)` is on while one of the chat's messages is sending; `byClientMessageId(chatId, id)` matches the server's echo of the host's own message, so the host inserts no twin row; `isFreshOutgoing(chatId, id)` answers true once per message the user just sent, and `appearanceOf(chatId, id, …)` how that row appears; `takeSendOrigin(mediaItemId)` answers an item's send origin once; `registerSender(sender)` makes the host's sender the chats' publisher; `cancel(chatId, id)` and `cancelItem(chatId, id, itemId)` cancel a message or one of its items (see Cancel); `pendingFor(chatId)` reads a chat's outgoing messages back from the engine's jobs after a restart, and `settleFromHistory(chatId, id, serverId:)` settles one the server already had; `debugSnapshot(chatId)` describes what it holds. Chats and messages are named by `ChatId` and `ClientMessageId`, nominal strings. |
| `OutgoingMessageSender<M>` | The host's transport: `send(OutgoingSendRequest)` once per attempt, with the chat, the `clientMessageId` (the idempotency key), the decoded payload, each item's remote references and, under `SequentialServerIds`, `proposedId`. |
| `OutgoingSendAnswer<M>` | What the server said: `sent` (`OutgoingSendResult(serverMessageId, serverKeys, payloadAsStored, missing)`), `reuploadItems(ids)`, `conflict(nextId, missing)`, `rejected(reason, retryable)` or `denied(action, reason)`. |
| `OutgoingSent<M>` | What `onSent` hands the host for a published message: its id from now on, the row to replace (`rowAt`), the payload as sent and as stored, the server keys. |
| `OutgoingMessage` | Chat id, `clientMessageId` (its identity), its current position in the provisional tail, its items (`OutgoingItem`: `MediaItemId` and local `ContentKey`), status and payload bytes. |
| `OutgoingIdStrategy` | The `allocate` / `rebase` seam of one chat's provisional tail: `allocate` places a new row at the next free id (never a reorder), `fail` holds a failed row under `LocalIds`, `incoming`, `retry`, `remove`, `removeAll` and `confirm` move it, each move one `rebaseTail` (a held row is removed and added again, never moved), and `held` lists the held rows; its getters (`tip`, `proposedId`, `positionOf`) only read, and `sync()` brings it up to rows a range fetch moved. It writes through `OutgoingTailTarget` (`OutgoingTailTarget.of(dataSource)`). A host may supply its own, held to `OutgoingIdStrategyContract` (`testing.dart`). |
| `SequentialServerIds` | For a server with one sequential id counter per chat that accepts a proposed id only if it is the next one: `proposedId` is `tip+1`, read at publish. |
| `LocalIds` | For global or UUID server ids, or any host that numbers its rows itself: the host numbers rows with local ids (`nextIncomingId` for an incoming message) and keeps the server id in its model. A failed message stays where it is for good and a row is confirmed where it sits (see Failed, retry, delete). `appendIncoming` puts incoming messages after the outgoing rows, which are then held. |
| `OutgoingPositionStore`, `OutgoingPositionsCodec` | Where each chat's held rows sit, kept in the host's `KeyValueStore` across a restart (`ChatOutbox(positions:)`), and its JSON form. |
| `OutgoingStatus` | `preparing`, `uploading`, `publishing`, `sent`, `failed(OutgoingFailure)`, `cancelled`. |
| `OutgoingFailure` | The closed set of reasons: `network`, `rejected(reason)`, `denied(CapabilityAction)`, `sourceLost`, `tooLarge`, `unknown`. |
| `OutgoingPayloadCodec<M>` | The host's message model to bytes and back, a `dart:convert` `Codec`; the outbox stores bytes only. |
| `OutgoingSendItem` | The host's answer for one attach item: its local `ContentKey`, its `MediaKey` and where its bytes come from (`PublishSource`). |
| `OutgoingCancelOutcome` | What a cancel did: `cancelled` (also while the sender call is out), `itemDropped`, `tooLate` (the server's accept came), `dropped` (a repeat), `unknown`. |
| `OutgoingCancelled`, `OutgoingItemDropped` | What `onCancelled` and `onItemDropped` hand the host: the cancelled message and whether its row left the tail; the message without the item, the item and its index. |
| `OutboxTransfers` | What the outbox uses of mpx's `Transfers`: `publish`, `watchJobs`, `registerPublisher`, and the owner's `cancel`, `removeItem` and `commit`. `OutboxTransfers.of(transfers)` wraps the host's facade; `FakeOutboxTransfers` (`testing.dart`) scripts job states and runs a registered publisher as the engine does. `RecordingOutgoingSender` (`testing.dart`) answers from a script. |
| `OutgoingAppearancePolicy`, `OutgoingAppearance` | How a fresh row appears per platform and the answer a row's situation resolves to (see Appearance). |
| `OutboxChatBinding<M, E>` | One chat's data source bound to the outbox: the outgoing rows and what they become, edits and deletes over the rows until the server confirms them, the server's messages placed among them without a twin (see One chat's binding). Its seams: `OutboxRowAdapter<M, E>` (the host's message model), `OutboxNumbering` (who numbers the rows), `OutboxHistory` (the stored messages) and `OutboxIdStore` (the id map across a restart). |
| `OutboxDebugSnapshot` | The strategy and tip, the tail row by row, the publisher, the send in flight and counters, as `toMap()`; no user content. |
| `OutboxOp` | The `outbox` diagnostics operations. |

## Host contract

| Duty | How |
| --- | --- |
| Make the outbox | `ChatOutbox(transfers: OutboxTransfers.of(transfers), codec:, itemOf:, idStrategyOf:, rowOf:, onSent:, capabilitiesOf:, feedbackOf:)` in the composition root. |
| Choose the ids | `idStrategyOf(chatId)` returns the chat's strategy over its data source: `SequentialServerIds(chatId:, tail: OutgoingTailTarget.of(dataSource))` or `LocalIds(…)`. Set the data source's `identityOf` to answer a row's client message id. |
| Build the row | `rowOf(message, payload)` returns the host's row for an accepted message, at `message.position`. |
| Say which rows are outgoing | Set `identityOf` on the chat's `ChatDataSource`: it answers a provisional row's `clientMessageId` and null for every other row. The data source reads the provisional tail through it, so `rebaseTail` needs nothing else. The outbox's `OutgoingTailTarget.of(dataSource)` is how a strategy writes. |
| Hand incoming messages | An incoming message whose id falls inside the provisional tail goes to `idStrategy(chatId).incoming([...])`; when it answers false, insert it as usual. |
| Register the sender | `registerSender(sender)` once at start; jobs wait at their publish stage until then, after a restart too. |
| Restore after a restart | `await pendingFor(chatId)` for each chat that may hold outgoing messages, after restoring the chat's history and before its first send of the run: each message the engine still holds gets a fresh row at the end (in creation order, a failed one in its place), inserted with no self-insert follow, so a reader scrolled up stays put. Under `LocalIds` with `positions:`, a message held before the restart goes back at its id, held, when that slot is free inside the history. |
| Map server ids (`LocalIds`) | Keep which local id shows which server message: `onSent` gives both (`position`, `serverMessageId`); number a delivered message from `nextIncomingId`; read a server id (read state, echo) through the map. | A job of an earlier run waits at its publish stage until its chat is restored. Pass `localKeyOf(mediaKey)` (the inverse of the media key `itemOf` gives) to restore media items, and `undecodableRowOf(message)` for the row of a message whose payload the codec cannot read: it reads as failed, and without that builder it is left out. |
| Match fetched history | Once `pendingFor` answered, hand each message of fetched history whose client message id `byClientMessageId` answers for to `settleFromHistory(chatId, id, serverId:)`: the server stored it before the app went, the restored row leaves and the history's row is its one row, so it does not show twice until the job's replay answers. |
| Settle a sent row | `onSent(sent)` (a required `ChatOutbox` argument) runs inside the publish call: replace the row at `sent.rowAt` with the confirmed message, synchronously (`updateMessage`, a message `identityOf` answers null for), from `payloadAsStored` when given (the rich-text reconcile); a row left provisional would leave the chat at the tail's next move. With `rowAt` null the row has left, since it could not sit at the server's id (a peer's message or a fetch moved the tail past it while the call was out, or a replay at another id): place the confirmed message at `sent.position`, in the slot the move left unloaded, unless a fetch brought it there already, or when the history reaches it. Address a provisional row by its current position (`positionOf`). |
| Follow a cancel | `onCancelled(cancelled)`: the row has left (a held row through `removeMessages`, its id a hole); when `rowRemoved` is false, remove the row at `message.position`. `onItemDropped(dropped)`: drop the item from the row at `message.position`. Both fire for the status control's cancel too, which reaches the outbox through the jobs. |
| Draw the status | `onStatusChanged(message)` hears each change of a message's status after its send (the job moving on, a failure, a retry, the server's accept), with the message as it is now: the time pill and the error badge redraw on it, since a change need not move the row. A cancel is `onCancelled`'s. |
| Animate a fresh row | As a row is first built, `appearanceOf(chatId, id, atBottom:, reduceMotion:, policy:)` answers once how it appears (see Appearance), null for a row that is not fresh; the host animates its own row with the answer's values. On the web pass the policy of the moment, `OutgoingAppearancePolicy.web(compactTouch:)` from the live width class and input class. |
| Follow account sync | `OutgoingReceipts(outbox).follow(engine)` hears a `SyncEngine`: each echo of a send (its client message id) is matched (`matchEcho`: `none`, `own`, or `settled` for a failed send the server stored), and the read outbox updates move each chat's read point (`readPointOf`, `isRead`), which is the `isRead` of `DeliveryMark.of`. A host that places rows calls `matchEcho` itself as each new message arrives, and shows the server's row only for `none` and `settled`. |
| Draw the time pill and the error badge | The pill shows `DeliveryMark.of(status, chat:, isRead:)`, one rule for every kind of message (text, media, sticker, GIF, emoji-only): a clock while sending, one check on `sent`, two once the server's read point reached it (`isRead`, which the host owns), two at once in the chat with oneself or a bot, none on a sent channel post. A `failed` message shows an error badge by the time, and a tap or click on it opens the message menu through the viewport's selection facade. |
| Offer Retry and Delete | For a `failed` message the menu calls `retry(chatId, id)` and `delete(chatId, id)`. Whether a denial offers Retry is the host's per-platform choice; an `undecodable` answer means only Delete helps. For `failed(sourceLost)` ask the user for the file again and pass its bytes: `retry(chatId, id, sources: {itemId: SourceBytes.blob(file)})`. A retry is one more send unit: slow mode holds it as it holds a send (`refused`, with `onDenied(sendNow)`). Delete is followed by `onCancelled`, as a cancel is. |
| Say why a send was refused | Pass `feedbackOf: (chatId) => …` so a refusal before the job and a server denial reach that chat's `onDenied`, with the host's `denialText`, whichever chat is on screen. |
| Answer the server | Return a conflict or a replay with the confirmed messages between the tip and the server's id in `missing` when you have them, so the row can move to the server's id; return a server denial as `denied(action, reason)`, not a rejection. |
| Resolve attach items | `itemOf(item, form)` returns the item's keys (the media key through the content assets' key mapping) and its source: a preparation input with its intent, a prepared file, or `remote`. What only one send knows (the files prepared for it, the keys its payload names) goes with that send: `send(..., itemOf:)`. |
| Pass the chat's capabilities | `capabilitiesOf(chatId)` returns the listenable the chat's other consumers read; the outbox checks slow mode and the limits against it before each job. |
| Fold the send in flight | Put `sendInFlight(chatId)` into the chat's capabilities as `slowMode.pending`, so the composer and the picker hold the next send. |
| Hand the send origins | Pass the picker's rects by item order with the send (`send(..., origins:)`), a recording's with `sendTake(..., origin:)`, and the outbox's `takeSendOrigin` to the media state as its one-shot origin lookup. |
| Date the rows | Keep one `OutgoingClock` for the app. Feed it each server answer that dates the request's own handling (`observeServerTime(date, requestedAt: clock.now())` read before the call) and each server message's date (`observeMessage`). Stamp a send with `stamp(chatId)` and keep the stamp in the payload, so a restored row shows it; date the row `shown(chatId, stamp)`. Answer `sent(serverDate:)` when the server gives the stored date, and date the confirmed row `confirm(chatId, stamped:, serverDate: sent.serverDate)`: a message stored after midnight moves under its day. |
| Set up the transfer envelope | The system envelope that keeps uploads going in the background is `mpx_transfer`'s, set up by the host there: its notification's strings, the iOS `Info.plist` entries, the Android permissions and the Play Console declaration (that package's README, "Android" and "iOS"). The outbox only reads what the jobs do (see System envelope). |
| Dispose | `dispose()` when the outbox goes; the jobs run on in the engine. |

## The publish job

| Field | Value |
| --- | --- |
| `tag` | `chat:<chatId>:<clientMessageId>` |
| `items` | one per attach item, in order; the item id is the `MediaItemId`'s string form, `<clientMessageId>:<index>` unless the host gives its own; empty for a text |
| `payload` | the host's model through its codec |
| `publisher` | `chat.send` |
| `idempotencyKey` | the `clientMessageId` |
| `durability`, `failurePolicy`, `orderingGroup`, `hold` | `system`, `wholeJob`, none, not used |

## A recording

`sendTake(chatId, take, payload:, itemOf:)` sends a voice message or a round
video as one job with one item. `OutgoingTake` is the recorder's result: the
file, its length, the waveform, and `MediaLifetime.once` for a view-once one.
`payload` gets the take as a `MediaItem`, with the id and the key the job
knows it by, so the row draws at once as the sent message will:

```dart
outbox.sendTake(
  chatId,
  OutgoingTake.voice(
    file: OutgoingTakeFile.finished(path, byteSize: size),
    duration: duration,
    waveform: waveform,
  ),
  payload: (item) => MyMessage(media: [item]),
  itemOf: myTakeItem,
);
```

A file that is still being written is `OutgoingTakeFile.growing(path,
growth)`. The engine uploads nothing of it: your sender finds it in
`OutgoingSendRequest.growing`, sends the bytes as `growth` reports them, and
answers once the file is finished. It is known in the run that made it only;
after a restart the request has no such file.

## Publishing

The outbox registers the host's sender as `chat.send`. A message publishes
once it is ready: a text, an emoji or content the server holds at once, a
media message once its uploads are done, so a text sent while an earlier
media message uploads goes out first and the server numbers it first. The
sender calls of one chat go out one at a time, in that order; a message
cancelled while it waits for its turn is never sent. Each call asks the
sender, proposing `tip+1` read then:

| The sender answers | The engine hears | The outbox does |
| --- | --- | --- |
| `sent` at the proposal | `published(payloadAsStored, serverKeys)` | confirms the row where it sits at the proposal, or takes it out when a peer's message or a fetch moved it past while the call was out; calls `onSent`; the job completes as `sent` |
| `sent` at another id (a replay) | `published` | moves the row to that id (after `missing`) and confirms it, or takes it out when it cannot reach it |
| `reuploadItems(ids)` | `reuploadItems` | the engine uploads them once more and calls again |
| `conflict(nextId, missing)` | nothing yet | places `missing` before the row and sends again in the same call; the third conflict is `rejected(chat.conflict, retryable)` |
| `rejected(reason)` | `rejected(chat.rejected:<reason>)` | `failed(rejected(reason))` |
| `denied(action, reason)` | `rejected(chat.denied:<action>)` | `failed(denied(action))` and one `onDenied` |
| a throw | the publisher's error | `failed(unknown)` |

Every code of the chat publisher carries the `chat.` prefix, apart from the
engine's own reasons, so a server's rejection code reads back as that
rejection whatever it spells (`network` included), after a restart too.

A job's state is the message's status: `preparing`, `uploading` and
`publishing` as they are, `completed` as `sent`, `failed` with its closed
reason; a paused job and one waiting for its publisher read as `uploading`
or `publishing` by how far its items got.

## Cancel

| The user cancels | The outbox does |
| --- | --- |
| the message (`cancel`) | cancels the job; status `cancelled`; the message is Absent and its row leaves the tail |
| one item of an album (`cancelItem`) | the item leaves the job; the rest publish |
| the only item, or the last one left, with no text | cancels the job, as above |
| the last item, with text | the item leaves; the text publishes alone and its row moves to the end of the tail |
| an item's upload, from a cell's status control | reads the item's removal from the jobs and applies the rows above (a job left empty waits for the outbox, its owner) |

While the message's sender call is out a cancel applies at once all the
same: the row leaves and the call's answer is no longer read for the
message. Should the server store it regardless, `onStoredAfterCancel`
hands the host the copy (`OutgoingStoredAfterCancel`, with its server id)
to delete and to keep out of the chat. A cancel once the server's accept
came, or of a sent message, is too late (`tooLate`); the host deletes it
as any sent message. A repeated cancel of a message, or of
one item, changes nothing (`dropped`). A cancelled message's
`clientMessageId` is never issued again; under `SequentialServerIds` the
next message may take its row's position.

## Failed, retry, delete

| Event | The outbox does |
| --- | --- |
| the job fails | status `failed(reason)`, the reason one of `network`, `rejected(code)`, `denied(action)`, `sourceLost`, `tooLarge`, `unknown`; any item's failure fails the message; the row stays where it is (under `LocalIds` it is held there, with every row above it) |
| a later send | its row goes below the failed rows; under `SequentialServerIds` it proposes `tip+1` |
| the server accepts the later send | `LocalIds`: confirmed where it sits, below the failed row, which never moves. `SequentialServerIds`: its row moves to `tip+1`, the failed rows passing below it in one `rebaseTail`, and is confirmed there, at the server's id (a row the server never numbered cannot sit between two it did) |
| `retry` after a prepare or upload failure | the failed items prepare or upload again, from the parts they journaled |
| `retry` after a publish failure | publish again only, with the same client message id |
| `retry` | the job publishes once what failed is done again, and the row moves to the end of the tail; a held row is removed (its id left a hole) and added again at the end |
| `delete` | cancels the job; the message is Absent and its row leaves the tail; a held row is removed and nothing shifts |

A repeated retry changes nothing (`dropped`) until the message fails
again; a repeated delete changes nothing either.

## Pending edits

`outbox.edits<E>(codec:, fold:, onSettled:)` makes `ChatEdits<E>`, the
user's edits until the server confirms them; `registerSender` takes the
host's `OutgoingEditSender<E>` at start. Each edit is a publish job of its
own (publisher `chat.edit`, its record a `PendingActionRecord`), so it
outlives the app and goes again with the same `EditId` after a lost
connection. The host shows the edit at once with the "edited" mark and,
while `isPending`, the clock (`DeliveryMark.of(editPending: true)`).

| The message | Trigger | Effect |
| --- | --- | --- |
| on its way, no send call made yet | `edit` | its send carries the edit (`rewrite`): `folded`, nothing pending |
| sent, or on its way after a call | `edit` | pending, its base the version the host passes; one of a message on its way waits for its send |
| an edit queued | `edit` | latest wins (`replaced`), the base kept |
| an edit's call out | `edit` | queued behind it; once the first is applied it is the base |
| an edit pending | the server applies it / refuses it | `onSettled(applied)` / `onSettled(rejected)`: back to the base, the host tells the user on the top surface |
| an edit pending | no network, timeout, 5xx, rate limit | still pending, sent again with the same key |
| an edit pending | `cancel` (Cancel editing) | `cancelled`, back to the base; with its call out, `pending` until the answer (`applied` if the server applied it) |
| an edit pending | restart | `pendingFor(chatId)` reads it back for the host to show again |
| an edit of the user's message pending | the message is deleted before the server had it | `dropped` |

Edits of one message reach the server in the order made; edits of
different messages do not wait for each other.

### An edit with media

`edit(…, items:)` takes the media the edit brings, by item id, each an
`OutgoingSendItem` as a send's. One job prepares it, uploads it and sends it
with the text, so the server applies both or neither; the sender reads the
uploads in `OutgoingEditRequest.items` (empty: the media stays as it is). The
message's cells read the progress by the item's media key, as for a send.

| An edit with media | Trigger | Effect |
| --- | --- | --- |
| preparing or uploading | it fails for good | `rejected`, back to the base |
| preparing or uploading | its item is cancelled on the cell | as `cancel` |
| no call made yet | a text edit | the same upload goes on with the new text (`replaced`) |
| a call made | a text edit | queued behind it; if the first is refused or cancelled, both go, told once |
| no call out | another edit with media | latest wins, the first one's upload stops |
| its call out | the server answers `reuploadItems` | uploaded again, once |
| any step | restart | goes on from there, applied once |

The job asks no rule: ask `outbox.acceptsEditItem` (the chat's limits) and the
edit policy before. The outbox deletes no file. `edits(onLetGo:)` hears of each version of a
message nothing needs any more (a replaced, refused or cancelled edit, or the
old version once an edit is applied) and which ones are still in use: the host
deletes the files only the first one names.

## The action log

`outbox.actions(onSettled:)` makes `ChatActions`, the log of the user's
small changes until the server confirms them: a delete, a read mark,
reactions, reactions read, mute, archive, a pinned chat, a draft, a
cleared history (`PendingActionKind`). The host applies each one locally at once and calls
`put(chatId, action, base:)`; `registerSender` takes its
`ChatActionSender` at start. Each action is a publish job of its own
(publisher `chat.action`, its record at the version that added the kind), so it outlives the app and
goes again with the same `ActionId` after a lost connection.
`ChatActionPolicy` holds each kind's rule:

| Kind | Target | Coalescing | Delay | Refused |
| --- | --- | --- | --- | --- |
| delete | message | latest wins | none | dropped silently |
| reaction | message | latest wins (the whole set) | none | reverted to the base |
| read mark | chat | highest | 3 s | dropped silently |
| clear history, mute, archive, pin chat | chat | latest wins | none | dropped silently |
| draft | chat | latest wins | 1 s | dropped silently |
| read reactions | chat | union of the messages | none | dropped silently |
| read all reactions | chat | latest wins | none | dropped silently |

Reactions are `ChatAction.reactions(message, reactions)`: the user's whole
set, empty for none, put with the server's set as its base. The reactions
seen are `ChatAction.readReactions(messages)`, a set of ids rather than a
mark, so an older message not seen yet stays unread; `readAllReactions()`
drops the queued ones of its chat.

A new action beside a queued one of its kind and target takes its place
(with the queued one's messages added, for the reactions read);
beside one whose call is out it waits behind it. The actions on one
message share its edits' line, so a delete waits for an edit in flight; an
action on the user's own message waits for its send and is dropped when
the send is cancelled. A delete drops the queued actions on its message.
A held action (read mark, draft) is journaled at the end of its delay, on
`flush`, or on `dispose`. After a restart `pendingFor(chatId)` reads the
actions back for the host to apply again; `readMarkOf` answers the highest
read mark not confirmed yet, `reactionReadsOf` every message whose
reactions were read, of the calls out and queued. A delete of a message still on its way is no
action: `delete` cancels its send.

## System envelope

| The envelope | The outbox does |
| --- | --- |
| the system ends it (an OS time limit, expiry, a low-memory kill), and its jobs pause `systemInterrupted` | by default keeps each message sending in its stage; it goes on once the app is in the foreground and the job resumes |
| the same, with `ChatOutbox(deleteOnSystemInterruption: true)` | cancels each job and deletes its message, as a cancel does |
| the user cancels all from its notification or the system's progress UI | reads the jobs' removal (it did not cancel them) and deletes every outgoing message among them, their rows leaving in one `rebaseTail` per chat |
| the app is force quit | nothing: the next start's `pendingFor` reads the jobs back and they resume |

While a message or an edit is pending (its call out, or held for the
network), its job holds the envelope where the platform starts one for
every job (iOS: a background task, no progress UI), and an envelope a long
upload started stays until the publish answers; a text starts no
foreground service on Android. After a kill the next start sends again
with the same key.

`deleteOnSystemInterruption` is false on every platform. A message whose
sender call is out when its job is cancelled is deleted at once, as a
cancel does; a copy the server stores all the same reaches
`onStoredAfterCancel`. A sent message stays sent when its job leaves.

## One chat's binding

`OutboxChatBinding<M, E>` does the per-chat duties of the table above for a
host that takes it: it builds no message of its own and composes `ChatOutbox`,
`ChatEdits`, `ChatActions`, `OutgoingReceipts` and `OutgoingClock`. `M` is the
payload, `E` the content of an edit. The host makes one per chat, over the data
source the chat keeps, and hands it the outbox's callbacks:

```dart
final outbox = ChatOutbox<Note>(
  // transfers, codec, itemOf, localKeyOf …
  idStrategyOf: (chatId) => bindingOf(chatId).idStrategy,
  rowOf: (message, payload) =>
      bindingOf(message.chatId).rowOf(message, payload),
  undecodableRowOf: (message) =>
      bindingOf(message.chatId).undecodableRowOf(message),
  capabilitiesOf: (chatId) => bindingOf(chatId).capabilities,
  feedbackOf: (chatId) => bindingOf(chatId).feedback,
  onSent: (sent) => bindingOf(sent.chatId).onSent(sent),
  onStatusChanged: (message) =>
      bindingOf(message.chatId).onStatusChanged(message),
  onCancelled: (cancelled) =>
      bindingOf(cancelled.message.chatId).onCancelled(cancelled),
  onItemDropped: (dropped) =>
      bindingOf(dropped.message.chatId).onItemDropped(dropped),
  onStoredAfterCancel: (stored) =>
      bindingOf(stored.message.chatId).onStoredAfterCancel(stored),
);
// The edits' and the actions' onSettled go to onEditSettled and
// onActionSettled of the pending one's chat.
```

An engine may tell of a chat that is not open (a cancel from the system's UI);
a host with no binding for it ignores the call.

| Seam | The host answers |
| --- | --- |
| `OutboxRowAdapter<M, E>` | its rows: an outgoing one, the confirmed one, one redated, renumbered, without an item, showing an edit |
| `OutboxNumbering.server()` | rows sit at the server's ids (`SequentialServerIds`); the data source places the server's messages itself |
| `OutboxNumbering.local(history:, ids:)` | rows sit at the host's ids (`LocalIds`); the binding places the server's messages and maps the two (`serverIdOf`, `rowOfReadMark`) |
| `OutboxHistory` | the stored messages with their client message ids: all of the chat's, or those at some ids. Account sync names what changed by id alone, so their bodies are read here |
| `OutboxIdStore` | the id map as last written, so stored messages and a failed one between them keep their places after a restart |

`restore()` is awaited on every open and runs once: stored messages at their
kept rows, the outbox's own, stored ones without a kept row at the end (one the
outbox held as unsent is settled), then pending edits shown and rows under a
pending delete taken out. Changes heard meanwhile wait for it.

What an open screen needs comes as listeners it adds and removes, or as an
argument of the call that needs it:

| Need | Through |
| --- | --- |
| a send started, was sent, failed (announcements) | `addSendPhaseListener` |
| a send was refused or denied | `addDeniedListener` |
| a pending edit ended | `addEditSettledListener` |
| the chat was read further on another device | `addReadElsewhereListener` |
| the reactions of messages changed on the server | `addReactedListener`, shown with `rowOfServer` and `replaceRow` |
| a message was opened (a voice heard), here or elsewhere | `addOpenedListener`, shown the same way |
| sync could not list what changed | `addHistoryStaleListener` |
| a mark may have changed | `deliveryChanges`, read with `deliveryOf` |
| the chat's capabilities while it is open | `followCapabilities(source)`, which answers its own end |
| the list was at its bottom at the send | `send(atBottom:)`, `sendInTurn(atBottom:)`, which may answer null once no list is open |
| a send while the chat's messages are still read | `ahead: true` on `send`, `sendTake` and `sendInTurn`: the job is stored now, the row and the sender call come with `restore()` |
| the kind of chat the marks follow, when this open knows it | `delivery`, which can be set |
| the file of a lost source | `retry(askForSource:)` |

The binding disposes nothing it was given: end the bindings first, then the
outbox, then the data sources.

## Send origin

The picker hands each item's on-screen thumbnail rect with the planned
send, by the item's order in it (null for an item it did not show). The
outbox keys the rects by the items' `MediaItemId`s, the ones it issues or
the host's, and `takeSendOrigin` answers each once, then null. An origin
nobody takes goes when its message is sent or cancelled, or
`ChatOutbox.sendOriginLifetime` (5 s) after the send. Neither the picker
nor the media cells depend on the outbox: the lookup is a plain
`Rect? Function(MediaItemId)`.

## Appearance

`OutgoingAppearancePolicy` holds how a fresh row appears on each platform
(`android()`, `ios()`, `desktop()`, `web(compactTouch:)`, `platform()`, the
outbox's `appearance`) and resolves a row's situation to an
`OutgoingAppearance`. A policy's own row motions are `OutgoingRowMotion`s
(`slideUp`, `fadeScale`, `none`): a flight comes from a send origin only.

The web is not the desktop: a page takes its form from its window and its
input, live. A compact window used by touch moves as Android does (no
flight); any other window is still. `platform()` gives the web's wide form
on the web whatever the system, and the host passes the live one to
`appearanceOf`.

| | Android | iOS | Desktop |
| --- | --- | --- | --- |
| list at the bottom | `slideUp`: the rows translate up by the added height, 250 ms on `(0.199, 0.011, 0.279, 0.910)` | `flight` while an item holds its send origin (the media cells fly, the row stays still); otherwise as Android | `none` |
| list scrolled up | `none`: the row comes with the list | `flight` or `fadeScale`: opacity 0 → 1 and scale 0.9 → 1 around the bubble centre, 250 ms, after `(1 − rowBottom / listHeight) · 100 ms` (`delayAt`) | `none` |
| the list then (`follow`, for `ChatScrollView.selfInsertFollow`) | to its end in 250 ms on the same curve, however far | in 180 ms | at once |
| text-only message | as media | as media, never a flight | `none` |

Reduce motion answers `none`. `appearanceOf` reads the message's items and
held origins itself (asking leaves the origin for the cell), shares
`isFreshOutgoing`'s one-shot, and reports `rowAppeared`. The motion itself
is the host's, since it owns the row.

## Identity and order

A row's id is a position in the provisional tail, `tip+1 … tip+k`, and moves
when an incoming message takes it. The message's identity is its
`clientMessageId`: look a message up by it, never by its row's id.

Rows keep the order they were placed in: a failed message's row stays where
it is and a new row goes below every row, at the next free id; a retried row
moves to the end. Under `LocalIds` that holds for good: a failed row is held
(`ChatDataSource.holdRow`: the tail ends above it, no fetch writes it, its
chunk is never evicted) and a row is confirmed where it sits. Under
`SequentialServerIds` a row the server accepts is confirmed at `tip+1`, the
rows still waiting above it passing below it, since the confirmed id is the
server's. A cancelled row's position may be taken by the
next row; confirmed ids are never reused. Rows the data source puts before
the tail on its own (a range fetch returning rows inside it) move the
strategy's positions and tip with them, at its next `sync()`, which every
move and every outbox entry point runs first.

## Diagnostics

Every path reports through `ChatDiagnostics.current` (`content_model`) under
the `outbox` category, with `chatId` on every event and, where they exist,
`clientMessageId`, the row's scroll id, `MediaItemId`, `MediaKey` and the
publish job's `jobId`. No event and no snapshot carries the payload, its
bytes or anything decoded from it; the payload is reported by its length.
A server's rejection code is never logged, only its form.

| `OutboxOp` | Reports |
| --- | --- |
| `accepted`, `refusedBeforeJob`, `jobCreated`, `sendInFlight` | a send entering, a refusal before any job, the job's shape, the send in flight turning on or off |
| `statusChanged`, `echoMatched`, `freshOutgoingTaken`, `rowAppeared` | the status moving, a lookup by client message id, the one-shot flag, how a fresh row appeared |
| `positionAllocated`, `tailRebased`, `incomingAppended`, `rowHeld`, `tailSettled` | a row placed, a row moved (one event per moved row, with its reason: `incoming`, `confirm`, `retry`, `removed`, `fetch`), `LocalIds` appending an incoming message, a failed row held, rows held because others were put after them |
| `positionsWriteFailed`, `positionsReadFailed` | the position store could not be written or read |
| `publisherRegistered`, `publishAttempt`, `publishConflict`, `publishConflictExhausted`, `published`, `replayRebased`, `reuploadRequested`, `rejected`, `denied`, `senderFailed` | the `chat.send` publisher and what the sender answered; a conflict's or a replay's moves are `incoming` right after |
| `cancelled`, `itemDropped`, `cancelTooLate`, `awaitingOwner`, `actionDropped` | cancel, with its trigger, and the input guard on cancel, retry and delete |
| `failed`, `retried`, `deleted` | a failure with its closed reason, a retry, a delete |
| `restored`, `payloadDecodeFailed`, `foreignJob` | the restart query and what it could not read |
| `systemInterrupted`, `resumed`, `envelopeCancelAll` | the system envelope |
| `storedPlaced`, `historyReadFailed`, `idsReadFailed`, `idsWriteFailed` | a chat's binding: a stored message given its row, and the host's history or id store failing |
| `sendOriginStored`, `sendOriginTaken`, `sendOriginDropped` | the send origin hand-off |

The tail's moves in the engine are the root package's `rebase` operations.
The trace sections `chat_scroll_view.outbox.project` (one job update
projected) and `chat_scroll_view.outbox.publish` (one publisher call, the
conflict loop included) cost nothing in a default build.

## Snapshot

`debugSnapshot(chatId)` returns an `OutboxDebugSnapshot`, and `toMap()` its
JSON form. It has the same shape every time; a part the outbox does not
know yet is null.

| Part | Holds |
| --- | --- |
| `strategy`, `tip` | the chat's id strategy and its last confirmed position; null before the chat has one |
| `tail` | each provisional row in order: position, `clientMessageId`, status, failure, fresh, payload bytes, job id, job state, stage, attempts, and its items (`MediaItemId`, local key, media key, transfer state, whether its send origin is still held) |
| `publisherRegistered`, `sendInFlight` | whether the sender is registered, whether a send is in flight |
| `counters` | accepted, rebases by reason, conflicts, retries, cancels, items dropped, cancels too late, restores |

An external key is reported as `external`, never its id, which may be a URL.
Reading a snapshot creates nothing and consumes no one-shot.

