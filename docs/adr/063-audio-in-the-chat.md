# ADR 063: Audio in the chat

A message can carry a voice message, an audio file or a round video. The
headless parts (the sound arbiter, engines, the shared player and its queue,
the recorders and the record session, the codec, the sample player) are
mpx's and never say "message"; this repo holds the chat's side, in the
packages that already own each concern and with no new package. The
**media item** gains three kinds and one typed **audio details** value;
"listened" is a message flag, **content opened**, carried by sync;
transcription is a seam of its own outside the message. Rows read playback
through one narrow **item playback** seam in the media scope, so
`message_media` takes no player. The **record control** is chat UI in the
composer's existing panel slot, driven by one new raw pointer action. Short
feedback goes through one door of named **moments** in `chrome_foundation`,
which a host binds to its cue layer.

**Status**: Proposed (2026-12-26, audio; decided with the maintainer in the
audio map, 2026-12-25; nothing is built or measured)  
**Date**: 2026-12-26  
**Amends**: [ADR 013](013-viewport-owns-markdown-text-selection.md) (a second
text body per message),
[ADR 015](015-per-body-scope-owns-continuous-text-gestures.md) (a body part's
horizontal drag), [ADR 020](020-package-topology.md) (where each piece
lands, no new edge), [ADR 026](026-composer-model.md) (a raw pointer
action), [ADR 047](047-message-media.md) (rows that play),
[ADR 048](048-outgoing-messages.md) (a recording's send path),
[ADR 051](051-local-message-cache.md) (the content opened column),
[ADR 053](053-account-sync.md) (the content opened update),
[ADR 058](058-message-notifications.md) (the sound choice)  
**Amended by**: [ADR 065](065-speech-in-the-chat.md) (transcription on the
device)  
**Relates to**: [ADR 049](049-chat-capabilities.md) (entry and denials),
[ADR 055](055-chat-list-engine.md) (`MessagePreview`),
[ADR 057](057-presence.md) (the send action while recording),
[ADR 030](030-testing-policy.md) (fakes and contracts),
[ADR 064](064-header-panel-stack-and-floating-media-host.md) (the header panel stack and the floating media host),
mpx ADR 0015 (the sound arbiter), 0016 (audio playback), 0017 (voice
recording), 0018 (cues and haptics)

Notes: the reference survey per platform, the feature table (277 behaviours
with a decision each, 58 policy values V-01 to V-58, the bug list B-nn) and
the decision tickets are in `.scratch/audio/` (`table.md`, `research/`,
`decisions/`). Every number and per-platform behaviour is the table's; this
ADR fixes the structure they plug into.

## Context

The chat drew no audio. Its edges were ready (capabilities for voice and
round, presence send actions, the `voice`, `roundVideo` and `music` preview
kinds, the notice alert) and its middle was empty: no kinds, no rows, no
record control, no listened state. The four reference clients agree on the
shape (a voice row with a waveform, a file row for music, a round video
that grows when it plays with sound, one player that outlives the chat) and
disagree on almost every value. The rule taken: each platform is its own
reference, every disagreement is a policy value whose default is that
platform's reference and which a host may override; the web is not lifted
to the phones' feature set and is not the desktop.

## Decided

### Scope

| Area | Decision |
| ---- | -------- |
| Default rule | Every behaviour is in as the reference does it on that platform. The disagreements are policy values (V-01 to V-58), pure Dart presets beside the session or row each governs, replaceable by the host. |
| Left out, each behind a host seam | Who may transcribe and the trial and upsell chrome, transcript rating and translation; the recogniser itself; paid, scheduled and silent sends and slow mode inside the recorder; the music listen report; profile saved music; cover lookup at an outside service; server emoji sounds; keyboard and picker ticks; calls; stories; the system's push sound; noise suppression; the desktop's message summaries; the mention-read rule. |
| Kept in | Round video recording under the same control and state machine as voice; custom notification sounds over a host's list; the one-platform extras (cast and the car browse tree, hold on a round to scan, the volume-key start, per-chat notification volume, system tones in the picker). |
| Bugs and guards | The reference's accidents are fixed and each is a recorded deliberate difference; its guards and device rules are copied. A file we write is clean; a file another client wrote with a bug in it is read and drawn as it came. |
| Deliberate deviation | Recording on the desktop pauses the app's own playback and resumes it after (the reference pauses nothing); a policy value a host can set back (V-03). |
| Dictation and transcript highlight | In as states of the record session and the row, the Android reference as the default and off by policy elsewhere. The recogniser, streaming and file, is one host seam; without it the gesture and the buttons are not shown. On-device recognition is not built. |

### Content (`content_model`)

| Area | Decision |
| ---- | -------- |
| Kinds | `MediaItemKind` gains `voice`, `audio` and `round`. `plays` is true for the three. An `audio` item still lays out as a file row and groups with other audio. |
| Audio details | One optional sealed value on `MediaItem`. `voice`: the waveform. `audio`: title, performer, cover (a `ContentKey`, absent when the file has none). `round`: none. A voice with a performer cannot be built. `ContentDescriptor` stays general (bytes, duration, MIME type, file name, thumbnail, preview). |
| Codec | The details are a branch of their own; records written before read without them. A `voice` or `round` item without details still draws (a flat waveform). |
| Waveform | A small value type. The wire form is the reference's (5-bit peaks packed, 63 bytes for 100 peaks), kept as received. Decoding gives peaks in 0 to 31, tolerant of any length and of files other clients wrote badly. Resampling to a row's bar count is the skin's. |
| Content opened | A message flag (the reference's inverse, "content unread"). The row's listened dot, a queue's "unlistened only" rule and a view-once item's "already played" read this one flag; the sender sees it on their own message. |
| Its update | The update log gains one update, content opened for a list of message ids, applied to the account cache in the same transaction as the rest ([ADR 053](053-account-sync.md) amendment). The account cache's table gains the column (a migration step); the cached message gains the field ([ADR 051](051-local-message-cache.md) amendment). |
| Its report | Playing an item locally sets the flag at once and reports through a seam the host sends in batches and retries offline. |
| View once | A field of the media item beside `spoiler`: a lifetime (none, once, or seconds), set by a recorded take and by the wire. A consumed one keeps its row and loses its content, by the host's re-mapping after content opened: `MessageRowForm` (`chat_ui`) says what the row is then, a service line in place of the bubble, for the one who got it and the one who sent it alike. |
| Transcription | A seam of its own: "transcribe this item" gives a watchable state per item key: none, pending, partial text, done, failed with a typed reason (the host's access rules map to reasons). The host backs it with its recogniser and decides what to keep on disk. The cache and sync do not change for it. The same seam later carries the live transcript of a recording. |
| Not content | Playback position, speed and the queue: the shared player's, behind its store seam (mpx ADR 0016). A row finds its slot state by the media item's id. |
| Previews | No new kinds. `MessagePreviewKind` already has `voice`, `roundVideo` and `music`; music's text is "performer – title", falling back to the file name. A notice and a reply header read the same preview. |
| What the wire must give for a row to draw without the file | Kind, duration, bytes, MIME type; the waveform for a voice; title and performer (or a file name) for audio; a thumbnail for round; content opened; view once. The cover is optional and loads like any thumbnail. |
| A recorded take | Maps to a media item by the same types (its waveform is already in wire form), so the provisional row draws as the sent one will. |

`content_assets` maps `voice` and `audio` to mpx's audio media kind and
`round` to video.

### Rows (`message_media`)

Three rows in one family, beside the box and the file row: a voice row with
a geometry of its own, the audio form of the file row, and the round box's
playing state. They read the item playback seam, never the player. The
transcript is a second text body of the message under the viewport's text
selection. Geometry, hits, the waveform's seek and the round's picture
hand-over are the [ADR 047](047-message-media.md) amendment's; the second
text body is the [ADR 013](013-viewport-owns-markdown-text-selection.md)
amendment's; the waveform's drag is the
[ADR 015](015-per-body-scope-owns-continuous-text-gestures.md) amendment's.

| Area | Decision |
| ---- | -------- |
| Listened | The dot reads content opened. When it clears (on the tap, at the first "playing", on the server's echo) is the row policy's (V-24). |
| View once | Never plays in the row: a tap opens its own surface in `chat_ui` by policy, or shows the platform's "cannot play here" form (V-43). |
| Refusal | A play the arbiter refuses (a call, a recording) goes to the denial feedback on the top surface with the typed reason; the row stays idle. |
| Provisional | A recorded take draws with the same rows; the control shows upload progress and cancel, then failed and retry, by the outbox's status as for any media. |
| Transcription access | "On by default without a paid plan" and "falls back to the server for a paying account" are both the host's access rules behind the transcription seam's reasons; nothing in a row depends on them. |

### The record control (`chat_ui`)

| Area | Decision |
| ---- | -------- |
| Home | `chat_ui`, over the record session's contract in `mpx_core` (an edge it already has); no edge to `mpx_capture`. A host that records adds `mpx_capture` and gives its session to the control as the contract's type; a host that gives none has no record control. It draws the circle, the lock, the timer, slide to cancel, the preview with trim and the round preview from the record session's phase and the gesture policy's progress (mpx ADR 0017). |
| The composer | Knows no recording: its only mpx dependency stays `mpx_core`, for its inline content. It gains one general thing ([ADR 026](026-composer-model.md) amendment): an action that gives its raw pointer events instead of one tap. No new slot: the control fills the existing panel slot, whose resolver already names recording and recorded preview. The host puts the control in. A host without recording links no camera or microphone code, whether it takes the composer alone or all of `chat_ui`. |
| Entry | Asked of `chat_capabilities` (voice or round denied, slow mode; `chat_ui` has the edge) before the session; a denial goes to the usual feedback hook. |
| Owner key | The chat gives its own key to the app-wide session. The chat keeps a paused take beside its text draft; on return the session lifts it back into the preview. |
| Presence | While recording the chat sends the presence action for the kind at the policy's cadence (V-18). |
| Send | Hands the take to `chat_outbox` as one job ([ADR 048](048-outgoing-messages.md) amendment), through a host-fed callback: `chat_ui` has no edge to `chat_outbox`. |
| Cues | The record session emits its own cue events; the control maps them to the cue door's moments. A raised start is `recordStarted`: its tone is the session's own start sound, before the microphone opens. |
| Headless | `ChatRecordController`, one per open chat, over the one session. The session is made before any chat, so its rules and its sender are the app's `ChatRecordDesk`, which asks the chat on screen under the owner key. An intent never reaches another chat's recording, and only the owner's control plays a cue. |
| Looks by window | The skin holds a style for touch and mouse, wide and narrow (`ChatRecordForms`) and picks by the live classes, as the gesture policy does. The web's four are its own, never the desktop's. |
| Keys | The gesture policy says which keys a platform has and what each does; `ChatRecordKeys` around the chat's page binds them (`ChatRecordKeyMap`, a host's to change). A recording takes the focus; a text field that is typed in keeps its keys. |
| The keyboard and the text's focus | A policy value (`ChatRecordPolicy.focus`), the reference as each platform's default, carried out by the headless `ChatRecordFocus`. Android and iOS: a keyboard that is up stays up and one that is down stays down; on Android the caret is in the text afterwards. Desktop: the focus leaves the text once it records and is always in it afterwards. Web: the text lets go as the recording is asked for; nothing comes back after a finger's press, and the text has the focus after a mouse's, where the reference waits for the first key. What is typed meanwhile is dropped. The composer keeps its field in the tree for it (`ComposerSpec.keepsField`). |
| A press beside a recording | Asks whether to throw it away, on the web only (`ChatRecordPolicy.asksOnPressOutside`, V-10): `ChatRecordOutside` around the page takes it by its pointer events, so nothing under it is pressed. A mouse asks as it goes down, a finger as it taps: a scroll and the wheel go to the chat, as in a browser. Not while a finger holds the recording, nor for dictation. |
| The words of a recording | Shown by the skin in one field over the row, for a locked recording that is written down and for a dictation (`RecordTranscript.of` is the table). A dictation's words land in the composer's own field only at its end, by the session's `RecordTextSink`. The field keeps its width beside the pill while the take waits. No rewriting, language or style of the text. |
| A raise to the ear | mpx's detector and arbiter move the sound; what a raise starts is `chat_ui`'s (`ChatRaisePolicy`, `ChatRaiseCoordinator`), one per open chat, heard only while the chat is in front. Android has two switches (listen on, speak off, and a raise starts something only with both), iOS one. A chat that denies voices records none by a raise, on iOS too, where the reference asks only for its text panel. |
| A volume key | Starts the round video on screen (`ChatVolumeKeyStart` over the media state's start candidates), never a voice, nor anything over a recording. |
| A round video's camera (2026-12-27) | The skin tells the session: change, light, and two fingers' scale (`RecordRoundSpec.zoomArea`: both on the circle on Android, anywhere over the composer on iOS, nowhere on the desktop and the web). How near a scale brings the camera, and how it goes back, is the recorder's policy. The front camera's light is the screen: the skin draws the glow (`RecordLightSpec`) and tells the host when it is on (`onScreenLight`), who alone may touch the screen's brightness. |
| The picture of a sent round (2026-12-27) | The recorder gives the first picture with the take; the host decodes it before the row goes in. The flying circle shows the camera's last frame, the row's own picture comes over it in 250 ms and stays there until the circle is gone. |
| Slow mode | Holds the start on the desktop and the web; on the phones it holds the send, which stops in the preview. |
| Denied kind | With the other kind allowed a tap switches to it on every platform; with none allowed a press is denied. |

### Player surfaces (`chat_ui`)

| Area | Decision |
| ---- | -------- |
| Binding | An adapter in `chat_ui` binds the item playback seam to the shared player; a host may bind its own. A second adapter in `chat_ui` is the player's queue source over the root package's history source (and over shared media or search results). The root package cannot hold either: it has no edge to `mpx_player`. The chat also fills the listened sink (to the content opened report) and the speed and position store. |
| Bar and float | The player bar is a row in a screen's header panel stack; the round's float sits in the floating media host ([ADR 064](064-header-panel-stack-and-floating-media-host.md)). |
| A take in the bar | Where the record session's skin policy has it (`previewInBar`, the desktop's preset), the bar shows a take from its first play until it is sent, thrown away or recorded on. The take keeps its own small player: `RecordPreviewSlot` gives the bar the session's phase in the form of a slot, in front of the player's two. It has play and pause, the line and the close, which pauses it. |
| Full player for music | Follows each platform's reference: a sheet on the phones (`ChromeSheetRoute`), a playlist panel under the bar on the desktop, none on the web at any width. For a host that is not the web preset the live width and input class chooses between the sheet and the panel. One headless controller under all forms: the queue list with paging and local search, order, repeat, speed, seek with buffered ranges, and the actions forward, share, save, show in chat, each gated by `chat_capabilities`. Cast stays a host seam the sheet shows when present. |
| The desktop's panel | An `OverlayEntry` of its own, an exception to the rule that a surface opens through the chrome's: it comes under a resting pointer and goes as the pointer leaves it and the bar, takes no focus and no back, and lets every press beside it through. A menu, a box and a sheet each take the page under them. It has the chrome's text root. A second surface of this kind makes it a surface of `chrome_foundation`. |
| View-once surface | Its own route in `chat_ui` (a chrome box layer) with its own small player, outside the slots and the bar. `ViewOnceController` is the whole of it without a widget; `ViewOnceSurface` draws it. |
| Its sound | The surface files one claim, of a kind its policy names. Android: `videoSound` for both kinds, whose arbitration row is A-13 and V-04 word for word (a playing voice and music go on after it, a round stays paused); a `voiceMessage` claim would stop the voice. iOS and the desktop play it in the voice slot, so there it is the message's own kind (`voiceMessage`, `roundMessage`). The cost: raise to ear (V-20) covers voice and round claims only, so Android's surface does not move to the earpiece. |
| Its end | The player falls silent at once and keeps its last frame and its claim until the surface has left, so what made room comes back after it. An item that never sounded is not spent. `onSpent` tells the host once, for a message its policy counts (`ViewOncePolicy.counts`, a received one in every preset); the host maps it again without its content. |
| What the device knows | `ViewOnceDevice`, a seam with a default that knows nothing: the volume, a screenshot, a screen recording, keeping the screen awake and out of screenshots. |
| Its capture block | A policy value (`hidesFromScreenshots`), on for Android and the desktop, a host's to change; without a device seam nothing is blocked. Android and Windows and macOS can hide the window (`FLAG_SECURE`, display affinity, `sharingType`); Linux and the web cannot. iOS has no public call, so its preset leaves it off: it refuses to open while the screen is recorded and closes at a screenshot, or as a recording begins, in a chat with one person, which is after the fact. The example's host fills the seam (`ViewOnceDevice$Platform`); the window's flag is shared with protected chats and counted, so one never lifts the other's. |
| System surfaces | The now-playing publisher's (mpx ADR 0016). Nothing here draws them. They are the only control where no screen opted in to a bar. |

### The cue door (`chrome_foundation`)

| Area | Decision |
| ---- | -------- |
| Door | `ChromeHaptics` grows into the chat's one door for short feedback, `ChromeCues`. Package code names a **moment** ("message sent", "record locked", "row held", "speed step"), never a haptic kind or a file. |
| Table | One pure table, moment × platform, gives a haptic kind and a sound slot, either of which may be none. Its presets are the reference's per platform (V-45, V-47, the table's rows S); a host replaces a row or the table. |
| Sink | Replaceable. The default plays Flutter's system haptic and no sample; a host binds the sink to its cue layer (mpx ADR 0018). |
| One path | Every direct `HapticFeedback` and `Feedback.forLongPress` call in the chat packages moves to the door, so one host switch reaches all of them. |
| Guards | The door holds the reference's: the minimum gap between two "sent" sounds, no tick while recording where the platform says so. |
| Ticks | "Sent" is a moment raised by the outbox's confirmation, never an alert. `NoticeAlert.inChat` stays the notification model's output; the host's sink maps it to the door's "received in the open chat" moment, and an in-app alert to "notice arrived", whose sound and haptic each follow their own setting. The mapping is `chat_ui`'s (`ChatCues`, `ChatNoticeCueSink`), its rules a preset per platform (`ChatCuePolicy`): "sent" is heard only in the open chat and not for a silent message, except in a browser. A posted notification's sound is the system's, except in a browser. The switches stand in front of the sink (`ChatUiCues.gate`). Whether a recording silences a notice is the notification policy's rule, not the door's. |
| Samples | The host's. The door names sound slots; the host registers a file per slot when it binds the sink. An empty slot is silent and the moment's haptic still plays. No chat package carries audio assets or depends on the cue player's package. The example ships its own set, rendered by a script; no reference file is copied. |
| Switches | The host's: it gates the sink ("Sounds", "Haptics", the in-chat sound of [ADR 058](058-message-notifications.md)). |

### The door's moments

The door is `ChromeCues`; its table `ChromeCueTable`, its sink
`ChromeCueSink`. The full table, settled with the door (rows S and V-47 of the
feature table):

| Moment | Rows | Android | iOS | Desktop | Web |
| ------ | ---- | ------- | --- | ------- | --- |
| `messageSent` | S-01, A-23, V-45 | sound "sent", gap 100 ms, not while recording | sound "sent" | none | sound "sent", at 0.2, gap 300 ms |
| `messageReceived` | S-02, A-23, V-45 | sound "received", gap 500 ms, not while recording | sound "notice": no tick of its own there (N-02) | none | none |
| `noticeArrived` | N-01, N-07, V-48 | sound "notice", notification | sound "notice", notification | sound "notice" | sound "notice" at 0.5, notification |
| `recordStarted` | S-11 | medium | light | none | none |
| `recordRaised` | S-05 | none | sound "record start" | none | none |
| `recordSent` | S-12 | medium | selection | none | none |
| `recordStopped` | S-12, S-06 | medium | none | none | none |
| `recordCancelled` | S-12, S-06 | medium | none | none | none |
| `recordTooShort` | S-12 | medium | error | none | none |
| `recordLocked` | S-13, S-06 | medium | none | none | none |
| `recordKindSwitched` | S-14 | medium | medium | none | none |
| `recordRefused` | S-15 | medium | error | none | none |
| `recordCancelArmed` | S-16 | none | none | none | none |
| `recordPaused` | S-16, S-06 | none | none | none | none |
| `recordResumed` | S-16 | none | none | none | none |
| `recordPreviewDeleted` | S-16 | medium | none | none | none |
| `trimHandleGrabbed` | S-16 | medium | none | none | none |
| `roundSeamCrossed` | S-17 | medium | light | none | none |
| `chapterCrossed` | S-18 | selection | light | none | none |
| `scrubStepped` | S-18 | none | medium | none | none |
| `speedStepped` | S-19 | selection | none | none | none |
| `speedMarkReached` | S-19 | none | soft | none | none |
| `playbackToggled` | S-07, S-20 | none | none | none | none |
| `playbackEnded` | S-07 | none | none | none | none |
| `trackSkipped` | S-20 | none | none | none | none |
| `speedTapped` | S-20 | none | none | none | none |
| `waveformSeeked` | S-20 | none | none | none | none |
| `transcriptRefused` | S-21 | medium | medium | none | none |
| `transcriptTrialsEnded` | S-21 | error | medium | none | none |

The interface's moments replace a call each; the kinds are that call's. The
desktop has none (Flutter's desktop engines have no haptics, so today's calls
do nothing there). A browser has the column of the system it runs on.

| Moment | Android | iOS |
| ------ | ------- | --- |
| `rowHeld` | long press | medium |
| `rowLifted` | long press | medium |
| `reactionHeld` | long press | medium |
| `menuHeld` | long press | medium |
| `messageHeld` | long press | long press |
| `swipeArmed` | medium | medium |
| `pullArmed` | medium | medium |
| `peekOpened` | long press | medium |
| `peekSwapped` | selection | selection |
| `peekMenuShown` | long press | long press |
| `peekExpanded` | selection | selection |
| `reactionStripTurned` | selection | selection |
| `scrollbarGrabbed` | medium | medium |
| `scrollbarLabelChanged` | selection | selection |
| `textHeld` | long press | heavy, the system's click |
| `textHandleMoved` | selection | none |
| `draftOptionsOpened` | medium | medium |
| `tonePickerOpened` | long press | long press |
| `toneHovered` | selection | selection |
| `toneChosen` | medium | medium |
| `limitNudged` | selection | selection |
| `limitRefused` | heavy | heavy |

| Point | Settled as |
| ----- | ---------- |
| Open or closed | Moments and sound slots are open names (as icon ids are), so a host adds its own; haptic kinds are the closed eleven |
| Silent rows | A moment with no cue on any platform is still named, so a host can give it one without a change at the call |
| The gap | Per row, leading: a sound inside it is dropped and does not extend it; the haptic is not held. "Received" gets a real 500 ms gap (B-01) |
| Volume | On the row (the web's sent sound is 0.2, V-45) |
| Speed slider | Two moments: every step, and beside it a marked speed; each platform gives a cue to one |
| Packages that see no chrome | A hook each, with the old calls as its default. `viewport_scroll`: the scrollbar's `cues`, which `attach_sheet` points at the door. `composer_editable`: `ExtendedFieldCues`, which `chat_composer` points at it as a field mounts. The root package: `ChatViewportCues`; none of its dependents is always there, so the host joins it once with `ChatUiCues.bindViewport` |
| `ChromeHaptics` | Removed once every call named a moment |
| Platform | A preset per platform; with no table bound the door follows the platform it runs on |
| The system's click | A slot of its own, `systemClick`, the only one the default sink fills: a long press on an iOS input clicks today, and the click has no file |
| Kinds the framework lacks | The default sink plays soft as light and rigid as medium |
| Left to the sink | The ringer (S-04), and iOS haptics while the microphone records (issue 14 decides) |
| A sink that throws | Reported through `FlutterError`, never thrown at the gesture |

### Notification sounds

Placed in the [ADR 058](058-message-notifications.md) amendment, not here:
ADR 058 already holds the notification settings, the policy per platform,
the alert and the in-app banner's skin, so the sound choice, the group
limit, the arbiter's inputs, the tone catalog seam, the picker and "save
for notifications" sit beside them. This ADR only supplies the player's
side: the alert's sound goes to the host's cue binding.

### Tests

| Area | Decision |
| ---- | -------- |
| Seams | One seam, one fake in `testing.dart`, one contract suite. The host seams here (the queue source's chat side, the content opened report, the stores, the tone catalog, transcription) have a fake and a contract only. |
| Tables | One table test per policy, generated from or checked against its rows of the feature table, so a change to the table fails a test; policy values keep their V-ids in the test names. |
| Widgets | Rows, the bar, the float, the record control, the picker and the full player get geometry tests on their layout values, goldens through `useGoldenBaselines`, `expectChromeText` on every surface, a tap-burst test on every control with a guard, and semantics checks. No test plays real sound. |
| Devices | A checklist per milestone, with record and compare against the reference's recordings. Look and motion (the waveform's played tint, the level blob, the round's growth and flight, the bar, the record control) are ported from the reference's draw code with a device loop; no separate prototype. Windows and Linux are accepted by contract suites and marked "not heard" until a machine exists. |

## Why

- Headless behaviour in mpx and skin here lets a host take one part (cues
  only, a voice row only, the recorder only) without the rest, and lets
  another host use the player or the recorder without our chat.
- A typed details value keeps the descriptor general and makes "a voice
  with a performer" unrepresentable.
- One flag for "listened" serves the dot, the queue and view once, and
  rides the sync that already carries read state, so every device agrees.
- Transcription outside the message keeps the cache and the sync free of a
  host's recogniser and its access rules.
- A row that reads a seam can be tested with a fake and used with another
  player.
- A door of moments keeps every package free of haptic kinds and files, so
  one host switch reaches every call site.

## Rejected

| Alternative | Why not |
| ----------- | ------- |
| The record control in `chat_composer` | The composer would know recording and the record session, which only a recording host needs. Reversed while deciding (decision `11` amends `09`) |
| `chat_ui` depending on `mpx_capture` for the control (the handoff's R10) | Every host of `chat_ui` would link the camera and microphone plugin, recording or not. Corrected after the handoff (R19): the session's contract is pure Dart in `mpx_core`, the implementation stays in `mpx_capture`, and only a recording host has that edge |
| A new package for the chat's audio | Audio lands in the packages that own each concern; the headless parts are in mpx, so nothing here needs a "player" package |

The tickets record no other rejected alternative on the chat's side.

## Consequences

- `content_model` gains the three kinds, the audio details, the waveform
  value, content opened and its update, the report seam, the view-once
  lifetime, the transcription seam and (by the ADR 058 amendment) the tone
  catalog, each seam with a fake and a contract suite. It stays pure Dart.
- The account cache gains a column and a migration step; a failed step
  drops the group as [ADR 051](051-local-message-cache.md) says.
- `chat_ui` gains no edge (the ADR 020 amendment): the record control reads
  the record session's contract in `mpx_core` and the two adapters use
  `mpx_player`, both edges it already has.
- Every chat-side haptic call site changes to the door.
- A host wires more: the codec into the recorder and the player, the queue
  source, the content opened report, the stores, the transcription seam,
  the take store, the cue sink and its samples. A host that records adds
  `mpx_capture` and gives its session to the record control.
- Glossary: *audio details*, *waveform*, *content opened*, *view once*,
  *transcription*, *tone catalog* in the Content and Assets glossary; *item
  playback*, *row policy*, *record control* in the Chat Scroll glossary;
  *moment*, *sound slot*, *header panel stack*, *floating media host* in the
  Chat Chrome glossary. The entries land with this ADR.

## Unverified

Nothing was built or run; every cell of the feature table is from source.
Of its holes 25 need a device and 8 are unread, and the bar during chat list
search on Android, the float over the media viewer and during a call, and
an account switch are left to the device pass.

## Open

- The names of the two mpx packages.

Settled since:

- V-51 (who may transcribe) has no preset: it is the host's answer behind the
  seam (`Transcription.accessTo`: allowed, locked, hidden, too long), each
  refusal a typed failure. `TranscriptionPolicy`, beside the seam in
  `content_model`, holds what a platform decides: which messages have the
  button, what each answer looks like on it, and V-52.
- V-41 (what is music, names, cover) is `MusicPolicy`, beside the media item
  in `content_model`. The outside cover lookup it may allow stays the host's.
- V-58 (preview text per platform) is `MessagePreviewPolicy`, beside
  `MessagePreview`: one form for the chat list and one for a reply. A stored
  preview holds no words of a language, so the names of missing tags come
  from the host when a preview is made to be shown, not kept.
  `MessagePreview` gains `viewOnce` (no new kind), for the platforms with a
  word of its own.
- What is left of a view-once message (amended 2026-12-27). Every reference
  keeps the message and shows a centred service line with no bubble, in the
  same words for both sides. So the row has a form of its own
  (`MessageRowForm`: content, or spent with the item's kind), the line and the
  turn into it are `SpentMediaRow`, it breaks the sender run
  (`StandaloneSenderRunLayout`), and `SpentMediaStrings` is one group read by
  the chat, the chat list and a notice. Photos and videos have the same form.
  `MessagePreview.spent` is the top message's side of it: the kind stays, the
  caption, the thumbs and the name go. `ChatListPatch` sets it at content
  opened, and `SyncEngine.openedHere` before the server says so.
- The surface closes at the player's own end, not at the message's duration
  or at a position, and does not pause a player that has ended: its last
  sounds may still be on their way out.
- Photos and videos viewed once (amended 2026-12-27). One controller and one
  policy serve all four kinds (`ViewOnceKind`). A picture has no engine and
  takes no claim, is told as opened when its first picture is on the screen
  and is over when its viewer closes; one that never arrived stays. Its
  surface is the media viewer with one item and no actions. The chat's own
  viewer, its media lists and its previews know such an item by its kind
  alone. A message with one is as a protected one but for its caption,
  which may be copied (`ChatProtection.forMessage(selfDestructs:)`), takes no
  reactions and gives its place to no other media. The control that sets it
  is `attach_sheet`'s, offered in a chat with one person.
- Photos and videos that stay for some seconds (amended 2026-12-27).
  - The time is on the message, not in the viewer: `CachedMessage` keeps when it
    was opened (`content_opened_at`, one more step of the account cache's group)
    and `MediaCountdown` is that and the item's seconds. A store beside the
    cache was rejected: it could disagree with the flag it belongs to.
  - It starts once the picture is open (the end of the 250 ms opening on
    Android), a video's at its first frame, and the server's date of the opening
    is every device's, the sender's too (MessagesStorage.java 15328–15370;
    MarkMessageContentAsConsumedInteractively.swift; history_item.cpp
    8190–8210). So the sender's row counts down as well.
  - Until its end the item opens again as often as the user likes; at its end
    its row is the spent line, whether or not its chat is open. A video in the
    viewer at the end: Android plays its first pass out, iOS stays for the
    longer of the time and the video, the desktop closes
    (`ViewOnceTimedRules`).
  - The values are 3, 10 and 30 seconds, and 1 to 60 of the user's own in the
    desktop's box (send_files_box.cpp 1735–1790), offered on every platform here.
  - Not taken over: the footer that says who has not opened it yet (iOS), and
    the 150 ms in which the ring comes in on Android.
- Corrections from the phone (amended 2026-12-27).
  - No picture of what goes once opened outside its own surface, on any platform
    and on both sides. The rule is in the value: `MessagePreview` drops the
    thumbs, so a summary stored earlier has none either. DialogCell.java
    5786/5796 and appDialogsManager.ts 2376 leave it out; the desktop shows a
    blurred one (data_media_types.cpp 773), which is not taken over.
  - A round video opened once does not play in its row and is covered, for its
    sender too (MessageObject.java 10366–10379, ChatMessageCell.java 9645–9652;
    ChatMessageInteractiveInstantVideoNode.swift 782 and 1490–1506;
    history_view_gif.cpp 180–235).
  - The viewer of a video opened once closes at the end of the pass when its
    content went by then: a received one's, the user's own where their view
    counts, and the user's own that the receiver opened meanwhile. Any other
    starts again (SecretMediaViewer.java 484–526; media_view_overlay_widget.cpp
    5279–5286). iOS starts every one again (SecretMediaPreviewController.swift
    531–541), and so does its preset.
- The way of what is seen once, out of its row and back (amended 2026-12-27).
  The surface begins and ends as the row's own picture, so that the change from
  one to the other is not seen. The row's parts at rest have one source
  (`MediaRoundRest`, `MediaPictureRest`, `MediaVoiceRowPolicy.once`), which the
  row and the surface both draw. Each kind has its motion in `ViewOnceStyle`.
  The reference lets the flame, the corner's mark and the time of a photo fade
  in after it has landed; here they land with it.
- The menu of what goes once it was opened (amended 2026-12-27).
  `MessageMenuSubject.life` says stays, goes or gone, and `MessageMenuPolicy`
  answers. ChatActivity.java, ChatInterfaceStateContextMenus.swift,
  history_view_context_menu.cpp and history_item.cpp, contextMenu.ts:

  | | Before it is opened | The line it leaves |
  | - | - | - |
  | Reply, delete | yes | yes |
  | Copy the caption, edit it | yes | no |
  | Pin | yes | Android in groups, the web always, iOS and the desktop never |
  | Forward, save, react | no | no |
  | Select | yes; the web no | no |

  Two quirks are not taken over: Android's edit of the line in a group, and the
  desktop's reactions on it.
- Words before opening (amended 2026-12-27). A voice message and a round video
  opened once are named so in the chat list, a reply and a notice on Android,
  the desktop and the web, and not on iOS (`MessagePreviewPolicy`;
  MessageObject.java 6258–6261, NotificationsController.java 2442–2445,
  data_media_types.cpp 1264–1276, messageForReply.ts 156–216).
- What of a row goes to the surface (amended 2026-12-27). The item's part:
  the voice with its bubble's inset, the round video's circle, the cell of a
  photo or a video. Its place is read live, also while it flies. The rest of
  the bubble (a name, a caption) goes along by the same shift, fades as the
  part leaves and is back when it lands. Android moves a second cell of the
  row's size laid over the row and reads the row's place again at closing
  (SecretVoicePlayer.java `setupTranslation`); its opened cell has no name.
- The time under an open transcript (amended 2026-12-27). It stands on the
  transcript's last line where that has room for all of it, its status with
  it, else on a line of its own; the rule is the message body's
  (`ChatMetaPacking`). A round video with its transcript open is a voice row
  in a bubble, and its time is there, not on the picture. Android packs a
  transcript as a caption: the time with 20 more for the user's own
  (ChatMessageCell.java 10067–10085); with reactions the time is on their
  line. While the bubble grows only the words it has room for are seen,
  without the corner of the time.
- Transcription on the device (amended 2027-01-01,
  [ADR 065](065-speech-in-the-chat.md)). The seam has a state for a model that
  downloads and failures about a model or a language; a transcript has its
  language and is heard again in another. Two rows above are replaced: the
  recogniser may be on the device, and where a recording is heard is a policy of
  the ready implementation in `chat_ui`, not the host's access rule. A request
  is no longer dropped as its text or its chat closes, and the reason of a
  failure shows on Android too.
