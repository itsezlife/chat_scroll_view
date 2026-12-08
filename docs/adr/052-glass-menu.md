# ADR 052: The glass menu

A control on glass (a header pill, a floating button) opens its menu as one
shape: the control's glass stretches into the menu and pours back into it.
The menu opens on a tap, or on a press held on the control that then slides
over the rows and chooses the one it lifts on. It lives in `chrome_foundation`
as the **glass menu** (`GlassMenuAnchor`, `GlassMenuTrigger`,
`GlassMenuEntry`, `GlassMenuStyle`, `GlassMenuMotion`), so every surface that
needs it takes the same motion, gesture and guards.

**Status**: Superseded by [ADR 054](054-chrome-menu-family.md) (2026-12-07): the glass menu is the glass look of the chrome menu family  
**Was**: Proposed (2026-12-02, header modes ticket T10)  
**Date**: 2026-12-02  
**Relates to**: [ADR 020](020-package-topology.md) (`chrome_foundation` stays a
leaf), [ADR 027](027-foundation-theme-glass-motion.md) (glass, motion roles,
speed), [ADR 031](031-localization-accessibility-and-input.md) (labels are host
strings), [ADR 026](026-composer-model.md) (the **pointer menu**, the desktop
popup, is a different component)

Notes: `.scratch/feedback-2026-11-30/T10-header-modes.md`.

## Context

The chat header's more-options button opened a stock popup route scaled from
the corner. The reference's current glass design does not open a popup
window from that button: it opens a full-screen overlay in the page whose one
glass shape starts as the button's pill and grows into the menu
(`SimpleActionBarMenuOverlay`, opened by `ActionBarMenuItem.toggleSubMenu`
through `setSubMenuOverlayProvider`, ChatActivity.java:2570-2587). Its motion
is two underdamped springs (width leads, height 20 ms behind) for the open
and smoothsteps for the close, then a squash of the pill
(SimpleActionBarMenuOverlay.java:417-492, 587-692). A long press on the
button opens it too and keeps the gesture: the finger slides over the rows,
the row under it is pressed, and the lift chooses it; lifted past the rows the
menu stays open (ActionBarMenuItem.java:305-444). The same overlay serves
other glass buttons; the reference has a variant that grows up out of a pill
below (`pillBelow`).

The user asked for this menu reusable on every surface and customizable.

## Decision

1. **Package**: `chrome_foundation`, next to the glass and the motion it is
   made of. It depends on nothing new and keeps the package a leaf.
2. **Shape**: `GlassMenuAnchor` wraps the control. While the menu is up the
   control is hidden and the menu's glass starts on its box: the control's
   `content` fades and shrinks inside the growing shape, the rows fade in and
   grow with the shape's width from the anchored corner. A control without
   glass of its own (`glass: false`) has the menu's glass fade in over it
   instead and no squash.
3. **Placement**: `GlassMenuPlacement.below` hangs the menu from the control,
   its top end corner 8 above the control's, covering it (a header);
   `above` stands it on the control, centred (a control at the bottom).
4. **Motion** is pure (`GlassMenuMotion`, seconds in, factors out), so a test
   reads any moment without a ticker; its clock runs under the motion scope's
   speed, and an instant speed opens and closes at once.
5. **Overlay, not route**: a pushed route makes the navigator cancel every
   pointer down in it, which would end the held press that opened the menu.
   The menu is an overlay entry in the page's overlay. It claims the page's
   back with a pop entry (a back closes the menu before the page's own pop
   scopes act), listens to a root back dispatcher where there is one, takes
   Escape, and closes on a press outside, which it swallows. Closing, it
   takes no input: a press goes to what is under it.
6. **Gesture**: `GlassMenuTrigger` wraps the button that opens the menu with
   a long-press recognizer (400 ms, the platform's long press). Held, it
   wins over the button's own tap, opens the menu with the platform's
   long-press feedback, marks the row under the finger as it slides, and the
   lift chooses the marked row; a lift with none marked (past the rows, or
   where it was held) leaves the menu open. A move past the slop before the
   hold is a drag: nothing opens.
7. **Guards**: an open while the menu is up or pouring back does nothing (a
   burst opens one menu); one row runs per open; a second tap inside the
   control's box within 300 ms of the open closes the menu (a double tap).
   A row runs as the close starts, as the reference's does; a row that
   opened a page takes the menu with it at once.
8. **Customization**: rows are `GlassMenuEntry.action` (label, icon,
   destructive, enabled), `.gap()` and `.custom(builder, height)`; the
   geometry and the two glasses are a `GlassMenuStyle` value with `copyWith`
   (`standard` is the reference's: rows 48, icon 24 at 18, label 43 after
   it at 16, padding 5, gap 8, at least 196 wide). Labels are host strings.
   Colours come from the palette (text and icon `onSurface`, destructive
   `destructive`, press `onSurface` at 6%).
9. The **pointer menu** stays the desktop popup at the pointer; a glass menu
   is for a glass control.

## Consequences

- The chat header's more-options menu is the first user. Other surfaces that
  should take it: the pack sheet's more-options button (`panel_pages`), the
  media viewer's more-options button (`chat_ui`), the send button's held
  options (send without sound, schedule) in `chat_composer`, the attach
  sheet's confirm box options (`attach_sheet`), and the chat list header.
- Not ported: the reference's swipe-back pages inside a menu (a nested page
  of rows) and the bulge of a menu standing above a pill; a menu taller than
  the screen scrolls, but a sliding finger does not scroll it.
