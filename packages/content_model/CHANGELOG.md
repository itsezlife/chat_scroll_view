# Changelog

All notable changes to `content_model` are documented in this file. The format
is loosely based on [Keep a Changelog](https://keepachangelog.com/); this
package is pre-1.0.

## [Unreleased]

### Changed (a recogniser on the device)

- A transcript may wait for a model: `TranscriptionState.downloading`, and the
  failures `modelMissing`, `downloadFailed`, `languageUnknown` and
  `languageNotSupported`, with the language they are about. Partial text may
  carry its words, a `TranscribedWord` has an end (`to`) where that is known,
  and a transcript its language (`TranscribedLanguage`).
- A transcript can be heard again in a language the user names:
  `Transcription.transcribe(item, language:)`. The old text is back after a
  cancel, and after a failure with the next ask.
- `TranscriptionBoard` also keeps who may have an item transcribed (`accessTo`,
  `readAccess`). An implementation outside this package names what it answers
  with (`WatchedTranscriptionAccess`, `WatchedTranscriptionState`) and needs no
  `listen` of its own.
- **Breaking**, for a host's own `Transcription`:
  - `transcribe` takes `{TranscribedLanguage? language}`. Hand it to
    `TranscriptionBoard.start(language:)` and `refuse(asked:)`, then to your
    recogniser; when it is null, as before.
  - A `switch` over `TranscriptionState` or `TranscriptionFailure` has the new
    cases. `downloading` is a running request (`isRunning`).
  - `TranscriptionHarness` requires `download` (null for a recogniser that
    needs no model), `requests` lists the language of each request, and `hear`
    and `fail` take `language`, `hear` also `words`.
- **Behaviour**: no preset of `TranscriptionPolicy` drops a request any more
  when its text closes or its chat does (`closeCancels`): what was asked for is
  there when the user comes back. On the desktop an empty transcript says so,
  and on the web a transcript stays with its message, not its row.

### Other changes

- A `MessagePreview` of what goes once opened has no `thumbs`, whatever made it,
  a summary kept by an earlier build too. **Breaking**:
  `MessagePreviewPolicy.viewOnceThumb` is gone.

- What stays for some seconds after it is opened: `MediaCountdown`, over
  `CachedMessage.contentOpenedAt`. `SyncUpdate.contentOpened(at:)` and
  `SyncStore.markOpened(at:)` carry when, and a `MessagePreview` turns by itself
  (`goesAt`, `at(now)`). **Breaking**: `SyncChatChanges.opened` is a map of the
  message to when it was opened.
- `MessagePreview.isRecordingOnce`: a voice message or a round video opened once.
  `NoticeText.of(namesViewOnce:)` names it so, by default where the platform does.
  **Breaking**: `NoticeStrings.veiledWord` words the two as well.

- `MediaItem.isVeiled`: a photo or a video that goes once it is opened.
  `MessagePreview.isVeiled` says it by its kind alone, with neither caption nor
  thumbs. **Breaking**: `NoticeStrings.veiledWord` words it.

- `MessagePreview.spent` and `toSpent`: a top message whose media went once it
  was opened, with neither caption nor thumbs. `MessagePreview.of` takes
  `opened`; the chat list follows the content opened update and
  `SyncEngine.openedHere`. **Breaking**: `NoticeStrings.spentWord` words it.

- `WriteBehindRecord`: a small record a host keeps in a `KeyValueStore`,
  answered from memory at once and written behind; a read or a write that fails
  is told as a `WriteBehindRecordOp`, and the next write makes up for it.
  `LatestMap` is a map of the latest entries, up to a limit.
- `ToneCatalogOp`: what a tone catalog's calls failed with, for the
  diagnostics.

- The sound of a notice is a choice (ADR 058 amendment): `NoticeSound` is the
  app's own, none, or a tone by the host's id, with an optional volume.
  - `NotificationSettings.sounds` (`NoticeSounds`) holds one per kind of chat
    and one for each chat that has its own; a chat's wins over its kind's.
    `NoticeSoundsCodec` writes them for a host's store.
  - `NoticeAlert.system`, `inApp` and `banner` carry the resolved choice.
    **Breaking**: `sound` was a boolean; `sound.isSilent` is the old `!sound`.
  - `NotificationPolicy.choiceInFront`, `choiceHidden` and `choiceVolume` say
    how much of the choice a platform follows. The policy has a `copyWith`.

- The tones to choose from:
  - `ToneCatalog`, a seam over the host's tones: the list, a tone's file
    (`ToneFile`: ready, pending, missing), add and remove. `FakeToneCatalog`
    and `ToneCatalogContract` in `testing.dart`.
  - `ToneRules`: the one check of a file that is to become a tone (type, size,
    length, count), with a preset per platform and the typed `ToneRefusal`.
  - `PlayableNoticeSound.of`: what a choice plays now. A tone that is missing,
    on its way or cannot be looked up plays the default sound, never silence.

- What takes a notice's sound, all of it in `NotificationPolicy`:
  - `MessageNotifications` takes `activity` (a recording, a call; the host
    feeds a plain `NoticeActivity`) and `quietModes`, a `QuietModes` seam over
    the system's own, with a fake and a contract. `soundsWhileRecording`,
    `soundsInCall`, `quietModes` and `silencing` say what they do.
  - `soundLimit` (`NoticeSoundLimit`): in a group or a channel two sounds, and
    then none until three minutes have passed without one. On in the Android
    preset; a third message there is posted quietly now. `soundLimitOf` gives a
    chat its own.
  - `openChat`: a desktop chat that is open but does not read a message as it
    arrives notifies of it. The host answers `readsOnArrival`; without it
    nothing changes.
  - `soundSettingAlways`: on the desktop and the web the in-app sound setting
    turns the sound of every alert off, a hidden app's too.
  - `SyncUpdate.newMessage` has `silent`: such a message makes no sound, and
    where only a banner shows it, the banner is quiet.
  - `NotificationOp.silenced` reports the gate. **Breaking** for an exhaustive
    switch over `NotificationOp`.

- Transcription (`src/transcription/`, ADR 063): the `Transcription` seam
  (a watchable `TranscriptionState` and the host's `TranscriptionAccess` per
  item, typed failures), `TranscriptionBoard` for its implementations,
  `TranscriptionPolicy` (where the button is, what a tap does, how an empty
  transcript shows), a fake and a contract. A finished transcript may say
  when its words are said (`TranscribedWord`).

- Content opened (a message's media was played or viewed, ADR 063):
  - `CachedMessage.contentOpened` and `withContentOpened`. A put or a write
    replaces the row whole, the flag included.
  - `SyncUpdate.contentOpened`, `SyncApplication.opened` and
    `SyncChatChanges.opened`: rows held are marked in the transaction that
    moves the state, a message not held is skipped, the chat list does not
    move. **Breaking** for an exhaustive switch over `SyncUpdate`.
  - `SyncStore.markOpened`: marks by id, for a play on this device.
    **Breaking** for an implementation of `SyncStore`.
    `SyncEngine.openedHere` writes it and tells the open chat.
  - `ContentOpened` turns a local play into the flag and its report, by a
    `ContentOpenedPolicy`; the `ContentOpenedReport` seam, with a fake and a
    contract.
  - `SyncStoreContract.run` takes `refuseWrites`, `SyncSourceHarness`
    `openContent`; without them their tests are skipped.

- Audio in a media item (ADR 063):
  - `MediaItemKind.voice`, `audio` and `round`, all three `plays`.
    **Breaking**: `MediaItemKind.custom` no longer takes these names, and a
    stored kind of that name now reads as the built-in one.
  - `MediaItem.audio`: `AudioDetails.voice` (a `Waveform`) or
    `AudioDetails.track` (title, performer, cover). An item without them
    stays valid.
  - `MediaItem.lifetime`: `MediaLifetime.none`, `once` or `seconds`.
  - `MediaItemCodec` writes both, and reads a record without them.
  - `MusicPolicy`: what counts as music, what a track is called, where its
    cover comes from.
- `MessagePreview.of` names voice messages, songs and round videos. A
  `MessagePreviewForm` from `MessagePreviewPolicy` says how a chat list row
  or a reply shows them. `MessagePreview.viewOnce`.
- `MediaItemFixtures` in `testing.dart`: a voice, a song and a round video.

- `ChatSummary.rights` (`EncodedChatRights`, null unless the server tells
  them with the chat): what the user may do in the chat, in the host's own
  encoding, stored and compared as text; an encoder writes equal rights as
  equal text. `ChatSummary.saved`: the user's own saved chat, as the server
  marks it. Both are in the `SyncStore` contract.
- Message reactions (`src/reactions/`, ADR 061):
  - Model: `Reaction`, `ReactionCount`, `Reactor`, `MessageReactions`,
    `ReactionLimits`, `ReactionsMode`.
  - Policies: `EffectiveReactions.of` (the pending set over the server's
    picture), `ReactionTap.of` (what naming a reaction does),
    `ReactionChipOrder.of`, `ReactionStripOrder.of`.
  - The full picker's sources: `ReactionCollections` (the first sixteen, the
    rest, the packs; or one flat grid) and `ReactionSearch` (a host's search
    narrowed to what can be a reaction).
  - Codecs: `ReactionSetCodec` (the user's set), `MessageReactionsCodec`
    (the whole picture).
  - Seams `ReactionSet`, `ReactorsSource`, `UnreadReactionsSource`, each
    with a fake and a contract.
  - `ReactionRole.activate`: what a chosen reaction plays in its chip. A
    set's `still` is a frame of what its other roles play.
  - `SemanticKind.reaction`: the reactions' own recents list. **Breaking**
    for an exhaustive switch over `SemanticKind`.
- `ChatListPatch`: a `readInbox` no longer clears
  `ChatSummary.unreadReactions`: reactions are read by message, not by the
  read mark.
- `CachedMessage.reactions` and `withReactions`. A put or a write replaces
  the row whole, reactions included, so an adapter's rows carry them.
- `SyncUpdate.messageReactions`: applied to the row held, in the
  transaction that moves the state (`SyncApplication.reactions`); a message
  not held is ignored and the chat list does not move. An open chat hears
  the ids in `SyncChatChanges.reacted`, apart from edits. **Breaking** for
  an implementation of `MessageCache` or `SyncStore` (both contracts cover
  it) and for an exhaustive switch over `SyncUpdate`.

- `MessageNotifications.readHere`: a read on this device takes its notices at once (after the policy's read debounce), before the read comes back through the sync.

- `ChatEventCategory.chatList`: the chat list's archive pull and the
  archive row's state changes, as offsets and states.
- Chat filters (`src/sync/chat_filter.dart`): `ChatFilterId`,
  `ChatFilterKinds` (contacts, non-contacts, groups, channels, bots, as
  bits), `ChatFilter` (kinds, exclude muted / read / archived, always and
  never sets, its own pins; `includes` in a fixed rule order, `select` in
  its own order, the sets made canonical) and `ChatFilters` (the user's,
  in order; `put`, `remove`, `reorder`, `nextId`).
- `ChatSummary.contact` and `bot`: a direct chat's other user is a
  contact (the saved chat counts as one), a bot. Both are part of
  equality and `copyWith`.
- Account sync carries the filters: `SyncUpdate.filters` (the whole
  list), `SyncSource.filters()` (asked on a start without state and after
  too long, beside the first page), `SyncStore.readFilters()`,
  `SyncApplication.filters` and `SyncCommit.filters` (null: unchanged),
  `ChatList.filters`. **Breaking** for an implementation of `SyncSource`
  or `SyncStore`, and for an exhaustive switch over `SyncUpdate`.
  `FakeSyncSource.userFilters` / `filtersRequests`, `FakeSyncStore` and
  both contracts cover them.

- `MessageNotifications`: opening a chat no longer takes its shown notices; they go as its messages are read, so a chat opened above its new messages keeps them.

- Message notifications (`src/notifications/`, ADR 058): the device's
  notifications as a projection of the account's unread incoming messages.
  - Domain: `MessageNotice` (key chat + message id, `NoticeOrigin` sync or
    push, sender and chat pictures), `ChatNotices`, `NoticeBoard` (newest
    chat first, `diff`, `take`, `summary`), `NoticeSummary`, `NoticeAlert`
    (`none`, `system`, `inApp`, `banner`, `inChat`), `NoticeResponse`
    (`opened`, `replied`, `markedRead`, `swiped`), `PushWakeUp` (`message`,
    `read`, `deleted`).
  - Settings: `KindNotifySettings` (mute, preview), `AccountNotifySettings`
    (per chat kind, the server's), `InAppNotifySettings`, `BadgeSettings`,
    `NotificationSettings` (both parts).
  - Seams: `NotificationSink` (post, remove, removeAll, summarize, alert,
    setBadge, listen) and `PushRegistry` with `PushDevice` (install id,
    platform, token, 8-byte key id, 32-byte key).
  - The model `MessageNotifications`: follows `SyncEngine` commits (a
    catch-up's posts quietly), the visible chat, the lifecycle, the
    settings; dismissal on read (here or elsewhere), delete, mute, removal,
    a zero counter, a swipe; one alert per change; the badge; a repeated
    reply or mark-read within a second acts once.
  - `NotificationPolicy` presets `android` (= `standard`), `ios`,
    `desktop`, `web`; `NoticeText` and the host's `NoticeStrings`.
  - `NoticePayloadCodec`: the push data `{v, kid, p}`, AES-256-GCM per
    install (adds the `pointycastle` dependency), tested against the
    server's shared fixture; `UnknownNoticeVersion`.
  - `FakeNotificationSink`, `NotificationSinkContract`, `FakePushRegistry`,
    `EnglishNoticeStrings` in `testing.dart`.
- `SyncUpdate.notifySettings`: the account's notification settings changed.
  A new variant of the sealed `SyncUpdate`: an exhaustive `switch` over it
  outside this package no longer compiles until it names the variant.
- `ChatEventCategory.notifications` (ADR 050 amendment 2026-12-11).

- `ChatEventCategory.presence`: the device's own status heartbeat and send
  actions, kinds and counts only (ADR 050 amendment 2026-12-11).

- Presence (`src/presence/`): who is in a chat and what they are doing,
  never stored. `SendActionKind` (twelve kinds, an unknown wire kind reads
  as typing), `SendAction`, `ChatActivity`, `UserId`, `UserStatus` (online
  until, offline at, four privacy buckets), `PresenceSignal`, `ChatOnline`;
  the seam `PresenceSource` (`listen`, `statuses`, `chatOnline`,
  `setOnline`, `sendAction`) with `PresenceUnreachable`; the model
  `Presence` (actions alive per chat with their life, statuses with a timer
  at each online's end, online inferred for a hidden user after their
  message or action, group counts polled while watched, everything heard
  cleared on hide and on a resubscribe), `OwnPresence` (the heartbeat) and
  `SendActionThrottle` (one send per window per chat and kind; a cancel only
  for a sticker choice or a recording). `PresencePolicy` has one preset per
  platform: `android` (= `standard`), `ios`, `desktop`, `web`.
  `FakePresenceSource` and `PresenceSourceContract` in `testing.dart`.
- `ChatSummary.peer` (`UserId?`): a direct chat's other user. `copyWith`
  takes it, and it is part of equality: code comparing summaries built
  with and without a peer now sees them differ. `SyncStoreContract` checks
  a store keeps it.

- `MessagePreview.of` names the first file of an album of files
  (`fileName`), as of a single one. Before, a message of two or more files
  had no name and its row read "File".

- `MessagePreviewThumb.descriptor` (made by `MessagePreviewThumb.of`, and
  by `MessagePreview.of` from each item): what the thumb's item is, as its
  message describes it (form, size, the small preview it carries). A chat
  list row draws the thumb, and a host warms its picture, from the summary
  alone; before, content only its chat's messages described showed nothing
  in the row until that chat was opened. `MessagePreviewThumb(key)` still
  names a thumb by its key alone. Existing code comparing
  `MessagePreview.of` thumbs to `MessagePreviewThumb(key)` now sees them
  differ by the descriptor.
- `ContentDescriptorCodec`: the descriptor's stored form on its own, the
  one `MediaItemCodec` embeds (unchanged), for a record that keeps a
  descriptor outside a media item.

- `ChatSummary.copyWith`: the summary with some fields changed (a nullable
  one set through a function, so it can be set to null). `ChatListPatch`
  uses it.
- `ChatMute` (off, until a date, for a duration, `forever` as the largest
  32-bit Unix second) and `ChatDeletion` (`forMe`, `forEveryone`, `leave`):
  the values the chat list's commands carry, shared by the action log and
  the chat list's seam.

- **BREAKING**: `ChatTopMessage.preview` and the `preview` of
  `SyncUpdate.newMessage` / `editMessage` are a `MessagePreview` (what a
  row shows of a message: its kind, an album's count, its words as one line
  with their inline entities, up to three thumbs, a file's name, a sticker's
  emoji), not a line of text. Build one with `MessagePreview.of(body,
  media:, describe:)`, or `MessagePreview.text` for words alone; the words
  around the kind are the presentation's.
- `ContentDescriptor.emoji`: the emoji a sticker or custom emoji stands for,
  when its pack says; the media item codec carries it.

### Added

- `TransportLink` and `LinkProbePolicy`: a link of the `ConnectionMonitor`
  read from its transport's own evidence. The owner reports each request
  `answered` (any answer, an error status included) or `unanswered` (a
  timeout, a socket or lookup that failed); one unanswered request takes the
  link down, so the status reads connecting while the device still reports a
  network (a captive portal, mobile data run out). While down it runs the
  owner's probe after 1 s, doubling to 16 s; the network going stops it, the
  network coming back takes the link down and probes at once. Before, a
  link was only as good as its feeder's guess, and the demo's followed the
  device's network.
- `ConnectionMonitor.network`: the device's network as last fed.
- `ChatEventCategory.startup`: a host's start, the work it began behind the
  first frame and that work's failures. Code that lists every category sees
  one more.

- Account sync's engine and chat list. `SyncEngine` applies the account's
  live batches by the cursor (fits, duplicate, or held past a gap for 1 s),
  asks for the difference one at a time on launch (with the launch count
  cutoff), the foreground after a pause (mobile only), a reconnect, a push
  and a gap wait that ended, applies slices, and on too long reloads the
  chat list's first page, keeps every row, tells open chats and runs each
  cached chat's `MessageCatchUp`. Its sealed `SyncPhase` holds a
  `ConnectionMonitor` catch-up while it catches up; failures retry with a
  doubling wait. Every write goes through `SyncStore.apply`; followers hear
  committed writes (`SyncCommit`, `SyncChatChanges`, `SyncEcho`). A chat an
  update names that the list lacks is fetched by `chatsById`. `SyncPolicy`
  presets `mobile`, `desktop` and `web`; `SyncOp` diagnostics (cursors and
  counts only). `ChatList` is the headless chat list over it (cached first,
  paged, per folder) and `ChatListPatch` the rule per update kind.
- `SyncSource.difference` takes an optional `limit`: more updates than it
  answer too long (the first difference after a launch). An implementation
  of the seam adds the parameter; `FakeSyncSource` honours it and records
  each request's limit, state requests, page tokens and ids asked, and
  `SyncSourceContract` checks it.

- Account sync's domain and seams (`src/sync/`). `SyncState` is the device's
  place in the account's update log; `UpdateBatch` is a batch of the log, and
  `placeAfter(local)` says whether it fits the cursor, is a duplicate or is
  past a gap. `SyncUpdate` (sealed: new, edited and deleted messages, read
  inbox and outbox, a chat's summary, chat removed, pinned order, draft, a
  chat's own log too long, unknown) and `Difference` (empty, complete,
  slice, too long). `ChatSummary` with its `ChatTopMessage`, `ChatDraft`,
  `ChatKind`, `ChatFolder` and `ChatOrder` (pinned by rank, then newest
  date, then chat id). The seams: `SyncSource` (state, difference, chat list
  pages and summaries by id, the live feed; `SyncUnreachable`) and
  `SyncStore` (the account cache: state, chat list and the `MessageCache`,
  written by one `SyncApplication` in one transaction, dropped by `reset`).
  `FakeSyncSource`, `FakeSyncStore`, `SyncSourceContract` and
  `SyncStoreContract` in `testing.dart`. Nothing existing changes; the
  engine that drives them comes next.

- The catch-up after a reconnect: `MessageCatchUp` asks a
  `MessageChangesSource` what changed in each cached chat since its cursor
  (`MessageChanges.since` with ordered `MessageChange.upsert` / `delete`,
  or `MessageChanges.tooFar`), writes each message's last change to the
  `MessageCache`, then the new cursor, and answers a `CatchUpOutcome` per
  chat (applied, up to date, too far, unreachable, failed). Runs one at a
  time; an open chat `follow`s its own. Emits
  `MessageCatchUpOp.caughtUp` (category `navigation`, ids and counts).
- `MessageCache.readCursor` / `writeCursor` (a chat's opaque catch-up
  cursor, kept apart from its bounds) and `readChats`; `clearChat` and
  `clear` drop cursors too. Every `MessageCache` implementation must add
  them; `FakeMessageCache` and `MessageCacheContract` cover them.

- `MediaItemCodec`: a media item to a JSON-ready map and back, with every
  fact its cells draw from before a byte loads (id, kind, spoiler, the
  descriptor's key, kinds, size, byte size, duration, thumbnail, the small
  preview as base64 or an outline, names, pack, MIME type). Defaults are
  left out; an unknown kind or form reads leniently as the model does;
  anything else unexpected throws a `FormatException` naming the field. A
  host that stores messages (the message cache's body) embeds it in its own
  versioned record.

- The `MessageCache` seam: the device's copy of the chats' messages by chat
  (`CachedChatId`) and message id (`CachedMessage`: the query fields and an
  opaque, host-versioned body), with complete spans (`CachedSpan.complete`:
  written whole from the server; every other id is a hole), tombstones for
  deletes, the chat's known span (`CachedChatBounds`), and `clearChat` /
  `clear`. `write` stores a span, tombstones what it left out and marks it
  complete in one step. `FakeMessageCache` and `MessageCacheContract` in
  `testing.dart`.

- The connection status: `ConnectionStatus` (waiting for network,
  connecting, updating, online, by the table of `ConnectionStatus.of` over
  the device's network, the links and the catch-ups), `ConnectionMonitor`
  (fed by the host: `networkChanged`, `openLink` for each connection the
  app uses, `beginCatchUp` for a source catching up after a reconnect) and
  `ShownConnectionStatus`, the status a header shows through the
  platform's `ConnectionGrace` (`mobile` 0.3 s; `desktop` 1 s, nothing in
  the first 3 s and no updating; `web` 0.4 s, nothing in the first 2 s).
  A drop shorter than the grace is never shown; online shows at once.

- `ChatEventCategory.presentation`: the panel's presentation (the kind a
  show chose, the height the keyboard-replacement panel opens at and its
  source, keyboard readings refused;
  [ADR 050](../../docs/adr/050-diagnostics-events.md) amendment). A host
  that switches over the categories handles one more.

- `ChatEventCategory.attach`: the attach sheet's way to a send (captures
  stored, selected and let go, Send, the sheet's close, each item's source
  read at preparation;
  [ADR 050](../../docs/adr/050-diagnostics-events.md) amendment). A host
  that switches over the categories handles one more.

- `ChatEventCategory.navigation`: the chat viewport's chunk fetches and
  evictions, placeholder rows on screen, navigations and the scrollbar grab
  ([ADR 050](../../docs/adr/050-diagnostics-events.md) amendment). A host
  that switches over the categories handles one more.

- `MediaItemKind.isPicture` (a photo, video or animation: drawn as a box,
  paged together in a viewer) and `MediaItemKind.plays` (a video or an
  animation).

- Link preview resolver seam ([ADR 023](../../docs/adr/023-data-layering-and-persistence.md)
  amendment): `LinkPreviewResolver.resolve(List<Uri>)` returns a
  `LinkPreviewRequest`, a `ValueListenable<LinkPreviewState>` that starts
  `pending` and moves once to `loaded(page)` or `none` (a failed lookup is
  `none`), with an idempotent `cancel()` after which it notifies no more.
  `LinkPreviewCompleter` keeps those rules for an implementation.
  `testing.dart` adds `FakeLinkPreviewResolver` and
  `LinkPreviewResolverContract`.
- Link preview model and wire ([ADR 034](../../docs/adr/034-rich-text-wire-and-persistence.md)
  amendment): `LinkPreview`, the page (an opaque `type`, a `RichText`
  description, `photo` and `media` descriptors, a nullable `hasLargeMedia`
  hint); `LinkPreviewOptions` with `LinkPreviewMedia` (`auto`, `small`,
  `large`; an unknown value reads as `auto`) and `removed`; and
  `LinkPreviewWire` with `MessageLinkPreview`, the codec of a message's
  `linkPreview` and `invertMedia` fields over a host map. The envelope stays
  the host's; `invertMedia` is written only when true; a message without
  `linkPreview` has no preview. A tolerated value is reported as
  `linkPreview` / `codecTolerated` (`LinkPreviewOp`), with the field and the
  kind of problem, never the value.
- Media items ([ADR 047](../../docs/adr/047-message-media.md)): `MediaItem`
  (id, descriptor, kind, per-item spoiler; the kind defaults from the
  descriptor and the host's kind wins), `MediaItemId` (host-issued, or
  `linkPreviewOf(messageId, slot:)` with `LinkPreviewMediaSlot`; a lossless
  string form read by `parse` / `tryParse`) and `MediaItemKind` (`photo`,
  `video`, `animation`, `file`, `custom(tag)`; a stable `value`, unknown
  values decode as `custom`, `fromDescriptor` maps media form and MIME type).
- Diagnostics events ([ADR 050](../../docs/adr/050-diagnostics-events.md)):
  `ChatDiagnostics`, the process-wide policy chat packages report through
  (`ChatDiagnostics.current`, `silent` by default, `developer`, `onEvent`
  with an optional minimum level; `emit` builds fields only when the level
  is enabled, and a throwing sink is swallowed); `ChatEvent` with
  `ChatEventLevel`, the closed `ChatEventCategory`, `ChatCorrelation` and
  fields held to numbers, booleans, enum values and strings of at most 64
  characters; `DiagnosticOp`, the contract each package's own operation
  enum implements. `testing.dart` adds `RecordingDiagnostics` (with
  `install`, which restores the previous policy after the test) and the
  `isChatEvent` matcher.
- `ChatEvent.clip`: a host string (a tag, a panel id, a type name) cut to
  the 64 characters a field holds, so an event never fails its assert on
  it. A throwing sink is now written to the `dart:developer` log
  (`chat.diagnostics`) in debug builds; release builds still drop it.
- `ChatEventCategory.diagnostics`: the host's diagnostics pipeline itself
  (its journal opening, restoring, exporting, a store that failed).
- `MediaForm.vectorImage` (`vector_image`): a resolution-independent still,
  such as an SVG document.
- `ContentDescriptor.byteSize`, `duration`, `streamable` and `preview`; the
  sealed `ContentPreview` (`raster` bytes, compared by content, or an
  `outline` path in a view box). A data source expands any wire form before
  it builds the descriptor.
- `EntityKind.heading` (level 1 to 6, one line, `#` marks in markdown) and
  `EntityKind.rawBlock` (whole lines kept as read: a thematic break, a GFM
  table). `RichTextMarkdown` reads and writes both; a table or a rule read from
  markdown is written back byte for byte.
- Packs and the content library ([ADR 044](../../docs/adr/044-content-library-packs-and-preview.md)):
  `Pack`, `PackId`, `PackKind`; `ContentDescriptor.pack`, the pack a content
  belongs to; the `PackSource` seam with `CachingPackSource` (memory tier and
  merged lookups over a host fetch); the `ContentLibrary` seam (recent
  stickers, favourite stickers, saved GIFs, installed and archived packs)
  with `LibraryEdit`, an undo window and ordered commits; the `LibraryStorage`
  seam with `KeyValueLibraryStorage`; `StoredContentLibrary.load`. Fakes and
  contract suites for the three seams in `testing.dart`.
- `RichTextMarkdown.codec`: `encode` and `decode` as a `dart:convert` `Codec`,
  so a host can `fuse(utf8)` a body into bytes or `inverted` it. The static
  functions stay.
- `TypedMarkdown.apply`: the markers a user typed become entities at send,
  with the chat-client rules: `` `code` ``, a triple-backtick code block
  (with a language first line), `**bold**`, `__italic__`, `~~strike~~` and
  `||spoiler||`. A pair that touches code, a code block, a link or an atom
  stays text. Call it before `EntityDetection.apply`.

### Fixed

- `TypedMarkdown`: a run of four or more backticks is not a code fence (it
  used to convert into a block with a stray backtick); `RichTextMarkdown`
  round trips what it made, pinned by a test.
- `RichTextMarkdown.decode` threw on `[`a`](u)`, a link whose label holds code:
  a `RichText` never lets the two overlap, and the decode contract is that it
  never throws. The link is kept and the label's code reads as text; one such
  message failed a whole fetched range.

### Changed

- Source-breaking: the contract suites in `testing.dart` are statics on a type
  per seam: `runKeyValueStoreContract(...)` is now
  `KeyValueStoreContract.run(...)`, and likewise `RecentsStoreContract`,
  `PreferenceStoreContract`, `CollectionSourceContract`,
  `SearchSourceContract`, `KeywordSourceContract`, `GlyphSupportContract` and
  `ContentResolverContract`.

### Added

- `EntityKind.isTextStyle`: whether a kind is a style that wraps text and
  holds other entities beside it (every `EntityStyle` but code and quote).
- `EntityDetection.apply(RichText, DetectionPolicy)` and
  `EntityDetection.strip`: bare URLs (`https://a.b/c`, `a.com`, `www.a.com`),
  emails (a `mailto:` link), `@name` (`EntityKind.username`) and `#tag`
  (`EntityKind.hashtag`) become entities with the chat-client rules, never
  inside code, a code block, a link, a mention, a username, a hashtag or inline
  content. At most `EntityDetection.maxMatches` (100) per text; a text over
  `EntityDetection.maxLength` (20 480) is returned unchanged. A scheme-less
  host must end in a TLD from the shipped IANA list
  (`tool/generate_tlds.dart` regenerates it) or in punycode. `strip` is the
  edit-load inverse. `DetectionPolicy({urls, usernames, hashtags, schemes})`
  replaces the root package's `ChatLinkifyPolicy`; `DetectionPolicy.urlsOnly`
  is the web-URL-only policy.

- `EmojiOnlyText.of(RichText)` returns the `EmojiOnly` items (`EmojiOnlyItem`:
  a unicode or document `ContentKey` and the line breaks before it) of a text
  that is nothing but emoji, spaces, tabs and line breaks, with inline content
  of a document key as the only entity; null for any other text. It follows
  the chat-client emoji parse with no count cap.

- `RichClipboard.attach(RichClipboardField)`: takes over the clipboard
  commands a platform performs itself for a focused text field (a browser's
  copy, cut and paste keys and menu), so they keep the rich form.
  `FakeRichClipboard.performCopy({cut})` and `performPaste()` stand in for
  them. Source-breaking for `RichClipboard` implementers.

- `PastedMedia` (`.bytes` with a MIME type and name, `.file` with a path)
  and `RichClipboard.readWithMedia()`: the clipboard's text and the images
  and files it holds as `ClipboardContents`, in one read, so a platform that
  asks before a paste asks once. Files a file manager copied come without
  text. `FakeRichClipboard.putMedia(media, text:)` and the contract's
  `putImage` harness hook; the contract takes an image as data or as a saved
  file. Source-breaking for `RichClipboard` implementers.
- Building a `RichText` takes time linear in its size: a text style's split
  at line breaks looked through the rest of the text, and its trim through
  every code and atomic entity, per entity.
- `EntityKind.codeBlock({language})` (ADR 033): whole lines of code with an
  optional language (letters, digits and `+ # . _ -`). It holds no other
  entity and overlaps no quote. Markdown writes it as a backtick fence with
  the language as the info string and reads fences back; JSON uses
  `kind: codeBlock` with `language`. Source-breaking for exhaustive switches
  over `EntityKind`.
- `RichClipboard`, the seam to the system clipboard for text that keeps its
  entities: `write(RichText)` puts its plain text and a rich form on the
  clipboard, `read()` answers a `ClipboardText` (the plain text, plus the
  `RichText` when the clipboard held a rich form). `FakeRichClipboard` and
  `RichClipboardContract.run` are in `testing.dart`. See ADR 032.
- `MediaForm.animatedImage` (`animated_image`): frames in an image format
  (animated WebP, GIF, APNG), decoded by image codecs. `MediaForm.video` is
  now video-coded media only: decoders are registered per form, and with one
  form for both, an animated-image decoder and a video decoder could not be
  registered side by side.
- `RichText.splitsSurrogatePair(text, index)`: whether an offset falls inside
  a surrogate pair, where no entity and no edit range may start or end, so an
  editor can move an edge off it before calling `replaceRange`.
- Source-breaking for implementers: `PreferenceStore.defaultVariant` and
  `setDefaultVariant(EmojiModifiers)`, a tone for every emoji that forgets the
  choices made per emoji; `KeyValuePreferenceStore` persists it as tone names,
  `FakePreferenceStore` and the contract cover it.
- `DeferredRecentsStore`: a `RecentsStore` view that shows the recents of
  another as of its last `commit()`, so a panel that lists them does not
  reorder under the finger picking from it. Picks go to the real store at once;
  a clear commits at once.

### Changed

- `PreferenceStore.preferredVariant` documents that choosing the base is stored
  as the base itself; no new member and no record change (the reference store
  already round-trips it), so existing data reads as before: a user who chose
  the base earlier is simply a user who has not chosen.
- Change notification is `package:listen` (`listen: ^1.0.1`), not a type of
  this package. The seams expose `Listenable` (`changes`) and
  `ValueListenable` (`collections`, `results`); the reference stores and the
  fakes are `ChangeNotifier`s, and `FakeCollectionSource` / `FakeSearchSource`
  hold a `ValueNotifier`. `Observable`, `ValueObservable`, `EventObservable`,
  `ObservableNotifier`, `ObservableValue`, `EventNotifier`, `FakeObservable`
  and `runObservableContract` are removed; the owners' `dispose` stays
  idempotent. What changes for hosts: a listener added twice runs twice, an
  owner no longer ignores `addListener` or a signal after `dispose` (they assert
  in debug builds), a throwing listener goes to the static `Listenable.onError`,
  whose default rethrows, and `batch` is gone (assign the final value once).
  Typed events are a broadcast `Stream` in the packages that publish them.

### Added

- `RecentsStore.remove(key, {kind})`: forgets one key under one kind, its count
  with it, and signals once (nothing when it was not listed). In the contract
  suite, the reference store, the ledger and the fake. Source-breaking for an
  implementer of `RecentsStore`.
  `DeferredRecentsStore.remove` forgets in the real store and takes the key out
  of what the view shows at once, leaving every other waiting pick for the next
  `commit` (a pick of the same key not yet shown is forgotten with it).
- Pure-Dart value types for catalog content: `ContentKey` (`unicode`,
  `document`, `external`, with a stable string encoding), `ContentDescriptor`,
  `SemanticKind`, `MediaForm`, `Collection`, `CollectionId`,
  `CollectionContents`, `CollectionItem`, `PageToken`, `EmojiEntry` with
  `EmojiModifiers` and `InlineContentRef`.
- `RichText` and `Entity`: plain text plus UTF-16 spans (styles, link, mention,
  inline content), always canonical, with `insert`, `delete`, `replaceRange`
  and `slice`, and JSON in and out. `package:content_model/markdown.dart` adds
  `RichTextMarkdown` to read and write the markdown the viewport's markdown
  library understands.
- The seams packages reach data through: `CollectionSource`, `SearchSource`,
  `RecentsStore`, `PreferenceStore`, `KeywordSource` with `KeywordPack`,
  `GlyphSupport`, `KeyValueStore` with `StoredValue`, and `ContentResolver`.
- `KeyValueRecentsStore` and `KeyValuePreferenceStore`, the reference stores
  over a `KeyValueStore`, created only by their async `load`.
- `package:content_model/testing.dart`: a fake and a contract suite for every
  seam (`runKeyValueStoreContract`, ...). It depends on
  `package:test`; production code never imports it.
