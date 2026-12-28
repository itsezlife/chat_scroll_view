# ADR 064: The header panel stack and the floating media host

Two general chrome components carry a playing item across screens. A
**header panel stack** is the ordered set of rows under a screen's header:
each row has an order key, a replacement rule and enter and leave motion,
and the stack gives one output, its total height, which the screen passes
to its list as an inset so the content keeps its place. The shared player's
**player bar** is one such row, drawn from a headless controller; a pinned
message or a call row sits in the same stack. A **floating media host** is
mounted once above navigation and holds slots; the round video's float is
the first. A tap on the bar is a **navigation intent** the host resolves.
Playback is owned above navigation: these surfaces observe and command, and
none can stop it by closing.

**Status**: Proposed (2026-12-26, audio; decided with the maintainer in the
audio map, 2026-12-25; the stack, the bar and the floating media host are
built)  
**Date**: 2026-12-26  
**Relates to**: [ADR 063](063-audio-in-the-chat.md) (audio in the chat),
[ADR 020](020-package-topology.md) (amended: no new package),
[ADR 027](027-foundation-theme-glass-motion.md) (motion presets, width and
input class), [ADR 047](047-message-media.md) (amended: the row's picture
surface), [ADR 058](058-message-notifications.md) (the window-level notice
host, the shape the floating host follows),
mpx ADR 0015 (the sound arbiter), 0016 (the shared player)

Notes: the per-client host table, the 21 rules a host-agnostic design must
express ("rule N" below) and the corrections to the feature table's rows
P-55, P-60, P-63 and P-64 are in
`.scratch/audio/research/22-player-across-screens.md`; values per platform
are the feature table's (`.scratch/audio/table.md`: P-55, P-60 to P-64, M-24
to M-27, V-34, V-39).

## Context

On all four reference clients playback is owned above navigation. The bar
is not one travelling widget: each opted-in screen (Android, iOS), each
window (desktop) or the app shell (web) draws its own from the same global
state, and a screen that appears while something plays shows it already
open. The bar shares its place with other accessory rows (a pinned message,
a group call), in an order and with replacement rules that differ per
client. The round's float is mounted once above navigation (the web has
none). "The round shows on another page" is never that page's code: the row
lost the picture, so the float took it.

## Decided

### The header panel stack (`chrome_foundation`)

| Area | Decision |
| ---- | -------- |
| What | Ordered rows under a screen's header. General chrome: wider than audio; pinned and future rows sit in the same stack. |
| Order | An order key per row. The order relative to other rows is the host's, with the reference's order per platform as presets (rule 5). |
| Replacement | Separate from order: a row may stand in another's place (rule 6). |
| Motion | Enter and leave from a platform preset (rule 8). |
| Output | One: the total height. The screen gives it to its list as an inset; the stack floats over the list and the content keeps its place (rule 7). |
| A screen entering during playback | Builds the row already open, with no appear motion; the row travels with its screen's transition (rule 9). |

### The stack as built

Built 2026-12-26: `HeaderPanelController` (headless), `HeaderPanelPolicy`,
`HeaderPanelMotion`, `HeaderPanelStyle`, `HeaderPanelStack`.

| Point | Settled as |
| ----- | ---------- |
| Order key | An open `HeaderPanelKind` per row; the policy's `order` lists the kinds from the top. A row's `id` is apart from its kind, so the bar may turn from a voice to music and keep its state |
| Replacement | **Places**: a place lists the kinds that share it, strongest first, and only the strongest shows. Android has one: call, listening (a voice), import, group call, playing (music). It is section 1.2's order of the one view, so music gives way to the group call too, which rule 6 does not say |
| Motion | One clock per change moves the rows, the height and the card together, started over from where everything is by a change during it. Android: 420 ms ease-out-quint, fade and scale from 0.95. iOS: 0.4 s, a fade as the height opens; the "spring" of a 0.4 s transition is the cubic (0.38, 0.7, 0.125, 1), the real spring is used only at 0.5 s. Desktop: 150 ms linear, the height opens. Web: 250 ms, a slide from above |
| A replaced row | Leaves in place while the other comes in the same place; the height goes from the one to the other |
| Hold before the leave | The row's (`leaveHold`), zero by default, since only the bar has it. 200 ms was inferred; the maintainer's Android recording shows it (the finger lifts, the card starts to close about 0.21 s later) |
| Height | The rows and the vertical padding, which comes with the first row and goes with the last |
| Measured rows | A row says its `extent` or is measured, which arrives one frame late |

On Android the enter was compared with the recording frame by frame: the
card's lower edge follows the curve within a few pixels of 95. There is no
iOS, desktop or web recording yet: those motions are from source only.

The chat viewport keeps its rows in place when the inset changes, except a
place a jump has just made: that one stands at the inset's edge and moves
with it until the reader scrolls (`ChatScrollView.topPadding`).

In the chat list the stack is one part of the header, which the list's own
layout places among the search band and the folder tabs (ADR 059, "One
layout"): under the tabs on Android, on one card with them on iOS, over the
band on the desktop and the web.

### The player bar

| Area | Decision |
| ---- | -------- |
| Row | A row for the stack, in `chat_ui`, reading the shared player. |
| Opt-in | A screen adds the row to its own stack, with an optional filter ("only a queue of this owner and kind") and its own veto (search open, a picker) (rules 2 to 4). An app shell may instead mount the row once: per window on the desktop, per app on the web. |
| Controller | Headless first, in `chat_ui`. It reads the shared player's two slots and gives one view state: which slot shows (voice over music), the lines of text, which controls exist for this kind and platform (speed, close, previous and next, repeat, volume, seek line, swipe to a neighbour), loading after its debounce. Its content never depends on the host (rule 10). |
| Intents | Toggle, speed step, speed menu, close, next, previous, open. |
| Skin | The row is the default skin; a host can draw its own from the controller. |
| Close | What close does is a policy value per platform (stop everything; stop the voice and bring back the music paused; stop the voice only), executed by the shared player. |
| No bar | A layout may have no bar while sound plays; the system's media controls are then the only control (rule 21). No design step assumes a visible bar. |

Built 2026-12-26: `PlayerBarController` (headless), `PlayerBarPolicy`, the
sealed `PlayerBarState`; then the row's skin, below.

| Point | Settled as |
| ----- | ---------- |
| Names | The player's item has none: the host gives `PlayerBarFacts` by the item's key, as a value that changes. A text rule per kind turns them into words, and the skin writes the words from its strings |
| Close | Ends the shown slot, or both. What happens to music under a voice is the shared player's rule, not the bar's |
| Filter | An item left out hides the bar, and does not uncover the music under it |
| Veto | The policy says which actions the host is asked before: close and open, on iOS every action but the speed. One question at a time. iOS's source closes without asking; the decision above is followed |
| Music's speed | From a length on, 10 or 20 minutes by platform; an unknown length has none |
| Speed notices | A rule beside the tap's rule: Android and iOS tell the same change differently |
| Seek | Only on the desktop (music) and the web. Silent while held; the item follows the pointer or only its release, by the policy |
| Order | Not in the bar yet: the pinned shared player has none |

The row as built (`PlayerBarRow`, `PlayerBarStyle`, `PlayerBarPanel`,
`PlayerBarShell`, `PlayerBarChatOpener`):

| Point | Settled as |
| ----- | ---------- |
| One row | The chat, the chat list and the shared media draw the same row; only the card and its insets differ, and those are the stack's |
| Parts | Two lists of parts, from each end inwards, each with its room; the text has what is left. A part the bar does not have takes no room |
| Leaving | The row keeps the last item and its position until it has gone; Android holds it 200 ms first |
| Entering | A row in the stack's first rows is at rest; one that comes later turns its glyph from play to pause |
| Position | A clock ticks as often as the line gets a pixel longer, only while the item plays and the row is seen |
| Neighbours by a swipe | The text goes out and the next item's comes in from the other side: the bar knows only the item it shows, so the neighbour's words are not seen under the finger, as they are on iOS |
| Speed menu | The chrome menu, with the speed slider; under a resting pointer it goes once the pointer has left it, and a press on the button under it is still the button's |
| A burst of closes | One: what plays behind comes in at once, and a second press in half a second does not close it too |
| Notices | The host's, on the surface the bar is on; the hint at the speed button is the row's |
| Presets | Android is measured against a recording; iOS, desktop and web are from source and unchecked |

### A tap is a navigation intent

The controller emits "reveal this item" (voice, round) or "open the full
player" (music) with the item and its owner key; the host's navigator
scrolls, pops, pushes or switches account (rule 11). `chat_ui`'s opener
gives the default for a chat. Before close and before a jump the host may
veto (a recording to discard first). The player spans accounts; the reveal
intent carries the account (rule 20).

### The floating media host

| Area | Decision |
| ---- | -------- |
| Package | `chat_ui`. |
| Mount | Once, by the app, above navigation, like the notice host; never per screen (rule 12). |
| Slots | The round float now; a regular video's picture in picture later; each with its own remembered place (rule 18). |
| Who draws the round | One predicate, "can the row show the picture now": the row reports visibility and that its screen is in the tree. Anything else (scrolled away, a screen pushed over the chat, another screen after leaving) means the float (rule 13). A surface can declare it never shows rows. |
| Hand-over | No gap: the receiving surface holds the last frame until the engine's picture arrives, and the move is the float's passage: a flight between the two rectangles is one of them (rule 14, corrected below). |
| Hidden is not closed | The float hides while the round recorder is open or the picture has no frame, and playback goes on (rule 17). |
| Place and gestures | Place, snapping, margins, the keyboard and the dismissal gesture are a float policy per platform (rules 15, 16). Dismissing stops the voice slot. Tap toggles. |
| Several windows | The float belongs to the last active window; one bar per window, closed together. |

Built 2026-12-26: `FloatingMediaController` (headless), `FloatingMediaPolicy`,
the sealed `FloatingMediaState`; `FloatingMediaHost`, and `FloatingRound` as the
first float in it. The state by trigger table is
`.scratch/audio/round-float-table.md`.

| Point | Settled as |
| ----- | ---------- |
| The passage | **Correction to rule 14**: no reference flies the picture between the row and the float. Android grows it in its place (seen in the recordings), iOS and the desktop slide it in from past an edge. Those are the presets; the flight is a passage a host can choose (`FloatingMediaPassage$Flight`), from the rectangle the row reports |
| Double picture | The row has the picture from the first frame it can; the float that leaves still shows it for its 250 ms, as the reference does |
| When it comes | Two frames after a start, since a row answers at the end of a frame; at once when a row loses the picture |
| No window active | The last active window keeps it: an app in the background moves nothing. When it closes, the one active before it. Without a window there is no float, and the item plays on. In another window it is there at once, at rest |
| Tablet columns | A value of the policy's rest. Android and iOS: the window is one room, over all columns. Desktop: each column's list is an area its screen reports (`FloatingMediaAreaBox`); the place names the area, and the main one stands in for one that is gone |
| Hidden | While a round is recorded, while the host asks, when the item cannot play, and on the desktop until there is a picture. Only Android's source hides it while recording; the rule above is followed on all, by one value |
| Thrown out | Ends the voice slot when it is out of the window (Android), or silences it at once and ends it then (iOS, desktop). Another item the user started meanwhile is left alone |
| Place | Per window size over restarts, while the app runs, or always, through `FloatingMediaPlaces` |
| Floats | The host takes any widgets; a later kind brings its own and keeps its place under its own `slot` name |

### Reflect, never decide

Interruptions and accounts are the arbiter's and the shared player's rules;
the bar and the float only reflect state (rule 19).

## Why

- A stack with an order and a replacement rule expresses all four clients'
  accessory bars with one component, and the next accessory row is a row,
  not a layout change in every screen.
- One height as the output keeps the list's content still while rows come
  and go.
- A per-screen row over global state is what the references do, and it
  makes "already open on entry" fall out of construction.
- A navigation intent keeps the controller free of routes; only the host
  knows how to reach an item's owner.
- One predicate for the round's surface removes every per-screen case: the
  float shows wherever the row cannot.

## Rejected

The tickets record no rejected alternative for these components.

## Consequences

- `chrome_foundation` gains the header panel stack and stays a leaf.
- `chat_ui` gains the player bar row and its controller, the default opener,
  the floating media host and the round float.
- A screen that wants the bar adds one row and passes one inset; a screen
  that does not, does nothing.
- A host supplies the order presets it wants, resolves the navigation
  intent and mounts the floating media host once.
- Look and motion (the row's glass and text, the speed button's morph, the
  float's flight and fling) are ported with a device loop at
  implementation.

## Unverified

The motion values and the float's rules of every platform but Android (rule 8)
are read from source, not seen side by side. On Android the float's keyboard
rule, its taps, its hiding while recording and the left side are from source.
Our own recording against the reference's is still to be made.

## Open

- For the device pass: the bar during chat list search on Android, the
  float over the media viewer and during a call, an account switch.
