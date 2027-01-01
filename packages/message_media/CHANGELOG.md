# Changelog

All notable changes to `message_media` are documented in this file. The
format is loosely based on [Keep a Changelog](https://keepachangelog.com/);
this package is pre-1.0.

## 0.1.0 (unreleased)

### Added (transcripts made on the device)

- The transcript's place says that a model downloads and how much of it is
  there (`MediaTranscriptText.downloading`, `MediaTranscriptLook.showsDownload`),
  and why there is no transcript, by `MediaStrings`.
- The word being said is tinted in a text still coming too.
- `MediaTranscripts.onModelMissing`: a transcript asked for here needs a model
  the user has to fetch; open the place for that, at the language given.
- **Behaviour**: Android shows a failure as the other platforms do. For the
  silence of before give `MediaTranscriptLook.android.copyWith(showsFailure:
  false)`. A tap on a text still coming changes nothing on any platform.

### Changed (what a spoiler's cover costs)

- Hidden pictures no longer slow down a chat, nor a photo opened once on its
  way out of its row and back. The cover's copy is blurred once
  (`MediaBakedBlur`, also behind a picture that does not fill its box), its
  particles are one draw, and it fades without a layer.
- **Behaviour**: the covers of a chat move by the content scope's clock. They
  stand still while a host pauses it and while a viewer has their picture.
- `MediaSpoilerQuality`: a budget for the particles, with a preset for a fast,
  a middling and a slow device (`MediaSpoilerCover.builderOf`).
- **Breaking**: `MediaSpoilerLook` and `MediaSpoilerParticles` come from
  `chrome_foundation`, with the veil itself (`MediaSpoilerVeil`); the attach
  sheet draws the same one. `MediaSpoilerLook.of(platform)` is
  `platform.spoilerLook`. `ContentSpoilerClock` moves a veil of the host's own
  with the covers of the chat.
- `MediaCoverFade` and `MediaCoverFadeScope`: a surface that flies a cover lets
  it draw itself faded.

### Fixed (a round video's transcribe button)

- The round video stands still as its transcribe button comes or goes: the
  button fades with the row's change, and its room is kept beside the circle
  from the start (`MediaRoundGeometry.buttonShown`).

### Added (what is seen once, out of its row and back)

- `MediaVoiceRowPolicy.once` (`MediaOnceWaveform`): the waveform of a voice
  message heard once is all in the colour of what was played, on Android from
  its end; it never empties. On the desktop and the web it is as any other's.
- `MediaRoundRest` and `MediaPictureRest`: what the row of a covered item draws
  over it, each part alone, for a surface that takes the item out and gives it
  back. `MessageMediaView.dataOf` has the data they are made of.
- `MediaRoundRowPolicy.veilFlame`: a flame stands in the middle of a covered
  round video that is here, as on a photo; on iOS it is the play glyph still.
- `MessageMediaState.setViewerCovered(landed:)`: marks that came back with the
  picture stand at once.
- Two covers of one item have their particles in the same places. A cover whose
  picture the viewer has holds what it shows, so that nothing fades in as the
  picture comes back.

### Fixed (the level in silence)

- The spectrum's blobs move while an item plays in silence: their corners start
  for another place every `MediaLevelLook.spectrum(restless:)`, 64 ms. They took
  one at the first silence and stood there, since silence is told once.

### Fixed (an open transcript and the message's time)

- The words never stand where the message's time does. The time's whole width is
  kept free on the last line, its status and a failed message's badge with it
  (`MediaLayoutChrome.timeLine`), or it has a line of its own; with
  reactions under the row neither is kept. While the bubble grows or closes only
  the words it has room for are seen, without the corner of the time.
  **Breaking**: `MediaTranscriptBox` takes `across` and `below`.

### Added (where a bubble's media is)

- `RenderMediaBubbleBox.mediaRect`: the media in its bubble, under the name and
  beside the caption.

### Fixed (the width of a text with a link preview)

- The text of a message without items wraps at the bubble's max content width,
  not at whatever room the row gives it, and the card goes to the bubble's end:
  `MediaLayout.widthMetrics` is there for such a message too, and its
  `MediaLayoutInput.captionWidth` widens the card. `LinkPreviewCardPolicy.shows`
  says whether a preview draws a card.

### Added (flights by where the list is)

- `SendFlightScope` around the chat's list and its `SendFlightPolicy`: from how
  far a text, media, a voice message and a round video fly into their rows, per
  platform, and where to while the list moves. `SendFlightCourse` reads it for
  a flight of the host's own.
- `MediaFlightSkip.tooFar`.

### Changed (a round video seen once)

- Its row does not play and is covered, sent or received, with the mark of what
  is opened once on its play control (`MediaRoundRowPolicy.veilsViewOnce`,
  `timesViewOnce`, `MediaRoundRowLook.once`). **Breaking**: `loopsViewOnce` is
  gone.

### Fixed (a paused round video)

- Its ring follows a position moved while it is paused: by a held side, by a long
  drag, by another control. **Breaking**: `MediaRoundMotion.isSettled` takes
  `progress`.
- A held side runs a round video on that is paused at its very start.

### Added (photos and videos that stay for some seconds)

- The veiled cell counts down once it was opened: `MediaRunningCountdown`,
  `MediaCountdownRing` with its sparks (`MediaSparks`), `MediaCountdownSeconds`,
  by `MediaVeilLook.ring` and `secondsGlyph`.

### Added (photos and videos viewed once)

- The cell of a photo or a video that goes once it is opened stays covered:
  `MediaChromeSlots.veil`, `MediaVeilLook`, `MediaVeilMark`. A tap opens it,
  never uncovers it in place.

### Fixed (rows that play)

- A press that asks for a download is told to the diagnostics
  (`MediaHitOutcome.download`), as every other press is.
- What plays from the device shows no wait before it sounds: the arc turns only
  while its file is on its way.
- The transcribe button's glyph and the held thumb of a seek line keep their pace
  when their row is built again; every build started them over.

### Added (a round video stands alone)

- `MessageMediaPolicy.bubbleOf`: whether media has a bubble and where the
  message's header goes. A round video has no bubble; `MediaRoundRowPolicy.header`
  hides the header or puts it on a plate beside the circle.
- `MediaBubbleBox`: the bubble behind media, as much of it as the media has.
- `MediaBubbleOutline`: the message's outline, the circle's where there is no
  bubble.
- `MediaRowRoom`, `MediaLayoutInput.gutter` and `growthWidth`,
  `MediaLayout.leading`: a round video that plays grows over the avatar's gutter
  and never past the row (`MediaRoundGrowth.takesGutter`, `timeShift`).
- `MediaLayoutInput.textDirection`: from right to left a round video grows from
  the right, its time and duration with it and its button on the list's side.

### Changed (the level of what plays)

- `MediaLevelView` listens to the level only while its item plays and it is in
  sight; it asked at every frame. `MediaRowLevel.delay` draws the level later
  than it is heard, 130 ms on Android.
- `FakeMediaItemPlayback.hearsLevel` tells whether anything listens.

### Added (the held thumb)

- The thumb of an audio row's seek line grows to `MediaSeekLine.heldThumbRadius`
  while it is held, over `thumbGrows`. `MediaSeekBar` takes the `itemId` and the
  `hold` it follows.

### Added (rows that play)

- `MediaRoundClock`: the time of a round video in its pill, for a surface that
  draws the round itself.
- `MediaRowClock.dropsStartedSecond`: a countdown that reads zero for its last
  second, whatever the item's length.
- `MediaVoiceStatusGlyph`: the glyph on a voice row's control by the row's look,
  for a surface that draws the control itself.
- `MediaVoiceRowSlots.control`: the whole control of a voice row. A voice
  message and a round video leave their send origin to it and to
  `MediaRoundRowSlots.picture`; `MediaSendFlightPolicy` flies pictures only.
- `MediaItemPlayback`: how rows read and drive the playback of their items,
  by media item id, with `MediaItemPlaybackScope` to provide it. The host
  binds it to its player. `testing.dart` has a fake and the contract.
- `MediaRowPolicy` (`MessageMediaPolicy.rows`): what varies on voice, audio
  and round rows, with presets for Android, iOS, the desktop and the web.
- The audio form of the file row (`MediaAudioRowCell`,
  `MediaCellBuilders.audio`): play control over the disc or the cover, title
  and performer, clock and seek line, per platform. An `audio` item was a
  plain file row before; without a `MediaItemPlaybackScope` its control does
  nothing.
- A drag on the waveform and on the audio row's seek line moves the position
  (`MediaRowSeek`: `grip`, `slop`, `holdsAtPress`, `live`, `movesClock`,
  `settle`), and on the desktop the clock tells the time under a mouse. The
  player is sent `beginScrub`, `seek` and `endScrub`. A cell or slot of a
  host's follows the held place with `MediaRowHoldScope`.
- Transcripts: `MediaTranscripts` (the transcription seam, the policy and what
  is open, for one chat) with its scope and `MediaTranscriptsBuilder`; the
  transcribe button's states (`MediaTranscriptGlyph`, `MediaOutlineRun`); the
  open text under the row (`MediaLayoutInput.transcripts`,
  `MediaFileRow.transcriptBox`), a text body of the message; the tint over the
  word being said; `MediaTranscriptLook.copyOf` for the message's Copy.
- `MediaAudioRowLook` (geometry and type), `MediaAudioWords` (the host's words
  for an unnamed track), `MediaSeekBar`, and the seek line's colours in
  `MediaFileRowColors`.
- The voice row (`MediaVoiceRowCell`, `MediaCellBuilders.voice`): play
  control with the level behind it, waveform (`MediaWaveformView`), time,
  unlistened dot, view-once mark, and the speed and transcribe buttons where
  the policy and the layout's input put them. A `voice` item was a plain file
  row before. Its look is `MediaVoiceRowLook`, its parts are replaceable by
  `MediaVoiceRowSlots`, and its motions are values with no widget
  (`MediaWaveformFrame`, `MediaPlayMorph`, `MediaLevelLook`).
- `MessageMediaView`: `contentOpened`, `isOutgoing`, `onPlaybackRefused` and
  `onSpeedMenu`. `MediaLayoutInput.transcripts` and
  `MessageMediaState.noteSent`.
- `MediaItemPlayback.levelOf`, and a refused start is told each time: an
  implementation clears the old refusal first.
- Body part hits on `control`, `seek`, `speed`, `transcriptButton` and
  `transcriptText`, and `MessageMediaState.setTranscriptOpen`.

- The round video (`MediaRoundCell`, `MediaCellBuilders.round`,
  `MediaBlock$Round`): the silent loop, the player's picture over its last
  frame, progress ring, time and marks, growth, ring seek, hold to scan, and
  the voice row it is with its transcript. A `round` item was a plain file row
  before. Its layout needs `MediaLayoutInput.playing` (`MediaPlayingBuilder`).
- `MediaRoundRowLook`, `MediaRoundRowSlots` and `MediaRoundScan` in
  `MediaRoundRowPolicy`, and its motions as values (`MediaRoundGeometry`,
  `MediaRoundMotion`, `MediaRoundWait`, `MediaRoundScanSession`).
- `MediaRowPictures` with its scope, and `MediaPictureView`: one picture, two
  surfaces. `MediaRowPictures.rectOf` tells where a row has it, or had it last.
- `MediaVolumeStart` and `MessageMediaState.startCandidates`: which item a
  volume key starts.
- `MediaItemPlayback.scan`, `playingRound` and `playsPictures`, which an
  implementation must add; `MediaAutoplayPolicy.rounds`;
  `MediaRowSeek.holdsAtTouch`.
- `MessageMediaTransition` and `MessageMediaBubbleLayout` hand on
  `isOutgoing`, `contentOpened`, `onPlaybackRefused` and `onSpeedMenu`.

### Changed (round presets)

- Android: the ring plays after a seek and the time pads its minutes. iOS: the
  ring can be moved while the item is paused too, and the player follows.

### Added (spoiler particles)

- `MediaSpoilerParticles`: the spoiler cover's particles alone, moved by a
  time the caller gives, for a surface that blurs its own small picture (a
  chat list thumb) and feeds many covers from one pausable clock.
  `MediaSpoilerCover` draws its particles through it.

### Fixed (stroke glyphs)

- The link preview card's enlarge glyph has no bump at its corners: each
  arrowhead is one stroke through its corner and the glyph one path
  (`ChromeStrokeGlyph`), where five separate segments met there before.

### Fixed (origins)

- A body leaving the tree stops answering `MessageMediaState.placeOf` while
  it is inactive, and answers again when it comes back under a global key.
  A viewer asking for its origin in the same build (a turn of the device
  rebuilding the chat under an open viewer) reached the inactive element's
  render object and failed.

### Changed (iOS geometry)

- An iOS album laid in rows stops at the bubble's content width. Each row
  rounds its boxes up, and under a host's width cap the last column could
  end a few points past the bubble's right edge; with room to spare the
  rows keep the rounding as before.
- iOS file rows take the reference's offsets: a thumbnail 8 from the
  bubble's edge and top, text 95 from the edge, 12 kept on the right, and
  rows of a stack 85 apart (70 without a thumbnail). The rows were 8 further
  in and 6 further apart. `MediaFileRowMetrics.centreShift` places the
  centred text 2 under the thumbnail's centre.
- An iOS file without a name shows the file kind as its name
  (`MediaFileStackPolicy.namesUnnamedByKind`, `MediaFileRow.nameText`), and
  its row keeps room for its widest progress line
  (`reservesProgressWidth`) and, on the last thumbnail, for the time
  (`reservesTimeWidth`). A picture sent as a file no longer draws a bubble
  as narrow as its thumbnail before its name and size arrive. Android and
  desktop are unchanged.
- The iOS link preview card sits 11 from the bubble's edges, its text 9
  after the card's left edge and 6 before its right (it was 20 and 17), and
  3 under the text above it. The time goes under the card
  (`LinkPreviewTimePlacement.belowCard`, `LinkPreviewCardPolicy.timeBelow`)
  instead of inside it, and the card is at least as wide as the time.

### Added (viewer origins)

- `MessageMediaState.placeOf` / `MediaItemPlace`: where an item's picture is
  drawn now with its corners, each its own (an album tile's, a file row
  box's), scaled as the surface is drawn, and whether its box shows it whole.
  `rectOf` answers its rectangle as before.

### Changed (corners)

- Media at the bubble's edge follows the bubble's own radius at each
  corner (`MediaLayoutChrome.bubbleCorners`, `bubbleOutline`), less the
  platform's inset, where it took one radius for all four. A bubble whose
  group pins its corners on the sender's side no longer has media rounder
  than itself there. The resolved radii are the cells' (`MediaCell.radii`),
  which the viewer's origin reads. A host that passes no corners keeps the
  one `bubbleRadius`.

### Changed (file rows)

- Which rows are boxes is the policy's (`MediaFileStackPolicy.box`,
  `MediaFileRowBox`). Android boxes every row: a file with nothing to show
  sits in a box as large as a thumbnail with its disc on the fill, and the
  stack's boxes touch. iOS boxes a picture file or one carrying a
  thumbnail. Desktop boxes only a file carrying a thumbnail and draws no
  fill under a picture not drawn yet, so a row with nothing to show is its
  disc. Hosts that relied on Android's 56-high plain rows see 86-high rows,
  or pass `box: MediaFileRowBox.pictures`.
- A file row's rectangle for the media viewer is its box
  (`MessageMediaState.rectOf`, `MediaViewerRequest.originRect`), not the
  whole row, and while the viewer stands over it only the box hides
  (`MediaViewerSourceScope`): the name, the info and the link lines stay
  drawn through the open and the close. A tap on a file opens the request
  with its message's files (`MediaViewerRequest.items`), so a host pages
  the pictures among them together. `MediaFileRow.placed` gives a row's
  rect as it is drawn in a right-to-left list.

- Every file row draws its box. A picture row whose picture is not drawn
  (still loading, or a form no decoder reads) shows the box fill in the
  thumbnail's corners with the file disc on it, where it drew an empty
  square; the status control on a disc takes the disc's colours
  (`MediaFileRowColors`, passed as `fileRowColors` to
  `MessageMediaBubbleLayout`, `MessageMediaTransition` and
  `MessageMediaView`; `MediaRowCell.discIconColor` and `boxColor`). The
  disc's glyph is a filled page.
- Android rows: the disc 12 from the bubble's edge and the text 53 after it
  (`leading` x 10, `textLeft` 63), a thumbnail 2 from the edge (x 0,
  `textLeft` 96); the thumbnails of a stack touch (`groupedThumbnail` 86
  high). Hosts that read these metrics see the new values.
- A tap on a file row whose control offers download downloads it
  (`MediaGesturePolicy.actionOf` `fileRow`); a loading row does nothing on
  Android.
- A cell fading out of the layout draws no options affordance
  (`MediaOptionsPlacement.affordanceOf` `leaving`, `MediaCellChrome.leaving`).

### Changed (change signals are Flutter foundation's)

- **Breaking:** `listen` is no longer a dependency.
  `MessageMediaState.of` returns a Flutter foundation
  `ValueListenable<MediaItemState>`; code that typed it as `listen`'s uses
  foundation's.

The first release ([ADR 047](../../docs/adr/047-message-media.md)). It lays
a message's media items out, draws them, answers taps on them and animates
their changes.

### The policy and the layout

- `MessageMediaPolicy` (`android()`, `ios()`, `desktop()`, `web()`,
  `platform()`, `forPlatform`), each part replaceable through `copyWith`: the layout step
  (`MediaLayoutStep`, the default `MediaLayoutPolicy`), the file rows
  (`fileStack`) and the link preview card (`linkPreview`), which every step
  is handed and the cells draw by, the corners (`MediaCornerPolicy`), the
  autoplay flag (`MediaAutoplayPolicy`: on Android and desktop a video
  alone or spanning its album row plays, the rest offer play; on iOS every
  video plays), the cell builders
  (`MediaCellBuilders`), the chrome slots (`MediaChromeSlots`), the layout
  transition (`MediaTransitionPolicy`), the send flight
  (`MediaSendFlightPolicy`) and the gestures (`MediaGesturePolicy`).
- `MediaLayoutPolicy` lays boxes (pictures: photo, video, animation) into
  mosaic blocks, files and custom kinds into file stacks and the link
  preview into a card block last. Its parts: `MediaBoxSizing` (`$Android`,
  `$IOS`, `$Desktop`, `$Web`), the `MosaicAlgorithm` slot (`GroupedMosaicAlgorithm`,
  `IosMosaicAlgorithm`, `DesktopMosaicAlgorithm`), `MediaFitPolicy` (per
  kind alone, `album` for a mosaic) and `MediaCaptionWidthPolicy`.
- `MediaLayoutInput` (with `MediaLayoutChrome`, `MediaLinkPreviewInput`,
  `MediaCaptionPosition`) in, `MediaLayout` out: `MediaBlock`s (`mosaic`,
  `fileStack`, `linkPreview`) of `MediaCell`s keyed by `MediaItemId`, each
  with a rect, a `MediaFit`, its `MediaNeighbours` and the corner radii
  `MediaCornerPolicy` resolves, plus the caption's `MediaWidthMetrics` and
  the time pill's rect.
- `MediaLayoutText`, the input's text: one base style (the chrome
  typography), one text scaler (the platform's), the host's media strings
  (`ChromeStringsScope.mediaOf`) and the `MediaTextMeasure`. The layout
  measures with it and the cells paint with the same, so a themed family or
  a larger text size lays out the lines it draws. Hosts build it with
  `MediaLayoutText.of(context)`.
- The geometry under the default layout: `SingleMediaLayout.compute`,
  `GroupedMessages.calculate` (`GroupedMediaMember`,
  `GroupedMessagePosition`, `GroupedPositionFlags`), `MosaicLayout.project`
  (`MosaicCellLayout`) and `MediaLayoutMetrics`.
- The file stack, `MediaFileStackPolicy`: rows in a vertical stack with each
  platform's bubble width, row metrics with and without a thumbnail, alone or
  inside a stack (a thumbnail never reaches past its row), name lines,
  pull-ups, the time's growth and the desktop footer line; each file
  keeps a caption slot of its own (`MediaLayoutInput.fileCaptionHeights`).
  `MediaFileRow` per row, type from `MediaFileText`.
- The link preview card, `LinkPreviewCardPolicy` with
  `LinkPreviewBlockStyle`, `LinkPreviewCardMetrics`, `LinkPreviewCardText`,
  `LinkPreviewCardWidth`, `LinkPreviewMediaSizeRule`,
  `LinkPreviewAppearForm`, `LinkPreviewCardPress`,
  `LinkPreviewEnlargeButton` and `LinkPreviewTimePlacement`; its media is an
  ordinary cell keyed by `MediaItemId.linkPreviewOf`.
  `LinkPreviewMediaSizeRule.offersSwitch` says whether a draft may switch a
  page's media size: for any shrinkable photo on Android, and on iOS and
  desktop only for a page whose media is large by default
  (`hasLargeMedia`). The card stays inside its bubble: every width rule is
  capped by the bubble's max content width, less the bubble's media inset
  a side. So is every media frame under a host's cap: a photo, an album, a
  file stack and a widened caption take the max content width less the
  inset a side, and the Android box sized from the screen is capped by it
  (it drew past a host's narrower bubble). Without a host cap the media
  lays out as before.

### The paint

- `MessageMediaView` paints a layout with the policy's cell builders
  (`MediaBoxCell`, `MediaRowCell`) through `content_assets`'
  `ContentAssetView`, with the chrome slots over them: the time pill's rect,
  the info badge, the status control, the sent check, the spoiler
  (`MediaSpoilerCover`, `MediaSpoilerReveal`) and the options affordance.
- A box decodes its photo only as large as it draws it
  (`ContentAssetPresets.messagePicture`, at most `MediaBoxCell.decodeExtent`),
  not at the photo's own size; `MediaBoxCell.presetFor` and `presetOf` take
  the `devicePixelRatio`. The bars behind a whole picture use its decode.
- A file row cuts its name in the middle (`MiddleElidedText`), with the full
  name in the chrome tooltip on the desktop; its words come from the host's
  media strings. A row without a picture draws the file disc
  (`MediaFileDisc`, the palette's accent or `MediaRowCell.discColor`) under
  its status control. A file stack is never wider than the bubble's max
  content width.
- The card is drawn in `LinkPreviewCardColors`, the host's or the chrome
  palette's accent (`LinkPreviewCardColors.of`); the fill's share in a dark
  theme follows the palette's brightness.
- `MessageMediaBubbleLayout` (with `MediaBubbleComposition`) places the
  caption, the header, each file's caption and the time around the media by
  `invertMedia`.
- Every route and overlay the package shows roots in the chrome text style;
  every text starts from `ChromeTypography`.

### Gestures, semantics and state

- With a selection facade the view is the message's non-text body and
  answers body part hits (`MessageMediaHitPart`: `MediaHitPart`,
  `LinkPreviewHitPart`) for the content, the status control, a hidden
  spoiler, the options affordance and the card. A card of a view with no
  message id is no part. `MediaGesturePolicy` says what a tap does, the
  cursor, the hover highlight and the input guard; `MediaViewerRequest`
  and `MessageMediaState.rectOf` give a viewer its origin frames.
- The web (`MessageMediaPolicy.web()`, what `platform()` gives in a
  browser): boxes by the window's width class (`MediaLayoutInput.widthClass`,
  else its `displaySize`), 340 compact and 420 wider, re-laid out at once on
  a resize; the hover highlight and the click cursor only for a mouse-class
  pointer (`MediaGesturePolicy.web`, `hoverNeedsMouse`). `isWeb` reads the
  web box sizing; its view reports a change of the width or input class
  after the frame (`webClassChanged`, the classes by name).
- One semantics node per item and one per card, worded by the host's media
  strings.
- `MediaItemAction.allowedItemActions`: the per-item actions an item allows
  under the chat's protection.
- `MessageMediaState`: what a chat's items remember while it is open (a
  revealed spoiler, the media viewer standing over an item, how far a video
  was watched: `setWatched` with a `MediaWatchPosition`), the send origin
  and the mounted views' rects (`MediaItemRect`).
- The watch bar (`MediaChromeSlots.watchBar`, `MediaWatchBarStyle`,
  `MediaWatchBar`): a video's cell draws how far it was watched along its
  bottom edge, inside its corners, faded with its controls. Android: 3 high,
  a white track at 0.35, the accent watched part, for a video of 10 s or
  more left between its start and its end; iOS: 3 high, white at 0.5,
  `#0A84FF`, for a video longer than 1 s; the desktop: 4 high, white at
  0.78, the accent watched part moving between the bottom corners, for a
  video of a minute or more, alone in its message, left 200 ms in or later
  and short of its end. The web's policy draws none.
- The media viewer's source: `MessageMediaState.setViewerHidden` hides an
  item's cell (picture and overlays) while the viewer's copy stands over
  it, and `setViewerCovered` takes its overlays away while the viewer shows
  it; a host's viewer bridge calls them by item id, so the hidden cell
  follows the page. The overlays come back over 200 ms once the viewer
  lets go. `MediaViewerFade` fades a host's own overlays over the media
  (the time pill) the same way.
- Outgoing media: `MediaSendState`, uploads on the status control (from an
  item's wait to send), the sent check of an album item whose upload is
  done while the rest send (`MediaSentCheck`: the same status control, its
  cross turning into the check; a tap on such an item, on its picture or
  its check, does nothing until the album is published;
  `MediaSentCheck.shownIn` is that rule), the cross that drops an item
  being sent (`onItemCancelled`) and the iOS flight from the send origin. A
  single item that is sent keeps the upload's cross over a full ring until
  its message is published, and the cross still cancels it
  (`MediaGesturePolicy.actionOf(sentCheck:)` tells the two apart).
- `MediaLayout.lerp` and the per-message clock `MessageMediaTransition`
  animate a change of the layout, jumping to the end under reduce motion.
- `chromeHitAt` (`MediaChromeHitTest`) on `MessageMediaView`,
  `MessageMediaTransition` and `MessageMediaBubbleLayout`: the host's
  chrome over the media (an error badge by the time pill) is asked before
  the media's own parts, inside the media's registration with the facade,
  and a cell under it is not hovered. One pointer position asks it once,
  for its hover and its hit alike.

### Diagnostics

- `media` events (`MediaOp`): `layoutComputed`, `layoutFallback`,
  `unknownKind` (once per kind for each diagnostics sink), `cellFailed`
  (with the `MediaBuilder`), `spoilerRevealed`, `transitionStarted`,
  `transitionInterrupted`, `hit` (with the `MediaHitOutcome`),
  `activationDropped`, `viewerOpened`, `originRectMissing` (with the
  `MediaViewerMoment`), `uploadState`, `itemCancelled`,
  `sendOriginFlight` (with the `MediaFlightOutcome`) and `webClassChanged`;
  `linkPreview` /
  `cardShown`. Timeline sections `media.layout`, `media.lerp`,
  `media.cellBuild` and `media.cardLayout`.

### Dependencies

- The root `chat_scroll_view` (body part hits), `chat_capabilities`
  (protection), `chrome_foundation` (typography, palette, strings, tooltip,
  ink), `content_assets` and `mpx_core` (the cells' pictures and status
  control), `content_model` (media ids and kinds).
