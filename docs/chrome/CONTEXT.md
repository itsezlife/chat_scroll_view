# Chat Chrome

The chrome around a chat's message list: the theme and glass it paints with,
the panel shell and its pages, how the panel is presented, the composer, and
the player chrome and the record control of `chat_ui`.
Covers `chrome_foundation`, `panel_shell`, `panel_pages`, `panel_presentation`,
`chat_composer`, `composer_editable`, `chat_wallpaper` and `bulletins`. Does not cover the catalog viewport (see the
[Panel Catalog glossary](../panel-catalog/CONTEXT.md)) or content and asset
terms (see the [Content and Assets glossary](../content/CONTEXT.md)).

Decisions: [ADR 025](../adr/025-panel-shell-and-pages.md),
[ADR 026](../adr/026-composer-model.md),
[ADR 027](../adr/027-foundation-theme-glass-motion.md),
[ADR 028](../adr/028-panel-presentation.md),
[ADR 029](../adr/029-host-integration.md),
[ADR 031](../adr/031-localization-accessibility-and-input.md),
[ADR 038](../adr/038-composer-editable-fork.md),
[ADR 040](../adr/040-chat-wallpaper.md),
[ADR 045](../adr/045-bulletins.md),
[ADR 063](../adr/063-audio-in-the-chat.md) (proposed: the cue door, the record control),
[ADR 064](../adr/064-header-panel-stack-and-floating-media-host.md) (proposed: the header panel stack, the floating media host).

## Language

### Foundation

**Chrome palette**:
A small semantic color set (surface, onSurface, accent, separator, destructive, placeholder) with light, dark and custom constructors.
_Avoid_: Flat per-widget color class, `ThemeData` colors as the chrome source

**Token group**:
An immutable per-component token class (composer, panel, glass, actions) derived from the palette, with `copyWith` and `lerp`.
_Avoid_: One flat token class, `ThemeExtension`

**Chrome theme scope**:
Required, nestable, animatable theme scope. Lookup asserts without one; a nested scope overrides only the groups it supplies.
_Avoid_: Silent light fallback, theme parameter on every widget

**Glass material**:
What a glass surface is made of apart from its colours: corners, edges, shadow, refraction and blur. A value: a surface takes the preset of its role (island, button, bar, menu, panel, bubble) and adjusts it, or builds its own. Its colours are the theme's for its colour role, or the surface's own.
_Avoid_: Flag-driven glass widgets; a closed list of looks named after their first call site

**Glass quality**:
Host policy (full liquid, frosted, flat, off) plus a lite-mode flag, combined with detected capabilities, the presence of a glass source and route motion to pick a strategy.
_Avoid_: A public renderer interface, per-widget quality flags

**Glass source**:
The content subtree that sampled glass frosts, marked by `GlassSource` inside a `GlassSourceScope`. One capture per frame is shared by every surface in the scope.
_Avoid_: Reading back the onscreen target for each surface

**Chrome scrim**:
The backdrop under a surface that comes up over the whole window: an optional blurred, toned still of the window taken just before the surface first paints, under a dim fill. A press outside the surface and back close it; it fades in and out and can be cancelled; it owns its stills and disposes them. Presets per platform say whether there is a still, how it is blurred and toned, and how dark the dim is. The still is an opaque picture of the whole window, so nothing beneath needs to hold still. The dim and the still may fade on separate clocks, and an outside press closes on contact or on lift as the preset says. Under a reduce-transparency setting it keeps the dim only. It may also give the surfaces on it (a menu, a tab pill) a toned still to frost.
_Avoid_: A full-window live blur filter; a backdrop each overlay builds for itself; a still that holds the surface it is under

**Peek**:
A source held under a finger (a chat in the list, a sticker cell) shown large over the window on a chrome scrim, perhaps with a menu beside it, until it closes, a row is chosen or it expands. One gesture policy for every site; the look is a frame (the card, or a site's own) with its motion preset.
_Avoid_: Preview fragment, popup, a route for the preview

**Peek session**:
One peek from its hold to its going: the phase in the policy's table, the overlay entry, the scrim, the clocks, the menu timer and the wait for the content. One at a time per peek controller.
_Avoid_: Preview controller (the controller is the host's handle across sessions)

**Pinned peek**:
A peek that stays after the finger lifts, taking taps: its menu rows, a tap on its content, a press outside, back.
_Avoid_: Sticky preview

**Expand**:
A peek turning into the full screen it previews (the chat opened in place), from a tap on a pinned card or a pull past the threshold of a passive one. The content stops being a preview when the expand is over.
_Avoid_: Open (an open starts from the list, not from a peek)

**Chat preview**:
The peek of a chat from the chat list: the chat read-only in a card (no composer, a simple header, no read marks), the chat's actions under it.
_Avoid_: Chat peek window, quick look

**Width class**:
How wide the window is, in three live classes a web policy reads for layout and presentation: compact (up to 600 logical pixels), medium (601 to 925), expanded (over 925). It changes as the window resizes. A host option counts a landscape phone (up to 950 wide and 450 high) as compact; it is off by default.
_Avoid_: Reading the platform for layout on the web; a device type (phone, tablet) where a width is meant

**Input class**:
How the user points, touch or mouse, from the browser's operating system and the pointer kind of each event; a web policy reads it for interaction (hover, long press, tap, density). The standing class follows the last pointer event; a single gesture reads its own event's kind.
_Avoid_: Picking a whole platform family from the width alone; one class fixed for every event

**Motion role**:
A named duration and curve (list transition, panel slide, search, popup show). A global speed scale implements reduce-motion and lite mode.
_Avoid_: Literal durations in components

**Chrome icon**:
A semantic icon id resolved through the foundation registry; hosts register painters for custom ids.
_Avoid_: Icon widgets named by shape in composer or tab descriptors

**Morph glyph**:
A stroke glyph with a closed set of states that morphs between them (back arrow and close X; menu bars and back arrow; magnifier, back chevron and busy arc; close X and busy ring; chevron up and down). One headless state machine runs every family: one state shown, one progress, a family's delay into a state, a spinner that must come round before its state is left, and a change mid-morph that moves on from the frame on screen. A family's look (stroke, measures, timing) is a value; a stock look is its default. A spinner turns only while it is visible.
_Avoid_: A painter per screen with its own animation controller; a busy spinner swapped in for an icon rather than morphed from it

**Counter roll**:
How a badge's number changes in place: it scales in, scales out, or replaces, with the changed digits rolling (a rise from below), the stable ones still and the pill's drawn width following inside a box that does not reflow. One headless roll under a motion value. The presets are the chat list row's, a folder tab's and a side control's; a new counter is a preset, not a port ([ADR 059](../adr/059-chat-list-next.md)).
_Avoid_: A counter animation per site; an animated switcher over a text; a number roll (that is text with no pill)

**Chrome strings**:
Required scope of grouped, host-provided strings, including plural functions. No production default language.
_Avoid_: Per-package label classes, hard-coded English defaults

**Cue door**:
The one point every chrome package plays short feedback through. Code names a **moment**; a pure table, moment by platform, gives a **haptic kind** and a **sound slot**, either of which may be none; the result goes to the **cue sink**. A host replaces a row of the table or the whole table. The door holds no switch.
_Avoid_: Haptics helper, feedback service, direct platform haptic calls

**Moment**:
A named point in the interface that may be felt or heard ("message sent", "record locked", "row held", "speed step"). A moment never names a haptic figure or a file.
_Avoid_: Event (unqualified), effect, sound id

**Sound slot**:
A named place for a short sample. The host registers a file per slot when it binds the **cue sink**; an empty slot is silent and the moment's haptic still plays. No chrome package ships audio files.
_Avoid_: Sound asset, sample id; slot (unqualified: a player's slot is a different thing)

**Haptic kind**:
One of a closed set of eleven figures: selection, light, medium, heavy, soft, rigid, success, warning, error, notification, long press.
_Avoid_: Vibration pattern, impact style

**Cue sink**:
The replaceable target of the **cue door**. The default plays the system haptic and no sample; a host binds it to its sample and haptic player and puts its own switches in front of it (the **cue gate**).
_Avoid_: Haptics sink (it carries sound too), feedback delegate

**Header panel stack**:
Ordered rows under a screen's header. Each row has an order key and a replacement rule (a row may stand in another's place); rows enter and leave with the platform preset's motion; the stack reports one total height that the screen gives its list as an inset, so content keeps its place. The order is the host's.
_Avoid_: Top bars, accessory bar, banner area

**Header panel row**:
One row of a **header panel stack**. A screen adds it to its own stack, with an optional filter and its own veto; an app shell may mount a row once instead. A row built while its content is already live appears open, with no appear motion.
_Avoid_: Strip, top panel

### Panel shell and pages

**Panel shell**:
The host-independent panel: pager, type tabs and bottom bar around the active page, and the search field for a page that does not place it itself. No insets, no positioning.
_Avoid_: KeyboardPanel, catalog shell, emoji panel

**Panel arrangement**:
How the shell lays out its chrome for the way the user points: `touch` (tabs and page actions in one floating bottom bar that hides as the content is read; the page's strip and inline search field as a sticky header that slides away with the reading) or `pointer` (tabs above the search field; a bar of the page actions the arrangement offers (backspace is not) that never hides on scroll and rises above the strip the page pins at the bottom, absent when none is left; an inline search field scrolls with the grid and never pins; nothing else a page draws slides). It is the one switch between those two layouts. Chosen by the presentation, given to the shell, read by pages through the scope. The platform is never read for it.
_Avoid_: Layout mode, platform layout, desktop / mobile shell

**Search exit**:
How the user leaves search mode, per platform family: `back` (a back press or Escape; the field's controls only clear the query) or `cancel` (also a Cancel text button beside the field while search is open, for a platform with no back press, where the hidden bottom bar would otherwise leave no way out). Given to the shell; defaults from the platform, `cancel` on iOS.
_Avoid_: Close button, dismiss mode

**Panel page**:
A registry entry: id, tab descriptor, builder and declared capabilities (search, bottom actions, top strip). The registry is open.
_Avoid_: Tab enum, allow bitset, plain widget page

**Sticky header**:
What a catalogue page draws over its content at the top under the `touch` arrangement (under `pointer` there is none): the strip, which slides away as the user reads on and returns as they read back (unless the page's policy pins it: the stickers strip stays whole, only search takes it away), and, for a page that places its search field inline, the field, which is the first thing in the content, scrolls away with it and pins to the top once search opens. The page pads the catalogue by their extent; the geometry is `CatalogStickyHeader`.
_Avoid_: A header that stands still, a field the shell draws for a page that placed it itself

**Panel shell controller**:
The single source of truth for the selected page id and the search state (open, query, focus intent). Presentation visibility is a separate controller.
_Avoid_: One controller for shell and visibility, `adopt*` back-doors, `GlobalKey` control

**Focus intent**:
Part of the search state: whether the search field should hold focus. The field realises it; losing focus withdraws it without closing search.
_Avoid_: Focus node owned by the host, search open as a proxy for focus

**Panel presence**:
Two `ValueListenable`s (`package:listen`) the shell publishes for the host's pause signals: panel visible (on screen, including while moving) and panel opening (moving). The presentation controller reports them.
_Avoid_: A shell that reads its own visibility, pause flags inside pages

**Fresh open**:
An open of a hidden panel after which every page comes back as a new open shows it: the presentation policy decides which kinds open afresh (the mobile keyboard replacement does, a popup or a dock does not), the presentation controller reports it to the shell before the panel is visible, and each page decides what it means for its content (back at its start, or its place kept). The shell shows the bottom bar on one. A panel of a kind that opens afresh ends a search left open once it is hidden, so a fresh open never starts in search.
_Avoid_: A reset on hide, a page that reads the platform or the arrangement to decide, a reset the shell decides

**Page controller registry**:
The per-page store of controllers (scroll offsets, loaded collections) that the shell controller owns, so a presentation switch restores page state.
_Avoid_: State kept in the page widget, `GlobalKey` reach-in

**Panel event**:
The one sealed outward effect type: content picked, backspace, action invoked, clear recents, page changed, search opened or closed. The host handles it and records recents.
_Avoid_: Callback bag, panel writing recents

**Page scroll activity**:
A typed drag, fling or idle signal a page publishes to drive bottom-bar hide and show.
_Avoid_: Reaching into page state through a key

**Catalog page**:
The shared page scaffold of `panel_pages`. Per-kind **page policies** supply layout presets, leaf tags, strips, long-press behaviour and declared actions.
_Avoid_: One page class per kind with copied viewport glue, a fully config-driven generic page

### Panel presentation

**Pack strip**:
The strip of the stickers page: a tab for the recents and one per pack, each drawn by the pack's cover, which plays when it is animated and its tab is in view, with a mark on the active one. It follows the catalogue's current section; a tap jumps to the head of the pack's section, marks the tab at once and holds the mark there until the jump ends, so one scroll controller (the catalogue's) drives both. A pack is a collection of the page's source, not a category of a catalogue.
_Avoid_: A second scroll controller for the strip, moving the mark from the strip's own scroll offset, a tab per sticker

**Justified rows**:
How the GIF page lays clips of different proportions out: rows of one height whose clips fill the width, each taking the share of the row its proportions ask for, the last row stretched to fill. Not a grid of equal cells, so it is not a `SectionLayout` of the catalogue viewport. `GifRowLayout` is the pure rule.
_Avoid_: Cropping every clip to a square, a masonry layout with ragged rows

**Panel presentation**:
The sealed kind of host for the panel: keyboard replacement, anchored popup, docked section (a sheet later).
_Avoid_: Platform-only fixed pair, open registry of presentations

**Presentation policy**:
A pure-Dart `$Mobile` / `$Desktop` strategy owning open triggers, dismissal, sizing and animation roles, with a browser `$Web` variant that is the mobile one in a handheld window (up to 600 logical pixels wide) and the desktop one in a wider window, and moves a panel it opened when a resize crosses that line. Defaults come from OS family and the window.
_Avoid_: `_vm` / `_js` forks, switching by last pointer kind

**Occupancy**:
A `ValueListenable` (`package:listen`) of the space a presentation takes (bottom, inline-end). The host aggregates it with composer extent into the viewport padding.
_Avoid_: A shared inset service every presentation reports into

**IME input port**:
The single host-fed entry for raw IME samples (height, animating, safe area).
_Avoid_: Foundation reading platform insets

**Presentation controller**:
The host-facing controller: sealed visibility state, show, hide, toggle, back, and strategy-aware intents. It wraps the shell controller.
_Avoid_: One controller class per presentation kind

**Auto-hide guard**:
True exactly while any `holdAutoHide()` hold is unreleased (a menu, a variant picker, a drag, a pointer button pressed inside the popup). The presentation controller counts the holds. A page's hold goes through the shell (**Page hold**); the shell counts those and the host turns the count into one hold here. Search focus is not a hold. A popup stays open while it holds, and hides 3 s after the last release if the pointer is away.
_Avoid_: Timers that ignore the guard, a flag the shell sets on the presentation, search focus as a hold

**Page hold**:
A claim a page keeps on the host's auto-hide while it shows a surface outside the panel's own box (a context menu, a variant picker): `PanelPageHost.holdAutoHide()` returns a handle whose `release()` is idempotent. The shell counts the holds of every page and publishes `PanelShellController.autoHideHolds`; the host listens and holds the presentation's auto-hide while the count is above zero.
_Avoid_: A page reaching the presentation controller, the shell naming a presentation

**Recents menu**:
The context menu a right click opens on an emoji of the recents under the pointer arrangement: copy, remove from recent, a separator, clear recent (attention colour). A page decision through a policy (`menuOf`), drawn by `CatalogContextMenuHost`, modal, with the keys of a menu and no item highlighted until the pointer or a key picks one; its items reach the host as `ContentCopyRequested`, `RecentRemoveRequested` and `ClearRecentsRequested`. The recents header has no clear button under either arrangement: a finger's long press on a recent asks the host to clear them.
_Avoid_: A header clear button, the page writing recents, a menu for a finger

**Variant picker**:
The card of an emoji's variants a press opens over the grid: the grid's own cell and glyph box for every option, one row with a separator after the first, above the pressed cell (below near the top edge), fading, modal on a barrier, holding auto-hide while open. A mouse opens it after a 500 ms hold, a click picks the emoji as shown; a finger after the platform's long press. Under the mouse the option under it gets the grid's 34 x 32 hover box.
_Avoid_: Options in a smaller container than the grid's cell, clipping the glyph, a picker that lets a press through

**Tone for all**:
The Smileys & People header's button under the pointer arrangement: a picker of the waving hand in each tone whose choice is the default variant of every emoji, forgetting the choices made per emoji.
_Avoid_: A tone that overwrites the recents, a button under touch

**Section tabs**:
The pointer arrangement's page switcher: one equal section per page across the column, the selected one marked by a sliding bar in the accent, the labels following it in colour, chosen on release; choosing slides the pages. Under touch the switcher is the pill in the bottom bar.
_Avoid_: The pill above the column on a desktop kind, a hover paint

**Anchored popup**:
The desktop and web presentation kind: the panel floats above the composer, opens at once on mouse hover over the toggle or on a click, hides when the pointer leaves it (at the next event pass from the toggle, after a short grace from the popup), and takes no layout space. It never takes focus: the composer keeps the caret however it was opened, and a click inside it (or in the dock, a picker, a menu or on a composer button) counts as the composer's tap region.
_Avoid_: Tooltip, dropdown, a popup that takes composer focus on any open, an idle timeout

**Popup hover area**:
What counts as the popup to the pointer: its card, a transparent gutter around it for the shadow, and a bridge down to the toggle, so there is no gap between the two where the pointer is over neither. A press in it is not an outside press.
_Avoid_: A gap between the toggle and the popup, hit-testing only the visible card

**Exempt region**:
A region of the host's screen, registered with the popup (the composer), where a press does not dismiss it. The toggle is exempt by itself.
_Avoid_: Dismissing on the press that is the user returning to type

**Panel toggle**:
The composer's one button for the panel. On the mobile kind it opens the panel and, while it is up, shows the keyboard glyph to give the keyboard back; on a desktop kind it opens, docks or undocks (per state) with one glyph in every state, drawn active while docked.
_Avoid_: A separate dock button, a second glyph for the open state on a desktop kind

**Dock preference**:
The user's choice to keep the panel docked at the inline end. It lives in the `PreferenceStore`; the controller starts from it and writes every dock and undock to it. Whether a dock is on screen is the **Standing dock**.
_Avoid_: A flag held only in the widget, persistence by the presentation package itself

**Hand-off**:
The phases by which the keyboard-replacement panel and the soft keyboard exchange the bottom slot: the panel keeps its emptied sheet until the keyboard is confirmed up (a settled reading that stands, with no other reading after it, for a short confirmation on the presentation clock), or closes cold after a timeout.
_Avoid_: Cross-fade between keyboard and panel, sample counters

**Panel height**:
The measured soft-keyboard height (content height without the safe area), remembered per orientation. The keyboard-replacement panel takes at least this height; a window-class default stands in until one is known.
_Avoid_: A fixed panel height, a height that includes the safe area

**Composer safe inset**:
The part of the bottom safe band that the keyboard presentation's occupancy has not covered yet: `max(0, band - occupancy)`. The host hands it to the composer as its bottom safe-area pad so the bottom of the window never steps.
_Avoid_: Adding the safe area to the occupancy a second time, peeling the safe area by platform

### Bulletins

**Bulletin**:
A short notice shown over a surface for a few seconds: a message, an optional title, an optional leading (icon, animation, thumbnail, countdown) and an optional action (Undo or a button). One is visible per surface; a new one replaces it.
_Avoid_: Toast, snack bar, banner (as the general term)

**Bulletin controller**:
The host-owned slot of one surface: shows a bulletin, replaces, dismisses, pauses and resumes it, and closes every bulletin exactly once with an exit reason.
_Avoid_: Global bulletin service, static visible bulletin

**Bulletin host**:
The widget that mounts a bulletin controller over a surface's content: layout, enter and exit, gestures and the announcement. Unmounting it closes the bulletin as the surface gone.

**Bulletin policy**:
Pure-Dart layout and motion values of one platform family (Android, iOS, desktop): placement, margins, radius, timeouts per duration class, transition, gestures. A host extends a stock policy to change a value.
_Avoid_: Platform forks of the bulletin view

**Commit on leave**:
An Undo bulletin's commit runs once when it closes by anything but Undo: timeout, swipe, replacement, dismissal, the surface gone.
_Avoid_: Commit on timeout only

**Bottom obstruction**:
What covers a surface's edges for a bulletin (the composer and its safe inset, the keyboard; a top bar), supplied by the host; the bulletin stays clear of it and follows it.
_Avoid_: Bulletin reading the keyboard or composer itself

**Surface**:
One route's page as feedback sees it: a screen, a sheet, a viewer, a dialog, a box layer, a pushed page. Each surface that can raise feedback, or sits over one that can, has its own bulletin slot, mounted over it and clear of its own bars.
_Avoid_: One feedback host on the main screen for every surface

**Surface stack**:
The app's live surfaces, topmost last, each with its slot (`BulletinSurfaces`). Feedback raised without a context (a denial from a callback, a job's outcome) shows on the topmost; a surface leaves it as its route starts to close and takes its notice with it. One per app, above the navigators.
_Avoid_: Sending headless feedback to a host captured where a screen was built, or to a host by name

**Surface layer**:
What a host lays over every surface's page (`ChromeSurfaceLayer`), applied once per route by the page's surface root (every chrome text root and box layer); the host's layer mounts the surface's own bulletin host. A surface reports its bottom bar into it (`ChromeSurfaceBar`).
_Avoid_: Mounting a host per call site, a host in the root overlay above all routes

### Player chrome

Decisions: [ADR 063](../adr/063-audio-in-the-chat.md) and
[ADR 064](../adr/064-header-panel-stack-and-floating-media-host.md) (proposed).

**Player bar**:
The **header panel row** that shows the app's player: one view state from a headless controller (which slot shows, the text lines, which controls exist, loading) and intents back (toggle, speed, close, next, previous, open). Its content never depends on the screen that hosts it.
_Avoid_: Mini player, now-playing strip

**Reveal intent**:
The navigation intent a tap on the **player bar** emits: "reveal this item" or "open the full player", with the item and its owner key. The host's navigator resolves it (scroll, pop, push, switch account) and may veto it.
_Avoid_: Jump callback, open chat action

**Floating media host**:
The one overlay above navigation (in the chat's UI package), mounted once by the app, that holds floating pictures, each kind with its own remembered place. The first draws a playing round item's **picture surface** whenever no row can. Hidden is not closed: a hidden float keeps playing.
_Avoid_: Picture in picture (that is the platform's window), overlay player

**View-once surface**:
The route a **view once** item plays on, over the chat (in the chat's UI package): the message comes out of its row, plays with a small player of its own, and goes back to its row or, **spent**, to dust. The shared player and the **player bar** never hear of it. What it does is a policy per platform; the web has none, and its row says to open the message elsewhere.
_Avoid_: One-time viewer, secret player

**Spent**:
Said of a **view once** message its receiver has played: its content goes, its row stays as a service line, on the sender's side too once the receiver opened it. An item that never sounded is not spent, nor is one its sender plays.
_Avoid_: Consumed, expired (a timer's word)

**Float policy**:
The per-platform strategy of a floating slot: default place, snapping, margins, keyboard avoidance, the dismissal gesture.
_Avoid_: Float config

**Full player**:
The surface over one headless controller for a queue of audio items (list with paging and search, order, repeat, speed, seek, item actions). Its form is the platform's: a sheet, a panel under the bar, or none.
_Avoid_: Music screen, player page

**Sound picker**:
The surface that edits one **sound choice** for a scope (chat or chat type): the catalog's list, default and none, add from a file, remove, a volume where the policy has one. A tap previews a tone; the preview stops on another row and on leaving.
_Avoid_: Ringtone picker

**Speech settings**:
What the user decides about speech turned into text: the languages whose models are on the device and the ones used, text while recording, and the device or a server where the host allows one. Their **privacy text** tells what becomes of the sound and where the models come from; it informs and asks for no consent.
_Avoid_: Model manager, consent sheet

### Composer

**Composer spec**:
A host-built, declarative description of the composer: header, panel, actions, enabled and busy.
_Avoid_: Mode enum, controller-owned mode state

**Composer header** / **panel** / **actions**:
Orthogonal slots: what sits above the field, what occupies the input row, and the data list of action descriptors.
_Avoid_: One growing mode enum, hard-coded buttons

**Action descriptor**:
Id, semantic icon, placement, enabled and visible, tap handler, and a required semantic label.
_Avoid_: Button widgets passed in

**Composer controller**:
Input only: text, focus, selection, queries, field scroll and height, and insert, backspace and clear.
_Avoid_: Reply or edit state, stored message ids

**Composer extent**:
The height the composer view takes in its parent, published as data while it animates: island, header and margins, without the bottom safe-area pad it draws and without any panel or keyboard below. The host adds the bottom band (the larger of the safe area and the presentation occupancy) and feeds the sum to the viewport padding.
_Avoid_: Reading the composer's render box from the host, a composer that knows insets

**Primary action**:
The one action of a composer spec that submit (Enter on a desktop policy) invokes. Flagged `primary` on its descriptor; submit does nothing when no primary action can be tapped.
_Avoid_: Looking an action up by id to submit

**Panel id**:
A `ComposerPanelId`: the name of what occupies the input row (the text field by default, or a host-resolved panel such as recording or restricted). An open set.
_Avoid_: A closed mode enum, the composer panel confused with the emoji panel

**Input query**:
The active token at the caret (kind, text, replace range, caret anchor) exposed for host-built suggestion panels.
_Avoid_: Suggestion panels inside the composer

**Formatting command**:
One of the closed set of operations on the composer's text controller that change the selection's entities: toggle a style, toggle a code block, apply or remove a link, clear formatting, with `isActive` / `canApply` queries. Selection-only (a collapsed caret disables them, except applying a link and the line-widening kinds); there is no typing style. The **selection menu** and the keyboard shortcuts call the same commands.
_Avoid_: Toolbar action, a command on the composer controller, typing style, formatting mode

**List item**:
An opt-in entity (bullet or ordered, depth 0 to 3), one per item, widening to its lines like a quote but never merging with its neighbours. Numbers are derived when written as markdown, not stored. Editing behaviour (typed markers, Enter, Backspace, Tab, list paste, gutter) exists only when the text controller is built with lists on.
_Avoid_: A composer-local list attribute, stored numbers, a list node, list-specific undo

**Message length budget**:
`ComposerSpec.messageLengthLimit`: a count of code points of the plain text (`ComposerController.length`), set by the host from its server configuration. The view shows the remaining count once 100 or fewer remain and refuses the primary action, with a shake, while it is negative. Formatting and markdown delimiters cost nothing.
_Avoid_: Counting markdown source or UTF-16 units or graphemes, truncating, a limit the composer picks

**Paste report**:
`ComposerPaste(range, text, wasRich)`, handed to `ComposerController.onPaste` after a paste put text into the field. The offer to apply formatting to a plain paste is the host's.
_Avoid_: Parsing markdown on paste, a composer-owned toast

**Sendable text**:
`ComposerController.sendableText`: the rich text with every mention the host did not resolve in this draft downgraded to a username (picked, restored, trusted or confirmed mentions stay). What the host encodes to send.
_Avoid_: Encoding `richText` straight to the wire, rejecting a message over an unresolved mention

**Selection menu**:
The composer's floating card on a text selection (`ComposerSelectionMenu`), the touch presentation (desktop's is the **pointer menu**), mounted through the **composer editable**'s menu builder on every platform. A two-page swipe-back card: the main row holds the clipboard actions and a More button, and the More page, which slides in from the right, holds the actions that did not fit the row and the formatting actions, with a Back row. Its sizes and fit: a page as wide as its widest label, four rows and half of a fifth before it scrolls. A formatting action that cannot apply is greyed. Its options, link prompt, labels (all `ChromeStrings`, the clipboard rows from `editMenu`) and back priority are host contract.
_Avoid_: The platform selection menu extended, context menu (alone)

**Pointer menu**:
The desktop presentation of the composer field's context menu (a component of its own, beside the **chrome menu**): the reference desktop client's popup list (`PointerMenu` in `chrome_foundation`) opened at the pointer by a secondary click, with Undo, Redo, Cut, Copy, Paste, Delete, a Formatting submenu and Select All, each with a shortcut hint, greyed when it cannot apply and never hidden. It leaves the caret and selection alone, takes focus as a child of the field's node, and is chosen by the composer menu policy (`$Desktop`); the **selection menu** stays for touch.
_Avoid_: Context menu (alone), popup (alone), right-click menu

**Chrome menu**:
The menu a control opens (`ChromeMenuAnchor`, `ChromeMenu.show` in `chrome_foundation`, [ADR 054](../adr/054-chrome-menu-family.md)): one headless core (entries, one gesture and dismissal policy, the anchored fit, an overlay session with its guards) under a **menu look**. It opens on a tap, or on a press held on the control (`ChromeMenuTrigger`) that slides over the rows and chooses the one it lifts on. Rows are actions, pages (a nested page with a back row), gaps, subheaders and host rows. One row runs per open; a back steps out of a page and then closes it, as Escape does; a press outside closes it and goes no further.
_Avoid_: Popup menu (alone), overflow menu, a popup route for a control's menu, a menu written into one screen

**Menu look**:
How a **chrome menu** looks and moves (`ChromeMenuLook`): the **glass menu** or the **classic popup**, or a host's own; each plays its motion preset under the motion scope's speed. An iPhone takes the Android looks and motion.
_Avoid_: Theme (alone), a second menu implementation per look

**Glass menu**:
The glass look of a **chrome menu** (`GlassMenuLook`), for a control on glass: one glass shape that starts as the control and grows into the menu, then pours back into it. Hangs from a control at the top, stands on one at the bottom.
_Avoid_: Popup menu (alone), a popup route for a glass control

**Classic popup**:
The card look of a **chrome menu** (`ClassicMenuLook`): a raised card over or beside its control, opening from the corner at the control by the platform's appear motion (the classic reveal on both phones, the context popup where a site names it).
_Avoid_: Material popup menu, dropdown (alone)

**Confirm box**:
The modal of the desktop and the web that every way of bringing a file leads to (the dialog, a drop, a paste): previews of what goes as it will go, the send options, a caption, the button that ends it. One per chat at a time; a later file is added to the open one. The box of a message being edited is the same box saying Save (`ConfirmBox`, `ConfirmBoxController` in `attach_sheet`).
_Avoid_: Send dialog, attach sheet (that is the phones' container), preview popup

**Drop zone**:
What letting files go at a place means: send as media, as files, add to the open box (`DropZone`, chosen by the `DropZonePolicy` from what is dragged). It is there only during a drag, and has a **drop card** for its look.
_Avoid_: Drop target (a place that leads to a chat, such as a list row, `DropTargetsPolicy`), drop area

**Drop card**:
How a **drop zone** looks: a card over the chat with a title and a line that say what it does, lit while the pointer is over it (`DropZoneCard`, `DropZoneStyle`).
_Avoid_: Drop overlay (that is the layer all cards of a region lie in), drop zone for the look

**Composer editable**:
The composer's one editable: the package `composer_editable`, a patched copy of the framework's text field kept as a patch series over a baseline of the pinned SDK. It supplies the touch gesture matrix, the handle and magnifier motion and the toolbar fade; a host reaches it only through the composer view.
_Avoid_: Extended text, a stock text field fallback, a second editable beside it

**Raw pointer action**:
A composer action that gives its pointer events (down, move, up, cancel) instead of one tap, so a host can put a gesture-driven control in an action's place.
_Avoid_: Gesture button, long-press action

**Record control**:
The skin of a record session, driven by a **raw pointer action** and shown in the composer's existing panel slot (no new slot): the circle, the lock, the timer, slide to cancel, the preview with trim. It draws the session's phase and forwards pointer events; rules live in the session and its gesture policy. It reads the session's contract only: a host that records binds an implementation, and a host that gives no session has no record control.
_Avoid_: Mic button (that is its idle form), voice recorder (that is the capture seam)

### Wallpaper

**Chat wallpaper**:
What a chat draws behind its messages: a value of one fill kind (solid, linear, freeform) with an optional pattern over it, or a wallpaper picture. Equal values paint equal pixels.
_Avoid_: Background image, chat theme

**Freeform fill**:
Three or four colour points on an eight-slot ring, mixed across the surface and rasterized as a small fixed bitmap drawn cover-fit. Motion moves the points around the ring.
_Avoid_: Mesh gradient, animated gradient

**Wallpaper pattern**:
Monochrome artwork named by slug, drawn over a fill with soft light or as a mask onto black. Rasterized once per display and scaled to the window when drawn ([ADR 040](../adr/040-chat-wallpaper.md)).
_Avoid_: Wallpaper image, overlay

**Wallpaper picture**:
The user's own picture behind a chat, named by id and drawn cover-fit over its average colour, which stands for it wherever the wallpaper's colours are asked for ([ADR 040](../adr/040-chat-wallpaper.md)). The host has the image.
_Avoid_: Photo background, custom wallpaper

**Service fill**:
Service chrome (day headers, system pills) filled with the part of the freeform gradient behind it, shaded, so it moves with the wallpaper.
_Avoid_: Translucent pill, blurred pill

### Host integration

**Composition root**:
The one place a host creates long-lived services in dependency order: KV adapter, stores, asset cache, data sources, resolver.
_Avoid_: Service locator, facade package

**Host contract**:
The README table of each package: what the host provides and what it must not do.
_Avoid_: Prose-only integration notes

**Inline embed**:
The generic painter-based seam in markdown bodies. A resolver maps scheme, id and alt to a size hint and a paint callback. Size: a square of `1.2 × (ascent + descent)` of the paragraph font, shared by every embed of the paragraph, centred on the line without changing line height. The alt text is the embed's rendered text for copy, selection and accessibility, and is atomic for selection (a boundary inside it snaps outward to cover it). A tap is an **inline hit**. An unresolved target paints its alt text; a bare emoji character is a glyph, never an embed ([ADR 029](../adr/029-host-integration.md)).
_Avoid_: `WidgetSpan` embeds, `ImageProvider` embeds, a broken mark for an unresolved target

### Localization, accessibility and input

**Spoken name**:
The per-locale accessible name of a content item (CLDR `tts`).
_Avoid_: Using the keyword list as a label

**Windowed semantics**:
Semantic nodes only for the visible leaves plus a small overscan.
_Avoid_: A node per leaf, page-level semantics only

**Panel focus policy**:
What takes focus when the panel opens and where focus returns when it closes.
_Avoid_: Leaving focus where the toggle was

**Roving focus**:
Arrow-key focus movement across leaves and sections of the catalog.
_Avoid_: Hard-coded key handlers, tab stops on every leaf

## Superseded terms

Migration notes. These terms name code that the package set replaces.

| Old term | Now |
| -------- | --- |
| KeyboardPanel | Panel shell, with a panel presentation |
| KeyboardPanelController | Panel shell controller (page, search) and presentation controller (visibility) |
| KeyboardPanelStore, `keyboard_panel_*` prefs | `PreferenceStore` and `KeyValueStore`, string page id |
| KeyboardPanelAllow, KeyboardPanelTab | Panel page registry |
| KeyboardPanelLabels | Chrome strings |
| ChatChromeColors | Chrome palette and token groups |
| ChatComposerMode, ChatEnterView | Composer spec and slots |
| ChatBottomInsetController | Occupancy and the host's padding aggregation |

**Standing dock**:
The docked section while the user prefers it and the window has the room for it (the content keeps 380, the dock is at least 292): on screen because of the window and the choice, not because of a click or a hover. A window without the room takes it away (no popup takes its place) and the choice stays; one with the room brings it back. No gesture dismisses it; the panel button undocks it.
_Avoid_: A dock that is a popup moved to the edge, a dock closed by back or Escape, a dock tied to a window class

**Dock width**:
How wide the dock is: the user's dragged wish held between 292 and 392 and to what leaves the content 380, in `PanelPresentationPolicy.dockWidthIn`. The wish is kept (`DockWidthStore`) as dragged and held when the drag ends, so a window that widens gives it back.
_Avoid_: A fixed dock width, a width kept already clamped by the window

**Dock resize strip**:
The 6 px strip along the dock's start edge that resizes it: horizontal-resize cursor, the grabbed point stays under the pointer, the chat narrows frame by frame, the wish is kept where the drag ends.
_Avoid_: A splitter that moves on release, a strip that only appears on hover

**Edge gap**:
`AnchoredPopupStyle.edgeGap`: the room between a popup and the composer's top and end edges.
_Avoid_: Margin inside the popup card, a gap the pointer falls through

**Emoji section**:
One category of the emoji grid, folded from the catalogue's groups by `EmojiSection`: the reference client's people, nature, food, activity, travel, objects and symbols (flags close the symbols). Its id is the `CollectionId.category` id.
_Avoid_: Unicode group slugs as the grid's sections, a tab for flags
