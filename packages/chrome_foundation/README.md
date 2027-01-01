# chrome_foundation

Leaf foundation of the chat chrome: a semantic colour palette, per-component
token groups, a required, nestable, animatable theme scope, **motion roles**
with a speed scale, a required **chrome strings** scope and a **chrome icon**
registry. It depends on no workspace package (`scripts/check` enforces that),
only on Flutter, `meta` and `morphnext` (used by the icon registry alone).
Composer, panel and page packages read their colours, durations, strings and
icons from here; none of them carries a default of its own.

Also here: the **glass stack**, named glass materials drawn by `GlassSurface`
under a host quality policy
([ADR 027](../../docs/adr/027-foundation-theme-glass-motion.md)).

## Types

| Type | Role |
| --- | --- |
| `ChromePalette` | The **chrome palette**: 15 semantic colour roles (surfaces, text, icons, accent, separator, ...) plus a brightness. Constructors: custom (every role), `light`, `dark`, `highContrastLight`, `highContrastDark`, `forBrightness`, `fromColorScheme`. |
| `ComposerTokens`, `PanelTokens`, `ActionTokens`, `PlaceholderTokens`, `GlassMaterialTokens`, `SelectionMenuTokens`, `PointerMenuTokens`, `SpoilerTokens`, `BulletinTokens`, `ReactionChipTokens`, `RecordTokens` | **Token groups**: immutable colours per component, each derived from a palette by `fromPalette`, with `copyWith` and `lerp`. `GlassMaterialTokens.colorsOf(material)` is what `GlassSurface` reads. `SelectionMenuTokens` is the selection menu's card, text, divider, shadow and page dim (the palette's raised surface and on-surface colour, its separator at half opacity, black at 0.45 and a black dim of `0x18` light or `0x40` dark; elevation 3 and radius 12 are constants on the class). `SpoilerTokens` is the spoiler particle colour (null follows the text colour; `colorOver(text)` resolves it) and its `SpoilerParticleMotion`. `BulletinTokens` is a bulletin's card, text, accent and countdown colours (the dark card on every palette, an opaque one on the high-contrast presets). `ReactionChipTokens` is a reaction chip's fill and text, plain and chosen: a phone and a desktop family, each by whose message it is and whether the chips are outside its bubble. `RecordTokens` is the record control's button, lock, dot, time, words and bin. |
| `ChromeThemeData` | A palette plus one value of every group: what a root scope carries and what two themes are interpolated between. |
| `ChromeThemeScope` | The **chrome theme scope** (`InheritedModel`). Required: a lookup with no supplier fails. Nested scopes override only the parts they supply. `of`, `paletteOf`, `composerOf`, ... |
| `AnimatedChromeThemeScope` | A scope that interpolates to new tokens with each part's `lerp`. |
| `ChromeContrast` | WCAG contrast ratio and the AA thresholds, for palette tests. |
| `MotionRole`, `MotionSpec`, `ChromeMotion` | The **motion role** table: one duration and curve per named thing chrome animates (list transition 250 ms on the Android cubic, panel slide, search, header reveal, press, release, fade, popup show / hide, presentation switch, theme switch, the 400 ms `selectionSlide` of a selection marker, the 900 ms `loop` of an indeterminate ring, which stands still under an instant speed, the three `menu*` roles of the selection menu (`menuEnter` 150 ms ease out, `menuLeave` 220 ms ease in, `menuPage` 300 ms on the CSS ease cubic for a page turn) the 300 ms `spoilerReveal`, and `bulletinShow` 255 ms ease-out quad / `bulletinHide` 175 ms ease-in quad for a bulletin's timed transitions). Immutable, overridable with `copyWith`. |
| `SpoilerParticleMotion` | Motion that is not a role: the spoiler particles' speed (4-10 dp/s), life (1-3 s) and 30 fps tick (`tickAt(speed)` is null under an instant speed: static particles). |
| `MediaSpoilerVeil`, `MediaSpoilerLook`, `MediaSpoilerQuality`, `MediaSpoilerClock` | A hidden picture: any child blurred once under particles, a look per platform and a budget per device. The clock is the host's, one for all veils of a surface; a veil that is not painted follows none. `MediaBakedBlur` and `MediaSpoilerParticles` are its two layers. |
| `ChromeCues`, `ChromeMoment`, `ChromeCueTable`, `ChromeCue`, `ChromeHapticKind`, `ChromeHapticPattern`, `ChromeSoundSlot`, `ChromeCueSink`, `ChromeCueGate` | The **cue door**: code names a **moment** (`ChromeCues.play(ChromeMoment.rowHeld)`), a pure table gives the moment's haptic kind and sound slot on the platform, either of which may be none, and the result goes to the sink. Presets `android`, `iOS`, `desktop`, and `forPlatform` with a browser's rows. The door holds the guards on a sound (the least gap between two of one moment, none while recording) and no switch. A moment may bring a file and a vibration of its own (`raise(sample:, pattern:)`). The default sink plays the system's haptics and no samples. |
| `ChromeMotionSpeed`, `ChromeMotionScope`, `ChromeMotionData` | The speed scale (`normal`, `times(n)`, `instant`) and the nestable scope that supplies roles and speed. Components call `ChromeMotionScope.of(context).specOf(role)`. |
| `ScalePressable`, `OvershootCurve` | Press-scale hit target driven by the `press` / `release` roles, and the overshoot easing (Android's `OvershootInterpolator`). |
| `ChromeIconButton`, `ChromePillButton`, `ChromeBarButton`, `ChromeBadgeButton`, `ChromeButtonInks` | Chrome buttons pressed with `ChromeInk`: a round icon button (40), a small pill (28, filled or plain, can stand disabled in place to trade places with another), the full-width button along a sheet's bottom (a filled pill inset in its bar, or a flat destructive bar) and a rounded button whose words carry a count badge. Geometry is a const metrics value per button (`ChromeBarButtonMetrics`, `ChromeBadgeButtonMetrics`, or a size parameter), overridable per use; the press and hover colours derive from the palette (`ChromeButtonInks`). |
| `HeaderPanelController`, `HeaderPanelStack`, `HeaderPanelRow`, `HeaderPanelKind`, `HeaderPanelPolicy`, `HeaderPanelMotion`, `HeaderPanelStyle` | The **header panel stack** ([ADR 064](../../docs/adr/064-header-panel-stack-and-floating-media-host.md)): ordered rows under a screen's header on one card over its list. The screen gives the rows it has something for (`update`) and insets its list by `height`. The policy holds the order, the places several kinds share (only the strongest shows) and the motion, with presets per platform; a host changes any of them, names kinds of its own, and draws the card itself with `cardBuilder` or everything from the controller's `slots`. Rows given at construction open with no motion. |
| `ChromeSpinner`, `ChromeCrossPainter`, `ChromeDotsPainter` | A busy arc in the accent that turns once a second and stands still under an instant speed; the close and more-options glyphs as painters in a given colour. |
| `ChromeStrokeGlyph` | A **stroke glyph**: an icon of strokes on a square grid, from compact path data (`pathData`: absolute `M`, `L`, `C`, `Z`) or connected polylines (`polylines`). `paint` strokes it as one path with round joins and caps, its weight in grid units (2 on 24), so the stroke scales with the size; `lerp` morphs two glyphs (point by point when they have one shape, through resampled outlines otherwise); `strokePaint` is the paint for drawing its `path` under a transform of one's own. Every hand-drawn stroke glyph uses it: separate segments meeting at a corner leave a bump there. A polyline that ends where it starts is closed (a ring joins, it gets no caps). |
| `ChromeMorphGlyph`, `ChromeMorphGlyphController`, `ChromeMorphGlyphPose`, `ChromeMorphGlyphPainter`, `AnimatedChromeGlyph`, `ChromeGlyphTiming` | A **morph glyph**: a stroke glyph with a closed set of states that morphs between them, some of which spin. The families: `ChromeBackGlyph` (back arrow ↔ close X, turning 135° and on round 225° back), `ChromeMenuGlyph` (three bars ↔ back arrow), `ChromeSearchGlyph` (magnifier ↔ back chevron ↔ busy arc; busy after 65 ms, leaving it once the arc comes round), `ChromeCloseGlyph` (an X that winds into a turning ring while busy and comes back at a cycle's end; `field()` is a search field's thinner X), `ChromeChevronGlyph` (up ↔ down) and `ChromePlayPauseGlyph` (the play triangle leaning back, then turning a quarter as its halves flatten into the pause bars). Each family is a const value whose fields are its look (stroke weight, measures, `motion`); the defaults are the stock look and `ChromeGlyphTiming` holds the default timing. The controller is the headless state machine (`go`, `jump`, `advance`, `isActive`): a request mid-morph moves on from the frame on screen, and under an instant speed a change lands at once and a spinner stands still. `AnimatedChromeGlyph` is its widget, ticking only while something moves and the glyph is visible; `ChromeMorphGlyphPainter` paints a pose a host drives itself. Every pose of a family has one shape, so any frame morphs into any other point by point; a stroke shorter than half its width is not drawn (`isDot`), so no morph leaves a dot. It paints and takes no input. |
| `PointerMenu`, `PointerMenuEntry` (`PointerMenuItem`, `PointerMenuSeparator`), `PointerMenuTokens` | The **pointer menu**: a popup list opened at the pointer by `PointerMenu.show` into the root overlay. Rows carry a label with an `&` mnemonic (drawn underlined), a shortcut hint, an enabled flag, an action or a submenu; a row that cannot be chosen is greyed, takes no hover and is skipped by the keys. Modal like a native popup: a press elsewhere closes it and is swallowed, Escape closes a submenu then the menu, every other key is swallowed. Hover opens a submenu at once, with a 300 ms aim hold toward it. The panel grows from the corner at the pointer (200 ms) and fades out (150 ms), both roles of the motion table. Placement, the reveal, the aim triangle and the navigation are pure (`PointerMenuPlacements`, `PointerMenuReveal`, `PointerMenuAim`, `PointerMenuNavigation`); the geometry is `PointerMenuMetrics` (each number verified, derived or UNVERIFIED). `PointerMenuTokens.day` and `PointerMenuTokens.night` are the preset colours. |
| `ChromeMenuAnchor`, `ChromeMenuTrigger`, `ChromeMenu.show` / `ChromeMenuHandle`, `ChromeMenuEntry` (`ChromeMenuAction`, `ChromeMenuPage`, `ChromeMenuGap`, `ChromeMenuSubheader`, `ChromeMenuCustom`), `ChromeMenuRow`, `ChromeMenuStyle`, `ChromeMenuColors`, `ChromeMenuScope` | The **chrome menu** ([ADR 054](../../docs/adr/054-chrome-menu-family.md)): the menu a control opens, one core under a swappable look. The anchor wraps the control; `open()` opens it, and a `ChromeMenuTrigger` around the button opens it on a 400 ms hold and keeps the gesture, so the finger slides over the rows and the lift chooses the marked one (past the rows the menu stays; a page row opens its page). `ChromeMenu.show` opens one at a rectangle. An overlay entry, not a route, so the held press survives; it claims the page's back with a `ChromeBackClaim` (a page first, then the menu; a page whose own `PopScope` acts asks `ChromeBackClaim.isHeldOn` first), takes Escape, closes on a press outside and swallows it, passes presses through while it closes, and closes the keyboard without giving it back. Guards: one menu per burst, one row per open, a second tap within 300 ms on the control closes it, a row that opens a page takes the menu with it. Rows are actions (icon, label, destructive, enabled, check mark), pages (nested, with a back row and a trailing value), gaps, subheaders and host rows (with a handle that closes the menu); the geometry is a `ChromeMenuStyle` (rows 48, icon 24 at 18, label 43 after it at 16, gap 8, at least 196 wide; a page without icons drops the icon slot; above the first row and below the last none on the classic popup, `standard`, and 5 on the glass menu, `glass`). An `accented` action is a toggle that is on, in the accent. |
| `ChromeMenuBody`, `ChromeMenuBodyController`, `ChromeMenuBodyChange` | The chrome menu's rows, pages and gesture embedded in a surface's own overlay (a peek's card): no entry, outside layer, back listener or close animation of its own. The owner places the card, slides a held press over it (`track`, `release`, `cancel`), steps a page back (`back`, false on the root) and is told `onClose` or `onChoose(work)` (it closes first, then runs the work). |
| `ChromeMenuGesture`, `ChromeMenuPhase`, `ChromeMenuEvent`, `ChromeMenuHit`, `ChromeMenuEffect` | The menu's gesture and dismissal policy: one pure step from a phase and an event to the next phase and an effect, the table in its doc. A host's own menu skin can drive it. |
| `ChromeMenuFit`, `ChromeMenuPlacement`, `ChromeMenuSide`, `ChromeMenuAlign` | The anchored fit, pure: the side (below / above, covering the anchor or beside it, an offset), the edge it lines up with, the flip when it does not fit, the height cut to the room, the slide inside the bounds. Usable for any anchored overlay. |
| `ChromeMenuLook`, `ChromeMenuStage`, `ChromeMenuAnchorView`, `GlassMenuLook`, `ClassicMenuLook`, `ClassicMenuMotion`, `GlassMenuMotion`, `ChromeMenuTiming` | The **menu looks**: the glass menu (one glass shape grown out of the control and poured back, `hangFrom` / `standOn`, motion `GlassMenuMotion`) and the classic popup (a raised card, `dropDown` / `popUp`, an `AppearMotion`: the unfold on both phones, the grow on a desktop, a site's `zoom` or `burst`). A host extends `ChromeMenuLook` to draw its own over the same core. Page turns (300 ms ease) and the slider's settle are `ChromeMenuTiming`. |
| `ChromeMenuSpeedSlider`, `ChromeMenuSpeed` | A playback speed slider row for a menu: 44 tall, the row its track, accent fill, ticks at the stops, the label and the speed ("1.5x") in bold, the speed rolling as it changes; a drag moves it by the finger's travel and snaps near a stop, a tap sets it under the finger. |
| `ChromeRollingText`, `ChromeTextRoll`, `ChromeRollingLine`, `ChromeRollingMotion`, `ChromeRollingSplit`, `ChromeRollingAlign` | A **rolling text**: one line whose changed runs (by the split's rules: in order, or places from the end, by characters or words) roll as it changes, the old run dropping and fading, the new one dropping in, kept runs sliding to their new place; its width follows, optionally in a wave and cut with a fade at the room's end. A change during a roll waits for it, or restarts it. `ChromeTextRoll` is the clock and `ChromeRollingLine` the laid-out line, for a painter that draws a rolling value among other things. |
| `ChromeStrings` (`PanelStrings`, `ComposerStrings` with its `DraftOptionsStrings`, `FormattingStrings`, `EditMenuStrings`, `MediaStrings`, `SemanticsStrings`, `RecordStrings`, `PlayerStrings`, `ViewOnceStrings`, `SoundPickerStrings`, `SpeechStrings`) | The **chrome strings**: grouped, host-provided text, with functions for plural and data-dependent wording. `FormattingStrings` holds the selection menu's item labels (Quote, Spoiler, Bold, Italic, Mono, Strikethrough, Underline, Create / Edit / Remove Link, Code block, Bullet / Numbered list, Regular), the "More" and "Back" labels and the semantics labels of a bullet and a numbered list item. |
| `ChromeStringsScope` | Required scope supplying `ChromeStrings`; a lookup with no scope fails in debug builds. |
| `ChromeIconId`, `ChromeIconPainter`, `ChromeIconRegistry` | A **chrome icon** is a semantic id; the registry maps ids to painters (stroke glyph, font glyph or paint callback). `ChromeIconRegistry.stock` paints the chrome's own ids with [Lucide](https://lucide.dev) icons (ISC licence, see `lib/src/icons/lucide/LICENSE.md`); an unknown id draws a neutral circle. |
| `ChromeIconScope`, `ChromeIcon`, `AnimatedChromeIcon` | Scope adding host painters, the widget that draws an id, and the variant that morphs (stroke to stroke, font to font) or cross-fades (any other change) when the id changes. |
| `GlassSurface`, `GlassMaterial` | A **glass material** drawn over what is behind it: a value, from a preset by role (`island`, `button`, `bar`, `menu`, `panel`, `bubble`, `tabs`, `header`) adjusted with `copyWith`, or a surface's own. Colours come from `GlassMaterialTokens` by the material's role in the chrome theme scope, or the surface passes its own (`colors`); `borderRadius` gives a surface corners of its own. The backdrop strategy is internal. |
| `GlassQuality`, `GlassQualityScope`, `GlassCapabilities` | The host's **glass quality** policy (`fullLiquid`, `frosted`, `flat`, `off`), a lite-mode flag, and the capabilities (shader filter, sampled backdrop, backdrop filter) that the strategy chain reads. `GlassCapabilities.detect()` is the default; a host or test can force a row of the matrix. |
| `GlassSourceScope`, `GlassSource` | Marks the content that sampled glass reads. A scope above the content and the surfaces, a source around the content. |
| `BackdropSnapshotSource`, `BackdropSnapshot`, `BackdropSnapshotView` | A small still of what the source last painted, captured between frames, stack-blurred and toned once on the CPU, drawn stretched at an animated opacity. |
| `ChromeScrim`, `ChromeScrimController`, `ChromeScrimPreset`, `ChromeScrimPhase` | The **chrome scrim**: the backdrop of a surface over the whole window. The controller captures the window when the owner opens it, before the surface paints; the widget draws the still (once made) under the preset's dim, each fading by opacity alone on its own clock, and closes on a press outside (on contact or on lift, by preset) and, where the preset says, on back (not on iOS or iPad) and on Escape. `cancel` takes it away at once; the controller disposes its still after the fade out, on cancel, or when the widget goes. Presets per platform (`android`, `ios`, `ipad`, `desktop`, `web`, `contentPreview`, `peekCard`: a 1/9 still blurred by `max(9, max(w, h) / 180)` under a wash of the window's background, `ChromeScrimStill.washOpacity`, under 18 % black, taking no back) are values with `copyWith`; under the host's reduce-transparency setting the still is dropped and the dim kept. The scrim emits nothing: its owner is told each phase (`ChromeScrimPhase`) with its level and its event fields, and reports it. |
| `ChromeScrimController.glassSource`, `GlassMaterial.scrimMenu`, `GlassMaterialColors.scrimMenu` | The scrim's **glass source**: where the preset names one, a second still, toned (`ChromeScrimTone.saturationScale`), that the scrim feeds to a `GlassSourceScope` around the surface, so a glass on the scrim frosts the window as it was before the dim. A menu there takes `GlassMaterial.scrimMenu` with `GlassMaterialColors.scrimMenu`, which leave the saturation to the still's tone. |
| `PeekPolicy`, `PeekPhase`, `PeekTrigger`, `PeekEffect`, `PeekPull`, `PeekLift` | The **peek**'s gesture ([ADR 056](../../docs/adr/056-peek.md)): one pure step from a phase and a trigger to the next phase and an effect, the table in `PeekPolicy`'s doc. Presets: `chatPreview` (a card with its menu: held 400 ms, waits up to 200 ms for its content, refuses input while it opens, the lift pins it, a tap on the card expands it, a rotation closes it, a second one is refused), `chatPreviewPassive` (no menu: a pull of 60 expands, the lift closes), `sticker` / `customEmoji` / `gif` / `contentPointer` (held 200 ms, or 500 under a mouse; slide between cells or pull a GIF to its menu; the menu by itself after 1300 or 2000 ms; a new one replaces the one up). |
| `PeekSession`, `PeekController`, `PeekFrame`, `PeekView` | The peek's runtime: `PeekSession.show` puts it in the root overlay under the opener's chrome scopes and a text root, with a scrim, and plays the policy's effects (the open, close and expand clocks, the menu timer, the wait for the content and `ready()`, haptics, back with a page of the menu first, a metrics change); it closes the keyboard unless the policy says it stands over a keyboard-replacing panel, gives none back, and mounts no feedback host (a chosen row closes the peek, then works). `isPreviewing` is true until an expand is over. `PeekController` is the host's handle (`isOpen`, `dismiss` for its back, `blursBackground` for every peek). A site draws its own look by extending `PeekFrame`. |
| `PeekKeepsTap` | A control inside a peek's content that keeps its taps (a chat card's page-down): a press that lands on it is not a tap on the content, so it never expands the card. Outside a peek it does nothing; `enabled` turns it off without changing the tree. |
| `PeekCardFrame`, `PeekCardLayout`, `PeekMotion`, `PeekTiming` | The card peek: a screen in a card (margins 8, corners 29 / 12, elevation 4), its menu at the start edge under it (`ChromeMenuBody`, rows 48, at least 160 wide), a pull arrow with no menu; one progress for alpha, the container's scale (0.7 → 1 past an overshoot, 1 → 0.9 going), the card's rise (40) and the menu's drop (70); expanding, it fills the window and bounces 1 → 1.05 → 1. `PeekCardLayout.place` is the geometry, pure. `PeekMotion.card` (190 ms overshoot 1.02 up, 150 ms ease-out-quint down, 200 ms ease-in-out expand), `content`, `contentPointer`, `pullSettle`; `PeekTiming` holds the holds, menu delays, the content wait and the tap timeout. |
| `ChromeOverlayScopes` | What a surface placed in an overlay takes from the page that opened it: direction, chrome theme, strings, motion and the chrome text style. |
| `ChromeWidthClass`, `ChromeWidthClassScope` | The **width class** of the window: `compact` (width ≤ 600), `medium` (601-925), `expanded` (> 925). `ChromeWidthClass.of(context)` reads the `MediaQuery` size, so it follows a resize. A landscape phone (≤ 950 wide and ≤ 450 high) counts as `compact` only under `ChromeWidthClassScope(landscapePhoneIsCompact: true)`; off without a scope. |
| `ChromeInputClass`, `ChromeInputClassScope` | The **input class**: `touch` or `mouse`. It starts from the operating system (`forPlatform`: Android and iOS are touch; on the web, the browser's OS) and, under a `ChromeInputClassScope`, follows the pointer kind of the last pointer event anywhere in the app. `fromPointerKind` maps one event's kind, for a decision made per gesture. |
| `OverlayBackButtonListener` | System back for content in a root overlay, which has no `Router` above it: `BackButtonListener` would throw there. The scrim and the selection menu use it; with no `parentDispatcher` it falls back to the platform's pop-route callback while mounted. |
| `ListenableBridge`, `ValueListenableBridge<T>` | A pure-Dart `package:listen` signal seen as a Flutter foundation `Listenable` / `ValueListenable`, where a Flutter package consumes a pure-Dart seam's signal and a builder, `Listenable.merge` or its own API takes a foundation one. Listeners go straight to the source, `value` reads through, and two bridges of one source are equal, so one built in `build` keeps its subscription. The source's owner disposes it. |
| `package:chrome_foundation/testing.dart` | `ChromeStringsPresets.english` / `.russian` and `ChromeStringsSnapshot.of` for completeness checks; `StrokeGlyphPixels`, which renders a glyph and counts the pixels it covers past its ideal shape (a bump at a joint). Tests and demos only. |

Web policies take layout and presentation (sizes, a menu's side, docking)
from the width class and interaction (hover or tap, long press, density) from
the input class, never one whole family from the platform. The package reads
neither: they are values for the policies of other packages, and a host may
hand them to a policy on any platform. Neither emits diagnostics (the package
depends on no workspace package); a reader reports a change it acts on.

Geometry is not a token here: the menu metrics stay constants owned by
the component that draws them. Labels are host strings, never tokens. Motion is
a role table with a speed scale, not a colour-style group, so it has no `lerp`.

## Using it

```dart
ChromeThemeScope(
  palette: const ChromePalette.dark(),           // every group derived
  child: ChromeThemeScope(
    composer: myChatComposerTokens,              // overrides only the composer
    child: ...,
  ),
)
// in a component:
final composer = ChromeThemeScope.composerOf(context);
```

- A scope that passes a `palette` supplies every group: the ones it does not
  pass are derived from that palette. A scope that passes only groups supplies
  just those; the rest resolve at the nearest outer scope that supplies them.
- A widget depends on the one group it reads (`InheritedModel` aspects), so a
  change to the panel group does not rebuild composer widgets.
- `AnimatedChromeThemeScope` takes the same parts and animates to new values
  (default 250 ms). Switching a part between supplied and absent is not
  interpolated.
- `ChromePalette.fromColorScheme` builds a palette from a Material
  `ColorScheme`; nothing else here reads `ThemeData`.

### Haptics and short sounds

```dart
// Once, before the first frame. The sink is the host's: its haptic and sample
// player, a file per sound slot, and its switches in front of both.
ChromeCues.bind(
  ChromeCues(
    sink: hostSink,
    table: ChromeCueTable.forPlatform(defaultTargetPlatform).withRow(
      ChromeMoment.playbackEnded,
      const ChromeCue(sound: ChromeSoundSlot('chime')),
    ),
    isRecording: () => recorder.isRecording,
  ),
);
```

Its switches go in front as a `ChromeCueGate`, so that each is a condition and
not a part of the player:

```dart
sink: ChromeCueGate(
  hostSink,
  sounds: (moment) => settings.sounds,
  haptics: (moment) => settings.haptics,
),
```

`ChromeSoundSlot.notice` is a notification's sound, not a tick: play it as one.

Without a bound door the chat plays the system's haptics by the platform's
preset. A slot with no file is silent, and the moment's haptic still plays. A
host's own moments and slots are any other names.

Every package of the chat plays through it. The chat viewport sees no chrome,
so a host joins its cues to the door once, beside the bind:
`ChatUiCues.bindViewport()` (`chat_ui`).

### Motion, strings and icons

```dart
ChromeMotionScope(
  // Reduce motion: the one input. The package never reads the platform flag.
  speed: MediaQuery.disableAnimationsOf(context)
      ? ChromeMotionSpeed.instant
      : ChromeMotionSpeed.normal,
  child: ChromeStringsScope(
    strings: myChromeStrings,                    // from the host l10n
    child: ChromeIconScope(
      icons: {const ChromeIconId('star'): ChromeIconPainter.font(Icons.star)},
      child: ...,
    ),
  ),
)
// in a component:
final spec = ChromeMotionScope.of(context).specOf(MotionRole.fade);
final hint = ChromeStringsScope.panelOf(context).searchHint;
AnimatedChromeIcon(ChromeIconId.keyboard);       // morphs on id change
```

- Components hold no literal durations (a test scans `lib/src` outside
  `lib/src/motion/`). A scope's `speed` scales every role, including an
  explicit duration given to `AnimatedChromeThemeScope`.
- `ChromeMotionScope` is optional: with none, widgets run the shipped roles at
  normal speed. Scopes nest; an inner one overrides only the `motion` or
  `speed` it names. Overriding one role is `motion.copyWith(search: ...)`.
- `ChromeStringsScope` is required and has no default language. Required
  constructor parameters make a missing string a compile error; run
  `ChromeStringsSnapshot.of(strings)` in a host test to check none is empty.
- `ChromeIconScope` adds painters to the enclosing registry (default
  `ChromeIconRegistry.stock`); a host registration wins over a stock one.
  Between two stroke glyphs the icon morphs over the `iconMorph` role and a
  new id mid-morph starts from the frame on screen; between two font glyphs
  it morphs through morphnext; any other change cross-fades over the `fade`
  role; under instant speed it swaps at once.
- The stock icons are glyphs of the Lucide icon font, which the package
  bundles (`fonts/lucide.ttf`, family `Lucide`, subset to the stock icons by
  `tool/lucide/subset_font.py` from the pinned `lucide-static` release).
  `dart tool/generate_lucide_glyphs.dart` generates their code points
  (`lib/src/icons/lucide/lucide_icons.dart`, from the release's code point
  map vendored in `tool/lucide`) and the same icons as stroke glyphs
  (`lucide_glyphs.dart`, from the vendored SVGs); nothing is fetched, and a
  test fails when a checked-in file differs from a fresh run. To add a stock
  icon, vendor its SVG, list it in the script, subset the font again and run
  the script.
- In a stroke morph, a contour without a partner in the other glyph shrinks
  onto, or grows out of, the other glyph's nearest stroke within the morph's
  own progress, so nothing of the old glyph outlives the morph.

## Host contract

| The host provides | The host must not |
| --- | --- |
| A `ChromeThemeScope` above every chrome widget, with a `palette` (or every group). | Rely on a default theme: a lookup with no supplier throws in debug builds. There is no silent light fallback. |
| A palette that keeps the contrast of the pairings it draws (text 4.5:1, icons 3:1, WCAG AA). The presets do; `ChromeContrast.ratio` measures a custom one. | Assume a custom palette or `fromColorScheme` is accessible: only the presets are tested. |
| Brightness changes by supplying another palette, or by `AnimatedChromeThemeScope` for a cross-fade. | Mutate tokens or keep its own light/dark flag in a chrome widget. |
| Per-surface variation (a per-conversation look) as a nested scope naming only the groups that differ. | Wrap a group in a second theme mechanism (a `ThemeData` extension, a per-widget colour parameter). |
| Spoiler colour and particle motion through `SpoilerTokens`, passed on to whatever renders the spoiler: the markdown fork does not depend on this package and reads none of it. | Expect the fork to read `SpoilerTokens`; `example` copies the resolved values into the fork's theme. |
| Wallpaper-dependent colours through the groups (for example `ComposerTokens.contentFade`). | Expect tokens to read the wallpaper. |
| High-contrast mode by choosing `highContrastLight` / `highContrastDark` (the package does not read `MediaQuery.highContrast`). | Expect geometry here: it stays with the component that draws it. |
| A `ChromeStringsScope` above every chrome widget, filled from its own localisation or server language packs, including plural rules for `searchResultCount` and every `FormattingStrings` member (all required: a missing one is a compile error, and there is no English fallback). | Expect a default language, or import `testing.dart` from production code. Packages ship no translation. |
| A `ChromeMotionScope` with `ChromeMotionSpeed.instant` when `MediaQuery.disableAnimations` or its lite mode is on. Under it the menu roles and `spoilerReveal` are zero and `SpoilerParticleMotion.tickAt` is null. | Assume the package honours the platform reduce-motion flag by itself: only the host maps it. |
| A `GlassSourceScope` over the content and the glass surfaces when sampled glass is wanted, and a `GlassQualityScope` to cap quality (low-power flag mapped by the host). | Import or name a strategy; the chain is not API. Put a fade or wash inside the `GlassSource` it should not frost. |
| Painters for its own icon ids through `ChromeIconScope` (or `ChromeIconRegistry.withPainters`). | Name an icon by glyph in a descriptor, or import morphnext to animate chrome icons. |

### Glass

```dart
GlassSourceScope(                       // chat screen: over content + chrome
  child: Stack(children: [
    GlassSource(child: messageList),    // what the glass frosts
    GlassSurface(material: GlassMaterial.island, child: composer),
  ]),
)
// Host policy (optional; the default is frosted on detected capabilities):
GlassQualityScope(quality: GlassQuality.fullLiquid, liteMode: batterySaver, child: ...)
```

`GlassSurface` picks how to draw its backdrop each build from four inputs: the
host's `GlassQuality` (lite mode caps it at flat), `GlassCapabilities`, whether a
`GlassSourceScope` is above it, and route motion. The chain is internal and not
exported:

| Quality | Source + sampling backend | No source, filter backend | Route moves, no source | No filters |
| --- | --- | --- | --- | --- |
| `fullLiquid` | sampled liquid (capture, refraction) | backdrop filter (liquid shader filter where supported, else blur and saturation) | flat | flat |
| `frosted` | sampled frost (capture, no shader) | backdrop filter (blur and saturation, no shader) | flat | flat |
| `flat` | flat | flat | flat | flat |
| `off` | nothing | nothing | nothing | nothing |

- The look. Frosted (the default): the content behind the glass at an
  eighth of device resolution, blurred by a 40 dp radius (a Gaussian of
  sigma 0.57735 r + 0.5 device px), its saturation tripled, under the tint at
  0.76. Refracting (`fullLiquid`, the host's opt-in): a quarter of device
  resolution, a 6 dp radius, saturation x3, the tint at 0.85, bent at the
  rim (intensity 0.75, index 1.5, rim 11 dp but at most a fifth of the
  shorter side). Flat: the tint opaque. `topPanel` never refracts.
- A sampled surface draws a capture of the source region behind it (plus the
  blur and refraction reach), blurred and saturated at the capture's size.
  Regions snap out to a 2 image px grid (16 device px at an eighth) and merge
  with nearby ones into one capture per look, which is kept while nothing
  under it changed. It never reads back the onscreen target, so route motion
  does not matter to it.
- A backdrop filter re-reads and re-filters everything under it on every frame
  it moves, so a surface paints its translucent tint flat while its route is
  pushed, popped, dragged by a back gesture, or covered by another route
  moving.
- Only refraction needs fragment shaders. They load on first need; until
  then a refracting surface draws frosted, and if loading fails it stays
  frosted. Where shaders or `ImageFilter.shader` are unsupported (the web,
  Skia), capabilities fall back to the scene filter (blur and saturation, no
  shader), then to flat.
- `GlassMaterial` fixes what does not vary with the theme: the default corner
  radius (island 22, button 18, top panel 0), the edge width (0.5, 0.5,
  0.55) and the shadow geometry (blur 1 at 1/3 down; a button 11/3 at 2/3
  down). Pass `cornerRadius` for a different size (half the height makes a
  stadium).
- `GlassMaterialTokens.fromPalette` tints the island and buttons with
  `surface` and the top panel with `surfaceDim`; light edges are opaque
  white, dark ones white at 0x28 (top panel 0x20) on top and 0x14 below;
  light shadows are the palette shadow at 0x20 (a button 0x40), dark ones
  none.
- Keep content fades and washes outside the `GlassSource` (or cut them out
  under the surface) so they are not sampled into the glass.

**Glass capture cost: not yet measured.** The per-frame cost of the shared
capture on a mid-range device (frame time with and without glass, by surface
count) needs a device run; none has been done, so this package states no number.
[docs/chrome/glass-device-checklist.md](../../docs/chrome/glass-device-checklist.md)
lists what to measure and fills in the fallback matrix (Impeller, web,
Android, Windows, Linux).

## Palette values

Presets keep the text and icon pairings at WCAG AA (4.5:1 text, 3:1 icons;
7:1 text in the high-contrast presets). Where an earlier flat colour class
failed that, the preset uses the nearest value that passes. The values were
not re-derived from the original measurements, so a fidelity review of the shipped
colours is open. The field-by-field mapping from that class, with the old and
shipped value of each, is in
[docs/chrome/palette-migration.md](../../docs/chrome/palette-migration.md).

New roles with no earlier counterpart: `ActionTokens.onSend` (glyph on the
send button), `PlaceholderTokens.skeleton`, `ChromePalette.destructive` and the
glass material colours (`GlassMaterialTokens`).

## Consolidated copies

`OvershootCurve` and `ScalePressable` live here, and `panel_shell`,
`chat_composer` and hosts use these copies. `panel_catalog` keeps
its own `OvershootCurve` because the dependency rules forbid it from reaching
this package.

## Tests and goldens

- Lerp, `copyWith`, equality, nesting, per-aspect rebuilds and missing-scope
  tests cover every group and the scope.
- `palette_contrast_test.dart` checks every text and icon pairing in the four
  presets (AA), and text again at 7:1 in the high-contrast presets.
- Motion: speed scale (scaled, instant, per-role override, nesting), role
  table, overshoot curve, press / release timing and a scan that no component
  spells a literal `Duration`.
- Strings: scope missing-scope assert and nesting, preset completeness (every
  key non-empty in each preset, same keys in both, snapshot lists every
  declared member) and plural wording.
- Menu and spoiler: the light menu colours and role durations against the
  fixed literal values, the two curves against worked values, the
  morph-duration ratios, the static spoiler tick under an instant speed, and the
  menu text on its card at AA in all four presets.
- Icons: registry lookup, custom registration, fallback, scope nesting and
  morph between two ids (same state morphs; instant skips it; painted icons
  cross-fade over the `fade` role).
- Glass: strategy-selection table (`GlassQuality` x capabilities x source x
  route motion, lite mode), surface behaviour per quality, theme colours per
  material, the shared capture and route-motion tests, and a check that the
  barrel exports no strategy, shader or resolved-style file.
  `glass_flat_<material>.png` goldens cover the flat path (light and dark over
  a striped backdrop, 1% pixel tolerance for anti-aliased edges, pinned to
  macOS); sampled and filtered output is device-dependent and covered by the
  device checklist.
- `test/goldens/` holds one swatch per preset. The swatch is solid rectangles
  on whole pixels with no text, so it renders identically on macOS and Linux
  with no tolerance. Regenerate with
  `flutter test --update-goldens test/palette`.

## Decisions

- [ADR 027: Foundation theme tokens, glass and motion](../../docs/adr/027-foundation-theme-glass-motion.md)
  (token structure, delivery, palettes)
- [ADR 031: Localization, accessibility and input](../../docs/adr/031-localization-accessibility-and-input.md)
  (contrast rule, strings scope, reduce motion)
- Glossary: [chrome CONTEXT](../../docs/chrome/CONTEXT.md) (chrome palette,
  token group, chrome theme scope, motion role, chrome icon, chrome strings)
