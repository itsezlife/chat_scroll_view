# Changelog

All notable changes to `panel_shell` are documented in this file. The format is
loosely based on [Keep a Changelog](https://keepachangelog.com/); this package
is pre-1.0.

## [Unreleased]

### Added (the search field's measures)

- `PanelSearchFieldMetrics`: the field's row, pill, icons and text, given
  through `PanelSearchFieldScope.metrics` or
  `StandalonePanelPage.fieldScope`. **Breaking:** the constants of
  `PanelSearchField` it replaces are gone. Its controls show the chrome's
  press, and its text starts from the chrome typography.

### Added (where a pick was)

- **Breaking for hosts of their own:** `PanelPageHost.pick` takes `bounds`, and
  `ContentPicked.bounds` tells where the picked cell was on the screen, for a
  host that moves the content from there.
- `StandalonePanelPage`: the host, events and search of one page shown on a
  surface of its own, with no shell around it.

### Changed (morph glyphs)

- **Breaking:** `PanelSearchStateIcon` and `PanelSearchIconState` are gone.
  The search field's leading icon is `chrome_foundation`'s search glyph
  (`AnimatedChromeGlyph` over `ChromeSearchGlyph`, states
  `ChromeSearchGlyphState`); a host that drew the icon itself draws that.
  Its motion is the same (350 ms, busy after 65 ms, leaving busy once the
  arc comes round); a new state mid-morph now moves on from the frame on
  screen instead of snapping to the old target first.
- The clear control draws the search field's X (`ChromeCloseGlyph.field`,
  strokes 1.25 on 24) in place of the stock close icon;
  `PanelSearchField.clearSize` is 24. It stays an X while a search runs:
  the leading icon shows that.

### Changed (stroke glyphs)

- The search state icon builds its shaft and chevron as
  `ChromeStrokeGlyph` polylines, still one path; it looks the same.

### Changed (change signals are Flutter foundation's)

- **Breaking:** `listen` is no longer a dependency. `PanelShellController`'s
  `selectedPageId` and `search`, `PanelPageHost`, the bottom bar visibility
  and the debounced search are Flutter foundation types; a host merges them
  with its own listenables directly instead of bridging them.

### Fixed (tab hint goes with the bar)

- A dimmed tab's hint fades out on the bar's own motion as the bar slides
  away (reading on, an open search) and is dropped once faded, so the bar
  comes back without it. Before, it stayed over the panel after the bar
  had gone.

### Changed (tooltip)

- The tab hint (`PanelTabHint`) draws chrome_foundation's `ChromeTooltip`
  with its `hint` measures; `PanelTabHint.maxWidth` is gone (it is
  `ChromeTooltipMetrics.hint.maxWidth`).

### Added (page availability, breaking)

- `PageAvailability`: `available` (the default), `dimmed(hint)`, `hidden`
  and `replaced(text)`, on the registry entry (`PanelPage.availability`)
  and set live by the host with `PanelShellController.setPageAvailability`.
  The controller exposes `availability`, `availabilityOf(id)`, `shownPages`
  and `selectedCapabilities`; a page that cannot be selected is left for
  the first that can, without persisting the move.
- `PageDenied`: a try on a dimmed page (tab, swipe, shortcut), at most once
  per `deniedRepeatWindow` (`ChromeHintTiming.tabHint`, 3.5 s); the shell
  shows the page's hint at its tab for as long. A host's exhaustive switch
  over `PanelEvent` must add it.
- The tabs draw a dimmed page at 0.15 alpha, still focusable, spoken as
  `PanelStrings.unavailableTab` with the hint as their hint; a hidden page
  has no tab and no place in the pager; a replaced page shows its text and
  none of its search or actions.
- `PageUnavailableForm.forPlatform`: dimmed on Android, hidden on iOS,
  replaced on desktop. `PanelShellOp.pageAvailability`, the debug event in
  the `capabilities` category.

### Changed (off-screen pages give their textures back)

- A page of the pager that is not on screen is under an invisible
  `Visibility` (`swipe_pager`), so a catalogue in it gives back its cells'
  textures keeping their frames; brought back, the cells show those frames
  at once.

### Changed (section tabs ink)

- The pointer arrangement's section tabs press with `ChromeInk`'s desktop kind.

### Added (content preview requests)

- `PanelEvent.libraryEditRequested(edit)` (`LibraryEditRequested`) and
  `PanelEvent.packRequested(id)` (`PackRequested`), published by
  `PanelPageHost.requestLibraryEdit` and `requestPack`: a page's content
  preview asks the host to favourite a sticker, save a GIF or forget a recent
  sticker, and to show a pack. The host applies the edit to its content
  library and opens its pack sheet. A host's exhaustive switch over
  `PanelEvent`, and an implementation of `PanelPageHost` outside this
  package, must add them.

### Added (a fresh open)

- `PanelShellController.reportFreshOpen` and `freshOpen`, and
  `PanelPageHost.freshOpen`: a presentation that opens the panel afresh tells
  every page before it reports the panel visible, and each page decides what
  a new open is for it (back at its start, or its place kept). The shell
  shows the bottom bar on one. Nothing signals unless a presentation
  reports it. An implementation of `PanelPageHost` outside this package must
  add `freshOpen`.

### Changed (the swipe pager)

- `PanelPager` is a `SwipePager` (package `swipe_pager`) instead of a
  `PageView`. A drag swipes only once it moved about 18.9 px sideways before
  8 px up or down, so a drag more than about 23 degrees off the horizontal
  scrolls the page's catalogue instead of changing the page; a strip that
  scrolls sideways keeps its drags; a quick flick still swipes. A release
  goes on from a third of a page or a fast fling and settles in 150..600 ms.
  A slide to a far page brings it in next to the current one without the
  pager passing over the pages between, so the slide no longer jumps to the
  neighbouring page first. Tests that read the pager through `PageView` read
  `SwipePager.controller` instead.

### Changed (the panel keeps its animations)

- The pager keeps every page it built alive for its own life (at most the
  registered pages) instead of dropping the ones off screen, and puts a page
  that is not on screen under `TickerMode(enabled: false)`. A type tab
  switched away from keeps its cells, their frames and positions. Code that
  expected an off-screen page's state to be disposed now sees it kept.
- `FakePanelPage` counts `mounts` and `disposals` of its body and records
  whether its tickers were on (`tickersEnabled`).

### Added

- `PanelSearchExit` and `PanelShell.searchExit`: how search is left. Under
  `cancel`, the iOS default, the field shows a Cancel text button at its end
  while search is open and the pill narrows for it; it closes search and
  lowers the keyboard. Before, a platform with no back press had no way out of
  search: the bottom bar with the tabs is hidden while it is open. `back`, the
  default elsewhere, is the field as it was. `PanelSearchField.exit` and
  `PanelSearchFieldScope.exit` carry it to a field a page places itself.

### Changed

- `ContentPicked` says what the content is and which recents list it is
  filed in apart: `kind` is the content's own kind, as in every other event
  about content (`ContentCopyRequested.kind`), and the new `recentsKind`
  (`kind` when omitted) names the list, as `RecentRemoveRequested` and
  `ClearRecentsRequested` do. A host records a pick under `recentsKind`, so a
  page with one list for several kinds (the emoji page's custom emoji among
  the unicode ones) needs no inference from the key.
- Source-breaking: `PanelPageHost.pick` takes `recentsKind`; an
  implementation of the host adds the parameter.

- Source-breaking: `runPageControllerRegistryContract(...)` in `testing.dart`
  is `PageControllerRegistryContract.run(...)`.

### Changed

- `PanelBackgroundScope`: the shell's background for a page's bands
  (transparent on glass).
- `PanelShell.sectionTabsBar` (`PanelSectionTabsBar.label`, the default, or
  `section`): the underline as wide as the label, rounded on top.
- A press on the focused search field raises its keyboard again.
- Under `pointer` the page switcher is a tabs
  slider (equal sections, a sliding accent bar, labels following it, a ripple,
  choice on release, a line under it), and choosing a page slides the pages
  over 200 ms. The pill stays in the bottom bar under `touch`.
- A press on a search field that kept its focus when search let go of it asks
  for focus again (`requestSearchFocus`).
- `PanelShell.background`: what the shell paints behind its column (null for
  the panel tokens' background); a presentation on glass passes transparent.
- Source-breaking: `PanelArrangement.narrowsEmptySearch` and `searchPlacementOf`
  are gone. An open search with no query keeps the whole catalogue under both
  arrangements, and a page's declared search placement is its placement: an
  `inline` field under `pointer` is the page's, scrolls with the grid and does
  not pin (`PanelArrangement.pinsSearchWhenOpen` is touch-only).
- The search field's trailing control shows only with text, under both
  arrangements, and only clears: it no longer closes search when the field is
  empty.
- The pointer arrangement does not offer backspace
  (`PanelArrangement.offersAction`), and builds no bar when a page has no
  other action. `PanelBottomBar` takes the `actions` it shows.
- The type tabs pill under `pointer` scales down as a whole when the column is
  narrower than it, instead of overflowing.

### Added

- `PanelPageHost.holdAutoHide()` returning a `PanelPageHold`, and
  `PanelShellController.autoHideHolds` (a `ValueListenable<int>`): pages hold a
  presentation's auto-hide while a menu or picker is open; the host forwards
  the count to its presentation. Source-breaking for an implementer of
  `PanelPageHost` (the fake in `panel_pages/testing.dart` is updated).
- `PanelPageHost.requestCopy` and `requestRemoveRecent`, and the matching
  `PanelEvent`s `ContentCopyRequested(key, kind)` and
  `RecentRemoveRequested(key, kind)`. Source-breaking for an exhaustive `switch`
  over `PanelEvent` and for an implementer of `PanelPageHost`.
- `PanelArrangement.usesContextMenu` (true under `pointer`).
- `PanelArrangement` (`touch`, `pointer`), `PanelShell(arrangement:)` and
  `PanelArrangementScope`, which hands the arrangement to the pages below the
  shell (`touch` outside any shell). `touch` is what the shell always did.
  Under `pointer` the type tabs sit above the search field, the floating bar
  holds the page actions only and is hidden by an open search alone (a
  scroll report, a wheel step included, never hides it), and it rises above
  the strip a page pins at the bottom. The shell keeps the safe inset for
  itself there and tells pages the bar's room only. Goldens for `pointer`
  were generated on macOS.
- `PanelPageHost.reportBottomExtent`, kept per page, and
  `PanelShellController.bottomExtent` (the selected page's). Source-breaking
  for a class that implements `PanelPageHost`; `FakePanelPageHost` records
  the reports.
- `BottomBarVisibility(hidesOnScroll:)`: a bar that scroll activity does not
  hide.
- `SearchPlacement` and `PageCapabilities.searchPlacement`. A page that
  declares `inline` draws the search field itself (a `PanelSearchField` under
  the `PanelSearchFieldScope` the shell provides above its pager), among its own
  content, so it can scroll away with it and pin when search opens; the shell
  draws none for it. `pinned`, the default, is the previous behavior. Only
  `touch` honours `inline`: `PanelArrangement.searchPlacementOf` answers
  `pinned` for `pointer`, where the shell draws the field below the type tabs
  whatever the page declared. `PanelArrangement.headerSlidesAway` says whether a
  page's strip and inline field may slide away (`touch`).
- `PanelSearchField` and `PanelSearchStateIcon` are exported. The field's
  controller is optional (the scope's is used), and it takes a `shadow`
  listenable for the hairline under it.

### Changed

- The search field looks and acts as the panel's did: the leading icon morphs
  from magnifier to progress ring (while a search is in flight) to a back
  chevron that clears the query (once it settled); the trailing control is a
  clear control that shows only with text. **Under `touch` the cancel control that
  closed search is gone**: search is left through the controller (`closeSearch`,
  `handleBack`), as the panel's back handling already did. Existing code that
  tapped the field's "Cancel" to close search closes it through the controller
  instead.
  Under `pointer`, which has no back gesture, the trailing control stays the
  cancel control it was: it shows while search is open, the first press empties
  the query and the second closes search. `FakePanelPage` with an inline
  placement draws its field only where the arrangement lets a page place it.
- The progress ring is the morphing icon's arc, which follows its own ticker;
  the `loop` motion role is no longer read by this package.

### Changed

- Change notification is `package:listen` (`listen: ^1.0.1`), not
  `content_model`'s removed `Observable` family. `selectedPageId`, `search`,
  `searchBusy`, `visible` and `opening` are `ValueListenable`s (import
  `package:listen/listen.dart`; Flutter's type of that name is a different
  one), `PanelPageHost.reselected` is a `Listenable`, and `events`,
  `scrollActivity` and `searchResultCounts` are synchronous broadcast
  `Stream`s: `listen` and cancel the subscription instead of
  `addListener` / `removeListener`. An event a listener publishes
  (selecting a page from a `SearchOpened` handler) is delivered once the event
  in flight has reached every listener, still before the intent returns. The
  same callback added twice is called twice. `BottomBarVisibility` ignores
  input after `dispose`.

### Fixed

- The pager's starting page is known to the type tabs before the pager mounts,
  so tabs mounted ahead of the pager (the `pointer` arrangement) are not marked
  dirty during the build.

- The search field's progress ring turns on the `loop` motion role and stands
  still under an instant speed, instead of spinning at a literal 900 ms.

### Added

- `PanelPage` registry entries (`PanelTab`, `PageCapabilities`, `PageAction`)
  and `PanelPageHost`, the page's connection to the shell.
- `PanelShellController`: selected page id (persisted as a string through
  `PreferenceStore`) and `PanelSearchState` as `ValueListenable`s, one-way intents,
  the per-page controller registry, `events` (one sealed `PanelEvent`), and
  `visible` / `opening` presence listenables for the host's pause signals.
- `PanelShell` with the pager, type tabs, bottom bar and search field;
  `PageScrollActivity` and `BottomBarVisibility` replace the clock-based
  scroll heuristics of the old panel; `DebouncedSearch` is the shared search
  helper.
- `PanelSelectPageIntent`, `PanelSearchIntent`, `PanelShortcuts`,
  `PanelFocusPolicy` and `PanelAnnouncer`.
- `testing.dart`: `FakePanelPage`, `FakePageControllerRegistry`,
  `FakePanelAnnouncer`, `PanelShellTestScope`,
  `runPageControllerRegistryContract` and `PanelSemanticsRule`.

### Changed

- `PanelPageHost` gains `panelVisible` and `panelOpening` (the presence the
  presentation reported, for a page that paces work on it) and
  `releaseSearchFocus` (a page asks for the soft keyboard to go when the user
  takes hold of its content). Implementers of the interface must add them.
- `PanelShell.deferSearchField` mounts the search field one frame after the
  first, for a cold mount that spreads its cost over frames.

### Fixed

- Under `ChromeMotionSpeed.instant` the search field slot no longer throws
  `RenderAnimatedSize was mutated in its own performLayout`: a zero duration
  skips `AnimatedSize`.
