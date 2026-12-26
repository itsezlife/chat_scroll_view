# ADR 049: Chat capabilities

What the user may do in a chat is one immutable value, **chat
capabilities**, in a new pure-Dart package `chat_capabilities`. The host
resolves its backend's rights and hands each chat package a live value of
outcomes and reasons, never protocol flags. Each package reads only its own
group, draws the denied form of its own controls per platform, takes every
text from the host and tells the host when the user tries a denied action.
A host that provides nothing gets everything allowed, so today's behaviour
holds.

**Status**: Accepted (2026-11-26, maintainer; decided in the
message-media-transfers map, ticket 20, revised by ticket 24 and the
acceptance pass; refined at issue slicing: the feedback type, the copy hook, the album limit and panel page availability)  
**Date**: 2026-11-26  
**Amended**: 2026-12-26 — where a host's rights come from, and the form of a chat the user was removed from; see the amendment before "Why"  
**Relates to**: [ADR 012](012-cross-platform-selection-policies.md) (policy shape),
[ADR 020](020-package-topology.md) (amended: `chat_capabilities`),
[ADR 023](023-data-layering-and-persistence.md) (`package:listen`),
[ADR 026](026-composer-model.md) (composer panels and limits),
[ADR 034](034-rich-text-wire-and-persistence.md) (the message length budget),
[ADR 045](045-bulletins.md) (feedback is the host's),
[ADR 046](046-media-picker.md) (attach limits),
[ADR 047](047-message-media.md) (link preview availability),
ADR 048 (outgoing messages; server denials),
[ADR 050](050-diagnostics-events.md) (diagnostics events)

Spec: `.scratch/chat-capabilities/spec.md`, with the per-platform inventory
in `.scratch/message-media-transfers/research/` (research 19).

## Context

Each chat package took its own constant for what is allowed: the picker an
`AttachLimits` per open, the composer a message length and a host-built
"restricted" panel, the large-emoji gate a sticker flag. Nothing modelled
content protection, slow mode or read-only chats, and nothing told the host
why an action was refused. The reference clients resolve one wire model the
same way on every platform (creator, admin, personal ban with an until date,
default ban, a bypass the user can earn) and pick the feedback text from the
reason. Their denied forms differ per platform: an input row replaced by a
bar, a locked field, a picker tab showing the ban text or a toast, a dimmed
button with a tooltip, a link preview that silently does not appear.

## Decided

### Package

| Area | Decision |
| ---- | -------- |
| Home | `chat_capabilities`, pure Dart, depending on `listen` and, for its diagnostics only, `content_model` ([ADR 050](050-diagnostics-events.md); ADR 020 rule 9 as amended). Every chat package may depend on it. |
| Passing | The host passes a `ValueListenable<ChatCapabilities>` explicitly to the controllers and sessions that need it (composer controller, picker session, the message media policy, the outbox), together with a `CapabilityFeedback` (below). There is no scope widget. `chat_capabilities` ships `capabilities.select((c) => c.sending)`, a `ValueListenable` of one group that notifies only when that group changes by `==`, built on `listen`'s `ChangeNotifier`. The seam is named `ChatCapabilitiesSource` (2026-11-29, M14), so the Flutter consumers take it without importing `listen`; where one needs a foundation value it adapts a selection with `chrome_foundation`'s `ValueListenableBridge`. |
| Default | No value means everything allowed with the default limits: message 4096 code points ([ADR 034](034-rich-text-wire-and-persistence.md)), caption 1024 code points, file size unlimited, album 10. Every length counts code points; the attach limits' caption length, which counts UTF-16 units today, is aligned to it. |
| Resolution | The host's. The value carries outcomes and reasons. |
| Diagnostics | `chat_capabilities` emits its own `capabilities` events (value changes, invalid values, denials and feedback calls) through `ChatDiagnostics.current` ([ADR 050](050-diagnostics-events.md)); `capabilities.debugDescribe()` describes the value without user content. |

### Shape

| Area | Decision |
| ---- | -------- |
| Capability | `allowed` or `denied(reason)`. |
| Denial reason | Sealed: `everyone`, `restricted(until?)` (null until is forever), `unlockable(kind)` (an opaque host string for a restriction the user can lift), `other(tag)`. Amended (review, 2026-11-27): two package forms, `noWriteAccess(access)` (a default write-access panel's text) and `sendPending()` (slow mode holding a send behind a message still sending), so a package never mints `other` tags in the host's tag space. |
| Groups now | `sending` (`text`, `stickers`, `linkPreviews`, `polls`, `inline` as plain capabilities; `media` as a payload-free `MediaKindSet allowed` over photo, video, animation, file, audio, voice and round video, plus `Map<MediaKind, DenialReason> denials`, which `reasonFor(kind)` reads), `writeAccess` (`canWrite` or a replacement: `readOnly`, `join`, `requestToJoin`, `restricted(reason)`, `custom(tag)`), `slowMode` (sealed: `none`, or `active` with interval, next send time, pending), `protection` (copy, forward, save, capture blocked for the chat; the value knows no messages, so `protection.forMessage(messageProtected: bool)` returns the `ProtectionFlags` for one message, the caller passing the message's own flag from its model), `limits` (message length, caption length, file size, album size). GIFs are their own `animation` right; a host may tie it to stickers. |
| Later groups | Editing (amendment 2026-12-24). Reactions, commands, paid messages, admin and others arrive as fields that default to allowed or none, so hosts keep compiling. `custom` maps host keys to capabilities for rules the packages do not model. |
| Bit flags | Only for flag sets with no payload: `MediaKindSet` and `ProtectionFlags`. A private constructor and named constants, at most 31 flags per type (safe as a web integer), a stable bit order that is the serialised form, and a removed flag's bit never reused. Rights with reasons, slow mode and limits are sealed classes or values. |

### Derived types

| Type | Decision |
| ---- | -------- |
| Attach limits | `attach_sheet` takes the `ValueListenable<ChatCapabilities>` and builds `AttachLimits` with a function of its own. `attach_model` stays on `content_model` only ([ADR 046](046-media-picker.md) rule 1). `AttachLimits` gains `albumSize`; the send plan groups at the smaller of its policy's group size and that limit. |
| Message length | The composer's message length limit comes from `limits`. |
| Input row | `chat_composer` picks the panel from `writeAccess` and ships a default panel per kind, showing the host's `denialText` and an optional host action. The host may replace any panel's builder through the existing `ComposerPanelId` resolver; the `ComposerPanelId` documentation is updated to say so. |

The existing constructors stay, so a host without capabilities changes
nothing.

### Denied forms and feedback

| Area | Decision |
| ---- | -------- |
| Forms | Each package draws its control's denied form, with a per-platform default (spec §8): the input row replaced by a bar, a disabled field, a picker page or a toast with the ban text, a dimmed button with a tooltip, a link preview silently absent. |
| Panel pages | The panel's page registry (`panel_shell`) gains a page availability, set by the host (from `sending.stickers` and `sending.animation`, with text from `denialText`); `panel_shell` takes no capabilities edge. Forms with per-platform defaults: `dimmed(hint)` (the tab dimmed, the panel moves to emoji, a tap on the tab shows the hint as a tooltip for 3.5 s), `hidden` (the tab removed, emoji only), `replaced(text)` (the page's content replaced by the text). |
| Feedback type | `CapabilityFeedback` in `chat_capabilities` carries both hooks below; each controller and session takes it with the capabilities listenable. Without one, texts are null and attempts are not reported. |
| Text | From the host: `denialText(action, reason)` for text drawn in place, null for the silent form. A package passes its own `DenialForm` (a closed enum implementing the interface in `chat_capabilities`) so the `denialTextMissing` event names where it drew the silent form. |
| Attempts | `onDenied(action, reason)` (a package also passes its `CapabilityConsumer`: `composer`, `picker`, `panel`, `selection` or `outbox`, and for a slow-mode send the wait left; the seam logs every attempt as `denied`, a repeat inside the package's window with `repeated: true` and without calling the hook) when the user tries a denied action: a tap on a dimmed control, a send during slow mode, a server refusal. `action` is a `CapabilityAction`: `sendText`, `sendPhoto`, `sendVideo`, `sendAnimation`, `sendFile`, `sendAudio`, `sendVoice`, `sendRoundVideo`, `sendSticker`, `sendLinkPreview`, `sendPoll`, `sendInline`, `sendNow` (slow mode), `copy`, `forward`, `save`, and since 2026-12-24 `editText`, `editMedia`. Capture blocking is a flag, not an action. The host shows the tooltip, toast or bulletin. |
| Semantics, RTL | A dimmed control stays focusable, labelled as not available, with the `denialText` as its hint. The slow-mode countdown is announced politely when it starts and ends, not every second. Restriction bars are plain text. Denied forms mirror with the layout. |
| Readers | `message_media` reads only protection, per message, through an `allowedItemActions` helper; the host and the viewer build per-item menu entries, share and save from it. |

### Live changes

| Change | Decision |
| ------ | -------- |
| Protection on | Copy, forward and save leave menus and the viewer. The root package's selection facade gains a capability-agnostic `canCopy(messageId) → bool` hook that gates text-selection copy; the host wires it from `protection.forMessage`, so the root takes no capabilities edge. On desktop a selection holding a protected message is cleared; on mobile it stays and loses the entries. Capture blocking reaches the host, which sets the platform's secure flag. |
| Slow mode | A countdown on the send button (Android, desktop) or in the empty field's placeholder (iOS); the picker sends one unit (an album is one); an early send is refused through `onDenied`. |
| Server denial | `onDenied` fires and the outgoing message follows a per-platform policy (ADR 048): on mobile it becomes failed with a denied reason, with Retry and Delete (iOS adds Retry All); on desktop denied media becomes failed with Delete only, and a denied text message is removed with its text restored to an empty composer. The host's `denialText` is shown, never the server's code. |

A kind that becomes denied while items are picked is checked on the
client on every platform: the send is refused through `onDenied` before any
job exists, the picker stays open with the selection and caption kept and
the denied items marked (decided with the maintainer 2026-11-27, after
checking the reference clients, which either send and fail or drop the
selection).

## Amendment (2026-11-27, accepted): names that landed

- The feedback seam is `CapabilityFeedback` (`denialText`, `onDenied`),
  with `CapabilityConsumer` and `DenialForm` beside it; the hooks the host
  gives keep the shapes above, the methods packages call take the extra
  arguments named in the Attempts and Text rows.
- The input row's default panels have ids `readOnly`, `join`,
  `requestToJoin`, `restricted` and `writeAccessCustom`
  (`ComposerPanelId.forWriteAccess`); the resolver is asked first, so a
  host replaces any of them.
- The copy hook is `ChatSelectionController.canCopy`
  (`bool Function(int messageId)`), with `reapplyCanCopy()` and
  `refusesCopy(ids)`; a refusal is reported as `ChatCopyRefused` and the
  facade leaves the selection to the host.
- Page availability is `PageAvailability` in `panel_shell`
  (`available`, `dimmed(hint)`, `hidden`, `replaced(text)`).
- The attach limits are derived by `attach_sheet` from the capabilities
  (`AttachCapabilities`); the picker refuses a send of a denied kind
  through `onDenied` before any job exists.

## Amendment (2026-12-24, proposed): editing a sent message

The first milestone issue of replacing media in a sent message
([ADR 060](060-media-editor-wiring.md) decision 6): what the reference
clients do, then the edit group. File and line citations are in the ticket's
comment (`.scratch/media-editor/issues/46-replace-table-and-right.md`).
Checked cell by cell against the sources in a second pass; the cells that
are judgement calls are listed there for the maintainer.

*Text* below is a message's text or its caption. *Replace* puts another file
in the message, *edit* opens the message's own picture in the editor. "The
server" means the client lets it through and shows the server's refusal.

### The message × platform: is Edit offered

A denied message shows no Edit entry on any platform; nothing is dimmed and
nothing explains. The last column is this repo's outcome.

| The message | Android | iOS | Desktop | Web | Here |
| --- | --- | --- | --- | --- | --- |
| own, sent, inside the window | yes | yes | yes | yes | allowed |
| own, sent, window passed | no; 1 h until the server's value arrives | no; 48 h until then | no; 48 h until then | no in private chats and small groups; channels and large groups are left to the server | denied, `windowPassed`; 48 h by default |
| own, in saved messages | yes, no window | yes, no window | yes, no window | yes, no window | the host sets no window |
| own, in a group where the user may pin | yes, no window (also when everyone may pin) | yes, no window | yes, no window | yes, no window | the host sets no window |
| a channel's post, by an editor of the channel | yes, no window | yes, no window | yes, no window | yes, no window | the host sets `everyMessage` and no window |
| someone else's, anywhere else | no | no | no | no | denied, `notOwn` |
| forwarded, or sent through a bot | no, also in saved messages | no | no | no | denied, `forwarded` |
| sending or uploading | no; Cancel sending | no | no; an upload's caption can be changed before it leaves | no | denied, `notSent` |
| failed | no; Retry, Delete | no; Resend, Delete | no | no | denied, `notSent` |
| sent, an edit on its way | no; Cancel sending returns to the version before | yes; the new edit replaces the pending one | text yes; not while a media edit is on its way | no while a media edit is on its way | allowed; the outbox replaces the pending edit ([ADR 048](048-outgoing-messages.md)) |
| scheduled | yes, no window; no once 60 s past due | yes | yes, no window | yes; the window counts from the due date | allowed, no window; the date is kept |
| in a chat the user left or may not write in | left: no; banned from sending: yes | yes, the server refuses | no in channels and large groups | no | denied, `noWriteAccess`, unless `everyMessage` |
| in a chat that protects content | yes, but not from the viewer | yes, but not from the viewer | yes | yes | allowed, but not from the viewer on Android and iOS (`protectedContent`) |
| in slow mode | yes | yes | yes | yes | allowed: an edit is not a send |

### The content × platform: what can be edited

| The content | Android | iOS | Desktop | Web | Here |
| --- | --- | --- | --- | --- | --- |
| text alone, link preview included | text; add a photo, video, file or music | text; add a photo, video or file | text; add any one file | text; add any one file | text; add a photo, video, animation, file or audio |
| photo | text; replace with a photo, video, file or music; edit | text; replace with a photo or video; edit | text; replace with any one file; edit | the same as desktop | text; replace with a photo, video, animation, file or audio; edit |
| video | as a photo | as a photo | as a photo, no edit | as a photo | as a photo; edit but on desktop |
| animation | replace, no edit | as a video | replace, no edit | as a video | as a photo; edit on iOS and web |
| file, audio | replace, no edit | replace with a photo or video, no edit | replace, no edit | replace, no edit | replace, no edit |
| voice | caption only | caption only | caption only | caption; replace is let through | caption only |
| round video, sticker | nothing | nothing | nothing | nothing | nothing, `contentFixed` |
| location, contact, poll, a service message | nothing (a poll and a checklist have editors of their own) | the same | the same | the same | nothing, `contentFixed` |
| a self-destructing photo or video | caption only | caption only | caption only | not told apart | caption only |
| in an album: a photo or video | a photo or video | a photo or video | a photo or video; an animation becomes a plain video | a photo or video, no animation | a photo or video, else `albumKind` |
| in an album: a file | a file | a photo or video is offered | a file | a document | a file, else `albumKind` |
| in an album: audio | music | nothing | music | a document | audio, else `albumKind` |

A replacement is always one file, on every platform. Every platform takes a
replacement's kind from the file, keeps the caption that is in the field, and
keeps the item's place in its album.

### Trigger × platform

For a message whose edit is offered.

| Trigger | Android | iOS | Desktop | Web | Here |
| --- | --- | --- | --- | --- | --- |
| Edit in the message menu | edit mode; for an album the one captioned item, and no entry with two captions | edit mode | edit mode | edit mode; also "Edit this photo / video", which opens the editor | the entry stands only while the text outcome is allowed |
| Edit in the selection bar | one message selected | cannot happen, because the bar has no such entry | the same | the same | as the menu |
| Arrow up in an empty field | cannot happen, because no such key binding | the last editable message, hardware keyboard | the last editable message | the last editable message; not in scheduled | the text outcome picks the message |
| The edit bar's media button | "Edit photo / video" and "Replace …"; for text alone a tap on the bar adds media | the attach button; at 0.4 alpha and disabled when the content allows nothing | replace or add, beside the field; a click on the photo opens the editor | the attach button's menu | the button stands when `replacements` is not empty; the editor when the edit outcome is allowed |
| The attach sheet while editing | one item, no order, only the kinds the content allows | photo or video, "Edit current" | a file dialogue filtered to the album's kind | the menu entries of the allowed class | `replacements` filters the sheet; a kind outside is refused with its reason |
| Paste or drop while editing | goes the same way as a pick, replaces | sends a new message | replaces; a toast when the content allows nothing | replaces with the first file; nothing when the class is not allowed | `replacement` of the file's kind; a refusal is told |
| Edit in the viewer | photos, not in a protected chat; also someone else's: it sends a new message, and Replace is a long press on send, only on an own one | photos, not in a protected chat | cannot happen, because the viewer has no such entry | photos, videos and animations; own ones | `viewerKinds`: photos on Android and iOS, none on desktop, photos, videos and animations on the web |
| Edit, the file not on the device | an alert: download first | waits for the download without a word | nothing happens | downloads with progress and Cancel | denied, `notDownloaded`; the web downloads |
| Done, nothing changed | leaves edit mode, nothing sent | leaves edit mode | leaves edit mode; the server's "not modified" counts as success | the same | the caller's: no edit is made |
| Done, the text emptied | media: the caption goes; text alone: refused | the same | media: the same; text alone: asks to delete the message | the same as desktop | the caller's: `ChatLimits` and the composer know it |
| Done twice | ignored while the first is out | the same | the same | the same | the caller's guard |
| Cancel | the field's draft returns | the same | the same | the same | the caller's |

### What happens meanwhile × platform

| Meanwhile | Android | iOS | Desktop | Web | Here |
| --- | --- | --- | --- | --- | --- |
| the window passes while the edit is open | 5 more minutes with a countdown, then Done goes | nothing; the server | a countdown over the last 5 minutes to 0:00; Done stays, the server | nothing; the server | `saveGrace`: 5 minutes on Android, then `windowPassed`; the others leave it to the server |
| the right to send the kind is taken away | the sheet shows the ban in place of the kind | replacing is let through, the server; adding to a text shows the ban | replacing is let through, the server | refused at Done with a toast | refused at Done with the kind's own reason |
| the user may no longer write, or left | the input row is replaced | the same | the same | the same | refused at Done, `noWriteAccess` |
| the message is deleted | edit mode closes | edit mode stays, Done does nothing | edit mode closes; an open box says it was deleted | edit mode closes | the caller closes the edit; the policy has no message to ask about |
| protection is turned on | nothing | the viewer's entry goes | nothing | nothing | nothing |
| another edit of it is saved from elsewhere | the row changes, the field stays | the same | the same | the same | the caller's; the later save wins |
| the upload fails | the message shows the failed mark | the version before returns, with an alert | the new media stays, marked failed; Cancel returns the version before | the version before returns | the outbox returns to the base |
| the server refuses | an alert, except for "not modified" | the version before returns, with an alert | a text edit: a toast, edit mode stays; refused media: the version before returns, with a box | the version before returns | `rejected` returns to the base, the host tells it |
| the app is restarted, the edit on its way | the upload is not resumed | the pending edit is lost | the pending edit is lost | the pending edit is lost | the outbox's journal resumes it |

### State × trigger: this repo's outcomes

`MessageEditPolicy` answers these; its table test has the same rows. The
first row that applies gives the reason. *Text* is asked by the menu, the
selection bar, the arrow key and Done; *replacement* by the media button, the
sheet, paste, drop and Done; *edit* by the bar's editor and the viewer.

| # | State | Text | Replacement | Edit | Done |
| --- | --- | --- | --- | --- | --- |
| 1 | not sent yet, or failed | `notSent` | `notSent` | `notSent` | cannot happen, because an edit opens on a sent message only |
| 2 | content with nothing to edit | `contentFixed` | `contentFixed` | `contentFixed` | cannot happen, because no edit opened |
| 3 | forwarded | `forwarded` | `forwarded` | `forwarded` | cannot happen, because no edit opened |
| 4 | someone else's, no `everyMessage` | `notOwn` | `notOwn` | `notOwn` | cannot happen, unless the right is taken away meanwhile: `notOwn` |
| 5 | the user may not write, no `everyMessage` | `noWriteAccess` | `noWriteAccess` | `noWriteAccess` | `noWriteAccess` |
| 6 | the chat denies the group's `text` or `media` | its reason | the reason of `media` | the reason of `media` | the same |
| 7 | the window passed, not scheduled | `windowPassed` | `windowPassed` | `windowPassed` | Android: allowed for 5 minutes, then `windowPassed`; the others: allowed, the server decides |
| 8 | voice, or self-destructing | allowed | `contentFixed` | `contentFixed` | as at the start |
| 9 | a replacement outside the album's kind | cannot happen, because text has no kind | `albumKind` | cannot happen, because an edit of a photo or video stays one; a video muted into an animation is asked as a replacement | `albumKind` |
| 10 | voice or a round video as the replacement | cannot happen, as above | `contentFixed` | cannot happen, as above | `contentFixed` |
| 11 | the kind may not be sent here | allowed | the kind's own reason | the kind's own reason | the kind's own reason |
| 12 | the platform has no editor for the kind | allowed | allowed | `contentFixed` | cannot happen, because no editor opened |
| 13 | opened from the viewer of protected content | cannot happen, because the viewer edits no text | cannot happen, because the viewer replaces nothing | Android, iOS: `protectedContent`; the web: allowed | cannot happen, because no editor opened |
| 14 | the file is not on the device | allowed | allowed: it is not read | `notDownloaded`; the web allows | cannot happen, because the editor read it |
| 15 | anything else | allowed | allowed | allowed | allowed |

### The group

| Area | Decision |
| ---- | -------- |
| Group | `ChatCapabilities.editing`, an `EditingCapabilities`: `text` and `media` (a `Capability` each), `everyMessage` (false: own messages only) and `window` (48 h; null for none). |
| Default | The one group whose default is not "everything": own messages, for 48 hours, is what every reference allows in an ordinary chat, and a host that sets nothing must not offer an edit the server refuses. Nothing read the group before, so no host changes. |
| Any message | A host's configuration: `EditingCapabilities.unrestricted` (every message, no window). The example uses it; that is its deliberate deviation (ADR 048 amendment, "Example"). |
| Who asks | `MessageEditPolicy`, pure Dart, answers a `Capability` from the chat's value, an `EditableMessage` (the message's facts, which the caller fills in, as for `forMessage`) and the caller's clock. No package decides an edit on its own. |
| Presets | `android`, `ios`, `desktop`, `web`. They differ in `saveGrace`, `countdownFrom`, `editorKinds`, `viewerKinds`, `viewerOpensProtected` and `needsDownload`, and in nothing else. A browser takes `web` at every width and with every input: the reference has one rule for both. |
| Two moments | `EditMoment.open` and `EditMoment.save`. Everything is asked again at Done; only the window differs. |
| Reasons | One package form, `DenialReason.notEditable(EditObstacle)`: `notSent`, `contentFixed`, `forwarded`, `notOwn`, `windowPassed`, `albumKind`, `protectedContent`, `notDownloaded`. A chat's own reason and `noWriteAccess` pass through as they are. |
| Actions | `editText` and `editMedia`, declared last. A refused replacement reports `editMedia` whatever its kind. |
| Feedback | An entry that is denied before it is shown is absent, as on every platform, and is no attempt. `onDenied` is for what the user did try: a pick, a paste or a drop, the editor without a file, Done after a right went. |

**Rejected.** Message facts in `ChatCapabilities` (the chat's value knows no
messages, as for protection). A resolved outcome per message from the host
(every host would write this table again). A denial reason per obstacle as
its own sealed form (eight new cases in every host's switch; the enum keeps
them in one). Dimming a denied Edit entry with a reason (no platform does).

## Amendment (2026-12-26): where the rights come from, and removal

The packages still take one resolved value and do not ask where it came from.
What the reference host does:

| Item | Decision |
| --- | --- |
| Sources | A chat's summary (`ChatSummary.rights`, [ADR 053](053-account-sync.md)), else a request made for the chat, else nothing denied beside what the chat's kind does |
| One value | The host merges them in one place; the open chat and the chat list read the same value, and neither knows which source filled it |
| Asking | The list asks nothing. An answer to a request is good for a minute; a chat told again by the log is asked for once more only while it is on the screen |
| Slow mode | Not a right: its interval is a fact of the chat, asked for with the member count |
| A change while the chat is open | At once, when the summary carries the rights: the composer takes its denied form |
| The user removed from a group or a channel | `WriteAccess.custom('removed')`: the row leaves the list, the open chat stays readable, the input row is replaced by a bar, no message is editable. A direct chat that was deleted is written in again |

## Why

- Every send path, menu and picker asks the same questions, and the
  feedback depends on why; one value with reasons answers both.
- Outcomes keep packages free of any backend's protocol; resolution order
  and bypass rules are the host's business.
- Rights are a different context from content identity, so they do not
  belong in `content_model`; a package on `listen` and the shared leaf
  (for diagnostics only) lets every chat package depend on it without
  pulling anything else.
- Passing the value explicitly to controllers makes the dependency visible
  and testable; a per-group selection keeps a slow-mode tick from
  rebuilding the picker's kind gate.
- Bit flags fit sets with no payload and match the engine's existing status
  idiom; reasons need real values.
- Packages know what their controls look like denied; hosts know their
  language and their feedback surfaces.

## Rejected

| Alternative | Why not |
| ----------- | ------- |
| Capabilities in `content_model` | Chat rights are not content identity |
| A scope widget above the chat | The consumers are controllers and sessions, which take their inputs as arguments; the maintainer chose explicit passing |
| Protocol flags in the value | Ties portable packages to one backend's wire model |
| Booleans without reasons | The host cannot choose the feedback text |
| `ChatAction` as the action enum's name | Reads as a typing status |
| A message-aware protection check on the value | The chat value would have to track messages; the caller already holds the message's flag |
| A `fromCapabilities` constructor on `AttachLimits` | Breaks [ADR 046](046-media-picker.md) rule 1: `attach_model` depends on `content_model` only |
| Bit flags for every right | Reasons and until dates are payloads |
| Replacing `AttachLimits`, the length limit and panel ids | Breaks hosts; deriving them keeps both paths |
| Packages showing their own denial toasts | Feedback UI is the host's |

## Consequences

- `chat_capabilities` joins the root `workspace:` list; ADR 020 gains its row
  (amendment). `chat_composer`, `attach_sheet`, `message_media` and
  `chat_outbox` depend on it; `attach_model` does not.
- `chat_composer` gains a default panel per `writeAccess` replacement.
- The root package's selection facade gains `canCopy(messageId)`; `panel_shell` gains page availability; `attach_model`'s `AttachLimits` gains `albumSize`. None of them depends on `chat_capabilities` for it. `chat_ui` does since 2026-12-25, for the message menu's policy (ADR 020).
- A new Chat Capabilities glossary and a context map row.
