# Changelog

All notable changes to `panel_presentation` are documented in this file. The
format is loosely based on [Keep a Changelog](https://keepachangelog.com/);
this package is pre-1.0.

## [Unreleased]

### Changed (the fallback height per platform and orientation)

- **Breaking:** `KeyboardReplacementTuning.compactHeight`, `mediumHeight`,
  `expandedHeight` and `defaultHeightFor` are replaced by
  `fallbackHeight`, a `KeyboardFallbackHeight`. A host that set the three
  heights passes `KeyboardFallbackHeight.windowClass(compact: …, medium: …,
  expanded: …)`.
- With no keyboard height known, the panel on iOS now opens at the standard
  iOS keyboard height of the device (keys plus suggestion bar, the
  home-indicator band included): 345 tall on a 440 × 956 phone, 209 turned.
  Before, it opened at 200 plus the safe area.
- Elsewhere the fallback reads the window class of the window's shorter
  side: a phone turned to landscape keeps 200, where it took the expanded
  320 in a window 440 tall. A tablet in landscape keeps its portrait height.

### Fixed (a keyboard reading too tall for its window)

- A settled keyboard reading whose content height exceeds
  `KeyboardReplacementTuning.keyboardCeilingShare` (0.65) of the window's
  height is not a keyboard: the slot no longer remembers it, no longer opens
  the panel at a stored height above it, and no longer sizes the panel by
  one standing beneath it. Before, one such reading (a platform that read an
  empty keyboard frame as the whole window) opened the panel over the whole
  screen in that run and every later one. A height already stored is passed
  over and replaced by the next real keyboard.

### Added (presentation diagnostics)

- `PanelPresentationOp.kindChosen`, `slotHeight` and `keyboardRefused`
  under the new `presentation` category: the kind a show chose and who
  chose it, the panel's resting height and its source (`stored`,
  `keyboard`, `fallback`), and readings refused as no keyboard.

### Changed (change signals are Flutter foundation's)

- **Breaking:** `listen` is no longer a dependency. The controller's
  `state` and `occupancy`, the strategies' listenables, the window, the
  keyboard slot and `ImeInputPort.samples` are Flutter foundation types; a
  host that passed a `listen` `ValueNotifier<PanelWindow>` passes
  foundation's, and reads `occupancy` without a bridge.

### Added (occupancy hold)

- `KeyboardReplacementStrategy.holdOccupancy(shrink)` (and
  `KeyboardSlot.holdOccupancy`): a `KeyboardOccupancyHold` keeps the bottom
  occupancy at the keyboard's height with no motion while the keyboard is
  hidden. Released, a keyboard that reopened takes the held height over;
  one that settles lower or stays down lets it shrink over `shrink`.
  `PanelPresentationOp.occupancyHold` reports its start and end under the
  `overlay` category.

### Added

- `KeyboardPanelDock` and `KeyboardPanelField`: the swap between a field's
  soft keyboard and the panel in its place (the button, the hand-off with
  the panel held until the keyboard rose, staying on the panel, holding the
  keyboard back and lowering a raised one, the field's tap arming, back
  during a hand-off), for any host that docks a field over a
  keyboard-replacing panel.

### Changed (a phone's browser shows the panel as a phone does)

- `PanelPresentationPolicy$Web` (`PanelPresentationPolicy.web()`), the
  default for `PanelOsFamily.web`: the mobile policy in a window up to 600
  logical pixels wide (`handheldMaxWidth`, inclusive), the desktop policy in
  a wider one. A browser used to get the desktop policy whatever its window,
  so a phone's browser opened a popup over the composer; it now replaces the
  keyboard. A host that passed `PanelPresentationPolicy.desktop()` keeps the
  old behaviour.
- `PanelPresentationController.updateWindow` moves a visible panel the
  policy chose to the kind the policy chooses in the new window (a popup to
  the keyboard's place and back), as a switch of kind. A kind the host named
  in `show` stays, and a dock follows only its own rule.

### Changed (a hidden panel says so to its content)

- `PanelPresentationView` hides the panel under a `Visibility` that keeps
  its state (offstage and out of focus, as before), so the content can read
  `Visibility.of`: a catalogue gives back the textures of a hidden panel,
  and keeps them while the panel only moves.

### Added (a solid popup)

- `AnchoredPopupStyle.surface` (`AnchoredPopupSurface.glass`, the default, or `.solid`): a solid popup lets the shell fill itself with the panel background.

### Added (a fresh open)

- `PanelPresentationPolicy.opensAfresh(kind)`: whether opening a hidden panel
  as `kind` asks the pages to come back as a new open shows them. The mobile
  policy answers yes for `KeyboardReplacement` only; the desktop policy never
  does, so a popup and a dock keep every page's place. The host decides per
  platform family by the policy it passes.
- `PanelPresentationController` reports
  `PanelShellController.reportFreshOpen` when it opens a hidden panel as a
  kind the policy opens afresh, before the presence that shows it. A panel
  turned back while hiding, or switched to another kind, is not opened
  afresh.

### Changed (the panel keeps its animations)

- `PanelPresentationView` keeps the last kind's subtree mounted while hidden,
  offstage and under `ExcludeFocus`, instead of building nothing: a hide and
  a show remount nothing, so the shell, its pages and their cells keep their
  state and frames. Before the first show it still builds nothing. Code that
  expected a hidden panel's state to be disposed now sees it kept; a finder
  that skips offstage widgets still finds nothing.
- `PanelPresentationStrategy.build` is also called with
  `PanelVisibility.hidden` once the motion out settles.
- The keyboard-replacement, popup and dock strategies put the shell under
  `TickerMode(enabled: visibility is shown)`: while the panel moves in or out,
  or is hidden, its content holds.

### Changed

- Source-breaking: the contract suites in `testing.dart` are statics on a
  type: `runPresentationPolicyContract(...)` is
  `PresentationPolicyContract.run(...)` and `runImeInputPortContract(...)` is
  `ImeInputPortContract.run(...)`.

### Changed

- The popup, the dock and the keyboard-replacement sheet put the shell on the
  composer's glass (`GlassSurface`, `GlassMaterial.composerIsland`) with a
  transparent shell background.
- The popup's hover area and the dock's body are part of the composer's tap
  region (`TextFieldTapRegion`): a click in the panel keeps the composer's
  focus on desktop platforms ([ADR 028](../../docs/adr/028-panel-presentation.md)
  amendment).
- Source-breaking: the dock is a standing section ([ADR 028](../../docs/adr/028-panel-presentation.md)
  amendment). `PanelPresentationPolicy.canDock`, `defaultKind` and `resolve`
  take the `PanelWindow` instead of its class; a window has the room for a
  dock when the content keeps 380 and the dock is at least 292. The dock shows
  by itself while preferred and fitting, goes (no popup) when the window
  narrows, returns when it widens, and is dismissed by no gesture
  (`dismissalsFor(Docked)` is empty; `handleBack` leaves it up).
- `DockedStyle.width` is optional: a dock nobody dragged is the policy's
  narrowest.

### Added

- Resizing: `PanelPresentationPolicy.dockMinWidth`, `dockMaxWidth`,
  `dockMinChatWidth`, `dockResizeExtent` and `dockWidthIn`;
  `PanelPresentationController.resizeDock`, `endDockResize` and `dockWanted`; a
  6 px strip on the docked view's start edge; `DockWidthStore` (the
  `dockWidths:` argument) keeps the width across sessions.
- `AnchoredPopupStyle.edgeGap` and `AnchoredPopupLayout.gap`: the room between
  the popup and the composer's top and end edges.

### Added

- `KeyboardReplacementTuning.sheetCornerRadius` (29): the keyboard-replacement
  sheet has rounded top corners, seen at rest.
- `KeyboardReplacementStrategy.animating`: whether the slot is moving, so a
  host can wait for search to collapse back to the panel's height before it
  hands the slot to the keyboard.
- `KeyboardReplacementTuning.settleConfirmation` (80 ms): how long a settled
  reading of a raised keyboard must stand, with no other reading after it,
  before the slot takes the keyboard to be up.

### Documented

- `ImeSample.height` counts the bottom safe area as part of the keyboard. A host
  whose platform reports the keyboard without it adds it back.

### Changed

- **The hand-off to the keyboard waits for a confirmed reading.** A settled
  reading of a raised keyboard counts once it has stood for
  `settleConfirmation` with no other reading after it, before a close and
  during the hold alike. Before, one settled reading handed over, and the
  lone full-height reading a crossing hide and show report between zeros
  dropped the composer by the keyboard's height and raised it again. A
  panel that replaces the keyboard drops the confirmation (it asks that
  keyboard down), and a hand-off that times out over a keyboard still
  reading settled up hands over instead of closing cold. A legitimate
  hand-off ends up to 80 ms later, while the emptied sheet sits under the
  keyboard at its height.
- **The anchored popup never takes focus when it opens.** Before, a click-opened
  popup moved the caret from the composer into the panel (a hover-opened one
  did not). Now no open does: the composer keeps the caret, the search field is
  focused only when the user clicks into it, and the panel is still reachable
  by Tab. Closing hands focus to `composerFocus` only if the popup held it.
  Code that relied on Escape working with no focus anywhere after opening by
  click must now have focus in the composer (the host wraps it in
  `AnchoredPopupActions`) or in the popup.
- **The hover machine's leave is immediate.** Leaving the toggle hides
  at the next event pass (it used to wait 300 ms), cancelled by entering the
  popup; the popup's hover area now includes a transparent gutter and a bridge
  down to the toggle, so the pointer never crosses a gap. Leaving the popup
  hides after 300 ms, or at the next pass while it is still appearing. Entering
  the popup during the fade-out shows it again. After a hold is released with
  the pointer away it hides after 3 s.
- **There is no idle timer any more.** An interaction in the panel with the
  pointer away used to hide the popup after 3 s; it arms nothing now, so a
  popup opened by click or key and never hovered stays until dismissed.
  `PanelDismissal.idle` is `PanelDismissal.afterHold` and
  `PanelPresentationPolicy.idleDelay` is `afterHoldDelay`.
- **Search focus is not a hold.** `autoHideGuard` is true exactly while a
  `holdAutoHide()` is unreleased. A popup with search focused and the pointer
  away now hides by the leave rule.
- A pointer button pressed inside the popup holds auto-hide until it is
  released, wherever the pointer goes meanwhile (a scrollbar drag, a
  selection).
- A press on the toggle, in the popup's own hover area or in a registered
  exempt region no longer dismisses the popup.
- Stale pointer flags are cleared: the touch flag when the popup is hidden, the
  toggle flag when the toggle leaves the tree under the pointer. The hover
  open no longer records which kind of open it was (nothing reads it).
- `popupHide` is 200 ms (was 150) in `chrome_foundation`.

- Change notification is `package:listen` (`listen: ^1.0.1`), not
  `content_model`'s removed `Observable` family: `occupancy`, `state`, `window`,
  `anchorRect`, `samples` and the like are `ValueListenable`s (the
  `package:listen` type, not Flutter's), `PanelPresentationController
  .interactions` and `KeyboardSlot.changes` are `Listenable`s, and
  `ValueObservableBuilder` becomes `ListenValueBuilder`. `dispose` of the
  strategies, `ImeInput` and the fakes stays idempotent, and
  `DockedStrategy` drops a late occupancy report after its disposal.

### Added

- `AnchoredPopupExemptRegion`, `AnchoredPopupStyle.hoverGutter` (default 10)
  and `AnchoredPopupLayout.outset`.
- Tests for `holdAutoHide` reentrancy: independent holds in any release order,
  idempotent release, a hold across a hide and show, inert after dispose.
- Sealed `PanelPresentation` kinds (`KeyboardReplacement`, `AnchoredPopup`,
  `Docked`), the sealed `PanelVisibility` state and `PanelOccupancy`.
- `PanelPresentationPolicy` with `$Mobile` and `$Desktop` variants, defaulting
  from `PanelOsFamily` and `PanelWindowClass`, overridable per call.
- `PanelPresentationController`: `show` / `hide` / `toggle` / `handleBack`,
  `dock` / `undock`, `anchor`, `updateWindow`, published occupancy, auto-hide
  guard and interactions; drives `PanelShellController.updatePresence`.
- `PanelPresentationStrategy` and `PanelPresentationView`, which projects the
  visibility through the strategy of the active kind.
- `ImeInputPort` / `ImeInput` / `ImeSample` and `PanelClock`.
- `testing.dart`: `FakeImeInput`, `ManualPanelClock`,
  `FakePresentationStrategy`, `runPresentationPolicyContract` and
  `runImeInputPortContract`.
- `KeyboardReplacementStrategy`: the panel replaces the soft keyboard in the
  bottom slot. Hand-off state machine (`KeyboardSlot`, `KeyboardSlotState`)
  with a fallback timeout, animated occupancy on the `listTransition` role,
  search expansion, safe area and the nav-bar scrim, and `composerSafeInset`.
- `KeyboardHeightStore` over a `KeyValueStore`: keyboard height per
  orientation, sanity floor, window-class defaults in
  `KeyboardReplacementTuning`.
- `AnchoredPopupStrategy`, the desktop and web popup: mouse-only hover open
  through `AnchoredPopupToggleRegion`, leave (300 ms) and idle (3 s) hide on
  the `PanelClock`, auto-hide guard, outside-press and Escape dismissal,
  bottom-end anchoring that mirrors in RTL, policy-sized height, scale and
  fade from the bottom-end corner with the `popupShow` / `popupHide` roles,
  focus in and back to the composer, zero occupancy.
- `AnchoredPopupStyle`, `AnchoredPopupLayout`, `AnchoredPopupActions`,
  `AnchoredPopupShortcuts`, `AnchoredPopupToggleIntent`.
- `DockedStrategy` and `DockedStyle`, the desktop and web docked section:
  end-edge placement that mirrors in RTL, `panelSlide` motion, animated
  inline-end occupancy, focus back to the composer on close.
- `PanelPresentationController(preferences:)`: the dock preference is read
  from and written to a `PreferenceStore`, and follows changes made elsewhere;
  `toggleDock()`; a docked section narrowed into a popup docks again when the
  window is wide.
