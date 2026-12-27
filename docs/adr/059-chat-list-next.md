# ADR 059: The chat list's next features: swipe actions, archive, folders, counters, badges

The chat list gets five more parts:

- **swipe actions**: one command a row offers to a horizontal swipe;
- **a real archive**: its row, its page, hidden above the list and shown
  by a pull;
- **user folders** (chat filters): saved predicates over the chat
  summaries with their own pins, shown as tabs over a pager;
- **the counter roll**: one headless roll for the row's count, the tab
  counters and the chat's side controls;
- **the reaction badge**: a heart beside the mention mark.

Each follows ADR 055's layering. The rules (which row swipes, when the
pager has the drag, what a folder includes, what a counter counts) are
widget-free, in the root package or `content_model`. `chat_ui` draws
them, and `chrome_foundation` holds the roll and the marks.

**Status**: Proposed (2026-12-11, chat list next)  
**Date**: 2026-12-11  
**Amends**: [ADR 055](055-chat-list-engine.md) (what a list shows is a
`ChatListScope`, a folder or a filter, not a `ChatFolder` alone; see the
amendment there)  
**Relates to**: [ADR 053](053-account-sync.md) (filters are account data
in the update log; `ChatSummary` gains `contact` and `bot`),
[ADR 054](054-chrome-menu-family.md) (the tab and archive menus),
[ADR 056](056-peek.md) (no swipe while a peek is up),
[ADR 045](045-bulletins.md) (Undo and hints on the list's own host),
[ADR 020](020-package-topology.md) (no new edge),
[ADR 031](031-localization-accessibility-and-input.md) (words, RTL,
shortcuts), [ADR 030](030-testing-policy.md) (table tests, burst tests)

Notes: the spec with the maintainer's decisions d1–d16 is
`.scratch/chat-list-next/spec.md`. The reference survey is
`.scratch/chat-list-next/research.md`: every value below with its
file:line in the Android client, and the iOS, desktop and web clients
beside it. ADR 058 is taken by the notifications spec, so this one is 059.

## Context

The list could open chats, select, pin, mute, mark, archive and delete
(ADR 055), but only through selection and its menu. The archive row
summed messages and dated itself, and nothing could open it. No user
folders existed. The unread badge was static. The "@" sat in a pill, and
unread reactions, though the summary carried them end to end, were never
drawn.

The reference has one shape for each of these, and our code already took
the word "folder" for the API's `folder_id` (main or archive): our
`ChatFolder`. A user's folder in the reference is a dialog filter. A chat
is in one `folder_id` but in many filters at once.

## Decision

### Naming (d1)

| Concept | Code | UI |
| --- | --- | --- |
| main list or archive (one per chat) | `ChatFolder` (unchanged) | "Chats", "Archived chats" |
| a user's saved predicate with pins (many per chat) | `ChatFilter`, `ChatFilterId`, `ChatFilters` | "folder" |
| what one list shows | `ChatListScope`: `ChatListScope$Folder(ChatFolder)` or `ChatListScope$Filter(ChatFilterId)` | a tab |

Not "view": `ChatListView` is the widget.

### Layers

```
host (example)      settings (swipe action, archive hidden, count muted chats), archive page,
                    notices, backend adapter, the demo's filters and reactions
chat_ui             ChatListSwipeCell, ChatListArchivePull, ChatListFilterTabs,
                    ChatListFilterPager, ChatListBadgeStrip
root package        ChatSwipeAction, ChatSwipeActionOf, ChatListSwipe (session) + ChatListSwipePolicy,
                    ChatListArchiveRow + ChatListArchivePull + ArchivePullPolicy, ChatListArchiveSummary,
                    ChatListScope, ChatFilterCounter, ChatListRow.reacted
content_model       ChatFilter (+ includes), ChatFilters, SyncUpdate filters kinds, SyncStore filters,
                    ChatSummary.contact / bot
chrome_foundation   ChromeCounterRoll, ChromeCounterMotion, ChromeCounterBadge;
                    ChromeIconId.reaction / mention; tokens and strings
```

### Rules

1. **One swipe action per list, chosen by the user**, kept on the device
   (d8). The default is change folder when the account has folders, else
   archive (d3). Change folder without folders reads as archive.
2. **The row swipe and the folder pager exclude each other**:

   | Action | Where | The horizontal drag goes to |
   | --- | --- | --- |
   | change folder | any tab | the pager |
   | archive | "All chats" | the row |
   | archive | a user folder | the pager |
   | pin, read, mute, delete | any tab | the row |

3. **No swipe** while selecting (a touch that began while selecting
   included), while a peek is up, while an open runs, while rows slide,
   while another swipe-out finishes, in pickers, archive on the saved
   chat, archive inside a user folder.
4. **Commit** past 0.45 of the width, or a fling of at least 3500 px/s
   along x, faster along x than across. Pin, read, mute and delete run on
   release and spring back in 200 ms. Archive and unarchive fly out, and
   the rows below rise in 180 ms; the list keeps the row's slot until the
   command's change lands.
5. **Felt**: a selection tick at each crossing of the threshold.
6. **The archive row** counts unread archived chats, always grey (d6).
   Mentions add to it, and it is drawn in the mention style when they
   outnumber. It has no date. Its title list is up to 150 characters,
   with unread titles in bold.
7. **Hidden archive** (d7). Pinned is the default. Hiding shows a hint
   without Undo. Each platform reveals it its own way:

   | Platform | Reveal |
   | --- | --- |
   | Android | a pull past 0.85 of the row held 220 ms, felt on arm and disarm |
   | iOS | a 40 pt overscroll |
   | desktop and web | none: hiding moves the archive into the header's menu |

   Scrolled fully away, the row hides again; scroll to top skips it.
8. **The archive page** has no tabs and no pull. Every row's swipe is
   unarchive. It closes when a multi-select unarchive empties it.
9. **Folder counters count unread chats** (d13). "All chats" leaves out
   archived chats, and muted chats unless the user counts them. A muted
   chat with mentions counts.
10. **A folder's own pins** order its chats first, by rank. Pinning in a
    folder pins there only, at most 100.
11. **Counter roll** (d14), the row's preset:

    | Change | Motion |
    | --- | --- |
    | 0 → n | 220 ms with overshoot |
    | n → 0 | 150 ms |
    | n → m | 430 ms: changed digits travel 17 within the first half, the pill's width follows from the end edge, a 1.10 bump at the middle |
    | a row rebound to another chat | no roll within 100 ms |

12. **Reaction heart** shows while there are unread reactions. It never
    shows on the saved chat, the archive row, a failed row or a chat
    with no message. It is red (#EB5E5E), grey when muted, and scales in
    over 220 ms with overshoot and out over 150 ms. A count change draws
    nothing new. The "@" is the blue mention glyph with no pill, muted
    or not (d15). Order from the end: count, "@", heart, each a gap of
    4.333 on.

### Counter roll: what is shared (the reuse survey)

The reference has three counters with a roll:

- the row's own count;
- the folder tab's count;
- the side controls' `CounterView`.

All three are one shape. A pill's drawn width lerps inside a fixed box,
digits split into stable, out and in by position, and the pill scales in
and out. They differ only in values (travel, bump, timing, clip, skip,
anchor). So there is one headless `ChromeCounterRoll`, a
`ChromeCounterMotion` value with the presets `dialogRow`, `tab` and
`sideControl`, and one `ChromeCounterBadge` painter. The example's
`ChatSideControlCounter` keeps its look and its test seam on it.

Kept apart:

- `ChromeNumberText` / `ChromeNumberRoll`: text with no pill. Its rule is
  different: 150 ms, no bump, and a new last digit rolls alone. It
  serves the selection count and "N of M".
- `ChromeRollingText`: words, not digits.
- `ChatListBadge`: the static pill, still the failed "!".

A roll's text layers are laid out whole, with the hidden characters
transparent. The stable, in and out layers line up digit for digit
whatever the font's advances.

### Swipe policy presets (d2)

| Preset | Shape |
| --- | --- |
| `$Android` | one configurable action from the end edge |
| `$IOS` | Android's, for now; the reference's two sets with a full swipe are a later preset |
| `$Desktop` | one quick action, off by default, touch and trackpad pans |
| `$Web` | none; a touch device at compact width takes `$Android`'s shape (by width and input class, never the desktop preset) |

### What a folder includes (d10 b)

`ChatFilter.includes(summary)` follows the reference's order for the
kinds we have:

- included kinds: contacts, non-contacts, groups, channels, bots;
- exclusions: muted, read, archived;
- always and never sets of chats.

A muted chat with mentions is kept by "exclude muted". "Exclude read"
keeps marked and mentioned chats.

`ChatSummary` gains `contact` (the direct chat's peer is in the user's
contacts; the saved chat counts) and `bot` (the peer is a bot). The
backend gains a contacts table with add / remove / list RPCs; the demo
log adds and removes a contact (`setContact`). The example's page to add
and remove a contact through chrome surfaces comes with the editor
(L11).

### Backend contract for filters (d11)

| Part | Contract |
| --- | --- |
| tables | `chat_filters` (user, id 2..255, position, title 1..12, `include_kinds` text[] of `contacts`, `non_contacts`, `groups`, `channels`, `bots`, the three exclude flags); `chat_filter_chats` (user, filter, chat, role `always` / `never`, `pinned_rank` for an always-shown chat that is pinned); `contacts` (user, contact) |
| RPCs | `get_chat_filters()`, `save_chat_filter(p_filter)` (whole), `delete_chat_filter(p_id)`, `reorder_chat_filters(p_ids)`, `pin_in_filter(p_filter, p_chat_id, p_pinned)`, `reorder_filter_pinned(p_filter, p_chat_ids)`; `get_contacts()`, `add_contact(p_user_id)`, `remove_contact(p_user_id)` |
| log | each change of the filters logs one `filters` update for the user: the whole list (it is small); a no-op logs nothing. A contact added or removed logs a `chat_summary` of each direct chat with that user. A chat the user leaves leaves their filters (one `filters` update) |
| summary | a dialog carries `contact` (the other member is the caller's contact; the saved chat counts) and `bot` (the other member's `users.flags` BOT bit) |
| limits | 10 folders (`filter_limit`); 100 chats named, always shown and pinned together (`filter_chat_limit`, a pin past it `pinned_limit`) |
| access | RLS: own rows to read; writes only through the RPCs; `anon` calls none |

The migration is `example/supabase/migrations/20261212000100_chat_filters.sql`,
its pgTAP `example/supabase/tests/database/chat_filters.test.sql`.
Migrations are applied by the user, never by an agent.

### Filters: the engine (L8, L9) and the API the tabs build on

| Layer | Piece |
| --- | --- |
| content_model | `ChatFilterId`; `ChatFilterKinds` (bits as the reference's: contacts `0x01`, non-contacts `0x02`, groups `0x04`, channels `0x08`, bots `0x10`; `ChatFilterKinds.of(summary)` is a chat's one kind, a bot before a contact); `ChatFilter` (`includes` in MC:1309-1370's order, `select` in its own order, `namedCount`, `copyWith`, `titleLimit` 12); `ChatFilters` (`put`, `remove`, `reorder`, `byId`, `nextId`, `ids`) |
| content_model | `SyncUpdate.filters` (the whole list); `SyncSource.filters()` asked beside the first page on a start without state and after too long; `SyncStore.readFilters()`; `SyncApplication.filters` / `SyncCommit.filters` (null: unchanged; the last filters update of a write wins); `ChatList.filters` (a `ValueListenable`) |
| account_cache_drift | `chat_summaries.contact` / `.bot`, `chat_filters` (in the cache group: a failed step drops it with the rest) |
| root | `ChatListScope` (`folder`, `filter`, `main`, `archive`, `select`); `ChatFilterCounter(countMuted:).count(scope, chats, filters:)`; `ChatListDataSource.filters`, `chatsOf(scope)`, `addFiltersListener`; `ChatListController.scope`, `showScope`, `addScopeListener`, `ChatListBackStep.allChats`; `ChatListCommands.saveFilter`, `deleteFilter`, `reorderFilters`, `addToFilter`, `removeFromFilter`, and `setPinned` / `reorderPinned` with `scope:`; `ChatFilterWrite`; `ChatListLocalChanges.putFilters` / `settleFilters` / `applyFilters`; `ChatListActionPolicy.filterLimit` / `filterChatLimit` |
| chat_ui | `ChatListView` shows the controller's scope (the archive row only on the main list) |
| example | `BackendAdapter.filtersOf`, `SyncSource$Supabase.filters` (`get_chat_filters`), `AccountCommands$Supabase.filter` (the five RPCs); `SyncSource$Fake` filters (`demoFilters`, "Personal" and "Unread", appended as a `filters` update on a first run), contacts (`setContact`), the bot chat "Helper Bot"; `AccountCommands.filter`, settled by `ChatListFilterWrites`, `ChatListDependencies.accountCommands`; the app database at version 4 |

How the tabs (L10) and the pager (L11) use it:

- **The strip's tabs** are "All chats" (`ChatListScope.main`) and
  `data.filters.all` in order, each `ChatListScope.filter(id)`; it shows
  when `data.filters` is not empty and follows `addFiltersListener`.
- **A tab's counter** is `ChatFilterCounter(countMuted: setting).count(
  scope, data.chats, filters: data.filters)` over the list as shown
  (local changes included), recounted on the chats and filters listeners.
- **A page** of the pager is a `ChatListView` over one data source and a
  controller per scope (`ChatListController(scope: …)`), so each keeps its
  own offset and selection; or one controller whose `showScope` the pager
  drives. The view reads only `controller.scope`.
- **Back** asks `controller.backStep`: `allChats` on a filter page.
- **Pins in a tab** go through `setPinned(…, scope: controller.scope)` and
  `onReorderPinned: (order) => commands.reorderPinned(order, scope:
  controller.scope)`; `ChatListScope.select` already gives the rows the
  filter's own ranks, so a lift moves among them.
- **The editor (d12 b)**: a preset is a `ChatFilter` with
  `id: data.filters.nextId` and a title, saved by `saveFilter`; rename is
  `saveFilter(filter.copyWith(title: …))`; reorder is `reorderFilters`;
  delete is `deleteFilter`; "Add to folder" is `addToFilter(selected, id)`.
  A refusal (`filterLimit`, `filterChatLimit`, `pinLimit`) is a notice on
  the surface's own host. A title outside 1..12 characters throws: the
  form checks it first.
- **Demo**: `ChatFilterKinds.contacts` and `.bots` already sort the demo's
  chats (Ada and the saved chat are contacts, "Helper Bot" is a bot); a
  contact is added or removed by `SyncSource$Fake.setContact`, by
  `add_contact` / `remove_contact` on the backend.

Filter notes (deviations and choices):

- **A pin is always shown.** A filter's pinned chats are part of what it
  names (`pinned` and `always` are disjoint, `never` holds neither), as
  the reference's pinned dialogs are added to its include list. An unpin
  takes the chat out of the filter's named chats: its rule alone decides
  it then (the reference keeps it in the include list).
- **Reorders put the unnamed first**: `reorderFilters`, a filter's pinned
  order and the backend's `reorder_*` keep the entries the order does not
  name first (made since, on another device), then the named ones in
  order, as `reorder_pinned_chats` does for a folder.
- **The saved chat is a contact**: the backend reports it so, so
  `ChatFilter.includes` needs no saved-chat rule.
- **Filter writes are not in the outbox's action log** yet: a write the
  server does not take now is answered not applied, and the server's
  filters show again (`ChatListLocalChanges.settleFilters`). The chats'
  own commands stay in the log.
- **Contacts on the device** are only the summary's flag: no contacts
  list or contacts page in the engine. `get_contacts` serves a host's own
  page.

### The archive (L3, L4)

| Layer | Piece |
| --- | --- |
| root | `ChatListArchiveSummary.of(chats)`: the count is the unread archived chats (muted and marked included; research §2.1, MS:2961-3070), no date (DC:4205; `newest` is for an order), the titles joined by ", " until the line passes 150 characters, a chat with unread messages bold (DC:1152-1210), `unread` for "mark all as read" |
| root | `ChatListArchiveRow` (`pinned`, `hidden`, `shown`; DA:718-720) on `ChatListController.archiveRow`, with `hideArchive`, `pinArchive`, `revealArchive`, `concealArchive`, `addArchiveListener`, and `archiveHidden` at construction; the archive row's swipe (`ChatSwipeForm.hideArchive` / `pinArchive`, chat null) runs them in `commitSwipe` |
| root | `ChatListArchivePull` (the pull, headless: the finger's share, arming, the release's outcome once per pull) and `ArchivePullPolicy` |
| chrome_foundation | `ChatListArchiveStrings` (`ChatListStrings.archive`), tokens `archiveAvatarHidden`, `archivePull` `0xFFC6C9CC`, `archivePullArmed` `0xFF229AF0`, `ChromeArchiveTiming`; the pull's arm and disarm play `ChromeHaptics.threshold` (one haptic for "a drag crossed the line its release acts on") |
| chat_ui | `ChatListArchiveCell(summary:, hidden:)`, `ChatListArchiveAvatar` (the grey circle grows over the hidden blue, 230 ms ease out quint; DC:4944-4966), `ChatListArchivePullCover`; `ChatListView.archivePull`, `archiveMenuLook`, `onMarkArchiveRead`; the row's menu on a long press or secondary click through the chrome menu family |
| example | `ArchiveHiddenSetting` (d8 a), the archive page (`ChatListScreen(folder: ChatFolder.archive)`), closing when an unarchive empties it (DA:9097-9124) with the Undo on the list below (dart-flutter §10.3, "feedback carried in the result"), the notices (UV:890-912), the header's archive entry where there is no pull |

Pull presets (research §2.2):

| Preset | Arms | Resistance | Past the row | Back |
| --- | --- | --- | --- | --- |
| `$Android` | 0.85 of the row, held over 220 ms from 4 into it (DA:4192-4209, PFD:35-39) | `0.45 − 0.25 k` (DA:4143-4156) | a band of 72: `0.2 (1 − o / 72)` (DA:4221-4227) | `max(100, 350 − 120 o / 72)` ms; 250 ms ease out quint otherwise |
| `$IOS` | 40 into the row, no wait (ChatListControllerNode.swift:2152-2268) | 0.52 (the edge's rubber band at its start) | the platform's overscroll | as Android |
| `$Web` / `none` | no pull: a hidden archive leaves the list for the host's menu | | | |

`ArchivePullPolicy.forPlatform` picks the web's by its live input and
width (a touch device at compact width pulls as Android), never the
desktop's. A fling or a jump from below stops under a hidden row; only a
drag pulls it, as the reference's list stops at position 1. A hidden row
that comes or goes (the first archived chat, the archive emptied) shifts
the list at layout so the rows stay put; a short list gets room below so
the row can stay above the top.

Archive notes (deviations):

- **Mention style.** The reference's archive row sets its mention count
  to 0 (DC:3334-3338), so its "mention style when mentions outnumber"
  (DC:2149-2165) never fires; summing mentions into the count would count
  a chat twice. Here the count stays the unread chats and takes the
  mention style when every unread archived chat has an unread mention.
- **Glyphs for Lottie.** The pull's arrow is one filled outline turning
  180°; the avatar is the Lucide archive glyph over the growing grey
  circle; the release's "out" is a 250 ms fade of the cover. The menu's
  "Hide above the list" uses `moveUp`, "Pin in the list" `pin`.
- **One settle owner.** The archive page shares the main list's local
  changes and action log; only the main list follows the log's answers.
- **Demo seed (L7).** The demo starts with three archived chats, one
  marked unread, so the row shows at launch. The demo log takes the seed
  once per store (a `seeded` flag in its state); a store kept from before
  the seed takes it on its next load, with the seeded chats' summaries
  appended so a device that already follows the log hears of them.

#### The pull, state by state (device fix, 2026-12-12)

The first device run showed four faults: the hidden row's top peeking
between the search field and the tabs, the grey cover letting the row's
words through, the header jumping during a pull, and an armed release
folding back. Re-traced in the reference (DA = `DialogsActivity.java`,
PFD = `PullForegroundDrawable.java`, DC = `Cells/DialogCell.java`) and in
its screen recording (no folders on that account; the tabs' interplay is
from the code):

| State | Trigger | Reference | Metrics | Here |
| --- | --- | --- | --- | --- |
| rest, hidden | none | the list stands at position 1, the archive cell above the list's top padding (which includes the tabs, DA:2075-2088); the cell draws only its share below the padding top (`clipRect(0, h (1 − k), w, h)`, DC:3857-3876), and `k` is 0 at rest, so nothing of it shows under the tabs | padding = bar + search 48 + tabs 36 + 14 − 5 | offset = the row's height; a row that is not pinned draws only below the list's top padding |
| pulling, under the line | drag down at the top | the list follows the finger (`0.45 − 0.25 k`, past the row `0.2 (1 − o / 72)`); the cell is covered by the pull band, opaque `chats_archivePullDownBackground`, which also fills the gap above the cell past its top (`drawOverScroll`, DA:1785-1797); the header does not move | band: pill track white at 40 %, 18 wide at x 28, from 8 under the band's top to 8 over its bottom, radius 9; white circle r 9 at (37, bottom − 17) with the down arrow in the band's colour; words bold 16 white, centred across the width, their bottom 11 over the band's bottom; dark band `#3D5060` on `#1A2530` in the recording | an opaque band over the list at its top padding, as tall as the row's visible share plus the overscroll; the header's "scrolled" stays 0 |
| armed | `k > 0.85`, held 220 ms from 4 in (DA:4192-4220) | haptic; a circle of `chats_archivePullDownBackgroundActive` grows from the arrow over the band (230 ms), the arrow turns up (250 ms), "release" replaces "pull" (170 ms) | blue `#5DA1DD` in the dark recording | as the reference |
| the pull's clock | the cell's bottom ≥ 4 past the padding top in `scrollVerticallyBy` | `startArchivePullingTime` set once (DA:4192-4195) and cleared only when the cell's bottom is under 4 (DA:4232-4234), never at a release or at the line: going back under 0.85 drops `canShowHiddenArchive` but not the clock, so past the line again arms at once | | one clock (`ChatListArchivePull`): started at 4 in, stopped under 4 (by the finger's `move` or the list's own `drift`), kept across a conceal |
| quick pull (flick down and lift) | ACTION_UP | after `super.onTouchEvent` (which starts the fling), `diff < 0.85 × row` or `now − startArchivePullingTime < minPullingTime` (200 ms, PFD:39) sends the cell back with `smoothScrollBy(diff)`; else revealed, haptic and colour if not armed yet (DA:2243-2275). A flick under 200 ms from 4 in is sent back, however far it went | arm while dragging `> 220` (`minPullingTime + 20`, DA:4208-4209), release `≥ 200` | release reveals past the line at 200 ms (`releaseHold`), arms while dragging over 220 ms (`hold`, strict) |
| quick pulls, one after another | a new ACTION_DOWN while the cell goes back | the touch stops the `smoothScrollBy`; the cell is still ≥ 4 in, so the clock from the first pull runs on: the second flick arms (and reveals) as soon as it passes 0.85, its time added to the first's | | as the reference: the conceal keeps the clock while the row is in view; the settle's moves `drift` it, so it stops only once the row is under 4 |
| fling after the lift | momentum toward the top | `!isDragging` in `scrollVerticallyBy` caps `dy` at the hidden cell (DA:4120-4140): momentum never moves the cell into view, never arms; the pull branch (DA:4142) needs `isDragging` | | a fling never pulls: it stops under the row (or under the header's collapse, see the band's table) |
| released armed | finger up | `smoothScrollBy` to the cell's top (ease out quint), the overscroll back in `max(100, 350 − 120 o / 72)` ms, `disableActionBarScrolling` (the header frozen), state SHOWED, the cell's out animation (DA:2243-2296) | | settle to 0 over the same timing, the header frozen; the settle survives a change of the list's size during it (see below) |
| released under the line | finger up | `smoothScrollBy(diff)` hides the cell, header frozen, state HIDDEN | | settle back to the row's height |
| pull turned back up (device fix, 2026-12-13) | the finger reverses while the band or the cell is out | `scrollVerticallyBy` with `dy > 0` while dragging eats the band first (`ty = viewOffset − dy`, the rest scrolls; DA:4170-4180), then the cell scrolls 1:1 (the parallax branch needs `dy < 0`, DA:4112) | | the band and then the row go pixel for pixel (the platform's share), then the list scrolls |
| pull turned back past the cell, lifted | ACTION_UP, the cell gone (`findFirstVisibleItemPosition() != 0`) | `super.onTouchEvent` flings the list; the snap branch needs position 0 (DA:2243-2250), so nothing pulls it back | | the platform's fling, or rest where the finger left it: never a settle back to the row (the recording showed the list springing back to the row's height in 150 ms, the header re-opening, the fling lost) |
| pull turned back and flung up with the cell or band out, not armed | ACTION_UP with upward velocity | `super.onTouchEvent` starts the fling; the band goes back over `max(100, 350 − 120 o / 72)` ms on its own animator (DA:2281-2295) | | the platform's fling from the list's start (`ChatListBandFlingSimulation`), the band going back over the same timing on top of it, when the fling carries past the row; a weaker fling settles under the row |
| shown, scrolled away | the cell's bottom under 4 past the padding top | state HIDDEN, nothing animates (DA:4232-4246) | | conceal at offset ≥ the row's height, never during the pull's own settle |
| shown, swipe | the swipe on the archive cell | "Pin": pinned, the notice "Archive pinned." with an info glyph | | as the reference |
| pinned, swipe | the swipe | "Hide": hidden, the list scrolls it away, the notice "Archive hidden." / "Swipe down to see the archive." with the archive glyph | | as the reference |
| archive page, first time | the page fully shown, the archive not empty, `archivehint` unset (DA:7280-7300) | the `ArchiveHelp` bottom sheet once: an 80 circle with the archive glyph, "This is your Archive", a subtitle, three sections (archived chats, hiding the archive, stories), "Got it" | | the help sheet on a `ChromeSheetRoute` + `ChromeSheet`, once per device; the stories section is left out (no stories here) |
| folders | any | only the default dialogs type (the "All chats" page) has the hidden archive and the pull; filter pages have neither (DA:8833) | | the archive row only on the main list |

Causes and fixes of the four faults:

1. **The row peeking.** Our hidden row sat in the list's top padding,
   under the tabs' glass, and drew whole. Fix: a row that is not pinned
   is clipped to its share below the top padding, as the reference's cell
   is.
2. **The cover letting words through.** The band's colour came from the
   palette's idle icon colour, which is translucent on the dark palette
   (`0x80FFFFFF`). Fix: the token is made opaque over the list's colour,
   the band paints the list's colour under it, and the band moved out of
   the row into one layer over the list at its top padding, as tall as
   the pull (the row's visible share plus the overscroll above it).
3. **The header jumping.** The list told the header how far the rows had
   scrolled past "the top", which was the row's height while hidden and 0
   while shown: the reveal moved the top, so the header collapsed by the
   offset during the settle, and the conceal moved it back. Fix: the top
   stays the row's height while the row is hidden or shown; only a pinned
   row moves it.
4. **The armed release folding back.** The settle after a pull was a
   ballistic simulation; when the list's size changed during it (the
   reveal itself drops the room kept under a short list, rows sliding
   change the count), the scroll position asked the physics for a new
   ballistic, which, no longer tracking a pull, handed over to the
   platform's fling with the settle's speed: the list ran past the row's
   top, the row was concealed as scrolled away, and the list came back
   under it. Fix: while a pull settles, a new ballistic is the same
   settle from where the list is to the same target; the conceal waits
   for the settle's end.

Diagnostics: the pull emits under the `chatList` category (ADR 050
amendment 2026-12-12) with `ChatListArchivePullOp`: `pullArmed` /
`pullDisarmed` (shown, row height), `pullReleased` (outcome, offset,
shown, `heldMs`: the clock at the lift), `pullSettled` (offset, row
state), `rowState` (from, to, why), `offsetCorrected` (from, to, what the
header last heard). Offsets in
logical pixels; no chat content.

Deviations: the header's band starts to collapse only once a shown row
has scrolled away (the reference counts every pixel); the release's "out"
stays a 250 ms fade, not the circle closing onto the avatar; the help
sheet has no stories section and no "tap to change" link (no archive
settings page here).

#### The search band and the list's room (device fix, 2026-12-13)

A second device run showed: quick pulls never opening the archive (the
clock rows above), and, with the archive pinned and chats archived one by
one from the bottom, the band collapsed over rows back at the list's top
(a gap of up to 48 under the tabs, which stayed), and with 9–10 chats a
few pixels of the field left under the bar with the list at its end.

The reference (DA, DAd = `Adapters/DialogsAdapter.java`):

| State | Trigger | Reference | Here |
| --- | --- | --- | --- |
| any | the list moves (drag, fling, a size change) | the band does not follow scroll deltas any more (`applyScrollY = false`, DA:4491); each draw reads the first row under a hidden archive (position 1, else 0) and sets the band to `clamp(paddingTop − row.y, 0, 48)`, fully collapsed when that row is not laid out (DA:956-1002): the band always agrees with the rows | `onScrolled` reports `offset − top` (top: the hidden or shown row's height, else 0) on every move, and now also after the frame when the list's new size corrected the offset (`offsetCorrected`) |
| slow drag up / down | drag | the band follows pixel for pixel, 0..48 | as the reference |
| released half collapsed | finger up at rest | stays: no snap on idle (`onScrollStateChanged` IDLE snaps nothing, DA:4392-4418) | as the reference |
| fling down | momentum | the band collapses with the rows | as the reference |
| fling toward the top, hidden archive | momentum (`!isDragging`) | capped at `pTop − row.top − 48` (DA:4120-4134): the fling stops with the first chat 48 over the padding top, the band collapsed; a drag then opens the band, then pulls | stops `collapseExtent` under the hidden row (`ChatListArchivePhysics`) |
| fling toward the top from inside the band, hidden archive | momentum | the cap is negative: the list is pushed back down to the band collapsed in one frame | deviation: it stops under the row, the band open (no jump) |
| fling toward the top, pinned or no archive | momentum | no cap: to the top, the band opens with the rows | as the reference |
| scroll to the top (tab tap) | `scroller` running | the cap adds the 48 back (DA:4135-4137): to the first chat's top, the band open | `scrollToTop` runs to the top (the physics' `toTop` lifts the stop) |
| list shorter than the screen | any | the last item (`LastEmptyView`, DAd:1498-1592) fills so the content is at least the screen + 48 (the band, part of the list's top padding, DA:2065-2088) + the archive cell's height when there is an archive, pinned or hidden: a short list can always scroll the band (and the archive cell) away | the room under the rows: viewport + `collapseExtent` + the archive row's height while it is in the list; it was only the hidden row's height, and none with a pinned row |
| rows go from under a scrolled list | archive / delete | the band follows the first row at the next draw | the platform keeps the offset in range by a silent correction (`RangeMaintainingScrollPhysics`, `correctPixels`), which told no listener: the header kept its last value over rows back at the top. The scroll position now notifies after the frame on any correction |

Causes: (1) the header heard the offset only from scroll notifications, and
the in-range correction of a shrinking list is silent; (2) the room under
a short list was kept for a hidden row only, so a pinned archive with few
chats could not scroll the band away, and a list a little longer than the
screen stopped a few pixels short of the band's 48 (the sliver under the
bar).

Other things seen in the recording: rows scrolling under the tabs show in
the 6.666 margin between the bar and the tabs' pill (the reference's list
draws there too, under its tabs frame); the bar's search cell fades over
350 ms as the band comes back, briefly beside the field (as the
reference's `animatorSearchButtonVisible`); no fault seen in the Undo
bulletins over the rows.

### Swipe wiring (L7)

- **Setting.** "Swipe left in chat list" in the example's settings: a
  chrome menu of pin, read, archive, mute, delete (change folder only with
  folders), checked on the current one, under a `ChatListSwipePreview`
  (the row held aside over the action's fill, glyph and words). Kept on
  the device (d8 a); unset means `ChatListSwipePolicy.defaultAction`. On
  desktop a "Quick action" switch turns it on (archive) or off (none),
  off by default; where rows do not swipe the section is absent.
- **Commits** go to the existing `ChatListCommands` from
  `ChatListController(onSwipe:)`, each notice on the list's own host:
  archive with Undo (5 s); pin and unpin silent but for the pin limit's
  refusal (DA:2223-2228, 9446-9456); read and unread silent; mute for
  good, unmute, each with the mute notice (DA:2211-2222); delete through
  the delete question on `ChromeAlert`, then Undo. The archive row's own
  swipe runs in the controller (hide / pin) and is noticed by the archive
  listener.
- **First archive hint** (DA:2588-2595, UV:976-988): the first archive on
  the device, unless the archive is already hidden, shows "Chat
  archived." without Undo, with "Hide the archive by swiping left on it."
  under it. The flag is kept on the device. The reference adds the line
  when the account has no folders; here the line shows only when the
  archive row would hide by its swipe (no folders, and an action that
  swipes: on desktop with the quick action off there is no such swipe).
  The selection's and the preview's archive take the hint too, as the
  reference's menu archive does (DA:9102-9110).
- **Unarchive by swipe** (inside the archive) shows the same Undo as the
  selection's unarchive; the reference shows nothing there. One notice
  for one command wherever it starts.
- **Glyphs.** The stand-ins stay: hide archive `moveUp` (Lucide
  `arrow-up-to-line`), pin archive `pin`, change folder in the setting's
  menu `folder` (`folder-open`). A closer glyph for hiding the archive
  (Lucide `archive-x` or `eye-off`) is not in the bundled font subset.

### Folder tabs and paging (L10, L11)

| Layer | Piece |
| --- | --- |
| root | `ChatListPages` (the pages: `first`, then each filter; a controller per page from the host's `create`, kept until its page goes; `select` ends the selection of the page left; `backStep` / `back`: selection, then the first page, then the host); `ChatListFilterTabsEditing` + `ChatListFilterTabsEdit` (the edit mode, headless); `ChatSwipeActionOf.pagerSwipes` (rule 2's pager side) |
| swipe_pager | `SwipePager.swipes`: false leaves every drag to the pages, `animateTo` still pages |
| chrome_foundation | `ChatListFolderStrings` (`ChatListStrings.folders`), tokens `tabActive` / `tabInactive` / `onTabCounter`, `ChromeFilterTabsTiming` |
| chat_ui | `ChatListFilterTabs` (+ `ChatListFilterTabActions`), `ChatListFilterPager`, `ChatListFilterEmpty`; `ChatListView` reads the swipe with the folders and the place (unread filter) |
| example | the main page pages through `ChatListPages` with the strip on the header's band (L12); the header's "Done" and the system back end the edit mode; back on a folder shows "All chats"; "Add to folder" in the selection's "more"; the settings' "Chat folders" (presets Personal / Groups / Channels / Unread, rename on its own page, reorder by handle, delete after a question) and "Contacts" (`AccountCommands.contact`: the demo log's `setContact`, the backend's `add_contact` / `remove_contact`); `SettingsPage(folders:)` over the list's session (`ChatListRoutes`) |

The metrics, traced (research §3.1–3.3, re-read in FTV for the tab and
the indicator):

| Flutter | Reference | Role |
| --- | --- | --- |
| strip 50, sides 4, glass pill inset 6.666, radius 18, `GlassMaterial.topTabs`: the tint is solved so that the pill over the list reads `glass_targetMainTopPanel` (about 5 % of the text over a dark list, white in light); shadow 1.75 blur, 0.6 down | DA:5065-5071; BBP:54-68 | layout box, painted pill |
| list padding 11.5 from the strip's ends | FTV:1555 | layout |
| tab = content + 24, content ≥ 16; spare width split when all fit, else scroll and "All" | FTV:161, 297, 1102-1104, 1549-1551 | layout |
| title 14 medium (`w500`, the reference's `bold()`), active `0xFF298ACF`, inactive `0xFF777C7F`, blended by `1 − |position − page|` | FTV:321-358, 824-828; TC:211-212 | paint |
| indicator: content ± 12.5 ± half the spare width the tab got (so the whole tab), 28 tall, radius 14, `actionBarTabLine` at alpha 31, drawn over the titles; x and width lerped linearly between the tab left and the tab gone to, never through the ones between | FTV:298, 1449-1516 | paint, one factor |
| counter: 17.333 tall, digits 11 medium white, slot `max(7.333, digits) + 10`, at title + 5; content = title + slot − 2 | FTV:136-160, 298, 377-494 | paint |
| edit: the counter's slot lerps to a 17.333 circle, the "×" ±3 at stroke 1.5 fades in, digits fade out | FTV:385-387, 546-552 | paint |
| wiggle: rotate 1.4° · sin((p + parity) · 2.5π), p ping-pong over 840 ms per half × the edit factor, alternate tabs opposite; drift 0.33 on a circle at time/400 ms · π | FTV:296-312, 1396-1446 | motion |
| tap: 320 ms ease out quint (`SwipePagerController.animateTo`), the strip refusing taps while the pager slides or settles | FTV:838, 856-882, 1166-1196 | motion, input guard |
| keep in view: a tab past an end, or within 21 of it, comes in with 60 more, 180 ms decelerate | FTV:1069-1090 | motion |
| show / hide: 350 ms ease out quint, alpha and scale 0.98 → 1; gone, no room | DA:324-325, 13668-13691 | motion |
| empty folder: title 20 medium, line 14 | `A:ui/Cells/DialogsEmptyCell.java:101-113` | text |

Input guards: one switch per slide (taps refused while the pager moves by
itself); one menu at a time (a long press, a secondary click or a second
finger while one is up opens nothing); no menu while chats are selected
or the tabs are edited; one delete question at a time; the pager takes no
drag in the edit mode; the contacts page takes one change per person at a
time.

L10 / L11 notes (choices and deviations):

- **A controller per page.** The reference keeps two page views and
  reloads the dialogs of the one shown; here every folder's list is its
  own `ChatListView` over its own controller, kept off screen for the two
  most recent pages, so a folder shown again starts where it was left.
- **Paging ends the selection** of the page left. The reference's
  `switchToCurrentSelectedMode` rebuilds the page under the action mode; a
  selection of chats the new page may not hold is not carried over.
- **The held tab** in the edit mode moves as the finger passes the other
  tabs' middles and is drawn slightly larger; it does not follow the
  finger freely as the reference's item touch helper draws it.
- **The menu** has no "Share" (no folder links), and "Mute all" only on a
  user folder (the main list is every chat).
- **The tab's press** follows the reference per platform
  (`ChatListFilterTabsStyle.press`), an exception to the rule that every
  tappable answers a press. Android and iOS draw none (Android sets a selector
  colour, `0x121A1D21`, but its selector type draws nothing; iOS has a plain
  tap recognizer). Desktop ripples over the section, with no hover
  (chat_filters_tabs_slider.cpp:273-282). The web fills under a mouse and has
  no ripple (_slider.scss, _hover.scss:14-15). A host turns the ink on with
  `ChatListTabsPress.ink`.
- **Per platform** the strip's look is `ChatListFilterTabsStyle`: Android's
  above; iOS's tabs of one width, 34 tall in a 40 row, titles 15 medium in one
  colour, a neutral indicator, a row of the panels' card
  (HorizontalTabsComponent.swift:650-905, 1078-1186;
  HeaderPanelContainerComponent.swift:117-330); the desktop client's words
  over a 3 line (dialogs.style:760-782); the web client's 48 plate, 8 clear,
  with 40 tabs (_slider.scss:5-130, _leftSidebar.scss:371-383).
- **The edit mode's "Done"** is the reference's "DONE" on the bar (L12).
- **Empty folder**: the words without the reference's 100 dp animation.
- **Keys**: the desktop client's Ctrl/Cmd + 1..8 and Shift + ↑ / ↓ (D:
  core/shortcuts.cpp:478-538), with 9 the last folder, on desktop and on
  the web with a mouse.
- **The editor (d12 b)** is the folders' page: presets, a rename on its
  own page (a field, not a dialog), the order by handle, a delete after a
  question. The include / exclude pickers stay deferred (L15).
- **Contacts**: the page lists the direct chats' people (the saved chat
  left out) and adds or removes one; the change shows when the log brings
  the chat's summary back. There is no contacts list beyond the chats.

### The list's header (L12)

The header of the chat list is the reference's plain action bar, not the
chat's glass pills. The reference has two header generations side by side
(the reuse survey): the chat's (`ChatActivity` calls `ActionBar.setupGlass`,
a back pill, a title pill and a menu pill, our `GlassHeaderBar`) and the
dialogs' (`DialogsActivity` never calls it: an opaque bar of the window's
colour with a bold title and bare 48 dp icon cells). The settings pages
keep the glass pills; the list takes the plain bar
(`example/.../chat_list/widgets/chat_list_header.dart`), sharing the tap
guard (`HeaderTapGuard`), the back glyph, the glass menu
(`ChromeMenuAnchor` + `GlassMenuLook`), the count roll (`ChromeNumberText`)
and the connection line (`ConnectionStatusLine`) with the chat's.

Anatomy, top down (portrait phone; AB = the status bar + 56):

1. **The bar**: the status bar and 56 dp, the window colour. The title
   ("Chats"; the reference draws its logo) 20 medium at 18 dp from the
   start, centred down the 56; with a back (the archive's page) the back
   cell is 54 at the start and the title at 72. The end holds 48 dp icon
   cells, the last 5 dp from the edge. The connection state replaces the
   title's words ("Connecting…", "Updating…").
2. **The search band**: 48 dp under the bar, a field 40 tall (radius 20)
   11 dp from each side, its top 2 dp under the bar; filled with the text
   colour at 5 % (7 % dark), the search glyph 24 at 12 dp in, the hint
   "Search" 15 at 44 dp in, both in the text colour (60 % glyph, 50 %
   hint).
3. **The folder tabs**: a 50 dp frame 4 dp from each side, its top 4 dp
   up into the band's bottom (AB + 44); the glass pill inset 6.666 dp on
   every side (10.666 from the screen's edges, 36.666 tall, radius 18,
   the top panel glass), the tabs 11.5 dp in from the frame.
4. **The list**: its rows from AB + 48 (+ 45 with tabs: 50 less 5), the
   list's top edge clipped under the band, so the rows scroll under the
   tabs' glass only.

Behaviour:

- **Scroll**: the band collapses with the rows, pixel for pixel, up to its
  48 dp; the field fades as it goes (1 − collapsed / 48); the tabs ride
  up with it (their 4 dp reach into the band fading with the field) and
  stick at AB. When the field is gone a search cell
  shows in the bar. A shadow (the 3 dp header shadow at half alpha)
  shows under the band whenever the first row is not at the top.
- **Selection**: the band collapses over 200 ms (ease) and the rows rise
  with it; the bar shows a close, the count (18 medium, rolling) and the
  commands (48 dp cells), which grow in from a tenth of their height over
  200 ms.
- **Edit mode of the tabs**: the field and the bar's cells go (scale 0.4,
  alpha, 350 ms ease out quint) and "DONE" (15 medium, upper case, 4 dp
  pad, 10 dp from the end) fades in over 180 ms.
- **The archive's page**: a back, the title "Archived Chats", the band,
  no tabs.

The metrics, traced (DA = `DialogsActivity.java`, AB = `ActionBar.java`,
FSF = `FragmentSearchField.java`, BBP = `BlurredBackgroundProviderImpl.java`,
ABL = `ActionBarLayout.java`, ABMI = `ActionBarMenuItem.java`, TH =
`Theme.java`, FFB = `FragmentFloatingButton.java`):

| Element | Flutter | Reference | Role |
| --- | --- | --- | --- |
| bar height | 56 + status bar (48 landscape phone) | AB:2105-2114 | layout |
| bar colour | the list's background | DA:5296, ThemeColors:79 (`windowBackgroundWhite`) | paint |
| title | 20, `w500`, `onSurface`, x 18 / 72 after a back | AB:654-668, 1634, 1711-1716 | layout, text |
| back cell | 54 square | AB:395-399 | hit |
| icon cell | 48 wide, ink circle radius 20, icon 24 | ABMI via ActionBarMenu:95; TH:4938-4983 | hit, paint |
| end inset | the last cell 5 dp in | DA:3138 (`menu.setTranslationX(-dp(5))`) | layout |
| band | 48 | DA:298 (`SEARCH_FIELD_HEIGHT`) | layout |
| field frame | 48 tall, 7 from each side, top AB + 2 − 4 | DA:5253, 1229-1300, 1082-1086, 1625-1627 | layout |
| field pill | frame less 4 each side: 40 tall, radius 20 | FSF:185-215 | paint |
| field fill | text colour at 5 % (7 % dark) | FSF:276-286 | paint |
| field glyph | 24 at 12 in, text at 60 % | FSF:133, 281 | paint |
| field hint | 15, 44 in (48 less the pad), text at 50 % | FSF:98, 105, 284 | text |
| tabs frame | 50 (36 + 7 + 7), 4 from each side, top AB + 48 − collapsed − 4 × field alpha | DA:5065-5071, 1290-1293, 6505-6520 | layout |
| tabs pill | inset 6.666 every side, radius 18, top panel glass | DA:5066-5068; BBP:37-51 | paint |
| rows under the tabs | the list is clipped at the band's bottom (AB + 48 − collapsed), not the tabs' (DA:900-905, 863-877); between the list and the strip `DialogsActivityTopBubblesFadeView` (added at DA:4625-4627, laid out at the strip's top DA:1312-1314, moved with it DA:6535-6539) fills from the strip's top: `windowBackgroundWhite` at alpha 0xE8 down 7, then 0xE8 → 0xC0 → 0x90 → 0 over 36 (`setPosition(lerp(7, 50, 0), min(40, 43 − 7))`; TopBubblesFadeView:28-63). The strip itself is clear around its pill. | DA:4625-4627, 6535-6539; DATBFV:28-63 | paint |
| list top | AB + 48 + 45 with tabs (36 + 14 − 5) | DA:2065-2087 | layout |
| collapse | rows' scroll past the top, clamped 0..48 | DA:4485-4505, 966-994, 5676-5682 | motion |
| field alpha | 1 − collapsed / 48 | DA:13700-13719 | paint |
| search cell | shows when the field's alpha ≤ 0.01 | DA:13718, 13783-13795 | presence |
| cell show / hide | alpha, scale 0.4 → 1, 350 ms ease out quint | FFB:295-304; DA:310-327 | motion |
| shadow | 3 dp `header_shadow` (alpha 32 / 18 / 4 rows) at half, 350 ms ease out quint, when the first row is off the top | DA:4517-4522, 13950-13983; ABL:1055-1063 | paint, motion |
| selection | band collapses 200 ms ease, rows rise with it | DA:9985-10030 | motion |
| selection bar | close 54, count 18 medium at 18 after it, cells 48, end pad 5 | DA:6635-6668 | layout |
| selection cells | scale Y 0.1 → 1, 200 ms | DA:9970-9980 | motion |
| Done | 15 medium upper case, pad 4, 10 from the end, alpha 180 ms; the other cells and the field go by the 350 ms factor | DA:3170-3184, 10183-10210, 13734-13800; ABMI:261-265 | text, motion |
| connection | the title's words replaced, the dots animated | LaunchActivity:8460-8500; AB:1845-1885 | text |

Current against the reference (before this change):

| Element | Was | Reference |
| --- | --- | --- |
| tabs pill | inset 4 from the screen's sides (6.666 only top and bottom), tabs 8.8 in | inset 4 + 6.666 = 10.666, tabs 15.5 in |
| bar | floating glass pills (title pill, actions pill), list under them | opaque bar, bare icon cells, list clipped under it |
| title | 17.5 `w600` in a pill | 20 medium on the bar, x 18 |
| search | none | a 48 band with the field, collapsing on scroll |
| tabs placement | AB, fixed | AB + 44, riding up with the band to AB |
| shadow | none | 3 dp, when scrolled |
| selection | glass pills; no collapse | plain cells, band collapses 200 ms, cells grow in |
| Done | a word in a glass pill | "DONE" on the bar, the other cells and the field hidden |
| list top | AB + 50 with tabs | AB + 93 with tabs, AB + 48 without |

Layers: `chrome_foundation` holds `ChromeHeaderTiming` (the motion roles
above) and `ChromeHeaderShadow`, and `ChatListStrings.header`; `chat_ui`'s
`ChatListView.onScrolled` reports the rows' distance past the list's top
(under a hidden archive row, the first chat's); the example's
`ChatListHeaderMotion` turns it, the selection and the edit mode into the
band, the tabs' top, the rows' lift, the shadow and the cells' factors.

**One layout (2026-12-27).** What plays joined the header (ADR 064) and was
laid out apart from the tabs, over them. `ChatListHeaderLayout` is now the one
place that says where the band, the tabs and the panels stand and where the
rows start, from how much of each is there. `ChatListHeaderForm` holds how
they stand to one another, a preset per platform:

| | What plays stands | Rows start (from the bar, the band open) | Source |
| --- | --- | --- | --- |
| Android | on a card under the tabs, 6.7 below their pill; under the band with none | 48; tabs 93; bar 93; both 136 | DA:2055-2080, 6505-6568 |
| iOS | a row of the tabs' card | the card's bottom + 3 | ChatListControllerNode.swift:1414-1690; ChatListNavigationBar.swift:743-805 |
| Desktop, web | from edge to edge under the title bar, over the band; it does not collapse | the tabs' bottom | mainwidget.cpp:2731-2739 |

The cards ride with the band and stay under the bar once it is collapsed. The
fade behind them holds down to the lowest card (`lerp(7, 50, min(tabs,
panels))`). While a part comes or goes the list keeps the larger room and is
moved by the rest, so its rows are laid out twice, not on every frame. The
strip's own show and hide moved to `ChatListHeaderMotion`, so the rows follow
it.

L12 notes (choices and deviations):

- **No stories row, no bottom tabs.** The reference's settings live in its
  bottom tabs; with none, the settings cell stays in the bar (before the
  overflow), and the overflow "⋮" carries the hidden archive (desktop and
  web) as before. Downloads and the passcode lock have no feature here.
- **The search field** holds its place, collapses and fades as the
  reference's; there is no chat search yet, so a tap on it (or on the
  bar's search cell) does nothing. The host gives `onSearch` when one
  lands.
- **Tabs in selection** keep their colours (the reference recolours them
  to the action mode's).
- **Desktop and web** take the same bar for now; the desktop client's
  column header (search field with the menu beside it) is deferred.
- **RTL**: the bar mirrors (title at the end side's opposite, cells at
  the start), as the reference's `isRTL` gravity does.

### Deliberate deviations

- **RTL** (d4): the swipe mirrors (from the end edge, the reveal at the
  start), as the pager and the preview's hit do. The reference swipes
  right to left in every direction.
- **Swipe icons** (d5): a Lucide glyph that bounces 170 ms past the
  threshold, not the reference's 36 dp Lottie. One-path morph glyphs are
  deferred.
- **Marks**: the reaction heart is our own filled outline, and the "@" is
  Lucide's `at-sign` drawn at the badge square. Both match the
  reference's painted sizes (a heart about 18.6 wide in a 24 box, an "@"
  about 19 across), not its drawables.
- **iOS** takes Android's one swipe action (d2), as our iOS menus take
  Android's look.

## Consequences

- Hosts get headless swipe, pull and filter rules they can skin
  themselves; the default list swipes with no host code.
- `ChatListController`'s folder intent widens to a scope (ADR 055
  amendment); `showFolder` keeps working for `ChatFolder`.
- The account cache gains a filters table and a migration step; a failed
  step drops the group as ADR 051 says.
- Every counter in the chrome rolls one way; a new counter is a preset,
  not a port.
- The reaction badge is fed by the demo until the reactions backend
  lands (d16 b, its own spec).

## Rejected

| Alternative | Why not |
| --- | --- |
| Number user folders into `ChatFolder` past archive | A chat is in one `folder_id` but in many filters |
| Rename `ChatFolder` and call user folders `ChatFolder` | Touches the drift column, the backend's `folder` and every caller, for a name |
| `Dismissible` for the row swipe | Claims at the platform slop with no direction rule, cannot spring back after a commit, cannot yield to the pager or to selection |
| A row-only roll in `chat_ui` with the tab's its own | Three reference sites of one shape; the side controls' port already existed |
| `ChromeNumberRoll` as the counter's core | A different rule (no bump, no width lerp, 150 ms, a lone new last digit rolls) that the selection count depends on |
| The "@" in a pill | The reference draws a bare glyph; beside the heart both read as one row of marks |
