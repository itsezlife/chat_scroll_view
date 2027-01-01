# Changelog

All notable changes to `chrome_foundation` are documented in this file. The
format is loosely based on [Keep a Changelog](https://keepachangelog.com/); this
package is pre-1.0.

## [Unreleased]

### Added (a recording that is written down)

- `RecordStrings.speech` (`RecordSpeechStrings`): what its field says in place
  of the words, and its actions. Without it the field has no actions.
- `ChromeIconId.language`, a globe.

### Added (the settings of speech)

- `SpeechStrings` (`ChromeStrings.speech`, `ChromeStringsScope.speechOf`): the
  words of the settings of speech turned into text and of their privacy text.
  Null in a host without them.

### Added (transcripts made on the device)

- `MediaStrings.transcriptDownloading`, `transcriptModelMissing`,
  `transcriptDownloadFailed`, `transcriptLanguageUnknown`,
  `transcriptLanguageNotSupported` and `languageName`. All are optional: a
  failure without words of its own says `transcriptFailed`.

### Added (a hidden picture)

- `MediaSpoilerVeil`: any picture blurred once under drifting particles, with a
  look per platform (`MediaSpoilerLook`) and a budget (`MediaSpoilerQuality`).
  All veils of a surface move by one clock the host gives (`MediaSpoilerClock`),
  and one that is not seen asks for no frames. Its parts, `MediaBakedBlur` and
  `MediaSpoilerParticles`, are there for a surface that lays them itself.

### Added (the cards at the top of a list)

- `GlassMaterial.topTabs` and `topPanel`, in the colours of
  `GlassColorRole.topPanel`: in a dark theme they are lighter than the list
  under them. `HeaderPanelStyle.iOSList`; the list's panels take these.
  **Breaking**: `GlassMaterialTokens` requires `topPanel`.
- `ChatListTokens.tabLine` and `tabPressed`. In a dark theme `onTabCounter` is
  the list's colour.
- `HeaderPanelController.rowsRoom`, the height of every row drawn, and
  `ChromeFilterTabsTiming.keepVisibleEdge`.

### Added (a spinner's colour)

- `ChromeSpinner.color`, the palette's accent without one.

### Added (content that goes once it is opened)

- **Breaking**: `AttachTimerStrings` requires `custom` and `customSeconds`,
  `VeiledMediaStrings` requires `voice` and `round`.

### Added (photos and videos viewed once)

- `VeiledMediaStrings` and `AttachTimerStrings`. **Breaking**:
  `ViewOnceStrings` and `ChatListStrings` require `veiled`, `AttachStrings`
  requires `timer`, and `ViewOnceStrings` has the hints of a photo and a video.

### Added (view once)

- `SpentMediaStrings`: the line in place of media that went once it was opened.
  **Breaking**: `ViewOnceStrings` and `ChatListStrings` require it as `spent`.

### Changed (the chat behind a round video)

- `RecordRoundTokens.veil` is the palette's `contentFade`, not its `surface`.

### Added (the words of a recording)

- `RecordStrings.listening`, `noWords` and `sendAsText`. **Breaking** for a host
  that makes its own `RecordStrings`.

### Changed (audio, reviewed)

- `HeaderPanelController`: a listener added twice hears once, and nothing is
  told after `dispose`. **Breaking**: it implements `Listenable`, is `final`
  and is no `ChangeNotifier`.
- `FullPlayerTokens.shadow` and `panelShadow` (**breaking** for a group with
  every colour given).
- `SoundPickerStrings` has the words of the picker alone. **Breaking**:
  `saveForNotices`, `saved` and `savedHint` are the host's own.

### Added (the sound of notices)

- `SoundPickerStrings` in `ChromeStrings.soundPicker`: optional, so a host
  without a sound picker gives none; `ChromeStringsScope.soundPickerOf` asserts
  them.
- Icon `add`, one stroked path.
- `ChromeCues.raise` takes a `sample`, a file played in place of the slot's, at
  a `volume` of the row's, and a `pattern`, the vibration felt in place of the
  kind's (`ChromeCue.sample`, `ChromeCue.pattern`, `ChromeHapticPattern`). A
  sink that knows neither plays the slot and the kind.

### Added (the full player)

- `FullPlayerTokens` in the theme (`ChromeThemeScope.fullPlayerOf`): the colours
  of the full player's sheet and panel, its line, controls and rows.
- `FullPlayerStrings` in `ChromeStrings.fullPlayer`, optional: a host without a
  full player gives none; `ChromeStringsScope.fullPlayerOf` asserts them.
- Icon `cast`.
- `ChromeMenuStyle.cards` (`ChromeMenuCards`): the groups of a classic popup on
  cards of their own, the screen between them.
- `ChromeMenuPlacement.inset`: how far inside its anchor's edge a menu stands.
- `ChromeMenuSpeedSlider.writesLabel`: false for the speed alone, at the start.

### Added (what plays once)

- `ViewOnceStrings` in `ChromeStrings.viewOnce`: optional, so a host that opens
  no such message gives none; `ChromeStringsScope.viewOnceOf` asserts them.
- Icon `flame`, one stroked path.

### Added (the player bar)

- `PlayerStrings` in `ChromeStrings.player`: optional, so a host without a
  player bar gives none; `ChromeStringsScope.playerOf` asserts them.
- `PlayerControlStrings` in `ChromeStrings.playerControls`, optional too: the
  names of a player's controls and the steps of its speed menu
  (`ChromeStringsScope.playerControlsOf`).
- `PlayerBarTokens` in the theme (`ChromeThemeScope.playerBarOf`).
- Icons `skipPrevious`, `skipNext`, `repeat`, `repeatOne`, `shuffle`,
  `reversed`, `volumeLow` and `volumeHigh`, each one stroked path.
- `ChromeMenuSpeedRange`: a `ChromeMenuSpeedSlider` over other speeds and
  stops than 0.2 to 3.
- `ChromeTooltipArrow.pointsUp`: a hint under its control.
- `ChromeMenuHandle.bounds`: where an open menu is.

### Added (the chat's moments)

- `ChromeMoment.noticeArrived` and `ChromeSoundSlot.notice`: a notice shown
  inside the app, with a row on every platform. On iOS a message that arrives
  in the open chat (`messageReceived`) has that sound too: it was silent.
- `ChromeCueGate`: a host's switches in front of its sink, for the sounds and
  for the haptics, by moment.
- `ChromeCues.play` and `raise` take `sound` and `haptic`: false leaves that
  half of the row out.

### Added (voice messages)

- `MediaStrings.voiceKind`, `speedAction` and `unlistened`, each optional:
  what a screen reader hears of a voice message.
- `MediaStrings.transcribeAction`, `closeTranscriptAction`,
  `transcriptEmpty`, `transcriptFailed` and `transcriptTooLong`, each
  optional: the transcribe button for a screen reader, and what stands in
  place of a transcript.
- `MediaStrings.roundKind` and `scanSeconds`, each optional: a round video's
  name, and how far a held side has run it.

### Added (the record control)

- `RecordTokens`: the colours of the record control, in `ChromeThemeData.record`
  and `ChromeThemeScope.recordOf`. The raw `ChromeThemeData` constructor now
  requires them; `fromPalette` derives them.
- `RecordStrings` in `ChromeStrings.record`: optional, so a host that does not
  record gives none; `ChromeStringsScope.recordOf` asserts them.
- `RecordTokens.round` (`RecordRoundTokens`): the colours of a round video's
  picture, its ring, the camera's buttons and the trim line. `RecordStrings`
  has the words of the kind hint, the camera's buttons and the trim line; both
  are required where a host gives its own.
- `RecordTokens.preview` (`RecordPreviewTokens`): the colours of a recorded
  voice message that waits. `RecordStrings` has the words of its buttons, the
  hints beside the lock and the questions; all are required where a host gives
  its own.
- `RecordTokens.pill` and `wave`: the tint and the bars of a recording that
  runs in a bar. `RecordStrings.voiceKind` and `roundKind` name the kinds in
  their menu, `discardVoiceTakeText` and `discardRoundTakeText` ask about a
  take that waits; all are required where a host gives its own.
- The icons `switchCamera`, `flash`, `flashOff` and `viewOnce`.
- `ChromeTooltip.arrow` (`ChromeTooltipArrow`): the box points at a control
  under it.

### Added (the header panel stack)

- `HeaderPanelController`: the rows under a screen's header with no widgets:
  which show, where each is as they come, go and stand in for each other, and
  one `height` for the list's inset. `HeaderPanelStack` draws them on one
  card.
- `HeaderPanelPolicy`: the order, the places several kinds share, the motion
  and the padding, with presets per platform for a chat and a chat list;
  `HeaderPanelMotion`, `HeaderPanelStyle` and the open `HeaderPanelKind`.

### Added (the cue door)

- `ChromeCues`: one door for haptics and short sounds. Code names a
  `ChromeMoment`; the `ChromeCueTable` of the platform gives its haptic and its
  sound; a host replaces rows, the table or the `ChromeCueSink`. The default
  sink plays the system's haptics, as before, and no samples.
- The menu and the peek play through it. `ChromeHaptics` is gone: name a
  moment (`rowHeld`, `swipeArmed`, ...) to `ChromeCues.play`.
- `testing.dart`: `RecordingChromeCueSink` and `ChromeCueSinkContract`.

### Added (the attach overflow menu)

- Stock icon ids `preview`, `openExternal`, `ungroup` and `highQuality` (the
  Lucide glyphs `eye`, `external-link`, `ungroup`, `image-up`); the bundled
  font is subset again with them.
- `AttachStrings.showPreview` (required).
- `ChromeMenuStyle.detailDrop`: how far a row's detail stands below its label.
- `ChromePillButton.scale`: how the button shrinks under a press.

### Added (the failed library read)

- `AttachStrings.libraryFailed` and `libraryRetry` (required): the words and
  the button of a photo library that could not be read.

### Added (media and paging icons)

- Stock icon ids `camera`, `video`, `audio`, `file`, `spoiler`, `next` and
  `previous`, painted by the Lucide glyphs `camera`, `film`, `music`,
  `file`, `sparkles`, `chevron-right` and `chevron-left`. The bundled font
  is subset again with them, the stroke glyphs and font icons regenerated,
  and the licence notice lists the ones from Feather.

### Added (attach file browser)

- `AttachStrings.files` (required): `AttachFilesStrings`, the words of the
  attach sheet's file browser and the units of a file's size. A host's
  `AttachStrings` must now supply them, `pickedElsewhere`,
  `searchFailedTitle` and `searchFailedText` among them.
- `AttachTokens.files` (required): `AttachFilesTokens`, its cards, root discs
  and file badges; `fromPalette` derives them.

### Fixed

- A page that hears its own shortcuts hears them again once a route, box, sheet,
  menu or peek over it closes: `SurfaceKeyboard` lets go of a field or a button
  and leaves a scope its focus (`SurfaceKeyboard.letGo`), a menu gives it back.

### Added (the send box)

- `ChromeIconId.timer` and `hide` (an eye crossed out), with Lucide's glyphs.
- `ChromeIconPainter.draw`: an icon on a canvas, for a painter that has no widget
  to put.
- `ChromeBoxLayer` takes a `transition`, a `barrierCurve` and a
  `reverseTransitionDuration`.
- `AttachStrings.box` (required): `AttachBoxStrings`, the words of the confirm
  box's own controls: one document, rename, a file's caption, the edit hint,
  several files brought to an edit.
- `ChromeGlyphTiming.pictureAction`: an action's glyph over a small picture
  under the pointer.

### Changed (drop cards)

- `AttachStrings.drop` (required): `AttachDropStrings`, the titles and second
  lines of the cards files are dropped on, by what is dragged. It replaces
  `dropAsFiles`, `dropAsMedia` and `dropAdd`.
- `AttachTokens.dropCard`, `dropText`, `dropTextTarget` and `dropShadow`
  (required; `fromPalette` maps them).
- `ChatListTokens.dropTarget`: the row files are dragged over; `pressed` by
  default.

### Added (replacing media)

- `AttachStrings.replacePhoto`, `replaceVideo`, `replaceFile` and `replaceGif`
  (required): the confirm box's titles while it replaces a sent item.

### Fixed (box layer)

- A box of a `ChromeBoxLayer` that makes room for the keyboard itself (the
  pack box) was lifted by it twice. The layer makes the room, and its boxes
  read no keyboard in their `MediaQuery`.

### Added (photo editor)

- `AttachStrings.libraryEdited` (required): what a screen reader adds to an
  edited photo.

### Fixed (a box over a raised keyboard)

- `ChromeBoxLayer` makes room for the keyboard once: its boxes read no keyboard inset. A box with a `ChromeSheetRoot` (the pack box) rose twice as high.

### Fixed (back over a page that steps back by itself)

- `ChromeBackClaim`: the back a chrome menu or a peek takes from the page under it. A page whose own `PopScope` acts asks `ChromeBackClaim.isHeldOn` first; it acted on the same press, and left with the menu still open. A menu or a peek gives the back up as it starts to close.

### Added (reaction chips)

- `ReactionChipTokens`: the colours of the chips under a message, a group of
  the theme (`ChromeThemeScope.reactionChipOf`). A family for phones and one
  for desktops, each by whose message it is and whether the chips are outside
  its bubble; plain and chosen. On a dark palette a chosen chip in the
  user's own bubble is white, its text in the accent.
- `SemanticsStrings.reactionChip` (required): a chip's label, from the emoji
  (null for a custom one), the count and whether it is the user's own.

- `ChromeIconId.expand`: a chevron down, for what opens the rest of a row.
- `ChromeIconId.nextReaction`: an outlined heart, the unread reactions
  control's.
- `ReactionStrings.unread` and `readAll` (required): the control of a chat's
  unread reactions, and its menu's entry.
- `ReactionStrings`, the group `ChromeStrings.reaction` (required): the
  words of who reacted (the count, everyone, the way back, when) and of the
  full picker (its name, the control that opens it, its titles, no results).
- `ChromeCounterMotion.reactionChip`: the count of a reaction chip.
- `ChromeCounterBadge.format`: how a count is written (`1.2K`), and
  `ChromeCounterRoll`'s `change`, the number's change when its texts are not
  plain digits.

### Changed (archive pull)

- `ChatListTokens.fromPalette`: `archivePull` is opaque, the idle icon
  colour at 30 % over the list's colour (the dark palette's idle colour
  is translucent and let the archive row show through the pull).
- `ChatListArchiveStrings.help` (required): `ChatListArchiveHelpStrings`,
  the archive's help sheet. The Russian preset's pull words, hidden and
  pinned notices are now "Тяните для вывода архива",
  "Архив скрыт", "Архив закреплен".

### Added (chat list header)

- `ChatListStrings.header` (required): `ChatListHeaderStrings`, the
  list's title, the search field's hint and the labels of the bar's
  settings and overflow cells. A host's `ChatListStrings` must now supply
  them.
- `ChromeHeaderTiming`: an opaque header bar's cells and search field
  coming and going (350 ms, ease out quint, from a 0.4 scale), the
  shadow under it (350 ms), the selection taking it over (200 ms, ease;
  its cells growing from a tenth of their height) and "Done" (180 ms).
- `ChromeHeaderShadow`: the 3 dp shadow an opaque header casts on the
  content scrolled under it, faded by an opacity.

### Added (chat list folder tabs)

- `ChatListStrings.folders` (required): `ChatListFolderStrings`, the folder
  tabs' words ("All chats" / "All", the tab menu's rows, the delete
  question, "Done", the remove mark's label), an empty folder's, and the
  folder notices ("Add to folder", added to, the limits). A host's
  `ChatListStrings` must now supply them.
- `ChatListTokens.tabActive` (`0xFF298ACF`), `tabInactive` (`0xFF777C7F`)
  and `onTabCounter` (white): the tabs' titles, the indicator's tint and
  the counters. From a palette: the accent, the muted text and on accent.
- `ChromeFilterTabsTiming`: a tab's tap (320 ms, ease out quint), the strip
  showing (350 ms, ease out quint, from a 0.98 scale), keeping the shown
  tab in view (180 ms, 60 past it), the edit mode (180 ms) and its wiggle
  (840 ms a half, 1.4 degrees, a 0.33 drift).

### Added (chat list swipe wiring)

- `ChatListArchiveStrings.swipeToHide` (required): the line under the
  first archive's notice where the archive row hides by its swipe
  ("Hide the archive by swiping left on it."). Code that builds
  `ChatListArchiveStrings` itself passes it.

### Added (chat list archive)

- `ChatListArchiveStrings` (`ChatListStrings.archive`, required): the
  archive row menu's rows, the pull's words and the notices of hiding and
  pinning the archive. Existing `ChatListStrings` constructions add it.
- `ChatListTokens.archiveAvatarHidden`, `archivePull`, `archivePullArmed`.
- `ChromeArchiveTiming`: the pull's arm, arrow, words and leaving, the
  list's settle, the avatar, and `bandBack` (the way back from past the
  row's top).
- `ChromeHaptics.threshold` also plays for the archive pull arming and
  disarming.
### Added (counter roll)

- `ChromeCounterRoll`: a counter's change, headless. Its text is digits,
  an empty string for a dot, or null for none (`textOf`). It splits a
  change into a phase (`ChromeCounterPhase`: rest, appear, disappear,
  replace) and gives a `ChromeCounterFrame` per time: the pill shown or
  not, the text slot's width (lerped in a replace), the scale (overshoot
  in, bump at a replace's middle) and the text layers
  (`ChromeCounterLayer`). Digits that keep their place stay still; the
  changed ones roll by the motion's travel, a rise from below.
- `ChromeCounterMotion`: the roll's timing and rules as a value, with
  three presets. `dialogRow`: in 220 ms with overshoot, out 150 ms,
  replace 430 ms, travel 17, a 1.10 bump, no roll within 100 ms of a
  rebind. `tab`: 250 ms each, travel 15, always up, no bump. `sideControl`:
  travel 13, clipped to the pill, bumps on a rise only, a jump past 99
  shown at once, scales in a count it is built with.
- `ChromeCounterBadge`: the counter pill over the roll. Measuring and
  drawing go through one `TextPainter` pipeline. The box is the end
  count's pill and the drawn pill lerps from its `ChromeCounterAnchor`.
  It stays mounted until its scale out ends. A new `subject` shows its
  count at once, and instant motion speed shows every change at once.
- `ChromeIconId.reaction`: a filled heart, one closed outline
  (`ChromeReactionGlyph`, a mark like the pinned one).
  `ChromeIconId.mention`: Lucide's `at-sign`, added to the bundled
  subset.
- `ChatListTokens.reaction` (#EB5E5E on every palette) and
  `reactionMuted` (the badges' muted fill unless given).
- **BREAKING**: `ChatListStrings.reacted` (the spoken "unread
  reactions"). A host that builds its own strings adds it.

### Added (chat list swipe)

- `ChatListTokens.swipe`, `swipeReveal`, `swipeDelete`, `onSwipe`: the
  fills under a chat list row swiped aside (day `0xFF229AF0`,
  `0xFF9FAAB3`, `0xFFE56555`, white; at night the accent and the
  destructive colour).
- `ChatListSwipeStrings` (`ChatListStrings.swipe`, required): the words
  under a swiped row (archive, unarchive, pin, unpin, read, unread, mute,
  unmute, delete, hide and pin the archive). Hosts building
  `ChatListStrings` add them.
- `ChromeSwipeTiming` (spring back 200 ms, fly out 120 ms, the reveal
  300 ms accelerating, the bounce 170 ms, the corners 150 ms, the
  fly-out's hold), `AccelerateCurve`, and `ChromeHaptics.threshold`.

### Added (notifications)

- `NotificationStrings` (`ChromeStrings.notification`,
  `ChromeStringsScope.notificationOf`): a notice's words when its preview
  is hidden, the reply action, the summary over several chats, a group's
  sender forms, the channel names and the in-app banner's spoken hint;
  English and Russian in the presets. `ChromeStrings` takes a thirteenth
  required group: a host building its own `ChromeStrings` adds
  `notification`.
- `ChromeNoticeBannerTiming`: the in-app notice banner's slide (400 ms,
  ease in and out, both ways) and settle back (300 ms).

### Added (presence)

- `PresenceStrings` (`ChromeStrings.presence`,
  `ChromeStringsScope.presenceOf`): every send action's words alone and
  with the actor's name (`SendActionWords`), two and many typers, online,
  the last seen ladder (at, yesterday at, date at; recently, within a
  week, within a month, a long time ago), member and online counts, the
  spoken "Online", and the "last seen" privacy setting's words. English
  and Russian presets; the snapshot lists them.
- **BREAKING**: `ChromeStrings` takes `presence`; a host that builds its
  own strings adds the group.
- `ChatListTokens.activity` (#298ACF by day, the accent otherwise),
  `onlineDot` (#4BCB1C on every palette) and `onlineRing` (the row's
  background unless given).
- `ChromePresenceTiming` (a status line's swap with its width easing,
  its slide and fade; a row's preview and send action trading places and
  the wait for the message that ended one; the online dot) and
  `ChromeSendActionTiming` (each send action mark's loop).

### Added (boxes with content)

- `ChromeBox`: the box's face (palette surface, 12 round, shadow) for any
  box on a `ChromeBoxLayer`.
- `ChromeAlert.content` (any widget under the message, scrolling when the
  room is short), an optional `confirm` (an alert with one action), and
  `ChromeAlert.open` (an alert box with its own result and an optional
  fixed barrier).
- `ChromeBoxLayer` keeps its box above the keyboard.

### Added (the chat list's marks and hold)

- Stock icon ids `pinned` (a filled, tilted pin: a mark beside small
  text, where an outlined pin reads as thin lines) and `reorder` (two
  bars, a row's drag handle), each one filled path of its own
  (`ChromePinnedGlyph`, `ChromeReorderGlyph`), listed in
  `ChromeIconId.markIds`; they cross-fade into other icons, never morph.
- Stock icon ids `sending` (Lucide `clock`), `sent` (`check`, the
  confirm's glyph), `read` (`check-check`) and `muted` (`volume-x`); the
  font is subset again with them (`tool/lucide`).
- `PeekTiming.rowHold`: 500 ms, a list row's long press.
- `ChatListTokens.selectedCheck` and `onSelectedCheck`, with defaults.
- `ChromeNumberText` (with the headless `ChromeNumberRoll`): a number
  that rolls digit by digit as it changes, matched from the start; a
  digit that stays keeps still, a number that grows rolls down by its
  line's height and one that shrinks rolls up, over 150 ms accelerating
  then decelerating ("#N": the other way, by 4, over 180 ms). One text
  pipeline measures and draws every digit. Beside `ChromeRollingText`,
  whose rules (parts by word or letter, from the end, always downward)
  are another reference's.

### Changed (rolling text)

- `ChromeRollingSplit` is now a set of rules rather than an enum: words or
  characters, places kept (from the end), by letter, common start and end,
  or the whole text. A run of changed units rolls as one part, so
  "5 messages" to "4 messages" rolls "4 " alone and "1 message" to
  "2 messages" rolls the whole text. Presets: `plain` (the new default of
  `ChromeRollingText`), `characters` (places from the end), `words`.
  Existing `ChromeRollingSplit.words` / `.characters` call sites compile
  unchanged; one that relied on the old default now gets `plain`.
- A part that goes stays where it was and a part that comes sits at its
  final place; only kept parts slide. Words keep their trailing space in
  their width instead of a gap.
- `ChromeRollingMotion` gains `wave` (parts start one after another from
  the leading edge; `quick` rolls in a one-font-size wave) and `scale`.
- `ChromeRollingLine.paint` takes bounds, the roll's linear progress, the
  motion, a `ChromeRollingAlign` (natural, left, right, center), the way
  the parts travel and an optional fade edge, replacing the origin,
  `distance` and `alignEnd`. A text with a Hebrew or Arabic letter places
  its parts from the right. Its `direction` argument is gone; `maxWidth`
  cuts a part with an ellipsis.
- `ChromeTextRoll`: `progress` (linear) beside `value` (eased), `moveDown`,
  `go(animated:, moveDown:)`, and `restart` (a new text ends the playing
  roll instead of waiting); asking for the text the roll goes to keeps a
  waiting text.
- `ChromeRollingText`: `align`, `animate`, `restart`, `layoutWidth` and
  `fadeOverflow` / `fadeInset` (cut at the room's end with a 16 px fade)
  replace `alignEnd`.

### Fixed (the alert's actions)

- `ChromeAlert`'s two actions stay in one row unless their words do not
  fit it (`ChromeAlert.stacksActions`: the words, 12 either side of each
  and 8 between, wider than the row). Before, each action's box centred
  its words and grew to the row's width under an overflow bar, so any pair
  stacked: a delete question showed "Delete chat" over "Cancel" on every
  phone. Stacked actions now take the alert's width, words centred, the
  confirming one on top, 6 apart. New constants: `actionHeight`,
  `actionMinWidth`, `actionPadding`, `actionGap`, `stackedGap`.

### Changed (the card peek, after a device pass)

- A card peek's content takes no tap and no long press: the card joins
  the gesture arena for every press on it and takes a tap as it lifts
  (which expands a chat preview) and a press held still for
  `PeekTiming.cardContentHold` (400 ms), so a link, a message or a long
  press under the card never fires; a scroll still reaches the content.
  `PeekKeepsTap` controls keep their presses as before; the new
  `PeekExpandsOnLift` makes a part's press expand the card as it lifts,
  however long it was held or far it moved (a previewed chat's header).
  A passive card's content takes no press. `PeekTapClaims.claimOf` /
  `claimExpand` and `PeekPressClaim` carry the two kinds of claim.
- The card's close no longer slides: the card's rise (40) and the menu's
  drop (70, 0.95) play on the open only; going, both stay in place and
  only fade and shrink to 0.9 with the container.
- `ChromeScrimPreset` takes `dimFadeOut` and `stillFadeOut` (each the fade
  in's spec unless set; a fade out's curve is read on the clock running
  back). `peekCard` now fades its still 190 ms in / 150 ms out (linear)
  and its dim on the card's eased value: in on the overshoot (held at full
  past 1), out over 150 ms ease-out-quint. It was 190 ms linear both ways.
- `ClassicMenuLook.shadows` (and `shadowsOf`): a look's own card shadow.
  `PeekCardFrame.defaultMenuLook` uses `PeekCardFrame.menuShadow`, the
  popup nine-patch's faint shadow (a 13 % hairline over a 3 / 5 deep tail),
  in place of the soft 12-blur shadow that read as a halo on a dark scrim.
- `ChromeHaptics.longPress()`: one long-press feedback (vibrate on
  Android, a medium impact on iOS) for the chrome menus, the peek's open
  and the chat list's selection.

### Changed (pull-to-close is the sheet's default)

- `ChromeSheetRoute` / `ChromeSheetRoute.show` close on a pull down by
  default: `drag` defaults to `ChromeSheetDragSpec.standard` (0.8 cm at
  160 dpi, about 50 px; a downward flick of 3500 physical px/s; spring back
  in 250 ms times the pull's share) and is no longer nullable. A sheet that
  must not close by a pull, or that moves itself, passes
  `draggable: false`. Before, a sheet without a `drag` argument never
  moved, and every new sheet forgot it. Existing code that passed no `drag`
  now gets a `ChromeSheetDrag` above its content; code that passed
  `drag: null` passes `draggable: false` instead.
- `ChromeSheetPull.release`: an upward flick as fast as the dismiss
  velocity springs the sheet back however far it was pulled.

### Added

- `ChromeSheet` (and `ChromeSheet.builder`): the standard bottom sheet
  surface. Optional `ChromeSheetGrabHandle` and header in the drag band, a
  body scrolled with the pull physics, a gap under the status bar, the
  bottom safe area cleared; a site that uses it closes on a pull from its
  body or header with no code of its own.
- `ChromeSheetContentPull` (physics for a sheet's own scrollable: past its
  top a drag pulls the sheet, a push back up gives the pull back first) and
  `ChromeSheetDragArea` (a header band that pulls the sheet).
- `ChromeSheetTiming.springBack`: the standard spring back (250 ms).

### Added (chat preview from the list)

- `PeekKeepsTap`: a control in a peek's content claims its presses, and
  the card frame counts no tap toward expanding for them (a chat card's
  page-down scrolls the chat; before, its press also opened the chat
  fully). `PeekKeepsTap.scope` / `PeekTapClaims` for a site's own frame.
- Chrome icons `unpin`, `mute`, `unmute`, `archive`, `unarchive`,
  `markRead`, `markUnread`, `saved` (Lucide `pin-off`, `bell-off`, `bell`,
  `archive`, `archive-restore`, `message-square-check`,
  `message-square-dot`, `bookmark`, vendored and subset from the pinned
  release). The glyph generator breaks a long name as `dart format` does.
- `ChatListTokens.savedAvatarTop` / `savedAvatarBottom`: the saved chat's
  avatar gradient (light blue to blue by default, on every palette).
- `ChatListActionStrings.pinned` / `unpinned`: the notices after pinning
  or unpinning chats (English and Russian presets).

### Fixed

- A peek that ended at once (an expand, a cancel) left its
  `PeekController.isOpen` true, so a host's back thought a peek was up.

### Added (chat list commands)

- `ChromeAlert` takes optional slots, its API otherwise unchanged:
  `leading` (a 30 square before the title, the title 13 after it, as an
  alert about one chat or user), `messageSpan` (the message as rich text, a
  name bold) and `check` (`ChromeAlertCheck`: a 48-tall check row under the
  message, an 18 rounded square 25 from the start, the label at 16; a tap
  on the row toggles it). `ChromeAlert.showChecked` shows one with a check
  row and answers `ChromeAlertAnswer` (`confirmed`, `checked`), once for a
  burst of taps. Existing `ChromeAlert.show` calls behave as before.
- `ChromeAlert`'s two actions stack at the end, the confirming one on top,
  when they do not fit one row (long words, large text) instead of
  overflowing.
- `ChatListStrings.actions` (`ChatListActionStrings`): the chat list's
  actions on whole chats (mark read / unread, pin, mute, archive, delete),
  the delete's question per kind of chat (title, question with the name
  between `**`, "also delete for", the button), the notices after (deleted,
  left, muted, archived, the pin limit, Undo) and the mute durations; the
  presets carry English and Russian. `ChatListStrings` now requires
  `actions`: a host that builds its own strings adds the group.

### Added (peek)

- The **peek** (ADR 056): a press held on a source shows it large over the
  window, perhaps with a menu, until it closes, a row is chosen or it
  expands. `PeekPolicy` is the pure gesture table (`step` from a sealed
  `PeekPhase` and `PeekTrigger` to the next phase and a `PeekEffect`) with
  presets for a chat preview (with its menu, and passive), stickers, custom
  emoji, GIFs and a mouse. `PeekSession.show` runs it in the root overlay
  under the opener's scopes and a text root, over a scrim, with its guards:
  input and back refused while a card opens, one card at a time (a burst
  opens one), a rotation closes it, a closing peek takes nothing. It closes
  the keyboard (unless it stands over a keyboard-replacing panel) and gives
  none back. `PeekController` is the host's handle (`isOpen`, `dismiss`,
  `blursBackground`).
- `PeekCardFrame` and `PeekCardLayout`: the card peek's look and geometry;
  `PeekMotion` (card, content, mouse, the pull's settle) and `PeekTiming`.
- `ChromeScrimPreset.peekCard` and `ChromeScrimStill.washOpacity`: a still
  can be washed with the window's background, fading with it.
- `ChromeMenuBody` / `ChromeMenuBodyController`: a chrome menu's rows, pages
  and gesture embedded in a caller's own overlay. The overlay menu and the
  body share their rows; `ChromeMenu.show` behaves as before.
- `ChromeOverlayScopes` (moved from `panel_pages`, where it was private):
  what an overlay surface takes from the page that opened it.

- `ChatListStrings` names what a preview shows in place of words: `photo`,
  `video`, `gif`, `sticker`, `file`, `voice`, `roundVideo`, `location`,
  `contact`, `album`, `photos(count)`, `media(count)`; the presets carry
  English and Russian. A host's own `ChatListStrings` must supply them.
- `ChatListTokens.mediaText`: the colour of a preview's media name and of a
  service line.

### Added (chat list)

- `ChatListTokens`: the chat list's colours (title, preview, sender
  prefix, draft, dates, badges, marks, separator, the avatar placeholder
  gradients), a token group of `ChromeThemeData` and `ChromeThemeScope`
  (`chatListOf`, `ChromeThemeAspect.chatList`), the Android day colours
  on the light palette and derived from the roles on the others.
- `ChatListStrings`: the chat list's words (Draft, You, the archive's
  title, a failed page and its retry, the date forms, what assistive
  technology reads of a row), a group of `ChromeStrings`
  (`ChromeStringsScope.chatListOf`), with English and Russian presets.
  `ChromeStrings` now requires `chatList`: a host that builds its own
  strings adds the group.

### Changed (held press on a menu)

- A chrome menu opened by a held press no longer stays open on every look
  when the press lifts past the rows: the glass look pins it (stays open for
  taps), the classic look closes it.
  `ChromeMenuLook.pinsOnLift` gives the look's rule (`GlassMenuLook` true,
  `ClassicMenuLook` false, both constructor fields); `ChromeMenu.show` and
  `ChromeMenuAnchor` take `pinsOnLift` to override it per site. The rule
  rides the gesture table: `ChromeMenuEvent.open(pinsOnLift:)` and
  `ChromeMenuPhase.open(pinsOnLift:)`, and a held lift with no row marked on
  a menu that does not pin steps to `closing` with `close`. A host that
  relied on a classic menu staying up after such a lift passes
  `pinsOnLift: true`. **Breaking** for a host's own `ChromeMenuLook`: it
  implements `pinsOnLift`.

### Added (header glass, message action icons)

- `GlassMaterial.header`, `GlassColorRole.header` and
  `GlassMaterialTokens.header`: the glass of a page header's pills and of
  the menu that grows out of them. It tints the surface as a floating
  button does, at the same opacity over the same frost, but casts a
  0x20 shadow 1 dp wide a third of a dp down (a button's is 0x40, 11/3 dp
  wide, two thirds down) under 0.55 dp edges, the dark top edge at 0x20,
  so the content behind reads through the pill instead of under a halo.
  `GlassMaterialTokens` takes `header` as a required field: a host that
  builds the group by hand passes it (`fromPalette` does).
- Stock icon ids for message actions, each a Lucide glyph in the bundled
  font (now 45 icons, still subset and regenerated by the tool scripts):
  `copy`, `link`, `code`, `favourite`, `unfavourite`, `pin`, `retry`,
  `select`, `selectUpTo`, `deselect`, `selectText`, `log`, `saveImage`,
  `saveAs`, `folder` and `image`.

### Fixed (search glyph)

- `ChromeSearchGlyph` no longer pops a ring or leaves a dot. Its lens shrank
  as a closed ring and vanished at a 1.8 radius (a ring nearly 5 wide gone
  in a frame), and leaving busy after the arc's tail had passed the right
  once capped the arc behind itself, so it vanished and left blank frames
  before the next shape. Now the lens unwinds into the shaft's start, where
  the chevron's point sits, the chevron folds into it, the arc shrinks into
  the right on the shaft (it turns with the handle) and the shapes grow out
  of it; into busy they shrink into the arc's start. `minStroke` is gone.
- `ChromeMorphGlyph.isDot`: a stroke shorter than half its width is not
  drawn by any family (it would draw as a dot of its caps); the last frames
  of an eased morph no longer keep one in view.

### Changed (menu padding per look, rolling text, play and pause)

- The room above a menu's first row and below its last is the look's: none
  on the classic popup (`ChromeMenuStyle.standard`, the rows start at the
  card's edge), 5 on the glass menu (`ChromeMenuStyle.glass`, the
  `GlassMenuLook` default). Before, every look had 5. A classic popup is 10
  shorter; a site that wants room says so with `copyWith(verticalPadding:)`.
- `ChromeMenuEntry.action(accented:)`: a toggle row that is on, its label
  and icon in the accent colour (a video's loop).
- `ChromeRollingText`, `ChromeTextRoll`, `ChromeRollingLine`,
  `ChromeRollingMotion`, `ChromeRollingSplit`: a line whose changed parts
  roll as it changes (a part that goes drops and fades, a new one drops in),
  split by characters or words and matched from the end, a change during a
  roll waiting for it. Moved here from the example app, where the selection
  count and the search line rolled by words.
- `ChromeMenuSpeedSlider`: the speed's words roll as the speed changes
  (165 ms, character by character from the end).
- `ChromePlayPauseGlyph` (`ChromePlayPauseGlyphState.play` / `.pause`): the
  play triangle that leans back, then turns a quarter as its halves flatten
  into the pause bars, and back. `ChromeGlyphTiming.playPause` (300 ms) and
  `.playPauseQuick` (200 ms, a media viewer's play button).

### Added (menus over another theme, row details)

- `ChromeMenuHandle.replaceEntries`: an open menu takes new first rows
  as the host's change under it (an action taken away) and fits itself
  around them; a finger's mark on the first page is dropped, a page open
  over them stays, and a closing menu keeps what it shows.
- `ClassicMenuLook.palette` (and `ChromeMenuLook.classic(palette:)`): a
  popup's own palette for its card, rows and custom rows, such as a dark
  popup over a dark viewer in a light app. Without it the popup takes the
  theme's palette, as before.
- `ChromeMenuEntry.action(detail:)`: smaller, fainter words after a row's
  label (an album's count after its name), at
  `ChromeMenuStyle.detailFontSize` (13) and `detailGap` (8) from the label,
  in the label's colour at 40%. The menu measures them in its width, and the
  row's semantics label reads "label, detail".

### Added (morph glyphs)

- **Morph glyphs**: stroke glyphs with a closed set of states that morph
  between them. `ChromeMorphGlyph` is the family (its strokes in every
  pose, all of one shape); `ChromeBackGlyph`, `ChromeMenuGlyph`,
  `ChromeSearchGlyph`, `ChromeCloseGlyph` and `ChromeChevronGlyph` are the
  families shipped, each a const value whose fields are its look and
  motion (defaults in `ChromeGlyphTiming`).
- `ChromeMorphGlyphController`: the headless state machine. A request
  waits for a family's delay (busy on the search glyph) or for a spinner to
  come round (leaving busy); a request mid-morph moves on from the frame on
  screen instead of snapping; an instant speed lands every change at once
  and stills the spinner.
- `AnimatedChromeGlyph<S>`: the widget over the controller. Its ticker runs
  only while something moves and the glyph is visible (a disabled
  `TickerMode` mutes it), and frames repaint without a rebuild.
  `ChromeMorphGlyphPainter` paints a pose a host drives itself.

### Changed (morph glyphs)

- `ChromeStrokeGlyph.polylines`: a stroke whose last point is its first
  (a ring) is closed, so its ends join. Before, its two round caps
  overlapped there and antialiased into a bump; an open stroke draws as
  before.

### Changed (Lucide icon font)

- The stock chrome icons are glyphs of the Lucide 1.88.0 icon font, which
  the package now bundles (`fonts/lucide.ttf`, about 10 KB: the release's
  font subset to the stock icons, its side bearings and line gap set to
  what the outlines are; glyphs sit centred either way), where they were
  Lucide stroke
  glyphs. They look the same. `AnimatedChromeIcon` morphs one stock icon
  into another through morphnext again, as it did with the Material glyphs:
  a contour without a partner shrinks to a point within the morph. The
  stroke morph left the old icon's marks (a keyboard's keys) as dots inside
  the new icon until the morph's last frame. The fallback for an
  unregistered id is the font's circle. Code that looked for a
  `CustomPaint` under a stock `ChromeIcon` finds an `Icon` again; a golden
  that shows a stock icon changes.
- `ChromeStrokeGlyph.lerp`: a contour without a partner in the other glyph
  collapses onto the nearest point of the other glyph's strokes (or grows
  out of it), not into its own centre. A stroke collapsed to a point is
  still a dot as wide as the stroke, so a contour collapsing into its own
  centre stayed on screen as a dot until the morph ended; under the other
  glyph's stroke the dot is covered. Host stroke icons and the hand-drawn
  glyphs morph without leftovers.

### Changed (the chrome menu family)

- **Breaking:** the glass menu is now the glass look of one menu family,
  the **chrome menu**. `GlassMenuAnchor`, `GlassMenuTrigger`,
  `GlassMenuEntry` (`GlassMenuAction`, `GlassMenuGap`, `GlassMenuCustom`),
  `GlassMenuStyle`, `GlassMenuPlacement` and `GlassMenuRow` are gone: use
  `ChromeMenuAnchor(look: GlassMenuLook(content: ...))`,
  `ChromeMenuTrigger`, `ChromeMenuEntry`, `ChromeMenuStyle`,
  `GlassMenuLook.hangFrom` / `standOn` and `ChromeMenuRow.keyOf`. The glass
  menu's motion, gesture and guards are unchanged; `GlassMenuMotion.hold`
  and `doubleTapWindow` moved to `ChromeMenuTiming`.
- Added the classic popup look (`ClassicMenuLook`, `ClassicMenuMotion`): a
  raised card over or above its control, opening by the platform's appear
  motion (the unfold on Android and iOS alike, the grow on a desktop, or a
  site's own).
- Added the headless parts, each usable alone: `ChromeMenuGesture` (the
  gesture and dismissal table), `ChromeMenuFit` / `ChromeMenuPlacement`
  (the anchored fit), `ChromeMenu.show` / `ChromeMenuHandle` (a menu at a
  rectangle) and `ChromeMenuLook` for a host's own look.
- Added rows: pages with a back row (`ChromeMenuEntry.page`), subheaders,
  check marks, host rows that can close the menu, and the speed slider
  (`ChromeMenuSpeedSlider`).

### Changed (Lucide icons)

- The stock chrome icons are [Lucide](https://lucide.dev) 1.88.0 icons
  (ISC licence, shipped in `lib/src/icons/lucide/LICENSE.md`) drawn as
  stroke glyphs, where they were Material icon font glyphs. Every stock id
  keeps its meaning; the glyphs change (the full mapping is in
  `ChromeIconRegistry.stock`). The fallback for an unregistered id is a
  stroked circle. A host registration of any id still wins, so a host that
  wants the Material look back registers `ChromeIconPainter.font` for the
  ids it shows. Code that looked for an `Icon` under a stock `ChromeIcon`
  finds a `CustomPaint` now.
- `AnimatedChromeIcon` morphs between two stroke glyphs (the stock emoji and
  keyboard toggle among them) over the `iconMorph` role, interruptibly. A
  font to font change still morphs through morphnext; a stroke to font
  change cross-fades.
- `ChromeCrossPainter` draws through `ChromeStrokeGlyph`; it looks the same.

### Added (Lucide icons)

- `ChromeStrokeGlyph` (`pathData`, `polylines`, `paint`, `lerp`,
  `strokePaint`): a glyph of strokes stroked as one path with round joins
  and caps, its weight scaling with its size, and a morph between two
  glyphs. A glyph whose strokes meet at a corner as separate `drawLine`
  segments shows a bump there (the caps stick out past where a join would
  be, and the edges are antialiased twice); a polyline through the corner
  in one path does not.
- `ChromeIconPainter.stroke(glyph, weight:, turn:, scale:)`: a stroke glyph
  as a chrome icon.
- Stock ids `play` and `pause`.
- `tool/generate_lucide_glyphs.dart` with the vendored Lucide SVGs it reads.
- `StrokeGlyphPixels` in `testing.dart`: the coverage of a glyph and the
  pixels it covers past its ideal shape.

### Added (viewer icons)

- Stock chrome icon ids `back`, `more`, `forward`, `share`, `save` and
  `settings`, each a font glyph in `ChromeIconRegistry.stock`. An id with
  one of these names that drew the fallback circle before (a composer
  header's default `forward`) now draws its glyph; a host registration of
  the id still wins.

### Added (glass menu)

- The **glass menu** (`GlassMenuAnchor`, `GlassMenuTrigger`,
  `GlassMenuEntry`, `GlassMenuStyle`, `GlassMenuPlacement`, `GlassMenuRow`,
  `GlassMenuMotion`): the menu of a control on glass, grown out of the
  control as one shape and poured back into it. It opens on a tap or on a
  press held on the control, which then slides over the rows; the lift
  chooses the row it marked, and past the rows the menu stays open. It
  claims its page's back, closes on Escape and on a press outside (which it
  swallows), runs one row per open and opens one menu for a burst of taps.
  Rows are actions (icon, label, destructive, enabled), gaps and the host's
  own; the geometry and the glasses are a `GlassMenuStyle`. Nothing existing
  changes.

### Added (connection strings)

- `ConnectionStrings` (`ChromeStrings.connection`,
  `ChromeStringsScope.connectionOf`): "Waiting for network…",
  "Connecting…" and "Updating…", the lines a header shows while the app is
  not online; English and Russian in the presets. `ChromeStrings` takes the
  group as a required argument: a host that builds its own strings adds it.

### Added (listenable bridge)

- `ListenableBridge` and `ValueListenableBridge<T>`: a pure-Dart
  `package:listen` signal seen as Flutter foundation's `Listenable` /
  `ValueListenable`, for a Flutter package that consumes a pure-Dart seam's
  signal where a builder, `Listenable.merge` or its own API takes a
  foundation one. They forward listeners to the source (its contract holds
  unchanged), `value` reads through, and two bridges of one source are equal,
  so one built afresh in `build` does not make a builder resubscribe. They
  replace the example's own `ListenableBridge` and attach_sheet's internal
  `SelectionListenable`. The package now declares `listen` (an external
  package; it still depends on no workspace package).

### Added (a host layer over every surface)

- `ChromeSurfaceLayer`, `ChromeSurface`, `ChromeSurfaceRoot` and `ChromeSurfaceBar`: a host lays its own layer (a feedback host) over every route's page, once per route. A surface reports its bottom bar into it, so a notice over the surface stands above the bar.
- `ChromeTextRoot` and the `ChromeBoxLayer` page are surface roots. Without a `ChromeSurfaceLayer` above them nothing changes.
- `ChromeSurfaceRoot.overlay`: an overlay entry that covers the screen (a scrim, a modal box) is a surface of its own, with no route. `ChromeSurface.route` is null for it, and `ChromeSurface.closing` turns true as it starts its leave, so a layer leaves then. `ChromeSurface.route` is nullable now: code that read it unconditionally checks it.

### Added (keyboard across surfaces)

- `SurfaceKeyboard`, `SurfaceKeyboardHold` and `SurfaceKeyboardObserver`: a
  surface opened over a focused text field closes its keyboard, and closing
  the surface gives nothing back. Before, the route under a surface gave its
  field focus back on pop, and the keyboard rose though the user had not
  asked for it. A host puts the observer on its navigator; a route with its
  own keyboard rule is named to it (`keepsKeyboard`); a panel standing in
  the keyboard's place keeps the field's focus with `holdFocus`.

### Changed (keyboard across surfaces)

- `ChromeSheetRoute.show` and `ChromeBoxLayer.open` close a raised keyboard
  before their push (`SurfaceKeyboard.closeForOpen`). A host field that kept
  focus under such a sheet or box now lets go of it; a flow that goes back
  to typing asks for focus after the close.

### Fixed (sheet spring back)

- A bottom sheet a short pull left low springs back from where the finger
  left it. Before, `ChromeSheetDrag` jumped to one pixel below its rest on
  release and moved only that pixel, so the return read as a snap.
- `ChromeSheetDragSpec.springBackCurve` (default `Curves.ease`, the curve a
  picker sheet returns to its rest on) replaces the fixed ease out.

### Moved (overlay back listener)

- `OverlayBackButtonListener` comes from here, not from `chat_composer`: a
  root overlay has no `Router`, and the scrim handles back through it.

### Added (draft options semantics, breaking)

- `DraftOptionsStrings.dismiss` (the spoken label of the area outside the
  draft options overlay's content), `.loadingPreview` and `.previewLoaded`
  (its polite announcements of the link's page). Required: a host that
  builds `DraftOptionsStrings` adds them.

### Added (card overlay timing)

- `ChromeCardOverlayTiming` (`motion`, 250 ms on the list cubic;
  `offsetsDelay` 50 ms): a full-window card overlay's open, close and
  change, each on the list's own motion.

### Added (source spring timing)

- `ChromeSourceSpringTiming`: the content fades of a surface growing out of
  its source on the context menu's spring (`AppearMotion$Spring`): in over
  0.15 s, out over 0.16 s, and its resize over 0.5 s.

### Added (draft options buttons, breaking)

- `DraftOptionsStrings.save` and `.cancel`: the desktop box's buttons.
  Required: a host that builds `DraftOptionsStrings` adds them.

### Added (anchored menu timing)

- `ChromeAnchoredMenuTiming` (`hoverOpen` 200 ms, `leaveGrace` 200 ms,
  `reveal` 0.2 s on the standard easing): a menu anchored at a control and
  opened by hovering it.

### Added (keyboard timing)

- `ChromeKeyboardTiming` (`heldReopen` 50 ms, `holdRelease` 15 ms): when a
  keyboard held down under a surface comes back as the surface closes.

### Added (link page rows, breaking)

- `DraftOptionsStrings` gains the link page's row labels (`moveUp`,
  `moveDown`, `enlargePhoto`, `shrinkPhoto`, `enlargeVideo`, `shrinkVideo`,
  `applyChanges`, `doNotPreview`, `removePreview`) and `chooseLinkHint`.
  Required: a host that builds `DraftOptionsStrings` adds them.

- Stock icons `moveUp`, `moveDown`, `enlarge`, `shrink`, `delete`.
- `ChromeMenuRowTiming`: a toggle row's label cross-fade (300 ms ease out
  quint) and the instant change.

### Added (draft options strings, breaking)

- `ComposerStrings.draftOptions`, a `DraftOptionsStrings` (`linkTitle`,
  `linkSubtitle`) for the draft options overlay's page titles. Required: a
  host that builds `ComposerStrings` adds it.

### Added (chrome scrim)

- `ChromeScrim` and `ChromeScrimController`: the backdrop of a surface over
  the whole window, a still captured before the surface paints under a dim,
  on separate clocks; closes on a press outside (`ChromeScrimCloseOn`), back
  and Escape where the preset says (`closesOnBack`, off for `ios` and
  `ipad`; `closesOnEscape`); `cancel` removes it at once; it disposes its
  still itself. Owners are told its phases (`ChromeScrimPhase`, each with
  its `level` and its event `fields`; a failed capture with its
  `stackTrace`) and report them; the package emits nothing.
- `ChromeScrimPreset` (`android`, `ios`, `ipad`, `desktop`, `web`,
  `contentPreview`), `ChromeScrimStill` (with `androidGlassSource`, declared
  for glass on a scrim) and `ChromeScrimTone`; the presets' fades in
  `ScrimMotion`.
- `BackdropSnapshot.width` and `height`: the still's size, known at capture.

### Added (scrim glass source)

- A scrim whose preset names a `glassSource` (the `android` preset) makes a
  second, toned still with its first one and feeds it to a
  `GlassSourceScope` around the surface: a glass on the scrim frosts the
  window as it was before the dim, not the dimmed scene. It is disposed with
  the scrim's still; `ChromeScrimController.glassSource` exposes it, and the
  owner is told `ChromeScrimPhase.stillReady(glassSource: true)` (or
  `captureFailed(…, glassSource: true)`).
- `ChromeScrimTone.saturationScale`: a saturation given as a scale (1 leaves
  the colour) mapped onto `BackdropSnapshot.toneMatrix`; the Android glass
  source uses it (2 dark, 3 light).
- `GlassMaterial.scrimMenu` and `GlassMaterialColors.scrimMenu(palette)`: a
  menu on such a scrim, with a 4 dp shadow (0x26 black in a light theme) and
  the backdrop's saturation left to the glass source's tone.

### Added (width and input classes)

- `ChromeWidthClass` (`compact` ≤ 600, `medium` 601-925, `expanded`
  > 925) with `fromSize` and a live `of(context)` from the `MediaQuery`
  size; `ChromeWidthClassScope.landscapePhoneIsCompact` makes a window
  ≤ 950 wide and ≤ 450 high `compact` (off by default).
- `ChromeInputClass` (`touch`, `mouse`) with `forPlatform`,
  `fromPointerKind` and `of(context)`; `ChromeInputClassScope` makes the
  class follow the pointer kind of the last pointer event. Without a scope
  the class is the platform's, fixed for the run.

### Added (media strings)

- **Breaking:** `ChromeStrings` requires `media` (`MediaStrings`): the
  words of a message's media, what a screen reader hears for an item and a
  link preview card, and a file row's size, info and link lines.
  `ChromeStringsScope.mediaOf`; English and Russian in the presets. A host
  building its own `ChromeStrings` adds the group.

### Added

- `ChromeTapTiming.repeatGuard` (400 ms): the window in which a control
  that opens or removes something ignores a repeat tap.

### Added (press scale)

- `ChromeInk.scale` with `ChromeInkBounce` (a fixed factor, an overshoot on
  release; presets `card` 0.99 and `button` 0.98) and `ChromeInkInset` (to
  `(w - inset) / w` of the laid-out width; presets `card` and `button`). The
  scale follows the feedback's press, slop and cancel and is removed by an
  instant motion speed. Null by default: existing users are unchanged.
- `ChromeInk.yieldsTap`: the target shows its press but leaves the gesture
  arena on the pointer's up, so a recognizer above it (a chat list that
  arbitrates taps on its rows) takes the tap; `onTap` is then null (a
  yielding target with a tap callback asserts). `ChromeInk.pressableAt`:
  where a press may start, for a target
  whose links or buttons press on their own. Both off by default.

### Added (tooltip)

- `ChromeTooltip` and `ChromeTooltipMetrics` (`pointer`, `hint`): the
  chrome's one tooltip box, in the panel tokens' tooltip colours, with its
  own text root and an optional live region. The panel's tab hint and the
  catalogue's pointer tooltip draw it instead of their own boxes.

### Added (panel page availability, breaking)

- `PanelStrings.unavailableTab` (required): the spoken name of a type tab
  whose page is not available, from the tab's own label. In the English and
  Russian presets and the snapshot.
- `ChromeHintTiming.tabHint`: how long a hint at such a tab stays up
  (3.5 s), longer than a control's.

### Added (slow mode, breaking)

- `ComposerStrings.slowModeStarted` and `slowModeEnded` (required): what
  assistive technology announces when slow mode's countdown starts and
  ends. `ComposerStrings.slowModeCountdown` formats the wait, `m:ss` by
  default (`ComposerStrings.minutesSeconds`). In the English and Russian
  presets and the snapshot.
- `ChromeCountdownTiming`: how often a countdown redraws in a control, in a
  polled control and in a placeholder.

### Added (denied forms, breaking)

- `ComposerStrings.unavailableAction` (required): the label of an action
  the chat does not allow, from the action's own label. In the English and
  Russian presets and the snapshot.
- `ChromeIconId.lock` (a stock icon) and `ChromeHintTiming.controlHint`,
  how long a hint at a control stays up.

### Added (the selection header, breaking)

- `AttachStrings.selectedPhotos`, `selectedVideos` and `selectedMedia`
  (required plurals) for the Gallery's selection header,
  `selectionPreviewTitle` for its title over the selected-items preview,
  and `closeSheet` for the pinned bar's close button. They are in the
  English and Russian presets and the snapshot.

### Added (the capture flow, breaking)

- `AttachStrings.capturedPhotos`, `capturedVideos` and `capturedMedia`
  (required plurals) for the shots counter, and `captionAddPhoto` (required)
  for the camera viewer's add-photo button, in the English and Russian
  presets and the snapshot.
- `ChromeIconId.addPhoto`, painted by the stock registry.

### Added (capture modes, breaking)

- `AttachStrings.captureVideoMode` and `capturePhotoMode` (required): the
  capture surface's mode names, in the English and Russian presets.

### Added (capture refusals, breaking)

- `AttachStrings.captureVideoNotAllowed` and `captureMicrophoneDenied`
  (required): the notices for a hold on the capture surface where videos
  may not be sent, and for a refused microphone, with where to allow it.
  The English and Russian presets carry them.

### Fixed (glass inside its source)

- A glass inside the `GlassSource` of its own scope no longer samples it.
  Its capture held the glass, whose compositing captured again, without
  end (a stack overflow each frame, the UI frozen). `GlassSourceLink.of`
  is null there: such a glass samples a `GlassSourceScope` nested inside
  the source, or filters the scene. A sampler composited while a capture
  renders gets no capture. `GlassSource` is a `StatelessWidget` now (its
  render object is still `RenderGlassSource`).

### Fixed (glass fade)

- A glass that fades in no longer shows its bare tint first. An `Opacity`
  above a scene-filtered glass gave the filter the opacity layer's empty
  content in place of the scene until the fade ended. `GlassSurface.opacity`
  fades the backdrop (inside the filter), the tint, the edges, the shadow
  and the child with no layer over the filter; at 0 no backdrop is read.
  The surface's own fade is a private render object, not an `Opacity`, so
  a host's fade around a glass (a popup's appear) stays the one `Opacity`
  above its content.

### Added (tab bar glass and colours, breaking)

- `GlassColorRole.tabs` and `GlassMaterial.tabs`: a tab bar floating over
  content (a 28 stadium, 0.4 edges, a 8/3 shadow 0.85 down). Its colours
  are `GlassMaterialTokens.tabs` (required): the surface tint, faint dark
  edges under a 0x20 shadow in light, faint white edges under a 0x04 white
  glow in dark.
- `AttachTokens` gains the tab bar's colours (required): `tabSelected`,
  `tabSelectedLabel` (the accent), `tabUnselected` (the text colour),
  `tabIndicator` (the accent at 9 %) and `tabPressed` (the text colour at
  0x0F).

### Changed (glass materials, breaking)

- `GlassMaterial` is an immutable value (`colorRole`, `cornerRadius`,
  `strokeWidth`, `shadowBlur`, `shadowOffset`, `refracts`, `blurRadius`)
  with `copyWith`, `==` and `lerp`, not an enum. Presets by role:
  `island`, `button`, `bar`, `menu`, `panel`, `bubble`. Before / after:
  `composerIsland` → `island`, `panelButton` → `button`, `topPanel` → `bar`,
  `messageMenu` → `menu`; the geometry is unchanged.
- `GlassMaterialTokens` holds colours per `GlassColorRole` (`island`,
  `button`, `bar`, `menu`, `panel`, `bubble`; `of(role)`, `colorsOf(material)`
  by the material's role). Before / after: `.composerIsland` → `.island`,
  `.panelButton` → `.button`, `.topPanel` → `.bar`, `.messageMenu` → `.menu`;
  `panel` defaults to the island's colours, `bubble` to the bar's.
- `GlassSurface` takes `colors` (a surface's own `GlassMaterialColors`) and
  `borderRadius` (corners of its own for the clip and shadow; the effect
  keeps `cornerRadius`).

### Added

- `MotionRole.counterShow` (100 ms) and `MotionRole.digitRoll` (150 ms).

### Added (text root)

- `ChromeTextRoot`: the chrome face as the inherited text style, for the
  root of every route, overlay and popup (and above a host's navigator);
  `ChromeSheetRoot` builds on it.
- `expectChromeText` in `testing.dart`: fails on text in the fallback style
  (underlined, monospace).

### Added (bottom sheet)

- `ChromeSheetRoute`: the chrome's modal bottom sheet, the touch counterpart
  of `ChromeBoxLayer`. It opens by `ChromeSheetOpening.slide` (the route
  slides it) or `ChromeSheetOpening.byContent` (the content runs its own
  motion), takes no focus, and with a `ChromeSheetDragSpec` closes on a pull
  (`ChromeSheetDrag`, `ChromeSheetPull`, `ChromeSheetRelease`).
- `ChromeSheetRoot`: the chrome text style (no inherited debug style under a
  popup route) and room for the keyboard, for any sheet or box page.

### Added (attach sheet group)

- `AttachTokens` (scrim, sheet background, grabber, pinned header), derived from the palette and carried by `ChromeThemeData.attach`, `ChromeThemeScope(attach:)`, `ChromeThemeScope.attachOf` and `AnimatedChromeThemeScope`.
- `AttachStrings` (the two discard questions and their actions, the stock Gallery and Files tab labels, the spoken name of a missing-permission badge, the caption placeholder, the send and overflow menu entries, the send and more buttons' spoken labels) as `ChromeStrings.attach` and `ChromeStringsScope.attachOf`, with English and Russian presets.

### Breaking

- `ChromeStrings` takes a required `attach` group, and `ChromeThemeData` a required `attach` group in its unnamed constructor. A host that builds `ChromeStrings` itself adds an `AttachStrings`; `ChromeThemeData.fromPalette` derives the tokens on its own.

### Added (backdrop snapshot)

- `BackdropSnapshotSource`, `BackdropSnapshot` and `BackdropSnapshotView`: a small still of what the source last painted, captured once at a fraction of its device pixels (`downscale`), then laid over an opaque `background`, stack-blurred (`blurRadius`) and toned (`tone`, `BackdropSnapshot.toneMatrix`) once on the CPU, off the UI isolate where there is one, and drawn stretched (bilinear) with only its opacity animated. For a scrim over a background that holds still while it is up, in place of a live full-window `BackdropFilter`. The still is made a few frames after the capture: the snapshot is a `Listenable` whose `image` is null until then (`ready` completes then too), and the view draws nothing until then. The still is opaque, smooth and blurred evenly out to its edges on every backend: the edges repeat the capture's own edge pixels. The caller disposes the snapshot; one disposed before its still is made lets the still go as it comes.

### Added (chrome buttons)

- `ChromeIconButton`, `ChromePillButton`, `ChromeBarButton` (with `ChromeBarButtonMetrics`), `ChromeBadgeButton` (with `ChromeBadgeButtonMetrics`), `ChromeSpinner`, `ChromeCrossPainter`, `ChromeDotsPainter`, and `ChromeButtonInks` (the press and hover colours of a button on the surface or on the accent). The pack sheet's buttons, spinner and glyphs, made reusable; they draw as the sheet drew them.

### Fixed (ink takes the primary button only)

- `ChromeInk` presses with the primary button only: a secondary click neither taps nor draws, and reaches the host's context handlers.

### Added (pack strings)

- `PanelStrings.removePackAction`, and `PackSheetStrings.addStickersLabel`, `addEmojiLabel`, `removeStickersLabel`, `removeEmojiLabel` (the pack box's button words beside its count badge). Required: hosts that build their own sets add them.

### Breaking

- `PointerMenuTokens.referenceDay` is `PointerMenuTokens.day`, and `PointerMenuTokens.referenceNight` is `PointerMenuTokens.night`.
- `BulletinTokens.referenceAndroid` is `BulletinTokens.android`, and `BulletinTokens.referenceDesktop` is `BulletinTokens.desktop`. The rename covers the unreleased `BulletinTokens` group too; no alias is kept.
- `AppearMotion.bloom` is `AppearMotion.burst` (`AppearMotion$Burst`), and `AppearMotion.pop` is `AppearMotion.zoom` (`AppearMotion$Zoom`): the corner popup variants are named by the motion they play, not by the surface that first used them. Same values; no alias is kept.

### Added (chrome typography)

- `ChromeTypography.of`: the base style of chrome text, the host theme's
  body face at the regular weight, not inheriting. Chrome drawn outside a
  `Material` (an overlay entry, a popup route) reads its face here instead of
  the framework's debug style. `PointerMenu` reads its face through it.

### Added (bulletins)

- `BulletinTokens`, a token group (`ChromeThemeData.bulletin`,
  `ChromeThemeScope.bulletinOf`, `ChromeThemeAspect.bulletin`): a bulletin's
  card, text, accent and countdown colours. `fromPalette` gives the
  dark card (`android`) on every palette but the
  high-contrast presets (`highContrast`). Code that builds a
  `ChromeThemeData` whole must now pass `bulletin`.
- `MotionRole.bulletinShow` (255 ms, ease-out quad) and
  `MotionRole.bulletinHide` (175 ms, ease-in quad). Code that builds a
  `ChromeMotion` whole must now pass both.
- `BulletinStrings`, the seventh group of `ChromeStrings` (`bulletin`,
  `ChromeStringsScope.bulletinOf`): `undoAction` and `dismissAction`. Code
  that builds a `ChromeStrings` must now pass `bulletin`; the presets and
  `ChromeStringsSnapshot` include it.

### Added (pack sheet strings)

- `PackSheetStrings`, the sixth group of `ChromeStrings` (`packSheet`,
  `ChromeStringsScope.packSheetOf`): a pack sheet's Add / Remove buttons by
  kind and count, the several-packs buttons and counts, Share and Copy Link,
  the not-found texts, and the added / removed / archived bulletins with
  Undo, in English. Existing code that builds a
  `ChromeStrings` must now pass `packSheet`; the presets and
  `ChromeStringsSnapshot` include it.

### Added (content preview strings)

- `PanelStrings` gains the content preview's menu (`sendStickerAction`,
  `sendEmojiAction`, `sendGifAction`, `sendWithoutSoundAction`,
  `addToFavouritesAction`, `removeFromFavouritesAction`, `viewPackAction`,
  `deleteFromRecentAction`, `copyEmojiAction`, `saveGifAction`,
  `deleteGifAction`) and the recent stickers' own clear confirmation
  (`clearRecentStickersTitle`, `clearRecentStickersMessage`). All required:
  a host's `PanelStrings` must add them. The presets carry English and Russian.

### Changed (glass look)

- The glass is frosted by default: `GlassQualityScope.quality` and a surface
  with no scope now mean `GlassQuality.frosted`. A host that relied on
  refraction without asking for it passes `quality: GlassQuality.fullLiquid`.
- The frosted look samples at an eighth of device resolution with a 40 dp
  blur radius and saturation x3, the tint at 0.76; the refracting look at a
  quarter with a 6 dp radius, the tint at 0.85. A flat glass paints its tint
  opaque (it was the translucent fill over unblurred content), except while
  only a moving route keeps it flat.
- `GlassMaterialColors.fill` is renamed `tint` (source-breaking) and is the
  material's surface colour: the glass sets its opacity per look, and the
  colour's own alpha multiplies it. `fromPalette` maps the panel button to
  `surface` (was `surfaceRaised`), the light shadows to the palette shadow at
  0x20 (a button 0x40), and the top panel's dark top edge to 0x20 white.
- `GlassMaterial` carries `strokeWidth` (0.5, 0.5, 0.55), `shadowBlur` and
  `shadowOffset`; the panel button's default corner radius is 18 (was 22).
- `GlassSource.captureScale` is 1/8 (was 1/4); `refractingCaptureScale` (1/4)
  is the scale a refracting glass captures at.
- A frosted surface no longer needs the glass shaders, and a failed shader
  load leaves surfaces frosted instead of on the scene filter.

### Added (favourite stickers)

- `PanelStrings.favouriteStickersTitle`, required, with English and Russian
  presets: the title of the stickers page's favourites section and the name
  of its strip tab. A host that builds `PanelStrings(...)` must pass it
  (source-breaking).

### Added (stickers page copy)

- `PanelStrings.stickersEmpty`, required, with English and Russian presets:
  the stickers page's placeholder when it has no recents and no pack. A host
  that builds `PanelStrings(...)` must pass it (source-breaking).
  `gifsEmpty` now also reads as the GIF page's placeholder when it has no clip
  to list at all.

### Added (GIF page copy)

- `PanelStrings.gifsEmpty`, `gifsFailed` and `retryAction`, required, with
  English and Russian presets: the GIF page's placeholders for a search that
  found nothing and for clips that could not be loaded, and the retry button.
  A host that builds `PanelStrings(...)` must pass them (source-breaking).

### Added (sticker pack strip label)

- `SemanticsStrings.stickerPackStripLabel`, the label of the stickers page's
  strip of packs, required, with English and Russian presets. A host that
  builds `SemanticsStrings(...)` field by field must pass it.

### Added (glass capture scale)

- `GlassSource.captureScale`: the scale, relative to the frame, at which a
  glass captures its source. A host that warms caches kept per scale (the
  engine's glyph atlas) before a glass first shows warms this scale too.

### Added (monospace face)

- `ChromeMonospace`: the system monospace family per platform and a fallback
  chain, the same mapping as `flutter_md`'s default, so code in the composer
  and in a sent message look alike. `ChromeMonospace.style` builds the style
  afresh, so a base in a host's packaged font does not turn the face into
  `packages/<package>/monospace`.

### Added (turned and scaled font glyphs)

- `ChromeIconPainter.font` takes `turn` (radians, clockwise) and `scale` (of
  the icon box). The box keeps its size. `AnimatedChromeIcon` animates both
  over the `iconMorph` role while the glyph morphs, so a tilted send still
  morphs into an upright confirm instead of cross-fading.
  The morph runs both ways: an upright glyph turning into a tilted one keeps
  its morph too, since the turned and the upright glyph share one tree shape.

### Changed (English wording in the presets)

- `ChromeStringsPresets.english`: the touch formatting page reads Code Block
  and Bulleted list, and the pointer menu's clear row reads Plain
  text. No API change.

### Changed (menu language)

- `EditMenuStrings` is now also the touch selection menu's source for Cut,
  Copy, Paste and Select all (it was the pointer menu's only): the composer no
  longer reads `MaterialLocalizations` for them. No API change. A host that put
  English there while its formatting rows were in its own language will see
  the touch menu's clipboard rows change to the `editMenu` strings; a `&`
  access mark in one is removed on the touch card (`Cu&t` reads "Cut"). The
  English preset's "Select All" now shows on the touch card where Material's
  "Select all" did.

### Added (pointer menu)

- `PointerMenu`, a popup list opened at the
  pointer: rows with a mnemonic label and a shortcut hint, greyed rows,
  separators, submenus that open on hover with a 300 ms aim hold, the
  arrow-key model, the grow-from-the-corner open animation and the linear
  fade out, a modal overlay that swallows the dismissing press, and focus kept
  as a child of a given node. With `PointerMenuEntry`, `PointerMenuItem`,
  `PointerMenuSeparator`, `PointerMenuMetrics` (every number marked verified,
  derived or unverified), `PointerMenuPlacements`, `PointerMenuReveal`,
  `PointerMenuAim`, `PointerMenuNavigation`, `PointerMenuTiming`,
  `EaseOutCirc` and the row and panel keys.
- `PointerMenuTokens` as a theme group (`ChromeThemeData.pointerMenu`,
  `ChromeThemeScope.pointerMenuOf`, `ChromeThemeAspect.pointerMenu`), derived
  from the palette, with the day and night colours as
  `referenceDay` and `referenceNight`. Source-breaking for hosts that build
  `ChromeThemeData` field by field or switch over `ChromeThemeAspect`.
- Motion roles `pointerMenuShow` (200 ms) and `pointerMenuHide` (150 ms).
- `EditMenuStrings` (`ChromeStrings.editMenu`, `ChromeStringsScope.editMenuOf`):
  the labels of the composer's pointer menu, with `&` mnemonics. Source-breaking for hosts that build
  `ChromeStrings`: the group is required; the English and Russian presets have
  it.

### Added

- `FormattingStrings` (`ChromeStrings.formatting`, `ChromeStringsScope.formattingOf`):
  the selection menu's item labels, the "More" and "Back" labels and the
  semantics labels of a bullet and a numbered list item. Source-breaking for
  hosts that build `ChromeStrings`: the group is required and has no English
  fallback; the English and Russian presets have it.
- `SelectionMenuTokens` (card, text, divider, shadow and page dim; elevation 3
  and corner radius 12 as constants) and `SpoilerTokens` (particle colour, null
  follows the text; `SpoilerParticleMotion`) as theme groups. The card is the
  palette's raised surface, the text its on-surface colour, the divider its
  separator at half opacity, the shadow black at 0.45, the page dim black at
  `0x18` on a light palette and `0x40` on a dark one. Source-breaking for
  hosts that build `ChromeThemeData` field by field or switch over
  `ChromeThemeAspect`; `ChromeThemeScope`, `AnimatedChromeThemeScope` and
  `ChromeThemeData.fromPalette` derive them like the other groups.
- Motion roles `menuEnter` (150 ms, ease out), `menuLeave` (220 ms, ease in),
  `menuPage` (300 ms on the CSS ease cubic `(0.25, 0.1, 0.25, 1)`) and
  `spoilerReveal`. Source-breaking for a host that builds `ChromeMotion(...)`
  field by field.
- `SpoilerParticleMotion`.

### Changed

- Source-breaking: the seven menu roles `menuEnter`, `menuExit`,
  `menuSizeEase`, `menuSizeAccelerate`, `menuMainFadeOut`, `menuMainFadeIn`
  and `menuOverflowFadeOut` are now three: `menuEnter` (150 ms, ease out),
  `menuLeave` (220 ms, ease in) and `menuPage` (300 ms, the CSS ease cubic).
  `ChromeMotion(...)`, `copyWith` and `MotionRole` switches change with them.
  `AccelerateDecelerateCurve`, `LogAccelerateCurve`,
  `ChromeMotion.linearOutSlowIn`, `ChromeMotion.fastOutLinearIn` and
  `SelectionMenuTiming` are removed.
- Source-breaking: `SelectionMenuTokens` drops `pressHighlight` (the menu uses
  the Material widgets' own press, hover and focus washes) and gains `shadow`
  and `pageDim`; `fromPalette` follows the palette's roles on both
  brightnesses, so the light card is the raised surface, not white.
- Source-breaking: `ComposerStrings.pastePlainAction` (required), the
  selection menu item that pastes the clipboard's plain text. The English and
  Russian presets have it.
- Source-breaking: `describeChromeStrings(strings)` in `testing.dart` is
  `ChromeStringsSnapshot.of(strings)`.

### Added

- `PanelStrings.colorAllTitle` (source-breaking for hosts that build
  `PanelStrings`): the title of the tone-for-all picker.
- `ActionTokens.iconHover` (from `ChromePalette.iconActive`): the colour of a
  composer action's glyph while a mouse is over it.

### Changed

- The preset strings' `categoryTitle` is keyed by the
  sections (`people`, `nature`, `food`, `activity`, `travel`, `objects`,
  `symbols`) in the preset wording, not by Unicode group slugs.

### Fixed

- Glass on a surface less than five pixels across (one growing from nothing)
  no longer throws from its rim thickness: the bound never falls below a
  pixel.

### Changed

- `MotionRole.popupHide` lasts 200 ms (was 150 ms), a fade-out;
  `popupShow` was already 200 ms. A popup that fades out for 50 ms longer can be
  turned back for that long, which is what hovering it again does.

### Added

- `PanelStrings.copyAction`, `removeRecentAction` and `clearRecentAction`: the
  labels of the recents context menu (the last is answered by the existing
  clear-recents confirmation). Required, like every member; the English and
  Russian presets have them.
- The `selectionSlide` motion role (a selection marker moving to the next
  control, 400 ms ease-out cubic). `ChromeMotion` takes and copies it. A host
  that builds `ChromeMotion(...)` field by field must pass it.
- `PanelTokens.stripFill`: the fill of the category strip where a page pins it
  at the bottom (the text colour at alpha `0x0A` over `background`), one step
  off the grid in light and dark. Required in the `PanelTokens` constructor.
- The `stripReveal` (150 ms, ease-out quint) and `iconMorph` (350 ms, ease-out
  quint) motion roles. `ChromeMotion` takes and copies them like the other
  roles, so code that constructs a full table must now give both.

- The `loop` motion role (one turn of an indeterminate loop, 900 ms linear).
  `ChromeMotion` takes and copies it like the other roles.
- `PanelStrings.categoryTitle` (the title of a category section by id) and
  `SemanticsStrings.categoryStripLabel`, both required, with English and
  Russian presets.
- `ChromePalette` (custom, light, dark, high-contrast, `fromColorScheme`).
- Token groups `ComposerTokens`, `PanelTokens`, `ActionTokens`,
  `PlaceholderTokens`, `GlassMaterialTokens`, each with `fromPalette`,
  `copyWith` and `lerp`; `ChromeThemeData` bundles them.
- `ChromeThemeScope` (required, nestable `InheritedModel`) and
  `AnimatedChromeThemeScope`.
- `ChromeContrast` for WCAG contrast checks.
- `ChromeMotion` role table (`MotionRole`, `MotionSpec`), `ChromeMotionSpeed`
  (normal, `times(n)`, instant) and the optional, nestable `ChromeMotionScope`.
- `ScalePressable` and `OvershootCurve`, moved here from `chat_chrome`.
- `ChromeStrings` (`PanelStrings`, `ComposerStrings`, `SemanticsStrings`) and
  the required `ChromeStringsScope`; English and Russian presets in
  `testing.dart` only.
- `ChromeIconId`, `ChromeIconRegistry` (stock painters, host registration,
  fallback glyph), `ChromeIconScope`, `ChromeIcon` and `AnimatedChromeIcon`
  (morph between font glyphs, cross-fade for painted icons).

- Glass stack: `GlassSurface`, `GlassMaterial`, `GlassQuality`,
  `GlassQualityScope`, `GlassCapabilities`, `GlassSourceScope` and
  `GlassSource`, with an internal strategy chain (sampled liquid, sampled
  frost, backdrop filter, flat) and the three fragment shaders, moved here
  from `chat_chrome`. `GlassMaterialTokens.colorsOf`.

### Changed

- `AnimatedChromeThemeScope` takes its default duration and curve from the
  `themeSwitch` motion role (`duration` and `curve` are now optional) and its
  duration is scaled by the motion speed. Explicit values still apply.
