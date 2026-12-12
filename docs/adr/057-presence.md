# ADR 057: Presence: send actions and user status

Who is in a chat and what they are doing: the **send actions** of a chat's
members (typing, uploading, choosing a sticker, recording) and the **user
status** of the people the screens show (online, last seen). Both are
ephemeral: nothing of them is stored on the device or in the account's
update log. One model per account (`Presence`, `content_model`) keeps
their lives, expiry, throttles and the device's own heartbeat over one seam
(`PresenceSource`); widget-free rules in the root package decide the form
of each line; the skin (`chat_ui`) draws indicators and words.

**Status**: Proposed (2026-12-11, presence)  
**Date**: 2026-12-11  
**Amends**: [ADR 053](053-account-sync.md) (S10's scope: presence is not in
the log; `ChatSummary.peer`)  
**Relates to**: [ADR 055](055-chat-list-engine.md) (the row's activity is
read beside `ChatListRow`, not stored in it),
[ADR 051](051-local-message-cache.md) (the `chat_summaries` column joins the
disposable group), [ADR 020](020-package-topology.md) (no new edge),
[ADR 030](030-testing-policy.md) (fake and contract),
[ADR 031](031-localization-accessibility-and-input.md) (words from the host)

Notes: the reference survey (send action kinds, sending and receiving
rules, strings, indicators, the status ladder, the own heartbeat, the online
dot, Supabase Realtime limits) is `.scratch/presence/research.md`; the spec
with its decisions d1–d12 is `.scratch/presence/spec.md`. Every policy value
below was re-read in the reference checkouts on 2026-12-11; the citations
are in [Policy per platform](#policy-per-platform).

## Context

The chat header's subtitle was a fixed string and the chat list had no
typing line and no online dot (`.scratch/sync/chat-list-micro.md` C1, C2).
The reference clients agree on the shape: a send action lives a few seconds
on the receiver unless refreshed, the sender throttles its own sends, the
device tells the server it is online with a heartbeat while in front and
offline once after it leaves, and other users' statuses are pushed and
decided locally as `until > serverNow`. They disagree on the timings, which
the maintainer chose to keep per platform (d2).

Our server is Supabase. Realtime replays nothing a dropped socket missed
(ADR 053 rule 5), so a device must ask for statuses again on every show and
every resubscribe, where the reference relies on its session replay.

## Decision

### Rules

1. **Not in the log.** Send actions and statuses never go to the update log
   or the account cache. Statuses live in memory.
2. **Sending throttle.** One action per chat per kind at most once per the
   preset's window (typing, uploads and sticker choice each their own).
   Never to the saved chat, a chat the user cannot write to, or while a
   message is edited (the host's `canSendActions`). Never to a direct
   chat's peer offline for more than 30 s, or whose hidden status is
   coarser than recently (every client's guard).
3. **Received life.** An action lives the preset's life from its last
   refresh (a game its own), is refreshed by the same action again, removed
   by a cancel, and removed when a message from that user arrives in that
   chat.
4. **Several in a chat.** Every actor is kept, in first-heard order; a group
   line names the first two by first name, then "and N more". Two or more
   actors read as typing whatever their kinds.
5. **Own status heartbeat.** Online after the preset's delay once shown,
   again every heartbeat; offline once after the preset's delay once
   hidden; a show within the delay cancels it. A failed online is sent
   again after 5 s.
6. **Others' status.** Online while `until` is ahead of the server's clock;
   a local timer at `until` turns it into last seen at `until` (a killed
   client never sends offline).
7. **Lifecycle.** Hide: the user's cancellable actions are cancelled,
   every received action is cleared at once, offline after the delay, the
   group polls stop. Show and resubscribe: online, every watched status and
   group count asked again (deliberate deviation, same reason as ADR 053
   rule 5).
8. **Typing replaces, never mixes.** Header: connection status > send
   action > status line. Row: send action > preview (drafts included).
9. **No explicit typing cancel (d3).** Typing and uploads end by the
   receiver's life or the message that follows; only a sticker choice and a
   recording send a cancel when the user stops (or sends).
10. **Privacy (d6).** A user who hides their last seen time reads as a
    bucket (recently, within a week, within a month, long ago); after their
    message or send action they read online for the preset's inferred
    online (30 s; web 60 s). A user with an exact status is never inferred.
11. **Group online (d9).** A watched group's member and online counts are
    asked on watch and polled at the preset's interval while shown; the
    header reads "N members, M online" when M > 1, M at most N.

### Layers

```
host (example)        Supabase adapter (user:<id> broadcast channel, RPCs), demo presence,
                      lifecycle, composer / outbox / sticker panel feeds
  │ implements        ▼
seam (content_model)  PresenceSource: listen(onSignal, onLink), statuses, chatOnline,
                      setOnline, sendAction
  │ used by           ▼
model (content_model) Presence: activityOf, statusOf, onlineOf, watchUsers, watchChat,
                      heardMessage, shown / hidden / userActive, userActed / userStopped /
                      messageSent; OwnPresence; SendActionThrottle; PresencePolicy
  │ read by           ▼
rules (root)          ChatActivityLine.of, StatusLine.of (+ nextChange), GroupStatusLine.of,
                      SendActionIndicatorKind.of, PresenceWording
  │ drawn by          ▼
skin (chat_ui)        indicators, the header subtitle, the row's preview swap, the online dot
words (chrome_foundation) PresenceStrings, tokens
```

### Domain (`content_model`, `src/presence/`)

| Type | Shape |
| --- | --- |
| `SendActionKind` | enum of twelve kinds with a wire `value`; an unknown wire kind reads as `typing`; `cancels` (sticker, recordings), `isUpload` |
| `UserId` | extension type over `int` (the backend's `users.id`) |
| `SendAction` | `(chat, user, name, kind)`; `name` is the first name the server sent with it |
| `ChatActivity` | the actions alive in one chat, first heard first; `ChatActivity.none` |
| `UserStatus` | sealed: `online(until)`, `offline(lastSeen)`, `recently`, `withinWeek`, `withinMonth`, `longAgo`; `isOnlineAt`, `isHidden` |
| `PresenceSignal` | sealed: `action(SendAction)`, `cancel(chat, user)`, `status(user, UserStatus)` |
| `ChatOnline` | `(members, online)` of a group |

A send action carries no time: the model keeps when it was last heard
beside it, so a refresh changes nothing a listener reads.

### Seam

```dart
abstract interface class PresenceSource {
  void Function() listen({
    required void Function(PresenceSignal signal) onSignal,
    required void Function({required bool up}) onLink,
  });
  Future<Map<UserId, UserStatus>> statuses(Iterable<UserId> users);
  Future<ChatOnline> chatOnline(CachedChatId chat);
  Future<DateTime> setOnline({required bool online}); // answers the server's time
  Future<void> sendAction(CachedChatId chat, SendActionKind? kind); // null cancels
}
```

`PresenceUnreachable` for transport failures; any other throw is a refusal,
reported to the host's `onFailure`. Presence never retries a send action
(the next supersedes it) and retries the online after 5 s. The answer to
`setOnline` sets the device's offset from the server's clock, which every
`until` is read on. `FakePresenceSource` and `PresenceSourceContract` are in
`content_model/testing.dart`.

### The model

`Presence` (one per account, made beside `AccountSync`, starts hidden):

- `activityOf(chat)`, `statusOf(user)`, `onlineOf(chat)`: one listenable per
  chat or user, so one typing chat rebuilds one row.
- `watchUsers(users)` / `watchChat(chat)`: reference-counted watches,
  returning their release. Every user watched in one turn is asked in one
  request.
- `heardMessage(chat, user)`: the host calls it for every committed
  incoming message (rule 3, and the inferred online of rule 10).
- One expiry timer per chat (its earliest action), one status timer per
  user (the end of an online grant, or of an inferred online).
- `OwnPresence` and `SendActionThrottle` are the two own parts, each usable
  and table-tested alone; `Presence.userActed(chat, kind, {peer})` adds the
  quiet-peer guard of rule 2 before the throttle.

The model is plain Dart: `package:listen` notifiers, `dart:async` timers, an
injected `now`. Its table tests run on `fake_async`.

### Rules for the line (root package, `lib/src/presence/`)

| Rule | Decides |
| --- | --- |
| `ChatActivityLine.of(activity, kind:)` | `none` / `private(kind)` / `one(name, kind)` / `two(a, b)` / `many(a, b, more)`; a channel shows none; a game never shows (d8) |
| `SendActionIndicatorKind.of(kind)` | dots (typing, location, contact, two or more actors), record (voice), round (record or upload round), upload (photo, video, file, audio), eyes (sticker; leading the words, d10) |
| `StatusLine.of(status, now:, serverOffset:)` | `unknown` / `online` / `todayAt` / `yesterdayAt` / `dateAt` (within 365 days) / `yearDateAt` / the four buckets; `nextChange` is the online's end, the midnight after today or yesterday, a date's 365th day |
| `GroupStatusLine.of(counts)` | `unknown` / `members(n)` / `membersOnline(n, m)` when m > 1, m capped at n |

Each rule's `words(PresenceWording)` puts the line together from the
host's words. `PresenceWording` is defined in the root package with the
member names of the spec's `PresenceStrings` (spec §6), plus the members
lines and the three date forms. `chrome_foundation` depends on no workspace
package, so its `PresenceStrings` cannot implement it; the skin (`chat_ui`)
adapts one to the other: `PresenceStringsWording(presence, chatList)` (times and dates from `ChatListStrings`), with `labelOf(line)` for the `ChatActivityLabel` it draws.

The ladder is the same on every platform (d5): no "just now" or "N minutes
ago". iOS, desktop and web have those phrases; the maintainer chose the
ladder that changes only at an online's end and at midnight, so a header
re-arms one timer, not one a minute.

### Policy per platform

`PresencePolicy.android` (= `standard`), `.ios`, `.desktop`, `.web`. A
browser takes `web` at every width and with every input: tweb's values do
not depend on either (its heartbeat interval and blur handling are
unconditional), and web is never the desktop preset.

Path prefixes: **A** `Telegram/TMessagesProj/src/main/java/org/telegram/`,
MC = `A:messenger/MessagesController.java`; **I** `telegram-ios/submodules/`;
**D** `tdesktop/Telegram/SourceFiles/`; **W** `tweb/src/`.

| Value | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- |
| typing window | 5 s (A:ui/Components/ChatActivityEnterView.java:6025) | 1 s (I:TelegramCore/Sources/State/PeerInputActivityManager.swift:49) | 5 s (D:api/api_send_progress.cpp:23) | 6 s (W:components/chat/input.ts:4184) |
| upload window | 4 s (A:messenger/DownloadController.java:1397, 1410) | 5 s, an ongoing activity re-sent (I:TelegramCore/Sources/State/PeerInputActivityManager.swift:382-391) | 5 s (api_send_progress.cpp:23) | 5 s (W:lib/appManagers/appMessagesManager.ts:15007) |
| sticker window | 2 s (A:ui/Components/EmojiView.java:10293) | 1 s (PeerInputActivityManager.swift:49) | 5 s (api_send_progress.cpp:23) | 6 s ours: web never sends it (receive only, W:lib/appImManager.ts:3880) |
| action life | 5.9 s (MC:10814-10820) | 8 s (PeerInputActivityManager.swift:334) | 6 s (D:history/view/history_view_send_action.cpp:26) | 6 s (W:lib/appManagers/appProfileManager.ts:1668) |
| game life | 30 s (MC:10816) | 8 s (default) | 10 s (history_view_send_action.cpp:38) | 6 s (default) |
| heartbeat | 55 s (MC:10558) | 30 s (I:TelegramCore/Sources/State/ManagedAccountPresence.swift:48) | 120 s (D:mtproto/mtproto_config.h:20) | 50 s (W:lib/appImManager.ts:3582) |
| online after shown | 1 s (MC:10557) | at once (ManagedAccountPresence.swift:45-56) | 1 s (`onlineFocusTimeout`, mtproto_config.h:23) | at once (W:helpers/idleController.ts:23-28) |
| offline after hidden | 2 s (MC:10581) | at once (ManagedAccountPresence.swift:57-60) | 5 s (`offlineBlurTimeout`, mtproto_config.h:21) | at once, on blur (idleController.ts:23-25) |
| idle offline | never | never | 30 s (`offlineIdleTimeout`, mtproto_config.h:22; D:api/api_updates.cpp:1003) | never |
| online retry | 5 s (MC:10574, 10593) | 5 s (Android's) | 5 s (Android's) | 5 s (Android's) |
| inferred online | 30 s, hidden users only (MC:10749, 19071-19072; A:messenger/LocaleController.java:2967-2973) | 30 s, `recently` only (I:TelegramStringFormatting/Sources/PresenceStrings.swift:618-623) | 30 s (D:data/data_user.cpp:45) | 60 s (W:lib/appManagers/appUsersManager.ts:1096) |
| quiet peer | 30 s (MC:11432-11434) | 30 s | 30 s (`kSendTypingsToOfflineFor`, api_send_progress.cpp:24) | 30 s (Android's) |
| group online poll | 300 s (MC:10783) | 30 s (I:TemporaryCachedPeerDataManager/Sources/PeerChannelMemberCategoriesContextsManager.swift:89-95) | 60 s ours (see deviations) | 60 s (W:components/chat/topbar.ts:1748; `getOnlines` cached 60 s, appProfileManager.ts:1295) |

The group header rule: "N members, M online" when M > 1, M capped at N in a
supergroup (A:ui/Components/ChatAvatarContainer.java:1314-1373; the user
counts while online, :1517-1519). The status ladder:
A:messenger/LocaleController.java:2634-2677 (its minutes branch is
commented out, :2648-2655); buckets :2957-2997.

### The direct chat's user (`ChatSummary.peer`)

`ChatSummary.peer` (`UserId?`) is the other member of a direct chat; null for
groups, channels and the saved chat. It is stored in the account cache's
`chat_summaries.peer_user_id` (nullable, last column). A host's step adds
the column inside `AccountCacheMigration.step`; a failure drops only the
cache group (ADR 051). A row stored before the column reads null and the
next page of the list fills it. Statuses are keyed by user, so one user
online lights every row and header that shows them.

### Backend contract (Supabase; applied by the user)

| Piece | Shape |
| --- | --- |
| `user_status` | `(user_id pk, online_until, last_seen_at, last_seen_privacy)`; RLS on, no direct client access |
| `update_status(p_offline)` | security definer: online grants `now() + 70 s` (d4); offline sets `last_seen_at`; `realtime.send` of the status to `user:<id>` of every co-member of direct chats and of groups up to 200 (d12), as a bucket to those the privacy setting hides it from; answers the server time |
| `send_chat_action(p_chat_id, p_kind)` | security definer: a member allowed to write; kind checked, null cancels; at most one per second per chat per caller; `realtime.send({chat_id, user_id, name, kind}, 'action', 'user:<member>')` to every other member of chats up to 200 members, none above (d12) |
| `get_statuses(p_user_ids)` | rows for users sharing a chat with the caller, buckets where privacy hides the time |
| `get_chat_online(p_chat_id)` | `{members, online}` for a member of the chat |
| Topic | `user:<users.id>`, private; Realtime authorization by RLS on `realtime.messages` (select only, the own topic, broadcast) |
| Dialogs | `peer_id` for direct chats (already in `load_dialogs`) |
| Never | nothing in `user_updates` |

### Privacy (d6)

A "Last seen & online" setting (at least everybody / nobody) in the
example's settings. The server hands a hidden user's status to others as a
bucket; the model infers online for the preset's window after the hidden
user's message or action (rule 10). The rules read buckets as their own
lines.

## Deviations from the reference

| Where | Reference | Ours | Why |
| --- | --- | --- | --- |
| Statuses after show / resubscribe | not re-fetched (session replay) | every watched status and group count asked again | Supabase Realtime replays nothing |
| Received actions on hide | expire on their own | cleared at once | nothing can refresh or cancel them while the socket may be dead |
| Others' `until` | Android waits for the server's offline push | a local timer at `until` (iOS, desktop, web) | a killed client never sends offline |
| Yesterday across the new year | Android compares day of year within one year, so Dec 31 is not yesterday on Jan 1 | the calendar day before | the reference's comparison is a slip, not a rule |
| Desktop group poll | none: desktop counts pushed statuses of loaded members | 60 s, as web | our model does not hold member lists; the server counts |
| Web sticker window | web never sends a sticker choice | 6 s (its typing window) | d8 sends it everywhere |
| Ladder on iOS, desktop, web | "just now", "N minutes / hours ago" | the Android ladder everywhere | d5 |
| Online retry off Android | each client its own transport retry | Android's 5 s | one rule; no other client states one |

## Consequences

- The header and the row read presence beside the summary: `ChatListRow`
  is unchanged and a typing chat rebuilds one row.
- A host feeds the lifecycle, the composer, the outbox and the sticker panel
  into one object; nothing else knows presence exists.
- The account cache gains one nullable column; an old row reads null.
- The demo needs its own `PresenceSource` (peers type before they post).

## Rejected

- **Presence in the update log**: a typing burst would move every member's
  cursor; ADR 053 rule 1 keeps the log to what must be seen.
- **Supabase Presence (track / untrack)**: five calls per 30 s per client,
  state per channel topic, one channel per chat past the 100 channels per
  connection.
- **One Android preset everywhere** (d2 a): the maintainer chose the
  reference's per-platform timings.
- **Minute phrases** (d5 b): a timer a minute per header for little news.

## Wiring notes (2026-12-11)

How the example and the backend carry the decision; no rule above changes.

- **Backend.** Migration `20261211000000_presence.sql`: the RPCs of the
  contract plus `set_last_seen_privacy` / `get_last_seen_privacy`; times on
  the wire in Unix milliseconds; a status is `{user_id, kind, until?,
  last_seen?}`, an action `{chat_id, user_id, name, kind}` (a null kind
  cancels). A hidden user's bucket is the age of their last seen (3, 7, 30
  days); `get_chat_online` counts a hidden member only for themselves. A
  cancel is never rate limited. The client follows `user:<id>` as a
  private channel (`BackendTransport.followBroadcast`).
- **Host.** `AccountPresence` beside `AccountSync`: the lifecycle (a
  desktop app and a browser go hidden on blur, a phone on leaving the
  screen), pointer and key input as activity where the preset has an idle
  rule, the sync engine's committed incoming messages as heard, the chat
  list's rows as watches (`ChatListPresence`), the outbox's uploads as
  upload actions. The composer and the sticker page feed one
  `ChatPresenceFeed` per open chat; nothing is sent while the app is
  hidden.
- **Header motion.** `StatusLineMotion.android` everywhere but an iPhone,
  which takes `ios`.
- **Diagnostics.** The own heartbeat and send actions are reported under a
  new `presence` category (ADR 050 amendment of the same date).
- **Tests.** The host's integration tests run without presence (an
  online peer's grant is a timer that would outlive them); presence has
  its own end-to-end tests over the demo source.
