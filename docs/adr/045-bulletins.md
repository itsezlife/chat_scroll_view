# ADR 045: Bulletins

A **bulletin** is a short in-app notice over a surface: "Copied", "Stickers
removed — Undo", "GIF saved". A portable `bulletins` package holds the
bulletin value, a host-owned controller per surface with the reference
clients' one-slot and commit-on-leave semantics, a mount widget with a
bottom-obstruction seam, and a pure-Dart presentation policy per platform
family. Colours are a token group and timings two motion roles in
`chrome_foundation`; labels come from chrome strings. The platform visuals
are builders the host picks, so they land without changing the core.

**Status**: Accepted (owner and undo rows confirmed by the maintainer 2026-11-10; the other [confirm] items stand as defaults, the platform values to be verified in tickets 130-132)  
**Date**: 2026-11-09  
**Amended**: 2026-11-10 (native-media ticket 193) — the web says only a full list's replacement and removes a pack with no confirmation (see *Desktop values*)  
**Amended**: 2026-11-10 (native-media tickets 173, 174) — the desktop toast's leading slot is as tall as its icon, centred with 2 px above and below, and never makes the toast taller than its text; under the desktop policy the host says no library edit in a bulletin (see *Desktop values*)  
**Amended**: 2026-11-11 (native-media ticket 199) — a host may track the obstruction (`tracksObstruction`): the bulletin sits at its value on the frame it changes, without the follow spring, so it moves with content laid out against the same animated inset (the chat's bottom padding while the keyboard slides) instead of trailing it (see *Host mount*)  
**Amended**: 2026-11-12 (native-media ticket 212) — a bulletin raised while a bottom sheet is up shows over the sheet, above its bottom bar, as the reference Android client's `BulletinFactory` puts it in a visible sheet's container: `PackSheet.show` and `ChromeBoxLayer` take a host `layer` / `overlay` over the whole sheet layer (with the sheet's bottom bar as a listenable), where the host mounts a `BulletinHost` with a controller of the sheet's own; as the sheet starts to close that bulletin leaves (an Undo commits, the reference's `hideAfterBottomSheet`), and what the sheet raises as it closes (the button's edit, a pack not found) shows on the screen. The sheet's button applies its edit once the sheet has started to go  
**Amended**: 2026-11-29 (feedback ticket M12) — feedback goes to the surface the user is on, by structure: every route page's surface root (each `ChromeTextRoot`, each `ChromeBoxLayer`) lays the host's `ChromeSurfaceLayer` over its page, where the host mounts a `BulletinSurface` (a slot of the surface's own, drawn in the route's overlay above the page and clear of the bar it reports with `ChromeSurfaceBar`); hosts register on one app-wide surface stack (`BulletinSurfaces`); code with a context shows through `BulletinScope.of`, code without one on the topmost live surface; a route that starts to close leaves the stack and its notice leaves as `surfaceGone` (see *Surfaces*)  
**Relates to**: [ADR 012](012-cross-platform-selection-policies.md) (policy shape), [ADR 020](020-package-topology.md) (amended: new leaf above `chrome_foundation`), [ADR 027](027-foundation-theme-glass-motion.md) (token group and motion roles added), [ADR 030](030-testing-policy.md) (fake clock and contract suite), [ADR 031](031-localization-accessibility-and-input.md) (strings group, announcement), [ADR 044](044-content-library-packs-and-preview.md) (an `AppliedEdit` behind an Undo bulletin)

Items marked **[confirm]** are defaults chosen without the maintainer and
open to change before the status moves to Accepted.

## Context

The reference clients show transient notices three ways
(`.scratch/native-media-ffi/research/bulletins.md`, constants with file and
line): Android's `Bulletin` (a card at the bottom of the screen above the
composer and keyboard, spring slide, horizontal swipe, press holds the timer,
one visible app-wide, an Undo button whose delayed action runs when the
bulletin leaves without Undo), iOS's `UndoOverlayController` (a blurred card,
fade and scale, no swipe, the caller dismisses the old one with its commit
action) and desktop's `Ui::Toast` (a toast centred in the window, no Undo).
The workspace had none: the example used Material snack bars, and feedback is
the host's ([AGENTS.md](../../AGENTS.md) invariant; [ADR 044](044-content-library-packs-and-preview.md) row *Feedback*).

## Decided

### Package

| Area | Decision |
| ---- | -------- |
| Placement | A new package `packages/bulletins`: a leaf UI package over `chrome_foundation` only. No chat, panel, content or asset dependency; a host that has none of those can show bulletins. The undo commit is a callback, so a host bridges an `AppliedEdit` ([ADR 044](044-content-library-packs-and-preview.md)) without the package knowing it. |
| Glossary | *Bulletin*, *Bulletin controller*, *Bulletin host*, *Bulletin policy*, *Commit on leave*, *Bottom obstruction* (Chat Chrome glossary). |

### The value

| Area | Decision |
| ---- | -------- |
| Bulletin | An immutable `Bulletin`: a `message`, an optional `title` (title over subtitle, the reference's two-line layouts), an optional `leading`, an optional `action`, a `duration` (null: chosen by the factory rule), an optional `placement` (null: the policy's), an optional body tap callback, an optional spoken label (default: title and message) and the message's links (character ranges with a tap callback, drawn in the accent; ticket 132, for the desktop toast's linked text). |
| Content kinds | What differs between the reference layouts is the leading slot, so that is the sealed family: `BulletinLeading.icon(ChromeIconId)` (a stock or host-registered chrome icon, tinted), `.animation(Object source)` (a vector animation such as the reference's Lottie icons), `.thumbnail(Object source)` (a sticker or photo), `.countdown()` (the ring with the seconds left, drawn from the handle's remaining time) and `.custom(WidgetBuilder)`. `animation` and `thumbnail` carry an opaque source the host's builder resolves (an asset key, a content key); with no builder the slot keeps its size and stays empty, never a failure state. Text is one line without a title and up to two lines under one, as the reference; `maxLines` overrides. |
| Action | Sealed `BulletinAction`: `.undo(onUndo:, onCommit:)` and `.button(label:, onPressed:)`. The undo label comes from chrome strings; a button's label is the caller's. Pressing either closes the bulletin. |
| Duration class | `BulletinDuration.short`, `.long`, `.prolonged`, `.untilDismissed` and `.exactly(Duration)`. The policy maps a class to a timeout. Factory rule when the bulletin names none (the reference's `BulletinFactory`): an undo bulletin is prolonged; otherwise text under 20 characters (title and message together) is short, longer is long. |

### Controller and semantics

| Area | Decision |
| ---- | -------- |
| Owner | One `BulletinController` per surface, created and disposed by the host and mounted by a `BulletinHost`. Not a global singleton: a sheet or a second window has its own. One visible app-wide (Android's static slot) is the host's choice of how many controllers it makes (confirmed). |
| One slot | `show(bulletin)` returns a `BulletinHandle` and takes the slot. A bulletin already showing closes as *replaced*; there is no queue (Android). The policy is fixed for the controller's life. |
| Closing | Every handle closes exactly once, with a `BulletinExit`: `timedOut`, `replaced`, `dismissed` (the host's `dismiss`), `swiped`, `actionPressed`, `undone`, `surfaceGone` (the host unmounted, or the controller was disposed). `handle.closed` completes with it and never with an error. |
| Commit on leave | An undo bulletin's `onCommit` runs exactly once when it closes with any exit but `undone`; `onUndo` runs once when Undo is pressed, and then `onCommit` never runs. So the commit runs on timeout, swipe, replacement, `dismiss`, an unmounted host and controller disposal (Android's `delayedAction` in `onDetach`; iOS's `.commit`). A bulletin shown on a disposed controller closes at once as `surfaceGone` and commits. |
| Undo window and `AppliedEdit` | The bulletin, not the library's timer, ends the window: the host applies the edit with an undo window comfortably longer than the bulletin can stay (the prolonged timeout plus any pause; 30 s in the README) and wires `onUndo: applied.undo`, `onCommit: applied.commit`. Commit is idempotent there, so the longer window is only a guard (confirmed; rejected: an untimed edit window in `content_model`). |
| Timer | The timeout starts when the view reports the enter transition finished (`handle.markEntered`), not at `show` (Android posts its hide runnable after the enter, B:355). `untilDismissed` has no timer. Time comes from a `BulletinClock` seam (`system`, and `ManualBulletinClock` in `testing.dart`), never `Timer` directly. |
| Pause | `handle.pause()` stops the timer; `resume()` starts the whole timeout again (Android re-posts the full duration on release, B:192-198). The host view pauses on press where the policy says so; a host may pause for its own reasons (an open reaction row). `remaining` is the time left while running, the full timeout before entering or while paused, and null without a timer. |
| Change signal | `controller.current` is a `ValueListenable<BulletinHandle?>`; it notifies on show and on close. |

### Host mount

| Area | Decision |
| ---- | -------- |
| `BulletinHost` | A widget over the surface's content: `BulletinHost(controller:, obstruction:, builders:, child:)`. It lays the bulletin out in the area the policy and the obstruction leave, plays the enter and exit (the outgoing bulletin finishes its exit while the new one enters), runs the policy's gestures, announces the bulletin to assistive technology on show through an `announce` seam (default: the platform service; Android announces, B:276; iOS relies on its nodes) and closes the current one as `surfaceGone` when it unmounts. It reads the policy from the controller. |
| Bottom obstruction | `obstruction`: a `ValueListenable<EdgeInsets>` of what covers the surface's edges (at the bottom the composer, its safe inset and the keyboard; at the top a bar). The bulletin keeps clear of it and follows a change with the policy's follow spring (Android: stiffness 900, no bounce, B:299-303). Null: the view padding and keyboard inset of the `MediaQuery` (Android's window-inset fallback). Where the policy clips at the obstruction, the bulletin enters from behind the bottom edge rather than over the composer (B:1222-1229). `tracksObstruction: true` (ticket 199) skips the spring: the host lays the bulletin out at the obstruction's value in the build of the frame it changes, for an obstruction that is already animated. The chat surface passes its viewport bottom padding (composer extent plus presentation occupancy, which follows the keyboard reading by reading) and tracks it; with the spring on top, the bulletin trailed the composer by the spring's settling time on every keyboard move. |
| Builders | `BulletinBuilders`: `frame` (the surface behind the content: shape, fill, glass or blur), `content` (the whole body; default lays out leading, title, message and action), `leading` (per leading kind, so the host resolves `animation` and `thumbnail`) and `action`. Each defaults to a stock builder (`BulletinBuilders.stockFrame`, `stockContent`, `stockLeading`, `stockAction`) that paints with the token group and the policy's metrics, plain and flat; a host builder can wrap a stock one. `BulletinCard` puts frame and content together with the bulletin's semantics (a live region, its spoken label, a dismiss custom action). Tickets 130-132 add per-platform builder sets (Android glass card, iOS blur, desktop toast) as more stock values; the host chooses one or its own. |

### Surfaces (amendment M12)

The rule (think `dart-flutter` §10.3): a notice is useful only where the
user's eyes are. Amendment 212 put a sheet's bulletins over the sheet once,
per sheet, by a layer the host passed; every other surface (the attach
sheet and its library viewer, the media viewer, the confirm box, dialogs,
debug pages) still showed what it raised on the chat's host behind it,
because the host captured the chat's controller at build and every
headless path (`onDenied`, save jobs, notices from callbacks) used it. The
fix makes the per-surface host and the routing structural, not per call
site.

| Area | Decision |
| ---- | -------- |
| Surface stack | `BulletinSurfaces`: the app's live surfaces, topmost last, one per app above its navigators (`BulletinSurfacesScope`). `show` goes to the topmost live surface and answers null with none. One surface per route: the first slot registered for a route holds it, a later one there (a popup's host inside the route that opened it) is not registered. A slot for no route is registered under itself. Plain Dart, testable without widgets. |
| Registration | A `BulletinHost` registers its controller as the surface of its `ModalRoute` on the stack above it as it mounts, and leaves the stack as the route's animation turns to reverse (the route starts to close) or as it unmounts; the bulletin showing then closes as `surfaceGone` (an Undo commits) and does not move to the surface below. No stack in context: nothing registers (a host without the stack behaves as before). |
| Context lookup | `BulletinScope.of(context)`, put by every host over its content: the surface's own slot while it is live; once it has started to close, the topmost live surface's (what a sheet raises as it goes shows on the screen it uncovers, as amendment 212 decided); in a route another host holds, that host's. Without a stack, the host's own. UI code (a tap, a menu action, a viewer's button) uses it; headless code uses the stack. Never a controller captured where a screen was built. |
| Per-surface host | `BulletinSurface`: a slot of the surface's own and a `BulletinHost` drawn through an `OverlayPortal`, so it covers the whole route from wherever in the page it sits (the page root, or a viewer's bottom slot a package fills), neither moves nor fades with the page's transition, and stays under any route pushed later. It keeps clear of the surface's reported bars, the view padding and a raised keyboard. |
| Where it mounts | `chrome_foundation` gains the **surface layer** (`ChromeSurfaceLayer`, a host builder above the navigator) and the **surface root** (`ChromeSurfaceRoot`), which calls the builder once per route. `ChromeTextRoot`, already required at the root of every route, overlay and popup a package pushes, and the `ChromeBoxLayer` page are surface roots, so every surface that keeps the text-root rule gets a host without its package knowing bulletins. A root outside a route (above the navigator, in an `OverlayEntry`) or below another root of the same route mounts none. |
| Bars | A surface reports what covers its bottom with `ChromeSurfaceBar` around its bar: the distance from the view's bottom edge to the bar's top, after each frame it paints (the attach sheet's bar, the library viewer's caption slot). Reported after the frame because a bar that goes goes mid-build. |
| Host | The example's `AppChrome` owns the stack and lays `ChatSurfaceBulletins.layer` (a `BulletinSurface` in the chat's look, the plain Android card) over every surface. The chat keeps its own host over the chat region (its glass card samples the chat); it holds the chat route. Pack sheets keep amendment 212's layer host, which now also registers for the sheet's route. Capability denials, save outcomes, the attach host's refusals and the chat's demo notices go to the stack. |
| Where reported below on purpose | A send that closes the attach sheet or the confirm box reports its outcome (a plan's refusal) after the close, on the chat: the outcome is carried in the result. Message menus pushed as routes (the root package, no `chrome_foundation`) have no surface: each of their actions closes them and reports on the chat, as the reference's popup menus do. |

Rejected: a root overlay above all routes (ignores each surface's bars and
the keyboard, and draws over later routes); inserting an overlay entry per
route from a navigator observer (the navigator moves foreign entries above
every route on its next rearrange); a dependency of each package on
`bulletins` (a layer seam keeps them unaware, as amendment 212 did for pack
sheets); a host per call site (it is forgotten on the next surface).

Follow-up: the media viewer (mpx `MediaViewer`) does not report its bottom
controls, so its notices keep clear of the safe inset and keyboard only and
may sit over the controls; mpx needs a bottom-extent report the host can
put in a `ChromeSurfaceBar`.

### Presentation policy (layout and motion values)

| Area | Decision |
| ---- | -------- |
| Shape | `BulletinPolicy`: plain values and decisions, no widgets and no platform reads, in the selection policy's shape: `BulletinPolicy.android()`, `.ios()`, `.desktop()`, `BulletinPolicy.forPlatform(TargetPlatform, isWeb:)` (the web gets desktop) and `BulletinPolicy.current()`. Unlike the selection and panel policies it is an `abstract base class`, not sealed, and the stock variants are `base` classes: a host replaces the policy by extending a stock variant and overriding one value, or by implementing its own. Nothing in the package switches over the variants. **[confirm]** |
| Values | Placement (`bottom`, `top`, `center`), outer margin, minimum height, corner radius, width (`maxWidth`, null for the full width; the card fills the width up to it), content padding, leading slot width, icon size, the three text sizes (message alone, title, subtitle), the timeout per duration class, the enter and exit transition, swipe to dismiss and its thresholds, press to pause, press scale, the follow spring, whether the bulletin clips at the obstruction; added in ticket 132 with defaults that keep the mobile families: a minimum width (null fills up to `maxWidth`; a value hugs the content), the transition per placement (`transitionAt`), and whether a card with nothing to press lets pointers through. |
| Android | Bottom; margin 16 horizontal and 8 vertical (the card is drawn inside the layout's 16 / 8 padding, B:800, B:1222; ticket 130 corrected the earlier 8); min height 48 (B:797); radius 16 (B:811); text 15 alone, 14 medium title, 13 subtitle; leading slot 56 (the 56 x 48 box from the card's edge, B:1979), icon 24; full width, capped at 400 on a wide window **[confirm]** (B:121-125 wraps on tablets); timeouts 1500 / 2750 / 5000 (B:89-91); `slide` enter and exit on the spring damping 0.8, stiffness 400 (B:1121-1163); swipe away past a third of the width or a fling over 2000 px/s (B:534-680); press pauses (B:192-198); press scale 0.98 (B:802), only on a card with a body tap (B:621); clips at the obstruction. Builders: `BulletinBuilders$Android` (ticket 130). |
| iOS | Bottom or top; 12 from every edge of the area (`sideInset ?? 12` spaces it from the sides and from the bottom or top, UON:1936, 2008, 2016), 49 more above an `elevated` bottom (UON:1996-1999); min height 50 (UON:1989); radius 25 with continuous corners (UON:1576, 1700); full width, 210 when `narrow` (UON:2004-2005); text 14 and 14 semibold, the title unbounded and the message 5 lines by default (UON:102, 149-150, 1154); leading slot 50 from the card's edge with the text at its end (`leftInset`, UON:1918), icon and animation 32 (UON:2138), thumbnail 34 (UON:902), countdown ring 30 with 16 digits (UON:2156, 1775); 10 above and below the text (UON:1934); Undo 17 regular, 16 from the right, hit area the full height (UON:1565, 1933, 2023-2024); timeouts 3000 / 3000 / 5000 (a plain notice 3 s whatever its length, UON:355, 1046, 1067, 953; one with Undo 5 s, UON:176, 204, 332); `fadeScale` from 0.96 on the reference timings: in, fade 0.3 s ease-in-out and scale 0.5 s; out, fade 0.25 s ease-out and scale 0.5 s, gone when the fade ends (UON:2208-2212, 2242-2247; the spring curve drawn as its fallback cubic 0.23, 1, 0.32, 1, `Display/Source/ListViewAnimation.swift:103`); no swipe, no press pause, no press scale; a card with nothing to press lets touches through (`passesThroughWhenInert`, UON:1596-1605); does not clip. The constructor takes the reference's per-overlay `Appearance` (`sideInset`, `bottomInset`, `narrow`) and `elevated` as surface values. Builders: `BulletinIOS.builders()` (dark blur, approximated; the system material's recipe is not in the checkout). |
| Desktop | The toolkit's `defaultMultilineToast` (verified in ticket 132; see *Desktop values* below): centred in the window, or attached to the top or bottom edge per bulletin; margin 13; padding 19 / 13 / 19 / 12; radius 8; as wide as its text between 160 and 360 (`minWidth`); text 13 in one block with the title as its bold first line, up to 16 lines; a 20 px icon in a 44 px slot that replaces the start padding; minimum height 24 (the icon and its 2 px; the text decides otherwise); timeouts 1500 / 4000 / 5000 (the toolkit default; the 4 s and 5 s are call sites, `history_view_context_menu.cpp:129`, `history_view_sticker_toast.cpp:31`) **[confirm]**; centred: linear fade, 200 ms in and 1000 ms out; attached: linear 160 ms slide, no fade; no swipe, no pause, no press scale, no follow spring; pointers pass through a card with no action, tap or link. The reference shows no Undo in a toast; the policy still shows the action, so an undo offered through the same API stays reachable. **[confirm]** |
| Timed motion | The two new motion roles `bulletinShow` (255 ms, ease-out quad) and `bulletinHide` (175 ms, ease-in quad), the reference Android `DefaultTransition` (B:1058-1098), time the `fade` and `fadeScale` transitions; a spring transition is physical and takes no role; a `fade` or `timedSlide` given its own `MotionSpec`s (the desktop toast's) uses them, scaled by the motion speed. A `fadeScale` may instead carry its own `enter` and `exit` (`BulletinFadeScaleMotion`: the fade and the scale timed apart, scaled by the motion speed), which the iOS family does, since the reference runs a 0.3 s fade under a 0.5 s scale and one role cannot say that. The Android family keeps the role table. Under `ChromeMotionSpeed.instant` every transition, the spring included, and the follow are jumps. |

### Desktop values (ticket 132)

Read from the toolkit `lib_ui` (github.com/desktop-app/lib_ui at
`049f46d5`, 2026-11-08; the reference checkout lacks the submodule, so its
pinned commit may differ). `W` = `ui/widgets/widgets.style`, `T` =
`ui/toast/`.

| Value | Source |
| ----- | ------ |
| A toast with no style named takes `defaultMultilineToast` | `T/toast.h:77` |
| `defaultToast`: padding 19 / 13 / 19 / 12, margin 13, max width 480, radius 8, fade in 200, fade out 1000, slide 160 | `W:1550-1560` |
| `defaultMultilineToast`: `defaultToast` with min width 160, max width 360 | `W:1562-1565` |
| Default duration 1500 ms; text up to 16 lines | `T/toast.h:46`, `T/toast.h:53` |
| Text: `defaultTextStyle`, 13 px | `W:1551`, `ui/basic.style:53-54, 84-85` |
| Colours: `toastBg` #2c3033e5, `toastFg` #ffffff; links `mediaviewTextLinkFg` #4db8ff | `ui/colors.palette:448-449, 531`; `W:1544-1547` |
| Icon padding 12 / 2 / 12 / 2, replacing the start padding; icon centred vertically | `W:1549`; `T/toast_widget.cpp:163-174, 294-305` |
| Lottie icon 20 px at the call sites (the toolkit's own default is 32) | `chat_helpers.style:968` (tdesktop); `W:1548` |
| The title is `Bold(title) + '\n' + text` in one label | `T/toast_widget.cpp:23-33` |
| Width: the content's natural width, capped by the max width and the parent less the margins | `T/toast_widget.cpp:433-443` |
| Centred: fade the whole toast (painted through an image at the shown level); attached: slide from beyond the edge to the margin, no fade | `T/toast_widget.cpp:457-496, 571-586`; `T/toast.cpp:35, 44, 113` |
| Linear easing (the `Animations::Simple` default) | `ui/effects/animations.h:72` |
| The hide timer counts from the show, not the end of the fade in | `T/toast.cpp:32-34` |
| One slot per show: a new toast hides the last one with its fade out; the toolkit's manager keeps both while the old one leaves | `ui/layers/show.cpp:36-44`; `T/toast_manager.cpp:48-85` |
| Mouse-transparent unless the text has links or the caller asks for input; no pause, no swipe | `T/toast_widget.cpp:409-413` |

Deviations: the timer here starts when the fade in ends (200 ms later than
the toolkit), the one timer rule all families share; a link does not
underline on hover (the toolkit's `kLinkUnderlineActive`); colours are the
`BulletinTokens.desktop` preset, which a desktop host puts in its
theme, since `fromPalette` does not know the platform.

Library edits under the desktop policy (ticket 174): the reference desktop
client shows no toast when a sticker leaves the favourites or the recents,
or a pack is added or removed (`StickersListWidget::removeFavedSticker`,
`removeRecentSticker`; `MakeConfirmRemoveSetBox` uninstalls with no toast).
A host under `BulletinPolicy$Desktop` therefore shows none for those edits:
the edit shows in the lists only. A pack's removal asks first in a
confirmation box (in the pack box's place when it comes from the box, the
box swapped for it) and is done at once, with no Undo. The decision is the
host's (the example's `ChatPackSheets.saysLibraryEdits`); the package
offers the policy family it reads.

The web (ticket 193) follows the web clients, not the desktop rule: they
toast only a full list that replaced its oldest (a favourite sticker, a
saved GIF: `LimitReachedFavorite*` in both web clients), and say nothing of
an edit otherwise; a pack is removed at once from its box, with no
confirmation, toast or Undo. The example's
`ChatPackSheets.libraryEditBulletin` and `confirmsRemovalsIn` carry it; the
panel's header remove cross is a desktop's only (the web clients cross the
recents alone).

The fade out stays the toolkit's 1000 ms linear (`defaultToast`
`durationFadeOut`, `Instance::hideAnimated`), checked again in ticket 173:
the long exit seen on a desktop came with a toast stretched to the
surface's height, which a leading slot that took the whole height caused.

### Tokens and strings

| Area | Decision |
| ---- | -------- |
| Token group | `BulletinTokens` in `chrome_foundation` (`ChromeThemeData.bulletin`, `ChromeThemeScope.bulletinOf`): `background`, `foreground` (title, message, icon tint), `accent` (the action and links), `countdown` (the ring and its digits). `fromPalette` gives the reference's dark card on every palette, as the reference keeps it dark in day and night themes (0xEA272F38, white, 0xFF85CAFF; ThemeColors:650-652; `referenceAndroid`), except the two high-contrast presets, which get an opaque black card with a lighter accent (`highContrast`) so the action reaches 7:1. **[confirm]** Metrics are policy values, not tokens ([ADR 027](027-foundation-theme-glass-motion.md) row *Metrics*). |
| Strings | `BulletinStrings` (`ChromeStrings.bulletin`): `undoAction` and `dismissAction` (the spoken dismiss action). Message texts are the host's: it already has them in its own strings (for packs, `PackSheetStrings`). |

### Tests

| Seam | Fake / suite |
| ---- | ------------ |
| `BulletinClock` | `ManualBulletinClock` (advances by hand, `now` included) in `testing.dart` |
| `BulletinPolicy` | `BulletinPolicyContract.run`: timeouts ordered short ≤ long ≤ prolonged and `untilDismissed` untimed, `exactly` passed through, positive metrics, swipe thresholds present when swipe is on. Run over the three stock policies; a host runs it over its own. |
| Controller | Behaviour tests over the manual clock: one slot, every exit once, commit on leave per exit, undo never commits, timer after enter, pause and resume, dispose. |
| `BulletinHost` | Widget tests: placement over the obstruction, follow, exit on unmount, swipe and press per policy, announcement, builders override. |
| `BulletinSurfaces`, `BulletinSurface`, `BulletinScope` | Stack semantics as plain Dart; in routes: a headless bulletin on the pushed surface above its bar and not on the screen, a context's bulletin on its surface, a closing surface takes its notice (`surfaceGone`) and what its page raises while it goes shows on the screen. Each surface a host or package opens: open it, raise each feedback (UI and headless), assert it on that surface above its bars, close it, assert it did not move below. |

## Why

- A notice is not chat or panel chrome; a host with neither still wants one,
  so the package sits on the foundation alone.
- The reference's leave rule (commit unless undone, whatever closes it) is
  the contract a pending library edit needs; making it a property of the
  controller means no caller can forget a path (replacement, unmount).
- A controller per surface keeps the reference's per-screen anchoring
  (Android's container per fragment, iOS's `.current`) and lets a sheet hold
  its own, without a hidden global.
- The three families differ in values (margins, radius, timeouts, transition,
  gestures), not in mechanism, so one view reads a value policy; the visuals
  that do differ (glass, blur) are builders, which a host must be able to
  replace anyway.

## Rejected

| Alternative | Why not |
| ----------- | ------- |
| A global bulletin service or a static slot | Hides who owns the slot, cannot follow a sheet, and makes tests share state |
| A queue of bulletins | None of the references queues; a stale notice after a newer one misleads |
| Content kinds as one sealed family per reference layout (simple, two-line, Lottie, two-line Lottie, ...) | The layouts differ in the leading slot and line count only; a family per layout multiplies the builders a host overrides |
| A sealed policy | A host could not restyle one value without forking the package |
| The policy building widgets | Layout and motion would stop being testable as values; the visuals belong to the builders |
| The undo window owned by the library's timer alone | The bulletin can outlive it (pause, a slow enter); Undo would show and do nothing |
| Depending on `content_model` for `AppliedEdit` | Couples a notice leaf to the data layer for one callback pair |
| Snack bars (Material) | No commit on leave, no obstruction seam, no platform looks, `ThemeData`-bound |

## Consequences

- `ChromeThemeData`, `ChromeThemeScope` and `ChromeStrings` gain a required
  group each; every host and test that builds them whole adds it.
- `ChromeMotion` gains two roles; a host table built whole adds them.
- Tickets 130 to 132 add per-platform builders and may adjust policy values;
  ticket 133 moves the example's snack bars to bulletins.
