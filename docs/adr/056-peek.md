# ADR 056: Peek

A press held on a source (a chat-list row's avatar, a sticker cell) shows
that source large over the window on a scrim, perhaps with a menu, until it
closes, a row is chosen or it **expands** into the screen it previews. This
is a **peek**: one headless core (a pure gesture policy and its runtime
session) under a swappable **frame** (the card or a site's own) and that
frame's **motion preset**. It lives in `chrome_foundation`, next to the
scrim and the chrome menu family.

**Status**: Accepted (2026-12-09, chat-preview P0; decisions D1–D10 in the
spec)  
**Date**: 2026-12-09  
**Relates to**: [ADR 020](020-package-topology.md) (amended: the peek core
in `chrome_foundation`, the chat preview in `chat_ui`),
[ADR 044](044-content-library-packs-and-preview.md) (amended: the content
preview is the content site of the core), [ADR 054](054-chrome-menu-family.md)
(the menu rows, now also embeddable), [ADR 053](053-account-sync.md) (read
marks, chat-level actions), [ADR 027](027-foundation-theme-glass-motion.md)
(motion, scrim)

Notes: the research, the reuse survey, the TRACE metric table and the
decisions are `.scratch/chat-preview/spec.md`.

## Context

The reference client has one gesture family over several sites: the chat
preview from the dialogs list, search, topics and the pinned list
(`ActionBarLayout.presentFragmentAsPreview[WithMenu]`, `movePreviewFragment`,
`finishPreviewFragment`), the calendar day, similar channels, the avatar
previewer (`AvatarPreviewer`, which copies the card's numbers), and the
content viewer (`ContentPreviewViewer`) for stickers, GIFs and emoji. Two
implementations, two motion and layout presets (the card: 190 ms overshoot
1.02 up, 150 ms ease-out-quint down, scale 0.7 → 1 / 1 → 0.9; the content:
120 ms linear), one shape: hold → peek → slide / pull / lift → pin / expand
/ close.

Here the content preview (`ContentPreviewSession`, ADR 044), the draft
options overlay and the message menu were three preview-plus-menu
composites over one scrim; the chat preview is the fourth. That is the
threshold for a shared core (think foundation §7).

## Decided

### Layers

```
behaviour (pure)   PeekPolicy.step(phase, trigger, hasMenu) → (phase, effect)
runtime            PeekSession: root-overlay entry, scrim, clocks, timers, haptics, back, metrics
look + motion      PeekFrame (PeekCardFrame; a site's own), PeekMotion presets, PeekCardLayout
menu               ChromeMenuBody: the menu family's rows inside the peek's overlay
content            the site's builder (a chat screen, a sticker view)
site               hit rule, rows, actions, expand (chat_ui; panel_pages)
```

### The policy

`PeekPolicy` is a value with open fields (hold, slop, `onLift` close / pin /
pinIfMenu, `pull` none / pin / expand with threshold, limit and rubber band,
slides between sources, the menu's own delay, a tap on the content expands,
closes on a metrics change, waits for the content, guards the open, replaces
a peek that is up, closes the keyboard, haptics). Presets:
`chatPreview` (portrait, with its menu), `chatPreviewPassive` (no menu: pull
60 expands, lift closes), `sticker` / `customEmoji`, `gif`,
`contentPointer`.

Phases are a sealed family carrying only what is true in each: `idle`,
`pressing`, `opening(ready, held)`, `peeking(menu, pull, up)`,
`pinned(menu)`, `expanding`, `closing`. Triggers and effects are sealed
too. The whole table is in `PeekPolicy`'s doc and is the one table test
(`peek_policy_test.dart`).

Guards (porting rule 14), each from the reference:

| Guard | Reference | Here |
| --- | --- | --- |
| Touches refused while the open runs | `ActionBarLayout.java:437-440` | `guardsOpening`: press, back, outside, moves refused; the overlay absorbs input |
| Back refused while opening | `ActionBarLayout.java:1786` | same |
| Close ignored while already closing | `ActionBarLayout.java:2656-2659` | `closing` refuses every trigger |
| Rotation closes | `ActionBarLayout.java:323-325` | `closesOnMetrics` |
| One preview at a time | the layout holds one preview fragment | `PeekController`: a card refuses a second (a burst yields one), a content peek replaces the one up |
| Open waits for the first page, else 200 ms | `needDelayOpenAnimation`, `ActionBarLayout.java:2384-2396` | `waitsForReady` + `PeekSession.ready()` |

### The runtime

`PeekSession.show` (a static on the session, like `ChromeMenu.show`) takes
the source, policy, frame, an optional `sourceAt` for sliding, the
controller, a scrim preset, `stillWithMenu`, `withMenu`, a per-source menu
delay and the site's hooks (`onClosing` for its holds, `onExpand`, the
scrim's phases). It owns: the root-overlay entry under the opener's chrome
scopes (`ChromeOverlayScopes`, moved here from `panel_pages`) and a
`ChromeTextRoot`; the keyboard closed on open and never restored (think
§10.2) unless the policy says the peek stands over a keyboard-replacing
panel; back (a `ChromeBackClaim` on the opener's page and the root back
dispatcher, a page of the menu first) unless the scrim preset takes it; one
`AnimationController` for the open and close, one for the expand, one for a
pull's settle. It mounts no feedback host: a chosen row closes the peek
first, and its work reports on the surface below, deliberately (think §10.3,
last row; the reference's undo view on the list).

`isPreviewing` is true until an expand is over: the content reads it (a
chat sends no read marks while it is true; P4).

### Frames and motion

`PeekFrame` is abstract, like `ChromeMenuLook`. `PeekCardFrame` ships: the
chat card, margins 8, top at the inset (+24 with no menu), corners 29 / 12
(29 all round with no menu; 24 / 12 for another screen), Material elevation
4 in `0xB0000000`; the menu at the start edge under it (rows 48, at least
160 wide, corners 12); one progress drives alpha, the container's scale
about the window's centre (0.7 → 1 past the overshoot, 1 → 0.9 going), the
card's rise (40) and the menu's drop (−70, 0.95 → 1); expanding, the card
fills the window and bounces 1 → 1.05 → 1 over 200 ms ease-in-out (the
reference's cubic (0.42, 0, 0.58, 1) is `Curves.easeInOut` exactly). The
geometry is pure (`PeekCardLayout.place`); the menu's 38 above the bottom
inset and its 10 below the card are traced with no navigation-bar inset
(the spec's TRACE row).

The content frame stays in `panel_pages`: its geometry
(`ContentPreviewLayout`) belongs to its kinds (sticker, GIF, emoji), so the
spec's `PeekFrame.content` is the content site's own frame over the core,
not a `chrome_foundation` preset. `PeekMotion.content` / `contentPointer`
are its motion. The desktop popup preset (D7) is P9.

The scrim gains `ChromeScrimPreset.peekCard`: a 1/9 still blurred by
`max(9, max(w, h) / 180)` under a wash of the window's background at
100 / 255 (`ChromeScrimStill.washOpacity`), under `0x2E000000`, the still
fading on the raw progress (190 ms in, 150 ms out, linear) and the dim on
the eased value (in on the overshoot, out over 150 ms ease-out-quint;
amended 2026-12-10), closing on release, taking no back. D8: `PeekController.blursBackground` is the one
setting every peek reads.

### The menu inside a peek

`ChromeMenuBody` / `ChromeMenuBodyController` (P2): the menu family's rows,
pages and gesture without its own overlay entry, outside layer, back
listener or close animation. The owner places it, slides a held press over
it (`track`, `release`, `cancel`), steps pages back (`back`), and is told
`onClose` (nothing chosen) or `onChoose(work)` (it closes first, then runs
the work, after a delay when a row reorders what is under it: the pin row,
100 ms). The overlay menu and the body share the pages and rows
(`ChromeMenuPager`, `ChromeMenuPageRows`, not exported).

D1: the portrait gesture is the reference's: the lift pins the preview with
its menu, a tap on the card expands, there is no hold-and-slide onto the
rows (the reference's `processMenuButtonsTouch` is commented out). The menu
stands with the card from its open, so the card is laid out around it; the
rows take taps once pinned.

### The chat in preview (P4, contract)

`ChatPreviewScope` (in `chat_ui`) exposes the session's `isPreviewing`.
A screen previewed shows no composer and no bottom fade (D10) and keeps
no room for the composer under its rows (amended 2026-12-10, third pass:
the composer is laid out offstage, its room not reserved), keeps the
page-down, mention and reaction buttons (D9), shows a preview header, turns
message taps, long presses, menus, reply swipe and text selection off,
refuses pushes (a press on its header expands it; amended 2026-12-10),
and its read gate becomes one
"being read" listenable (lifecycle × route × preview), never
`ModalRoute.isCurrent` alone.

As built (2026-12-09): `ChatPreviewController` is the preview's value
(`true` until `expand`, for good), its `ready` (the chat's
`HeldOpenScope.ready`, which a preview hears too, or 200 ms);
`ChatReadGate` is the
gate, with its table test. The example's chat screen keeps every slot of
its stack in a preview (an empty positioned box where the composer and the
fade go), so the expand rebuilds them in place without losing the rest;
its rows ignore pointers (the viewport still scrolls, and a tap reaches
the card), its viewport takes no tap or long press, and message selection
is off. A control claims its press with `PeekKeepsTap` (P6): it records
the pointer as the press goes down (pointer events reach the deepest
listener first), and the card frame counts no tap toward expanding for a
claimed pointer; the example wraps the chat's page-down. (The rest of the
content's presses: see the amendment below.)

### The chat list's site (P6, P8)

`ChatListPreview` (in `chat_ui`) is the chat list's site, handed to
`ChatListView.preview`. The row's long press (the card's hold, 400 ms) is
the view's, outside the cell: on the leading 60 of the row (`ChatPreviewHit`,
the trailing 60 right to left), with nothing selected and no open running,
it opens the peek and forwards the finger's moves and lift; elsewhere it
selects. The window's shape picks the policy as the reference does: taller
than wide, `chatPreview` with the menu; wider, `chatPreviewPassive` (no
menu, the arrow, the pull of 60 that expands, the lift that closes). The
passive pull follows the finger linearly, clamped at 60, with no rubber
band (`movePreviewFragment` sets the translation straight from the move),
and the expand is felt (a selection click, the reference's `KEYBOARD_TAP`).

The menu's rows are `ChatPreviewMenu` presets over `ChatListActions`:
`$Android` read or unread, pin or unpin (no pin once the folder is at its
pin limit, as the reference's `hasPinAction`), mute or unmute (none for
the saved chat), delete in the destructive colour; `$IOS` adds archive
after read (D4), in the same Android look (D6). A row closes the card,
then hands `ChatPreviewAction` to the host's `onAction` with the list's
context: the host applies it through `ChatListCommands` and shows its
notice on the list (the pin with `pinned` / `unpinned`, the limit's
refusal, mute forever with its notice, delete through the delete question
then its Undo). The pin runs 100 ms after the close starts, so the row is
seen moving once the card has left. A burst of taps on the rows acts once:
the closing peek refuses every trigger.

### Expand (P7)

D2, decided by the spike: **reparent**. The site builds the chat's screen
once, under a global key, inside a private stateful host that owns the
`ChatPreviewController` and puts the `ChatPreviewScope` above it, and the
card's content is that same widget. When the expand's bounce is over, the
site calls the host's `onExpand(chat, screen)` (through
`ChatListController.openWith`, the list's one-open guard), which pushes a
route whose page is `screen` with no push transition (the example's
`ChatPageRoute.expanded`: zero forward, the usual 220 ms back); in the same
frame the peek removes its entry. The global key moves the element, so the
screen's state, its data source, anchor, loaded rows and controllers
survive (Flutter retakes a keyed element from its old parent when the new
one inflates it in the same frame); only inherited dependencies change
(the route, its `PopScope`, the claims scope), and the screen hears them
as usual. The preview ends there (`ChatPreviewController.expand`): the
composer is built, the header gets its back, and the read gate opens
because the chat's route is now current. The only motion the user sees is
the card's: the frame snaps to the window and bounces 1 → 1.05 → 1 over
200 ms ease-in-out; neither the chat's route nor the list under it plays a
transition. Back from the opened chat is an ordinary chat page's.

The hand-over (a new screen at the preview's anchor) is not built: the
reparent keeps everything with no second load and no jump.

## Why

- One gesture family, one table: the content preview's rules, the chat
  preview's and every later site's (pinned list, message avatar, calendar
  day, similar channels, the draft options overlay) read the same step, and
  a guard is fixed once.
- The frame is the only thing a site changes: a host never copies the
  session to change the card's corners.
- The content preview moved onto the core with every existing test and
  golden unchanged, which proves the core on a shipped site.

## Rejected

- **A route for the peek.** A pushed route cancels the held press (the
  menus found this first, ADR 054); the peek is an overlay entry.
- **A bool soup for the phase** (`_up`, `_closing`, `_menu != null`): the
  content preview had it; the sealed phase makes impossible combinations
  unrepresentable.
- **`PeekFrame.content` in `chrome_foundation`.** It would drag the content
  kinds into the leaf.
- **A second overlay entry for the menu.** Its outside layer would fight
  the scrim's, and its back would race the peek's; the body is embedded.
- **Hold-and-slide into the chat preview's menu.** The reference has it
  commented out (D1).

## Consequences

- `ContentPreviewController` extends `PeekController` (its `library`
  stays); `ContentPreviewSession` keeps its API and implements
  `CatalogLongPressSession` by forwarding to its peek.
- `ChromeOverlayScopes` is a `chrome_foundation` type (it was private to
  `panel_pages`).
- A content peek's durations now follow the motion speed (they did not);
  at normal speed nothing changes.
- The card's scrim fades in over 190 ms and out over 150 ms
  (`ChromeScrimPreset.dimFadeOut` / `stillFadeOut`, amended 2026-12-10).
- Tap-to-expand counts a press within 6 and lifted within 100 ms; the
  content never gets a tap or a long press (amended 2026-12-10).
- A screen a site previews must not depend on anything only the peek's
  overlay provides, so that it can move into a route on an expand: the
  site's own scopes go inside the keyed subtree.

## Amendment (2026-12-10): after the first device pass

A device pass found a link followed under the tap that expanded the card,
a halo under the menu, a sliding close, rows jumping through the expand
and no fade under the header. Traced again from the reference
(`ActionBarLayout`, `ChatActivity`, `ActionBarPopupWindow`,
`ChatActivityFadeView`):

| Item | Reference | Here |
| --- | --- | --- |
| A press on the card's content | `ChatActivity.java:18211-18273`: a press within 6 dp lifted within the tap timeout expands, and the lift is turned into `ACTION_CANCEL` for the content (no link, no tap); moves reach the list (it scrolls); `canPerformActions` false (no long press) | the card joins the gesture arena for every unclaimed press: it takes a tap at the lift (expands) and a still press at `PeekTiming.cardContentHold` (400 ms, under the chat's 500 ms long press); a scroll that claims the press first is the content's. A scroll that starts after a still 400 ms is the card's: the one difference |
| Controls | the page-down / mention / reaction boxes (56 × 61) are left out | `PeekKeepsTap` (unchanged) |
| Header | `pressActionBar`: a press on the avatar container acts at the lift whatever its move or time; the code opens the profile, the device opens the chat fully | the device's: `PeekExpandsOnLift` on the preview header's title expands; `openInfo` is gone |
| Passive card | `dispatchTouchEvent` returns false for a down (`ActionBarLayout.java:437-440`) | the content absorbs every press |
| Close | `startLayoutAnimation` going: alpha `1 − quint(t)`, scale `0.9 + 0.1(1 − quint(t))`, 150 ms; the card's 40 rise and the menu's −70 / 0.95 are set only on the open (`:1990-2003`) | rise and drop open-only; going, the card and menu stay in place and only fade and shrink |
| Scrim | dim `0x2e · clamp(overshoot(t))` in over 190 ms, `0x2e · (1 − quint(t))` out over 150 ms; the list's blur `1 − t` / `t` on the raw progress (`DialogsActivity.java:8899-8908`) | `peekCard`: dim in on `OvershootCurve(1.02)` (clamped), out on the flipped quint, 190 / 150 ms; still linear 190 / 150 ms |
| Menu shadow | `popup_fixed_alert4.9.png`: a 1 px edge at alpha 33 / 255 over a tail of ≤ 16 / 255 fading over 3 dp (top, sides) to 5 dp (bottom), `MULTIPLY`-tinted by the menu background (black stays black) | `PeekCardFrame.menuShadow`: `0x21000000` hairline (1/3 spread) and `0x1F000000` blur 3 offset 1, both themes |
| Top fade | `ChatActivityFadeView`: top zone = action bar height + 1 (+ top panels), `setFadeHeightTop(dp(48))`, in preview too | `ChatTopFade` (example): the composer fade's ramp upside down over `topPadding + 1`, 48 ramp, both modes |
| Expand | `expandPreviewFragment`: margins snap to 0, `setInPreviewMode(false)` at once (composer, back arrow, status bar), the 1.05 bounce; the list relayouts | the preview ends as the expand starts (`ChatListPreview` hears the phase); the example's screen holds its rows (`PreviewExpandHold`: a floor under the bottom inset at the card's band edge, and off the tail a scroll for the box's move), then lets the floor down over 250 ms ease-out-quint after the bounce, so the rows come down to the composer instead of jumping |
| Back from the expanded chat | an ordinary pop | `ChatPageRoute.expanded` pops as a tapped chat does: a test compares the two frame by frame |

The selection haptic: `RecyclerListView` plays `LONG_PRESS` for an
accepted long press (selection or preview, one each); a tap that toggles in
action mode plays none; a long press in action mode toggles
(`showOrUpdateActionMode`). Here `ChromeHaptics.longPress` is the one
long-press feedback (menus, the peek, the list), and
`ChatListController.hold` toggles while selecting.

## Amendment (2026-12-10, second pass): the expand as the reference's

The settle above (the rows held at the card's edge, then let down over
250 ms after the bounce) read as a jump to the composer, and the back
arrow came only when the route was pushed, after the bounce. Traced from
the reference:

| Item | Reference | Here |
| --- | --- | --- |
| The list's room in a preview | the composer is `INVISIBLE`, still laid out; `calculateInputIslandHeight` counts its island in preview too, so `checkUi_chatListViewPaddings` keeps `16 + island + bottom inset` under the rows (`ChatActivity.java:47083-47113`, `:12527-12550`) | `ChatViewportInsets.setComposerShown(false)` keeps the composer's extent (the seed before it has one) and the safe band; no occupancy |
| The expand | `expandPreviewFragment`: margins to 0 and `MATCH_PARENT` at once, `setInPreviewMode(false)` in the same call, the 1 → 1.05 → 1 bounce over 200 ms; the list relayouts at the full height, its paddings set straight (`ChatListViewPaddingsAnimator.setPaddings`, no animation), its rows laid out from the bottom (`ActionBarLayout.java:2607-2650`) | the card snaps, the screen is the full chat in that frame; at the tail the rows go with the band's edge, off it the box's growth is scrolled back (`PreviewExpandShift`): no hold, no settle. `PreviewExpandHold` and `setBottomFloor` are gone |
| The composer | `chatActivityEnterView.setVisibility(VISIBLE)` in `setInPreviewMode(false)` (`ChatActivity.java:30558-30580`) | built in the expand's frame, in its room |
| The back | `actionBar.setBackButtonDrawable(new BackDrawable(false))` in `setInPreviewMode(false)`, at the expand's start; the fragment is in the stack at once (`presentFragmentInternalRemoveOld`) | the header shows its back from the expand's start (`backInChat` true for a chat that was a preview); a back before the route is pushed (the bounce) does nothing |

## Amendment (2026-12-10, third pass): no composer room in the card

The second pass kept the composer's room under the rows in the card, so
the expand would move no row. On a device that room read as a large empty
band under the last message, at the card's bottom edge, which the
reference does not show. Traced again:

| Item | Reference | Here |
| --- | --- | --- |
| The list's room in a preview | `inputFieldHeight = 0` in preview: the composer is `INVISIBLE` and its height is not reserved, so the list fills the card to its bottom edge and its rows sit there | `ChatViewportInsets.setComposerShown(false)` publishes a bottom inset of 0: no composer extent, no safe band (the card ends above the window's bottom), no occupancy. The composer is built offstage (not painted, no focus, no tickers), so its extent is known before the expand |
| The expand | `expandPreviewFragment`: in one step at its start the fragment view's margins go to 0 (the card snaps to the window) and `setInPreviewMode(false)` makes the composer `VISIBLE` with its height reserved; the list, laid out from its bottom, relayouts and its rows move up by the composer's height in that same frame; then the 200 ms 1 → 1.05 → 1 bounce (`CubicBezier(0.42, 0, 0.58, 1)`); nothing settles after | the card snaps and `setComposerShown(true)` reserves the composer's true room (its measured extent, not the seed) in that frame; at the tail the rows go up with the band's edge, off it the box's growth is scrolled back (`PreviewExpandShift`) and the inset's growth moves the rows with the band; no row moves after that frame |

The back from the expand's start and the rest of the second pass stand.

## Amendment (2026-12-10, fourth pass): the list's own gap under the rows

The third pass put the newest row on the card's bottom edge. On a device
it read as too tight. Traced once more, the list's bottom padding is
`checkUi_chatListViewPaddings` (`ChatActivity.java:12527-12545`):
`blurredViewBottomOffset + dp(9 + 7) + inputIslandHeightCurrent +
bottom tabs + the bottom inset`. The blur offset cancels (the list is
measured taller by it, `:19143-19149`); in preview the island is 0 (the
enter view `INVISIBLE` hides the input container, `:7896-7899`, `:8101`,
so `calculateInputIslandHeight` multiplies by a visibility of 0,
`:47089-47112`); the preview's container passes consumed insets to the
fragment (`ActionBarLayout.java:2136`, `:3688-3693`), so the inset is 0.
What stays is `dp(16)`.

| Item | Reference | Here |
| --- | --- | --- |
| Under the newest row in a preview | 16 dp of list padding, no island, no inset | `ChatViewportInsets.previewGap` (16): the bottom inset while the composer is not shown; the expand still reserves the composer's room in the snap's frame, the rows keeping their distance to the band's edge |

The chat in preview reads nothing; expanded, it reads the rows on screen
as an open does (the passes made in the card wrote nothing and are not
counted), and a scroll the reader could not see (the card's, the expand's
shift) is not reading.

## Related

- [ADR 054](054-chrome-menu-family.md), [ADR 044](044-content-library-packs-and-preview.md),
  [ADR 020](020-package-topology.md)
- Spec and tickets: `.scratch/chat-preview/spec.md` (P0–P9)
