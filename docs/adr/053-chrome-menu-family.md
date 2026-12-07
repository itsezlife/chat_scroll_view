# ADR 053: The chrome menu family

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
     the held press), with a pop entry on its page, the root back
     dispatcher, Escape, an outside layer that swallows the press, the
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
- Listed, not converted (they live in mpx, which this repo pins):
  - the media viewer's ⋮ and its video settings menu (`mpx_ui`
    `ViewerChromeOverlay`, a plain container): mpx needs a menu seam
    (`ViewerChrome` handing the actions and the anchor rectangle to a host
    builder) before `chat_ui` can open the classic menu there with the speed
    slider and the five preset rows;
  - the library picker's album switcher (`mpx_ui` `LibraryAlbumSwitcher`).
- Listed, not converted (no behaviour behind them yet): the composer send
  button's held options (the reference now opens a send preview with an
  options list; the outbox has no silent or scheduled send to run), the chat
  list ⋮ (no chat list in the repo).
- Not ported yet: the classic reveal's per-row fade and 6 dp rise, the main
  page's half slide, 0.95 scale and 25% dim under a nested page (the rows
  slide and the card resizes), a swipe right to go back, the classic header
  button's press-and-drag-down open, `ItemOptions`' blur and anchor redraw
  above the dim.
