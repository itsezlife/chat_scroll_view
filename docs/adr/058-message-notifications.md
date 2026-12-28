# ADR 058: Message notifications

The device's message notifications are a **projection** of one piece of
account state, "incoming messages that are unread, not muted and not on
screen" (the **notice board**), kept equal to it as the account changes,
with an **alert** decided when a notice first appears. A **push wake-up**
tells a device that is not running that the account moved, sealed for that
device, and carries enough to show or dismiss a notice before the sync
confirms it. One model per account (`MessageNotifications`, `content_model`)
follows the sync's commits; a platform draws through one seam
(`NotificationSink`); the in-app banner is one skin (`chat_ui`).

**Status**: Proposed (2026-12-11, notifications)  
**Date**: 2026-12-11  
**Amended**: 2026-12-26 (audio, proposed) — the sound is a choice per chat and per type, a per-group limit, a recording and a call as policy inputs, the tone catalog seam and who plays the sound ([ADR 063](063-audio-in-the-chat.md)); see the amendment at the end  
**Amends**: [ADR 053](053-account-sync.md) (S11's scope, the
`notify_settings` update kind), [ADR 050](050-diagnostics-events.md) (the
`notifications` category)  
**Relates to**: [ADR 055](055-chat-list-engine.md) (the chat's mute),
[ADR 057](057-presence.md) (the wiring shape),
[ADR 020](020-package-topology.md) (no new package, no new edge),
[ADR 030](030-testing-policy.md) (fakes and contracts),
[ADR 031](031-localization-accessibility-and-input.md) (words from the host)

Notes: the reference survey (Android, iOS, desktop, web, the settings
minimum, the reuse survey, the master table, the platform and service
facts) is `.scratch/notifications/research.md`; the spec with its decisions
d1–d17 (all recommendations taken, application id `dev.itsezlife.chat`) is
`.scratch/notifications/spec.md`; the backend's client contract is
`.scratch/notifications/backend-contract.md` (where it differs from the
spec, the contract wins).

## Context

Every reference client notifies only a message that is incoming, still
unread and not muted when shown, and takes it down as soon as it stops
being so (read here or elsewhere, deleted, chat muted). Android rebuilds
its whole set from one list on every change; desktop and web re-check
"still unread" before showing; the iOS service extension drops a push
whose message is read. They group per chat, never notify the open visible
chat, and differ in what a notice does while the app is in front. Push is a
wake-up with a preview, encrypted per device; the sync replaces it.

Our sync engine (ADR 053) already commits every trigger of that table:
`newMessage`, `readInbox`, `deleteMessages`, `chatSummary` (mute),
`chatRemoved`. What was missing: the projection, the seam to a platform's
notifications, the push wire, the settings and the in-app banner.

## Decision

### Rules

1. **Projection of unread.** A chat's notification shows its incoming,
   unread, not deleted messages that arrived since its last read. It exists
   while one is left; it goes when the read mark passes them, they are
   deleted, the chat is muted or removed, or its unread count is zero.
2. **Who notifies.** Incoming only (never the user's own, from any
   device); not in a muted chat unless the message mentions or replies to
   the user (d11); not when the chat's kind is off; not in the open,
   visible chat (the app shown × the route current × not a preview: the
   chat's read gate). Opening a chat never takes its shown notices: they
   go as its messages are read (the open chat reads what it shows), so a
   chat opened above its new messages keeps them (amended 2026-12-12).
3. **Alert once, on arrival.** A notice alerts when it first appears. One
   change alerts once: the newest live arrival's chat; every other chat
   re-posted in it is quiet. A catch-up's arrivals post quietly (d10); a
   silent message never alerts; an edit changes nothing (d12).
4. **In front, per platform (d8).** The open visible chat plays the in-chat
   sound (setting, mobile presets). Another chat's notice: Android posts on
   the in-app channel by the in-app settings; iOS shows the in-app banner
   and plays the in-app sound, never a system notification; desktop posts
   its system notification; a browser tab posts by its settings.
5. **Grouping.** One notification per chat. Android: at most 7 chats drawn
   (the newest; a chat past them stays on the board), a summary over two or
   more, up to 10 messages per chat. Apple: one per message, the thread id
   the chat. Web: one per chat, the newest replaces.
6. **Dismissal.** A read mark here or elsewhere removes the chat's notices
   at or below it (iOS batches reads for 2 s; leaving the app clears the
   batch at once); a delete removes those messages; mute, removal or the
   kind turned off removes the chat's; sign-out removes all. A swipe away
   remembers the chat's last swiped message, so a rebuild never shows it
   again (in memory; persisted later, N16).
7. **Push is a wake-up and a preview.** The server pushes a new message
   (not muted, kind on, or a mention), a read and a delete, to every
   device of the member. A running app hands the cursor to the sync and
   shows nothing from the push; the sync's notice replaces a push's by key
   (chat, message id). A stopped app shows from the push (Android's
   background handler, iOS's service extension).
8. **Payloads are sealed** per install with the key it registered (d4);
   the server never sends message text in the clear; the visible iOS
   fallback is "New message".
9. **Badge** = unread messages of unmuted chats (Android, iOS), muted
   included (desktop), unread chats (web); two device settings change it
   (d13).
10. **Input guard.** A reply or mark-read for the same chat and message
    within 1 s acts once (an OS may redeliver an action); the banner opens
    once (a leaving banner takes no touch).

### Layers

```
host (example)        local notifications adapter (Android / Apple / Linux / Windows), web adapter,
                      push client + background handler, iOS service extension, lifecycle,
                      the visible chat from the read gate, settings page, permission port
  │ implements        ▼
seams (content_model) NotificationSink: post / remove / removeAll / summarize / alert / setBadge / listen
                      PushRegistry: register(PushDevice) / unregister(token)
  │ used by           ▼
model (content_model) MessageNotifications: follow(SyncEngine), heard(commit, catchUp), foregroundChanged,
                      visibleChat, settings, pushed / pushedUnread, clear; NotificationPolicy presets;
                      NoticeText + NoticeStrings; NoticePayloadCodec
  │ drawn by          ▼
skin (chat_ui)        InAppNoticeController (headless), InAppNoticeHost, InAppNoticeBanner,
                      NotificationStringsWords (the rules' words from the chrome strings)
words (chrome_foundation) NotificationStrings, ChromeNoticeBannerTiming
server (Supabase)     push_devices, notify_settings, the push queue, push_dispatch (FCM, APNs via FCM)
```

The sync engine does not know notifications: the model follows its commits
as the chat list and presence do. The model knows unread, mute, the visible
chat, the settings and the policy; it knows no plugin, channel or token. A
sink knows how one OS draws; it decides nothing.

### Domain (`content_model`, `src/notifications/`)

| Type | Shape |
| --- | --- |
| `MessageNotice` | chat, message id (the key), `NoticeSender` (id, name, avatar version or URL), chat title, kind, avatar URL, `MessagePreview?` (null: preview off), date, mention, silent, `NoticeOrigin` (sync, push) |
| `ChatNotices` | one chat's notices, oldest first, with its unread count |
| `NoticeBoard` | chats newest first; `diff(previous)` → posted, removed; `take(n)`; `summary` |
| `NoticeAlert` | sealed: `none`, `system`, `inApp(sound, vibrate, preview)`, `banner(notice, sound, vibrate)`, `inChat` |
| `NoticeResponse` | sealed: `opened(chat, messageId?)`, `replied(chat, text, toMessage)`, `markedRead(chat, maxId)`, `swiped(chat, upTo)` |
| `PushWakeUp` | sealed: `message(notice, pts)`, `read(chat, maxId, pts)`, `deleted(chat, ids, pts)` |
| Settings | `KindNotifySettings` (mute, preview), `AccountNotifySettings` (direct, group, channel: the server's), `InAppNotifySettings`, `BadgeSettings`, `NotificationSettings` (both parts) |
| `PushDevice` | install id, platform, token, 8-byte key id, 32-byte key, locale, app version |

### Seams

```dart
abstract interface class NotificationSink {
  Future<void> post(ChatNotices chat, {required NoticeAlert alert});
  Future<void> remove(CachedChatId chat);
  Future<void> removeAll();
  Future<void> summarize(NoticeSummary? summary);
  Future<void> alert(NoticeAlert alert, {required CachedChatId chat}); // banner, in-chat, in-app sound only
  Future<void> setBadge(int count);
  void Function() listen(void Function(NoticeResponse response) onResponse);
}

abstract interface class PushRegistry {
  Future<void> register(PushDevice device); // upsert by install id
  Future<void> unregister(String token);
}
```

Every call may repeat; a sink that cannot draw completes; a throw is
reported (`notifications` / `failed`) and otherwise ignored.
`FakeNotificationSink`, `NotificationSinkContract`, `FakePushRegistry` and
`EnglishNoticeStrings` are in `content_model/testing.dart`.

### The model

`MessageNotifications` (one per account, beside the account's sync and
presence; starts hidden with an empty board):

- `follow(engine)` hears each commit, marked a catch-up while the engine's
  phase is catching up. A commit's summaries refresh the chat's title,
  kind, mute and read mark (a read the summary carries clears like a read
  update; a muted summary keeps only mentions).
- The board is drawn by diff: removals, then posts oldest first, the
  alert on the newest arrival's chat; the summary when it changes; the
  badge when it changes.
- In the banner preset while in front, an arrival is not put on the board:
  the sink's `alert` gets `banner` (in-app preview on) or `inApp` sound
  only (preview off).
- A sounding alert within the policy's sound throttle of the last (per
  chat on desktop, for all on web) is posted quietly.
- `pushed(wakeUp)` only calls `engine.pushed(pts)`; `pushedUnread()` (a
  push of another version or key) calls `engine.pushed()`.
- Responses: a swipe is the model's; opens, replies and marks read go to
  the host's `onResponse` (a reply or mark-read clears up to it at once).

### Policy per platform

`NotificationPolicy.android` (= `standard`), `.ios`, `.desktop`, `.web`. A
browser takes `web` at every width and with every input (never the desktop
preset). The host picks the preset of the platform it runs on.

Path prefixes: **A** `Telegram/TMessagesProj/src/main/java/org/telegram/`
(NC = `A:messenger/NotificationsController.java`, NSA =
`A:ui/NotificationsSettingsActivity.java`); **I** `telegram-ios/submodules/`;
**D** `tdesktop/Telegram/SourceFiles/` (NM =
`D:window/notifications_manager.cpp`); **W** `tweb/src/` (UNM =
`W:lib/uiNotificationsManager.ts`).

| Value | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- |
| `maxChats` | 7 (NC:4991-4997) | the OS's | the OS's | the OS's |
| `perChat` | 10 (InboxStyle lines, NC:4366-4422) | 1 (one per message, thread id the chat: `telegram-ios/Telegram/NotificationService/Sources/NotificationService.swift:642-644`) | 1 (one toast per message, NM:852-916) | 1 (tag replaces, UNM:726) |
| `summary` | from 2 chats (NC:4981) | none | none | none |
| `inFront` | in-app channel (NC:4466, 4572-4584) | banner (I:TelegramUI/Sources/ApplicationContext.swift:324-423; AppDelegate.swift:3028-3037) | system (NM:247-280) | in-app, the tab's notification (UNM:974-1060) |
| `openChatSound` | yes (NC:3394-3447) | yes (ApplicationContext.swift:386-391) | no: read on arrival (D:history/history_widget.cpp:4480-4502) | no (W:lib/appImManager.ts:852-868) |
| `readDebounce` | none | 2 s (I:TelegramUI/Sources/ClearNotificationsManager.swift:103) | none | 0.1 s (UNM:70-72) |
| `bannerDuration` | 5 s | 5 s (I:TelegramUI/Sources/NotificationContainerControllerNode.swift:225-246) | 5 s | 5 s |
| `soundThrottle` | none | none | 500 ms per chat (NM:61-72) | 1 s for all (UNM:1089-1091) |
| `autoClose` | the OS's | the OS's | the OS's | 8 s (UNM:1056-1060) |
| `titleForm` | android | apple | desktop | web |
| badge default | messages, muted excluded (NC:209-211) | messages, muted excluded (I:TelegramUIPreferences/Sources/InAppNotificationSettings.swift:41-43) | messages, muted included (D:core/core_settings.h:1103-1105) | chats, muted excluded (UNM:317-323) |
| in-app default | sound, vibrate, preview (NSA:650-677) | sound, preview, no vibrate (the same lines) | sound, preview | preview, no sound (W:config/state.ts:538-545) |
| `responseGuard` | 1 s (ours, rule 10) | 1 s | 1 s | 1 s |

The words: `NoticeText.of(notice, strings, form)`. Android titles a group
by the chat and a private chat by the sender (the platform names each
message's sender); Apple titles a group by the chat with "Sender: words";
desktop titles by the chat with "Sender: words" in groups; web titles a
group "Sender @ Chat". The words are the message preview's (a caption,
else the kind's word; a sticker's emoji before its word; a file's name);
a hidden preview reads "New message". `NoticeStrings` is pure Dart (a
background isolate has no widget tree); `chat_ui`'s
`NotificationStringsWords` reads it from the chrome strings
(`NotificationStrings` plus the chat list's preview words).

### Push contract (the backend's; `.scratch/notifications/backend-contract.md`)

- **Registration**: `register_push_device(p_device_id, p_platform,
  p_token, p_key_id, p_key, p_locale?, p_app_version?)` on sign-in, each
  start, every 3 h while running and on a token refresh; upsert by install
  id. `unregister_push_device(p_token)` on sign-out. The key is 32 random
  bytes made once per install (`NoticePayloadCodec.newKey`), kept in the
  platform's secure store (Keychain shared with the extension's App Group
  on iOS), never logged; the key id is any 8 bytes the install picks
  (`NoticePayloadCodec.keyIdOf`: the first 8 of its SHA-256).
- **Data**: `{"v": "1", "kid": <base64 8 bytes>, "p": <base64 nonce(12) ‖
  ciphertext ‖ tag(16)>}`, every value a string; AES-256-GCM, 128-bit tag,
  no associated data; the plaintext is the UTF-8 JSON notice:
  `msg {k, pts, chat, chat_kind (0, 1, 2), chat_title, chat_avatar?, msg,
  sender, sender_id, avatar?, text?, media? (photo, file), mention, silent,
  date (Unix s)}`, `read {k, pts, chat, max_id}`, `del {k, pts, chat,
  ids}`. Neither `text` nor `media`: preview off. Unknown `v`: a sync
  trigger only. `NoticePayloadCodec` is tested against the server's shared
  fixture (`example/supabase/functions/push_dispatch/fixtures/notice_v1.json`):
  each wire opens to its notice and the notice seals back to the same wire
  under the case's nonce.
- **What is pushed**: `msg` for an incoming message (not when the chat or
  its kind is muted, unless it mentions the user), `read` for every read of
  the user, `del` for a deleted incoming message above the read mark;
  nothing for edits and the user's own messages. iOS `msg`: an alert push
  with `mutable-content`, the thread id the chat, category `r` / `gr` / `c`
  (no sound when silent); iOS `read` / `del`: a background push, best
  effort.
- **Pure Dart crypto**: `pointycastle` (Bouncy Castle's port,
  synchronous AES-GCM and SHA-256 with no plugin, so the Android background
  isolate and tests run it; already in the workspace's lock). `cryptography`
  was passed over: an async API and its fast path needs a Flutter plugin,
  which the pure-Dart leaf cannot take.

### Settings (d7)

| Part | Where | Shape |
| --- | --- | --- |
| Per kind (private, groups, channels): on / off until, preview | server, account-wide | `notify_settings (user_id, kind, muted_until, preview)`; `get_notify_settings` / `set_notify_settings(kind, muted_until, preview)` / `reset_notify_settings` answer `{direct, group, channel: {muted_until (Unix s or null), preview}}`; a change appends a `notify_settings` update `{settings}` to the user's log (`SyncUpdate.notifySettings(AccountNotifySettings)`), so every device follows |
| Per chat mute | server | the chat's own (`chat_members.muted_until`, ADR 055's mute) |
| In-app sound, vibrate, preview; in-chat sound; badge include muted, count messages | device | the host's key-value store; defaults per preset |

The model reads `ValueListenable<NotificationSettings>`; the host's
settings store follows the update and the device's rows. A kind turned off
removes its chats' notices.

### The in-app banner (`chat_ui`)

Reuse survey (research §6): the iOS banner is the only in-app message
notice of the reference (Android uses heads-up system notifications,
desktop the OS's or its own corner toasts, web the OS's). One component,
the iOS look the default preset, used where the policy says (`banner`) or
anywhere a host configures it.

Path prefix **I** `telegram-ios/submodules/`: CMNI =
`I:TelegramUI/Components/Chat/ChatMessageNotificationItem/Sources/ChatMessageNotificationItem.swift`,
ICN = `I:TelegramUI/Sources/NotificationItemContainerNode.swift`, CCN =
`I:TelegramUI/Sources/NotificationContainerControllerNode.swift`.

| Part | Value | Reference |
| --- | --- | --- |
| Box | width `min(window, 440)`, the card inset 8 each side | ICN:112-120 |
| Card | height 64 (the words never resize it), corners 24, glass (the panel material) | CMNI:425, 497; ICN:13, 119 |
| Top | a bar over 50 (an island): bar + 6; 44 and up: 42; 39–43: 37; else bar + 8 | ICN:100-110 |
| Picture | 40 at x 12, centred; initials 20 | CMNI:426, 435, 186 |
| Words | from x 62 to 10 from the end; title semibold 15, one line; body regular 15, two lines, paragraph breaks one space; 1 between | CMNI:343, 374-377, 427-447, 465-474 |
| Motion | slide down 0.4 s ease in-out from above; back up the same, from where it is | ICN:80, 86 |
| Drag | up follows; down rubber-bands to 50 (`50·(1 − 1/(d·0.55/50 + 1))`); past 4 the timer stops | ICN:163-180 |
| Let go | up past 5 or faster than 200/s: gone; down past 20 or faster than 300/s: the chat opens; else settles back in 0.3 s and the timer starts whole | ICN:181-244; CCN:123-127 |
| Time | 5 s | CCN:225-246 |
| Replacement | any newer banner replaces the shown one (the old slides out as the new slides in) | CCN:87-146 |
| Tap | opens the chat, the banner goes | ICN:138-153 |

`InAppNoticeController` (headless: show, dismiss, open once, hold,
release, chatVisible), `InAppNoticeHost` (window-level: above the
navigator, inside the top inset; the exception of dart-flutter §10.3: it
belongs to no surface), `InAppNoticeBanner` (the look, in
`InAppNoticeBannerMetrics.ios`), timings in `ChromeNoticeBannerTiming`.

### Diagnostics

Category `notifications` (ADR 050 amendment), closed enum
`NotificationOp`: `posted`, `removed`, `alerted`, `suppressed(reason)`,
`pushed(kind)`, `responded(kind)`, `failed(call)`; ids, counts and kinds,
never words or names.

## Deviations from the reference

| Where | Reference | Ours | Why |
| --- | --- | --- | --- |
| Catch-up after a launch | Android alerts if booted < 60 s ago; web drops them unless idle | posted, never alerted (d10) | one rule; a long offline does not ring |
| Read elsewhere on iOS while the app is stopped | the official app's filtering entitlement drops a delivered alert | a best-effort background push; else cleared at the next run | the entitlement is granted to the official id only |
| Android's 1 s hold before alerting (3 s when online elsewhere) | NC:3449-3461 | none now (d16) | needs the own "online elsewhere"; deferred |
| Swipe memory | Android stores the dismiss date | in memory | persisted later (N16) |
| Desktop look | Windows defaults to own corner toasts | native everywhere (d9) | one path now; own toasts deferred (N10) |
| Banner top under a short status bar | iOS hides a 20 pt bar and sits at 8 | bar + 8 | a bar that stays (Android, desktop) is not covered |
| Banner semantics | none | a live region: "title: body", a button with the open hint | assistive technology must hear and open it |
| Banner queue | — | none, as the reference: a newer replaces | the spec's "one per chat, another waits" read the reference wrong |
| Group "smart notifications", repeat | NC:4428-4457; NC:3302-3317 | none | deferred (N12) |

## Consequences

- The sync gains one update kind; an older client skips it as unknown and
  still moves its cursor.
- A host builds one more object beside the account's sync and presence and
  supplies the sink per platform, the settings, the visible chat and the
  lifecycle; nothing else knows notifications exist.
- `ChromeStrings` takes a thirteenth required group (`notification`).
- `content_model` depends on `pointycastle`.

## Rejected

- **A package of its own** (`chat_notifications`, d1 b): the model must run
  without Flutter in a background isolate; adapters pull plugins; UI
  packages converge.
- **Plain text in the push** (d4 b): Google and Apple would read messages.
- **A difference in Android's background isolate** (d5 b): a second writer
  to the account cache.
- **All settings on the device** (d7 b): iOS shows the alert itself; the
  server must know a mute.
- **The banner everywhere in front** (d8 b): not what Android does.

## Amendment (2026-12-26, audio, proposed): the sound choice, the group limit, the arbiter's inputs, the tone catalog

Values per platform are the feature table's (`.scratch/audio/table.md`: rows N,
S-01 to S-04, V-48 to V-50).

**The sound is a value, not a flag.**

| Area | Decision |
| ---- | -------- |
| Sound choice | Sealed: default, none, or a tone by an opaque id (an account tone or a system tone), with an optional volume. |
| Shape | `NoticeSound` (`standard`, `none`, `tone(id)`). `NotificationSettings.sounds` is a `NoticeSounds`: one per kind of chat and a map of the chats that have their own. A chat with no entry takes its kind's; an entry of `standard` is a choice and wins over a kind's tone. An entry with no volume takes its kind's volume. |
| Where | In the settings model at the two levels that exist, the chat and the type, read from the same watchable settings value (`ValueListenable<NotificationSettings>`) and resolved chat → type by the model that resolves mute. `NoticeAlert` carries the resolved choice. A topic level arrives with topics. |
| Storage | The host's: on the device or on the server. This ADR's server shape (`notify_settings`, `chat_members.muted_until`) does not change. The example keeps the choice on the device, in the key-value store beside the in-app settings. |
| Fixed-sound platforms | A platform where the app always plays one sound has a policy value for how much of the choice it follows (`NoticeSoundUse`): all, only "none", or nothing. |
| The volume | Gated by the policy on every platform (`choiceVolume`), on in the desktop preset only. A volume of 0 is silence everywhere. |
| The in-app switch | `InAppNotifySettings.sound` stays a switch of its own: off, the alert carries `none`. |

`NotificationPolicy.soundOf` resolves this table (N-01, N-09; V-48, V-50):

| Alert carries | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- |
| in front, a tone chosen | the tone | the app's sound | the tone | the app's sound |
| in front, none chosen | none | the app's sound | none | none |
| hidden, a tone chosen | the tone | the tone | the tone | the app's sound: the page plays it |
| hidden, none chosen | none | none | none | none |
| the volume of the choice | no | no | yes | no |

**When it sounds stays this ADR's.** `NotificationPolicy` decides (the open
chat, another chat, gates, delays, the throttle, the batch rule); nothing
in a player decides.

| Area | Decision |
| ---- | -------- |
| Group limit | In, as on Android (2 sounds per 180 s): one more field of `NotificationPolicy` beside the throttle, its values from the host. |
| New inputs | The gates the policy lacks come in as inputs: a recording and a call from the arbiter's "who sounds now" (mpx ADR 0015), fed by the host as a plain value (`content_model` imports no mpx); the OS quiet modes on Windows and Linux from a host seam; the desktop's "read on arrival" test. |
| Who drops the sound during a recording or a call | `NotificationPolicy`, by the input above. The arbiter's verdict on the claim is only the backstop. One table test owns the rule, here. |
| The web with system notifications denied | The in-app sound still plays, as the reference: it is its own setting. |
| Web tabs of different accounts | Deviation: any two tabs of the app pause each other; the arbiter's cross-tab hand ignores the account. |
| The desktop's sound override by a settings code | Out: samples are the host's already. |

The gates as built (`MessageNotifications`, one table test over rows N-02 to
N-06; the first gate that is closed decides):

| Gate | Input | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- | --- |
| the open chat's message is seen (`openChat`) | `visibleChat`, `readsOnArrival` | visible | visible | read on arrival, else it notifies | visible |
| recording, call (`soundsWhileRecording`, `soundsInCall`) | `NoticeActivity Function()` | silent | silent | silent | silent |
| quiet modes (`quietModes`) | the `QuietModes` seam: do not disturb, presenting, locked, away | none | none | all four; a macOS host gives no seam | none |
| throttle (`soundThrottle`) | — | none | none | 500 ms per chat | 1 s for all |
| group limit (`soundLimit`; a chat's own from the host's `soundLimitOf`) | — | 2 in a group or a channel, then none until 180 s have passed since the last one that sounded | none | none | none |
| what goes with the sound (`silencing`) | — | everything: posted quietly | the sound; a banner stays | the sound | the sound |
| the in-app sound switch reaches a hidden app (`soundSettingAlways`) | — | no | no | yes | yes |

Muted chats and kinds, the user's own messages, catch-ups, edits and reactions
make no alert at all, as before. A message sent silently
(`SyncUpdate.newMessage(silent:)`) makes no sound anywhere; where a banner is
all that shows it, the banner shows with no sound and no vibration.

The defaults checked against rows N-01 to N-04, cell by cell: `openChatSound`
and the in-app defaults stay as they are in all four presets. What changed is
the reach of two of them, `openChat` and `soundSettingAlways` above.

| Cell not built | Why |
| --- | --- |
| Android's hold of 1 s (3 s when online elsewhere), the desktop's of 100 / 500 ms | deferred with d16 |
| iOS: nothing while the app is locked by a passcode | the model has no app lock; a host with one drops the sink's `alert` while locked |
| desktop: other accounts by a setting | one model per account; the host decides which it runs |
| the limit counting a chat with no sound chosen | ours counts sounds that are heard |

**Who plays it.**

| Area | Decision |
| ---- | -------- |
| The alert | The sink's in-app alert goes to the host's cue binding. A tone by id is looked up in the tone catalog and played by the sample player from a file, under the "in-app notification sound" claim (mpx ADR 0018). The arbiter answers per platform: over anything, ducking playback on the desktop. |
| In-chat ticks | Moments of the cue door ([ADR 063](063-audio-in-the-chat.md)). `NoticeAlert.inChat` stays the model's output; the host's sink maps it to the "received in the open chat" moment. "Sent" is a moment raised by the outbox's confirmation, never an alert. `inChatSound` gates both at the host's binding. |
| The alert, as built | `ChatCues.tones` looks the tone up (`PlayableNoticeSound.of`) and raises the notice's moment with the file as `ChromeCue.sample`: the door's guards, the host's switches and the notice slot's use (the claim) hold for it. The vibration is felt at once and waits for no file. A longer tone takes the same path: on Android the sample player itself puts a file too large for the system's pool on a prepared player, so the binding chooses none. |
| Vibration | The haptic kind `notification`, with a `NoticeVibration` by policy: a pattern of waits and pulses or the device's own, and whether it is felt only while the ringer is silent. The modes: the device's own, short (100, 100 ms), long (1 s), only when silent; none is `null`. Presets: the device's own on Android, iOS and the desktop (whose table has no haptic for a notice), 200 / 100 / 200 ms on the web. The host gives the user's mode and the ringer's state as it plays; an unknown ringer counts as not silent. A sink whose device takes no pattern plays the kind. |
| Push | Handing a tone to the system's notification channel stays the host's. |

**The tone catalog** is a host seam in `content_model`:

| Area | Decision |
| ---- | -------- |
| Lists | Tones: id, title, origin (built in, account, system). |
| Resolves | An id to a file, or "not on disk yet". |
| Changes | Adds a tone from an audio file; removes one. |
| Backing | The host's: its account's list and sync; on Android also the system's tones. |
| Missing tone | Falls back to the default sound for that alert. |
| Limits | The limits for a custom tone (size, length, count, MIME types) are one pure check with the reference's values per platform (V-50), used by both "save for notifications" on a message and "upload" in the picker, so the menu item and the tap agree. |
| Names | `ToneCatalog` (`tones`, `load`, `resolve` → `ToneFile` ready / pending / missing, `add` → added or a typed refusal, `remove`), `ToneRules.check` (→ `ToneRefusal`), `PlayableNoticeSound.of(choice, catalog)`. |
| The check | Android: MP3, Ogg, M4A, 100 KB, 5 s, no count limit. iOS and desktop: MP3, 100 KB, 5 s, 100 tones. Web: none is taken, so none is offered. The limits themselves pass; a length that cannot be read does not. A type has one spelling whatever name it came with; the file's extension counts only when the type says nothing. |

**The picker (`chat_ui`),** headless controller first: the scope it edits
(chat or type), the list from the catalog, default and none, upload,
delete, the volume slider where the policy has one. A tap previews through
the sample player marked "the user asked to hear it" (it ignores the
ringer); the preview stops on another row and on leaving. A chrome surface
(sheet or page by platform), with the chrome text root.

The controller as built is `SoundPickerController` with a `SoundPickerPolicy`:

| | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- |
| A choice is saved | on leaving | on confirm | on confirm | at once |
| Tones, upload, delete | yes | yes | yes | no: default or none |
| Volume | no | no | yes; heard on letting go, never 0 | no |
| A chat's "default" | the app's sound, a choice of its own | follows the kind | the app's sound | the app's sound |
| An uploaded tone is chosen | no | no | yes, not played | — |

| Deviation | Why |
| --- | --- |
| The preview stops on leaving everywhere, and on none | N-12: a sound outliving its page |
| A chosen tone that is deleted gives way to the default everywhere, never to no sound | the rule of a missing tone (N-14) |
| A burst of taps on a row is heard once (400 ms) | the preview restarted on each tap |
| A length or size over the limit is refused before the upload everywhere | one check; the user is not made to wait for a refusal |
| A picker that was opened and left saves nothing | a chat that follows its kind keeps following it |

**"Save for notifications"** is a message menu action offered when the
catalog's check passes for that item and the chat allows it (not view once,
not protected), gated by capabilities.

As built: `ToneSaver` answers `MessageMenuSubject.canSaveTone` and saves; the
entry is `MessageMenuEntry.saveTone`. It asks the same `ToneRules.check` as the
picker's upload, where the references offer it by looser limits and refuse at
the tap (N-11). It comes first in Android's menu and in iOS's (after a
sticker's favourite), before the item's rows on the desktop; a browser has
none. Protection denies it as it denies saving. The host feeds `isAllowed`
(R17), and `NoticeToneId` of a tone that is saved already where it can tell.

**The picker's surface.** One `SoundPickerSurface` over the controller, a
`SoundPickerStyle` per platform and a presenter for the form. No recording of
the references exists: the values are read from their sources, unchecked
(`.scratch/audio/sound-picker-line-map.md`).

| | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- |
| Form | page | sheet | box | box, a sheet in a narrow window |
| Mark | radio | check | radio | radio |
| Delete | hold to select, asked | swipe | menu of a secondary click | — |
| Feedback | on the picker's own host, on every platform | | | |

### What it changes above

| Where | Before | Now |
| --- | --- | --- |
| Domain, `NoticeAlert` | "`inApp(sound, vibrate, preview)`, `banner(notice, sound, vibrate)`" with `sound` a boolean | `sound` is the resolved **sound choice** |
| Settings table | per kind: mute and preview (server); per chat: mute (server); "In-app sound, vibrate, preview; in-chat sound" (device) | the settings model gains the sound choice per chat and per type. The three rows keep their place: the server still carries only mute and preview. Where a host keeps the choice is the host's |
| Policy table | `soundThrottle` | gains a group limit beside it |
| Deviations, last row | "Group 'smart notifications', repeat ... none ... deferred (N12)" | the per-group sound limit is in; repeat stays deferred |
| Rule 4 and the sink's `alert` comment | "The open visible chat plays the in-chat sound"; "banner, in-chat, in-app sound only" | unchanged in the model: `NoticeAlert.inChat` stays its output. The host's sink maps it to the cue door's "received in the open chat" moment, gated by `inChatSound` at the host's binding |

### Consequences

- `content_model` gains the sound choice, the tone catalog seam with a fake
  and a contract suite, the limits check, and a policy field.
- The account cache and the backend contract do not change for the choice.
- A table test per policy value (V-48 to V-50 and the notification gates),
  checked against the feature table's rows N.

### Open

- A host that wants the choice on every device adds its own server columns
  and a wider `notify_settings` update; none of that is designed here.
