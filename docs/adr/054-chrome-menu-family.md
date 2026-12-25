# ADR 054: The chrome menu family

Every menu a control opens (a header's more-options button, a sheet's
overflow button, a send button held) is one **chrome menu**: one headless
core (entries, the gesture and dismissal policy, the anchored fit, the
overlay session with its guards) under a swappable **look** (the glass menu,
the classic popup, or a host's own) and that look's **motion preset**. It
lives in `chrome_foundation`.

**Status**: Proposed (2026-12-07, menu system)  
**Date**: 2026-12-07  
**Supersedes**: [ADR 052](052-glass-menu.md) (the glass menu is now the
glass look of this family; its motion, gesture and guards carry over)  
**Relates to**: [ADR 020](020-package-topology.md) (`chrome_foundation`
stays a leaf), [ADR 027](027-foundation-theme-glass-motion.md) (glass,
motion roles, speed), [ADR 031](031-localization-accessibility-and-input.md)
(labels are host strings), [ADR 026](026-composer-model.md) (the **pointer
menu** and the composer's **selection menu** stay separate components)

Notes: the reuse survey, with file:line references into the reference
client, is `.scratch/menus/reuse-survey.md`.

## Context

ADR 052 ported the reference's newer glass menu for the chat header. The
reuse survey found the reference shows menus in four containers over one row
widget (`ActionBarMenuSubItem` rows in an `ActionBarPopupWindowLayout`):

| Container | Where (reference) | Look | Motion |
| --- | --- | --- | --- |
| Glass overlay (`SimpleActionBarMenuOverlay`) | the chat header, the profile, every simple-header screen (about 85) | glass shape grown out of the button | two underdamped springs, smoothstep close |
| Classic popup (`ActionBarPopupWindow`) | the media viewer ⋮ and its video settings, the attach sheet ⋮, the sticker pack ⋮, the photo picker's send hold, the story viewer | raised card, ~12 dp corners, soft shadow | unrolls from its top over 150 + 16 per row ms, rows fading in and rising 6 dp; leaves over 150 ms drifting 5 |
| `ItemOptions` | the chat list ⋮, the send preview's options, many context menus | the same card, optional dim and blur | fade 150 ms + scale 0.95 → 1 on an overshoot from the corner |
| Message menu | the message context menu | card on blurred glass, reactions strip | the context popup, reactions growing on fast devices |

Rows, gaps (8), subheaders, check rows, swipe-back pages (300 ms on the ease
curve; the main page slides half out under a 25% dim while the nested page
slides in and the card resizes) and custom rows (the speed slider, toggles)
are shared by all of them. Hold-and-slide exists on the glass header button
(long press), the classic header button (press and drag down) and on every
`ItemOptions` anchor; the send options and the message menu have none.

The repo had the glass menu (ADR 052), a framework `RawMenuAnchor` with the
catalog's panel on the pack sheet, a pushed route with plain text rows in the
attach sheet, and a plain container inside mpx's viewer. The user asked for
one reusable, customizable menu system used everywhere, with motion by
platform and site, and the iPhone taking the Android menu until a native
glass is built for it.

## Decision

1. **One family, one package**: `chrome_foundation` (`src/menu/`). It
   depends on nothing new and stays a leaf (ADR 020).
2. **Headless core, each part usable alone**:
   - **Entries** (`ChromeMenuEntry`): `action` (label, icon, destructive,
     enabled, check mark), `page` (a nested swipe-back page with a back row
     and an optional trailing value), `gap`, `subheader`, `custom` (a host's
     row, which gets a handle to close the menu).
   - **Gesture and dismissal policy** (`ChromeMenuGesture.step`): one pure
     table of phase (closed, open: held / marked / page depth, closing) by
     event (open, slide, lift, cancel, tap, the anchor again, outside, back,
     close, gone) to the next phase and an effect (show, mark, choose, open
     page, close page, close). The table is in the class's doc and in its
     test, row by row. Guards are rows of it: a burst opens one menu, one row
     runs per open, a closing menu takes no input, back steps out of a page
     before it closes the menu.
   - **Anchored fit** (`ChromeMenuFit.place`, `ChromeMenuPlacement`): side
     (below / above, covering the anchor or beside it, an offset), the edge
     it lines up with (start / end / centre), flipping when it does not fit
     (preferred side unless clipped, then the roomier one, its height cut to
     the room), sliding inside the bounds but never further out than an
     edge-aligned anchor. Taken from fish_hub's anchored overlay (side
     strategies, keyboard-aware bounds) and kept pure.
   - **Session** (`ChromeMenu.show` → `ChromeMenuHandle`; `ChromeMenuAnchor`,
     `ChromeMenuTrigger`): an overlay entry, not a route (a route would cancel
     the held press), with a claim on its page's back (`ChromeBackClaim`, held
     until it starts to close; a refused pop is told to every entry of the
     route, so a page whose own pop scope acts asks `isHeldOn` first), the
     root back dispatcher, Escape, an outside layer that swallows the press, the
     keyboard closed on open and never given back, the double-tap window
     (300 ms) on the anchor, a 400 ms hold that keeps the gesture, and the
     long-press haptic. The core measures the page (widest label, at least
     196) and lays the rows out; a page whose rows have no icon drops the
     empty icon slot.
3. **Looks** (`ChromeMenuLook`, an extendable class; the core hands it a
   `ChromeMenuStage` and the built rows, the look plays its open and close
   and reports `gone`):
   - `GlassMenuLook` — ADR 052's glass shape, motion (`GlassMenuMotion`),
     content cross-fade, 10% dim and anchor settle, now a skin over the core;
     placements `hangFrom` (default) and `standOn`.
   - `ClassicMenuLook` — the classic card (12 corners, shadow, palette
     surface, separator band gaps, optional dim), placements `dropDown`
     (default: over the control from its end corner, turned up when it does
     not fit) and `popUp` (above a control at the bottom).
   - A host extends `ChromeMenuLook` for its own look; the core, the policy
     and the fit stay.
4. **Motion presets**: the glass look plays `GlassMenuMotion`; the classic
   look plays an `AppearMotion` (the existing appear family):
   `ClassicMenuMotion.forPlatform` is `unfold` (the classic reveal) on
   Android **and iOS**, `grow` on a desktop; a site names `zoom` (the
   context popup, `ItemOptions`) or `burst` (reactions) where the reference
   does. Page turns and the slider's settle are `ChromeMenuTiming` specs; all
   run under the motion scope's speed.
5. **The iPhone takes the Android menus** until a native glass menu is built:
   the classic motion preset does not branch for iOS, and the example's
   message menu chrome is a host policy (`AppPlatformPolicy.messageMenuLook`,
   `MessageMenuLook`) that is `android` on both phones (`desktop` on a
   desktop and in a browser). A host gives an iPhone another look with
   `AppPlatformPolicy$Mobile.iOS(messageMenuLook: …)`.
6. **Custom rows**: `ChromeMenuSpeedSlider` is the reference's speed slider
   (44 tall, the whole row its track, accent fill lightening below 1x, ticks
   at 0.5…2.5, "Speed" and "1.5x" in bold, white over the fill; a drag moves
   by the finger's travel and snaps within 5% of a stop, a tap sets the
   value under the finger and snaps within 10%; the range 0.2–3).
7. **Sites in this repo**:

   | Site | Look | Placement / motion |
   | --- | --- | --- |
   | Example chat header ⋮ | glass | hang from the end pill; tap or hold-and-slide |
   | Pack sheet ⋮ (`panel_pages`) | classic | drop-down over the button; tap or hold-and-slide |
   | Attach sheet send button held (`attach_sheet`) | classic | pop up above the button, the context popup (`zoom`), 20% dim |
   | Attach sheet ⋮ and the confirm box's menus (`attach_sheet`) | classic | drop-down at the control or the pointer |
   | Example message menu on iOS | the Android message menu chrome | its zoom from the corner by the press |

8. **Not this component**: the **pointer menu** (the desktop popup at the
   pointer with shortcut hints and keyboard navigation) and the composer's
   **selection menu** stay their own components; both are candidates for a
   later look over this core.

## Consequences

- The glass menu's public names (`GlassMenuAnchor`, `GlassMenuTrigger`,
  `GlassMenuEntry`, `GlassMenuStyle`, `GlassMenuPlacement`, `GlassMenuRow`)
  are gone: `ChromeMenuAnchor(look: GlassMenuLook(...))`,
  `ChromeMenuTrigger`, `ChromeMenuEntry`, `ChromeMenuStyle`,
  `GlassMenuLook.hangFrom` / `standOn`, `ChromeMenuRow`. `GlassMenuMotion`
  stays (its `hold` and `doubleTapWindow` moved to `ChromeMenuTiming`).
- Converted through mpx menu seams (amendment 2026-12-08 below): the media
  viewer's ⋮ and its video settings menu, and the library picker's album
  switcher.
- Listed, not converted (no behaviour behind them yet): the composer send
  button's held options (the reference now opens a send preview with an
  options list; the outbox has no silent or scheduled send to run), the chat
  list ⋮ (no chat list in the repo).
- Not ported yet: the classic reveal's per-row fade and 6 dp rise, the main
  page's half slide, 0.95 scale and 25% dim under a nested page (the rows
  slide and the card resizes), a swipe right to go back, the classic header
  button's press-and-drag-down open, `ItemOptions`' blur and anchor redraw
  above the dim.

## Amendment 2026-12-08: the viewer's menus and the album list

mpx now has menu seams (its ADR 0006 and 0011, amendments 2026-12-08):
`ViewerChrome.presentMenu` hands a host the viewer's overflow menu
(`ViewerMoreMenu`) or video settings (`ViewerSettingsMenu` with
`ViewerVideoSettings`: the speed as a listenable, the speed rule, the
qualities), and `LibraryPicker.albumMenu` the album list
(`LibraryAlbumMenu`), each with the control's rectangle; the host returns a
`PresentedMenu`, and mpx keeps one up at a time, holds the viewer's controls
while it is up and closes it when they hide or the item changes. A press
dragged down out of the control opens the menu held: mpx forwards it to
`track` / `release`, the classic header button's press-and-drag-down open,
which this family had not ported yet.

| Site | Look | Rows |
| --- | --- | --- |
| Viewer ⋮ (`chat_ui` `ChatViewerMenu`) | classic, its own dark palette (card `F9222222`, rows `FAFAFA`, gap band `181818`, accent `6BB6F9`), drop-down over the button | the item's menu actions with their icons |
| Viewer video settings (`ChatViewerMenu`) | as above | `ChromeMenuSpeedSlider`, a gap, then the five named speeds (0.2, 0.5, 1, 1.5, 2) with the speed playing checked, or a Quality subheader and the qualities with the one playing checked when there are two or more. The slider keeps the menu open and sets the speed (settled by the policy's rule) as it moves; a speed or a quality closes it |
| Attach album switcher (`attach_sheet` `AttachMenu.presentAlbums`) | classic, theme palette, drop-down at the switcher's start | per album: its 30 cover 16 in, the name 12 after it, the count after the name in 13 at 40% |

For these the family gained `ClassicMenuLook.palette` (a popup over a
surface of another theme) and `ChromeMenuEntry.action(detail:)` (the
count after the name).

Not done: the ⋮ menu's Save to gallery → download quality page. The chat's
viewer offers no qualities (no host passes `qualitiesOf`), and the actions
carry no download qualities; the page needs both before it means anything.
The opening hold plays the long-press feedback (`byHold`), where the
reference's classic drag-down plays none.

## Amendment 2026-12-08 (2): room around the rows per look, the viewer's lists

**Room above the first row and below the last.** The style had 5 for every
look; the reference has it on the glass menu only.

| Look / site | Reference | Room |
| --- | --- | --- |
| Classic popup (`ActionBarPopupWindowLayout` with `popup_fixed_alert4` / `alert2`): header ⋮ drop-downs, the media viewer's ⋮ and video settings, the sticker pack sheet ⋮, the attach sheet ⋮ and album list, `ItemOptions` (send hold) | `setPadding(dp(8))` equals the 9-patch's shadow: in the xxhdpi bitmaps the card turns opaque at pixel 25 from the edge, the padding marker starts at 25 too, so the first row starts at the card's edge. The blurred variant pads `dp(8)` with `BlurredBackgroundDrawable.setPadding(dp(8))`, again the shadow. | 0 (`ChromeMenuStyle.standard`, the classic look's default) |
| Glass menu (`SimpleActionBarMenuOverlay.prepareContent`) | `takeOffPopupLook(content, dp(5))`; nested pages `takeOffPopupLook(page, 0)` inside the same padded content | 5 (`ChromeMenuStyle.glass`, the glass look's default) |

A site that differs passes its own style; the sites in the repo all take
their look's default, held by a per-site table test in the example.

**The media viewer's ⋮ for a chat item** (`PhotoViewer` menu, shown for a
message in a chat that is not a thread): Save to gallery, a gap (`0xFF181818`),
Open in…, PiP, Show all media, Save GIF, Show in chat, Create sticker, Reply,
Report, Share, Show stickers, Set as main, Translate, Delete, Stop download;
Forward (`sendItem`) sits in the bar. Ported: Save, the gap, Show in chat and
Reply (both close the viewer first, as `closePhoto` does before the chat acts),
Share, Delete; Delete left the bar. Not ported: Open in… (no external open
of a picture in the host), PiP, Show all media (no media screen), Save GIF,
Create sticker, Report, Show stickers, Set as main, Translate, Stop
download (no seams for them). The example's Reply, like the message
menu's, is a notice: the demo composer has no reply.

**The video settings** gained Loop after the speeds or qualities, a toggle
drawn in the accent while on (`setEnabledByColor(playerLooping, white,
0xFF73B4EC)`; the family's `accented` row, in the popup's accent). It turns
the loop over through mpx's `ViewerVideoSettings.onLooping`; the user's
choice holds over the policy's loop rule while the item plays (the reference
also keeps it per message, `VideoPlayer.saveLooping`; not kept here).
Chromecast, the last row there, is not ported: no cast seam.

**Motion.** The speed's words roll on the slider (`ActionBarMenuSlider`'s
`AnimatedTextDrawable`: 165 ms `EASE_OUT_QUINT`, amplitude 0.3, characters
from the end) and on the settings button's badge (`ChooseQualityLayout.QualityIcon.topText`:
the speed in a 10 tall pill of radius 3 cut out of the gear by a 1 ring, text
7, empty at 1x; default `AnimatedTextDrawable` timing 320 ms
`EASE_OUT_QUINT`). The rolling text moved from the example into
`chrome_foundation` (`ChromeRollingText`); the attach sheet's count badge
still rolls its own digits, driven by its controller, and can move onto
`ChromeRollingLine` when its tests stop reading the digits as widgets. The
play button morphs (`PlayPauseDrawable`, 200 ms on the viewer's progress
view): `ChromePlayPauseGlyph` keeps its timeline (lean −5° over steps 0–100,
turn to 90° over 100–484, both ease in-out; shape over 166–383 of 500) on
the stroke family's outlines instead of the filled `Theme.playPauseAnimator`
paths; mpx's `ViewerChrome.playPauseIcon` lets one widget carry both states.


## Amendment 2026-12-09: a held press pins the glass menu only; the viewer's bar buttons press

**Pin on lift.** A menu opened by a held press used to stay open when that
press lifted past the rows, on every look. In the reference that is the glass
menu's rule only:

| Generation | Reference | Lift on a row | Lift past the rows |
| --- | --- | --- | --- |
| Glass menu (`SimpleActionBarMenuOverlay` from `ActionBarMenuItem.onTouchEvent`, long press) | `ACTION_UP` with `selectedMenuView == null` and the overlay shown: nothing closes ("released past the items, the menu in the overlay stays open") | chosen, closes (a page row opens its page and stays) | **stays open** (pins) |
| Classic popup (`ActionBarMenuItem.onTouchEvent`, `showSubmenuByMove` drag down out of the button) | `ACTION_UP` with `selectedMenuView == null`, `showSubmenuByMove && !overlayShown`: `popupWindow.dismiss()` | chosen, closes (a page row opens its page and stays) | **closes** |
| `ItemOptions` hover release (`releaseHover`) | performs the click of the hovered row; none hovered, nothing dismisses | chosen | stays open |

The rule is the phase's: `ChromeMenuEvent.open(byHold:, pinsOnLift:)` puts it
on `ChromeMenuPhase.open`, which keeps it while the press slides, and a lift
with no row marked closes (`close`) when it does not pin. The look gives the
default (`ChromeMenuLook.pinsOnLift`: glass true, classic false, each a
constructor field), a site overrides it (`ChromeMenu.show` and
`ChromeMenuAnchor`'s `pinsOnLift`), so an `ItemOptions`-like classic site can
pin. A cancelled press unmarks and leaves the menu as it is on both looks (no
row is chosen, nothing closes), as `ACTION_CANCEL` does there.

Sites, all on their look's default: the chat header (glass, pins); the media
viewer's ⋮ and video settings (mpx's drag out of the button, classic), the
sticker pack sheet ⋮ (held press, classic), the attach album list (drag out
of the switcher, classic) close on a lift past the rows. The attach send menu
and overflow open by a tap and are untouched.

**The viewer's bar buttons press.** mpx's `ViewerChrome.barButton` builds
each top bar button around its icon; `ChatViewerChrome.inkBarButton` fills it
with `ChromeInk`: the reference's action bar items take
`Theme.createSelectorDrawable(ACTION_BAR_WHITE_SELECTOR_COLOR)` from
`ActionBar.setItemsBackgroundColor` (the back button and every menu item),
which is `RIPPLE_MASK_CIRCLE_20DP`: an unbounded ripple of radius `dp(20)`
around the item's centre (a mask circle of the same radius before API 23) in
`0x40FFFFFF`. Ported as a circle of 20 in white at 25 %, the platform's kind
of feedback (`ChromeInkKind`). The viewer keeps each button's semantics and
the drag out of a menu button around what the builder returns.
