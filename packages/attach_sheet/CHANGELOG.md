# Changelog

All notable changes to `attach_sheet` are documented in this file. The format
is loosely based on [Keep a Changelog](https://keepachangelog.com/); this
package is pre-1.0.

## [Unreleased]

### Added (a hidden picture in the gallery)

- A photo or a video hidden under a spoiler is hidden in the Gallery's grid too:
  blurred, under drifting particles. It fades in and out as the menu says; a tap
  uncovers it on its way into the viewer. `AttachGalleryStyle.hidden`
  (`GalleryHiddenStyle`) has the look, the budget and the times per platform;
  null draws nothing.
- The confirm box draws the same without a host's help, on the web too, and no
  longer blurs its pictures in every frame. **Breaking**: `ConfirmBoxStyle.spoiler`
  is a `MediaSpoilerLook`, `ConfirmBoxSpoilerStyle` is gone, and
  `ConfirmBoxSlots.spoiler` gets the picture and takes the place of the whole
  cover.
- **Breaking**: `AttachGalleryStyle` takes `hidden`; `ConfirmBoxScope` takes
  `clock`.

### Added (a time of the user's own)

- `AttachTimerBox` and `AttachTimerRange`: the timer's menu ends with a time to
  choose, where the host gives an `AttachSheetHost.timerRange`.

### Added (photos and videos viewed once)

- `AttachTimerButton` in the viewer's caption, and the box's item menu: how
  long a photo or a video stays after it is opened, where the limits allow a
  timer. `AttachPanelStyle.timer` is its look, `AttachSheetHost.timers` its
  values. **Breaking**: `AttachSheetHost.pickTimer` is gone.

### Changed (haptics through the cue door)

- A refused send and the grid's fast scrollbar name `ChromeMoment`s to
  `ChromeCues`; what plays by default is the same.

### Added (the floating Gallery header on iOS)

- `AttachFloatingHeader` over the iOS Gallery: close (back from the
  preview), the album's name in the middle, the count of the selection and
  the menu, the grid fading out under them. Its values and its state table
  are `AttachFloatingHeaderStyle`; `AttachSelectionHeaderStyle.ios` carries
  it in the new `floating`. The preview opens from the count and cross-fades.
- The overflow menu starts with "Show preview" from two picks, has an icon on
  every row and a gap between groups; the send menu has icons too.
- `AttachGalleryStyle` (`AttachSheetPolicy.galleryStyle`): the banners, the
  states, the cell placeholder and the camera icon of the Gallery per platform.
  iOS shows a camera button under the access one and a settings button when
  the access is restricted; Android shows a denied camera as one row over the
  grid; the live camera cell has its icon.
- `AttachSheetFloat` (`AttachSheetPolicy.floatFor`): the iOS sheet at rest
  stands off the sides with round bottom corners.

### Changed (metrics and motion)

- Send is a capsule inside the caption field: 52 x 38 with the count at its
  corner on Android, 40 x 34 without a count on iOS. The iOS caption is a 40
  high field that fades in where it stands; the Android one grows to 4 lines.
- Android: corners 24; the header fades over 380 ms (ease out quint); the
  pinned bar is 48 in a phone's landscape and 58 on a tablet.
- iOS: the sheet rests and expands 10 under the status bar; the card is 620
  high; the tab bar is 20 from the sides, full width with two tabs, with
  larger icons and smaller labels, and leaves shrinking toward the start.
- The album list: the count 6 after the name and a little lower; the picture
  icon for an album without a cover.
- **Breaking:** `AttachPanelStyle.sendButtonSize` is `send`
  (`AttachSendButtonStyle`), `overflow` and `AttachSendController.overflow`
  are lists of groups, `AttachCaptionBar.fieldStartInset` is
  `AttachPanelStyle.captionStartInset`.
- **Breaking:** `AttachSheetPolicy.pinnedBarHeight` takes the size (it left
  `AttachSelectionHeaderStyle`), `expandedTop` the size and the padding, and
  `topBleed`, `pinnedWithin` and `pinSnapZone` the size.
- A header that is always there (`headerFade` null) floats with no fill of
  its own: a page's `headerItems` draw theirs.

### Fixed (every state of the gallery)

- Every state without a grid, on the Gallery page and on the Files page's
  gallery level, scrolls with the sheet and stands in what the sheet shows,
  clear of the pinned header and the bar: the access being asked for and the
  albums being read (a spinner), a failed read (its own words and a retry; it
  used to spin for ever), media not allowed, no access, an empty album.
  `AttachDeniedPage` does the same.
- The banners over the grid (some items allowed, the camera denied) are drawn
  with the chrome's type, colours and ink, scroll with the grid, and the
  "Manage" menu is the sheet's own.
- A burst of taps is one request on every button of a state or banner, on the
  camera cell and on a picture of the selected-items preview. The camera
  opens once, whichever way it is asked for.
- A swipe over the grid past the cap reports the refusal once, not for every
  cell; on iOS a double tap on a check is one tap.
- On Android "Allow access" asks again after a first refusal, and leads to the
  settings only once the system would not ask.
- The camera cell shows the camera icon while there is no picture, or with the
  camera denied. It was blank.
- The album switcher leaves the pinned bar with the access, and comes back
  with it.
- The overflow button is not there while its menu would be empty (iOS with
  nothing selected).
- The library grid takes all its colours and type from the chrome theme: its
  dark defaults no longer show in a light sheet.
- The album title and the count text press with the chrome's ink; the count
  text only where a tap opens the preview.

### Added (state pictures)

- `GalleryStatePicture`: `GalleryPage.create(statePicture:)` and
  `FilesPage.create(galleryPicture:)` put the host's picture over a state's
  words; null keeps the package's glyph.

### Changed

- **Breaking:** `AttachFileSkin.gridTokensOf` is gone; both pages take the
  grid's tokens from one internal skin. `AttachFileSkin.press` takes mpx's
  renamed `MpxPress`.

### Fixed (the Gallery page's states)

- The Files page's gallery level shows the same states as the Gallery page
  (denied, restricted, an empty album): they scroll with the sheet, stand
  where it shows them and press with the chrome's ink. Before, the library
  picker's own stood in the middle of the level's full height, under the bar.
- Media the host does not allow says so in the same way.
- A burst of taps on a state's button, the access button or the camera's, is
  one tap, also where the request is answered before the settings or the
  camera come up. The Gallery page opens one camera at a time.
- An empty album is the Gallery page's own state too, drawn through the
  library picker's `statusBuilder` like the no-access state: its text
  stands centred in what the sheet at rest shows above the tab bar (not in
  the middle of the page's full height), under a camera tile at the
  top-start corner where the grid's camera cell stands, which opens the
  camera. It scrolls on the sheet's controller, so a drag on it raises,
  lowers or closes the sheet, and text taller than the room scrolls up
  clear of the bar.
- Every icon is a chrome icon: the confirm box's more button, check rows,
  item pills (spoiler, delete) and item kinds, the send button, the
  overflow button, the selection header's chevrons and the pinned bar's
  back arrow. The no-access state's camera button and tile show the camera
  icon.
- The Gallery page draws its own state while the device library cannot be
  read (denied: title, text, the access button and the camera button;
  restricted: the text), in place of the library picker's centred one. The
  content stands at the page's top, where the sheet at rest shows it, not
  in the middle of the page's full height (under the tab bar); it scrolls
  on the page's controller with the bar's height as bottom room, so a drag
  on it raises, lowers or closes the sheet and content taller than the
  sheet shows (a short screen, large text) scrolls up clear of the bar. The
  buttons are 44 high pills of one width (the widest label's, 40 at either
  side), the access button filled; on iOS the access button opens the
  settings and the camera is a tile at the top-start corner. A burst of
  taps on the access button asks once while the request is open.
- Every tappable of the sheet's own presses with the chrome's ink: the send
  button and its count, the overflow button, the pinned bar's close, and
  the confirm box's buttons, check rows and item pills.

### Fixed (the confirm box)

- `ConfirmBox.show` opens nothing when every file was refused. Before, an
  empty box came up with a send button.

### Fixed (the wide-screen card)

- The card shows the page's header and, at its bottom edge, the tab bar, the
  page's bottom slot and the attach panel. Before, it drew the page alone: no
  way to another page, and nothing to send a selection with. What stands at the
  bottom rises over a keyboard by the part of it that covers the card.

### Changed (the Files page's refusals and look)

- `AttachFileSelection` says each refusal as `FileRefusal.host` of its
  `AttachRefusal`, and `attachRefusalOf` reads it back unchanged. `picks` names
  the files and the library items picked through it; `orderOf` answers for
  every pick.
- A picked file that does not open is refused first, as
  `AttachRefusal.unreadable`. `FilesPage.create(opens:)` and
  `AttachFileSelection(opens:)` replace the check (a test over files that are
  nowhere on the disk).
- `AttachFileSkin.of`, `tokensOf` and `labelsOf` take the browser's `style`
  in place of its `policy`; `AttachSheetPolicy.fileBrowserStyle` is new.
- Files picked from elsewhere are listed at the root, and a search that did
  not run says so.

### Added (the Files page's refusals and look)

- `FilesPage.create(noticePicture:)`: the host's picture over the page's own
  words in an empty state.

### Changed (the Files page is a file browser)

- `FilesPage.create` hosts `mpx_ui`'s file browser and requires a `source`
  (`FileSource`); `recent` is now `recents`, a list of `RecentFiles` asked in
  order. New and optional: `search`, `actions`, `thumbnailOf`, `notice`,
  `onOpenSettings`. `RecentFilesSource` is removed.
- A photo or video of the gallery root joins as a file and no longer turns the
  whole send into files. Where the platform sends a tapped file at once, and
  in an open for one item, the page selects it and sends.
- `AttachInteraction.filesUnavailable` (a folder or the system file picker
  did not open): a host's exhaustive `switch` gains a case.

### Added (the Files page is a file browser)

- `AttachFileSelection`, `AttachFileSkin`, `AttachSheetPolicy.fileBrowser`.
- `AttachPageScope.headerLeads`: the page's header items bring their own back
  button, so the pinned bar draws no close button. Code that implements
  `AttachPageScope` gains a setter.
- `AttachMenu.show(byHold:)`: the long-press feedback for a menu a held press
  opened.

### Changed (the confirm box's file rows)

- A file in the confirm box is drawn on mpx's `FileRow`: a badge in the
  colour of its extension (or the host's picture, for media sent as a
  document), the name cut in the middle and clear of the remove control, and
  the size under it. Before, it was a grey tile with an icon and the name
  alone, cut at its end. `ConfirmBoxSlots.thumbnail` is no longer asked
  for a document's or an audio file's picture.
- Its colours are the attach tokens' (`AttachTokens.files`), the Files page's
  own.
- `ConfirmBoxRowStyle` has `height`, `badge` and the row's measures from them
  (`file`), in place of the two layouts, the disc and the name and size styles
  (`ConfirmBoxRowLayout` is gone). A larger text scale grows the row; its
  buttons stand in the middle of it.

### Added (what a page places at the sheet's bottom)

- `AttachPageScope.bottomSlot`: the page's widget over the soft keyboard (or
  the safe area) and above the attach panel, which it rises with as the
  first item is selected. `AttachPageScope.tabBarHidden`: the tab bar away
  while the page is shown, on its hide motion. Both are the page's own, so a
  page can put a search field at the bottom without touching the others.
  Code that implements `AttachPageScope` gains two setters.
- `AttachPanelReveal.slot`: what stands above the panel's place.

### Added (a library item of kind file)

- A library photo or video picked to go as a file (`AttachItem.asFile`) is
  prepared from its original as it is, whatever the send options say, beside
  media prepared as media.
- The download of such an original from the cloud is its progress:
  the handle of `AttachPreparation.startSource` tells it, `prepareInput` takes
  an `onProgress`,
  `prepareAll` counts it into the share done, and `AttachMediaPreparation`
  tells it on the publish job's handle. Before, the item stood at nothing
  until it was whole.

### Fixed

- `AttachEditor` without a `textLook` starts a text as the platform's policy
  has it, smaller on desktops. It gave every platform the phone's size.

- While a box prepares a send no drop cards come over it, and files that arrive
  then, dropped, promised, pasted or picked, are told to
  `ConfirmBoxController.onDropRefused` (`DropRefusal.notHere`). They were lost
  without a word.

- A box that is given up while it prepares a send ends once: the preparation
  that ended while the box was leaving closed the page under it.

### Added (a box of the host's own)

- `ConfirmBoxStyle.shortcuts` (`ConfirmBoxShortcut`, with `EditKeys` of
  `mpx_editor`): the keys of the box, as `EditPolicy.shortcuts` are the
  editor's. On a Mac Cmd+O adds, no longer Ctrl+O; elsewhere the other way
  round.
- `ConfirmBoxController.onOutcome` and `cancel`: the controller remembers the
  options, prepares the items and ends the box, so a host's own box only
  listens.
- `ConfirmBoxAlbum` is exported, with `ConfirmBoxAlbumDrag`: the clock, the
  scrolling at the edge of the list and the drop into the selection.
- Breaking: `DropTargetsPolicy.copyWith(opensAfter:)` takes a getter, so that
  `() => null` clears it.
- Breaking: the full constructor of `ConfirmBoxStyle` takes `shortcuts`, that of
  `ConfirmBoxGroupStyle` `heldCursor`, that of `ConfirmBoxColors` `selection`.

### Changed (the parts of the box)

- `AttachSheetPolicy.macOS`, which `forPlatform` picks there: the closed hand on a
  held picture is its `ConfirmBoxGroupStyle.heldCursor`. A host that extends
  `AttachSheetPolicy$Desktop` for macOS too extends `AttachSheetPolicy$MacOS` to
  keep it.
- The box is a box of a `ChromeBoxLayer`.
- A finger that lands beside a button over a picture sees the button's press.
- The icons are the chrome's (`ChromeIconId.image`, `video`, `music`, `file`,
  `timer`, `spoiler`, `delete`), so a host's registry changes them.
- The room beside a file's name follows the buttons there are: the box of an
  edited message has one.
- The web's options menu opens at its button, not at the corner of the window.

### Changed (what the send box knows, and its numbers)

- `ConfirmBoxController.readFacts` reads the size of a picture and the size and
  length of a video that was dropped or pasted; `AttachFactsReader` does it for
  files. The box waits for it for at most `ConfirmBoxStyle.wait` before it comes
  in, so no picture changes its place as the box opens.
- A photo smaller than the box is shown as large as it is; a video or a GIF is
  still enlarged (`ConfirmBoxSingleStyle.fit`, `minWidth`).
- The list scrolls while a picture is held near its edge
  (`ConfirmBoxGroupStyle.scrollEdge`, `scrollSpeed`), and a held picture stays in
  the hand when the wheel scrolls.
- The scrollbar has a track (`ConfirmBoxColors.track`, `trackHover`). Lighter
  plates on pictures and a lighter shadow; 13 for what is typed; corners of 4 on
  the buttons.
- The caption's caret and selection have the accent, not the app theme's colour.
- Breaking: the full constructors of `ConfirmBoxStyle`, `ConfirmBoxSingleStyle`,
  `ConfirmBoxGroupStyle` and `ConfirmBoxColors` take the new values.
- Breaking: `ConfirmBoxDialogStyle.text` is `name` and `caption`.

### Changed (the editor's form)

- Breaking: `AttachEditor.skin` is nullable. Without one the editor opens in the
  platform's own form: a window with floating bars on desktops, the phone's or
  the web's form elsewhere. A host's skin starts from
  `EditorLook.forEnvironment` to keep it.

### Changed (the album in the send box)

- A picture of a group is dragged both ways: all shrink, their buttons fade, the
  two beside the gap go apart, and the drop settles into its place. It can be
  caught again on its way. A finger holds it first.
- Pictures and the box's height settle as a ratio gets known.
- Pictures show play, their length, GIF, HD, the chosen quality, the timer and a
  spoiler's cover.
- The words of the footer are cut only where they do not fit in the row.
- `ConfirmBoxStyle.group`, `badges` and `spoiler` hold the values.
- Breaking: `ConfirmBoxStyle.reorders`, `AttachSheetPolicy.boxReorder` and
  `ConfirmBoxReorder` are `ConfirmBoxStyle.group` (`ConfirmBoxGroupStyle`).
- Breaking: `ConfirmBoxGroup.nearest` is gone.

### Changed (the desktop's box of an edited message)

- With `isReplacing` the desktop's box says Save and has no title, no Add, no
  delete and no send menu; `ConfirmBoxStyle.edit` (required;
  `ConfirmBoxEditStyle`) holds its values, null keeps the titled box, as on
  the web.
- `ConfirmBoxController.saveDenial` is asked at Save: its words show under the
  caption (`error`) and the box stays open.
- One file dropped, pasted or picked takes the item's place under the same
  spoiler; several take none. Ctrl/Cmd+E opens the editor, Ctrl/Cmd+O the
  item's menu.
- `ConfirmBoxController.submit` is the button that ends the box, as a value.

### Changed (the send box on the desktop)

- Files dropped on the open box and media pasted into its caption are added to
  it (`ConfirmBoxController.dropSource`, `onDropRefused`,
  `AttachSheetHost.captionClipboard`, `filesOfPasted`).
- The footer is a line field with Add, Cancel and Send. `footer:
  ConfirmBoxFooter.island` brings the island back; the web keeps it.
- A photo or video on its own keeps its ratio. A file shows its size and own
  caption; a click on its name renames it.
- An item has a menu (its button or a right click): replace, edit, rename,
  caption, spoiler, timer, delete, and a host's own entries. A click on a photo
  or video edits it.
- The dots at the top and a right click on Send open the send menu.
- The title counts photos only when all are photos; else it counts files.
- `AttachSheetHost.createCaptionPopup` gives the caption an emoji panel.
- `hintStore` counts how often the editor was opened: the hint that a photo can
  be edited goes after a few times.

### Changed (the style of the box)

- `ConfirmBoxStyle` holds every size, colour, text style and motion of the box,
  in parts (`ConfirmBoxHeaderStyle`, `ConfirmBoxRowStyle`,
  `ConfirmBoxFieldStyle` and others), each with `copyWith` and a `$Desktop`
  preset.
- Breaking: its `singleMediaMaxHeight` is `single.maxHeight`; `fileRowHeight`
  and `fileThumb` are `row.height` and `row.badge`.
- Breaking: `ConfirmBox.show` takes `slots: ConfirmBoxSlots(...)` in place of
  `groupPreview` and `thumbnail`. `groupLayout` gives the places of a group's
  pictures; the box draws them.
- `AttachMenuEntry.checked` puts a tick on an entry.

### Fixed (drops)

- `AttachDropOverlay` lays its cards over its child, not over all the room the
  child was offered.

### Changed (the drop cards)

- `AttachDropOverlay` shows the cards that fit what is dragged: two for photos
  and videos, one for a file, mixed files or a folder, none for a link or a
  file over the limit. They fade in and out from where they are, and hide at
  once on a drop. Where the words of one do not fit, all cards' words shrink
  alike.
- `DropZonePolicy` picks the cards, `DropZoneStyle` their look and motion,
  `cardBuilder` replaces a card. `AttachSheetPolicy` has the presets:
  `dropZones`, `boxDropZones`, `dropZoneStyle`.
- Breaking: `boxOpen` is gone (give `policy.boxDropZones(...)` as `zones`), and
  `onDrop` gets the `DropZone`, whose `meaning.asFiles` is the former `asFiles`.
- A picture without a file and a file its source writes only after the drop get
  cards of their kind.
- `AttachDropOverlay.onRefused` hears of every refusal: files let go where no
  card takes them, too large ones and things that do not go together too. A
  link is still refused by the pointer alone.

### Added (files dragged over a chat list)

- `AttachDropTargets`: the place under a drag is lit, opens when the drag rests
  on it, and takes the files let go on it. `DropTargetsPolicy`
  (`AttachSheetPolicy.dropTargets`) says whether and after how long;
  `DropTargetsSession` is the same without widgets.

### Fixed (edited videos)

- The size of an edited video is held to the limit with the margin of the
  policy its editor had, not always the phone's.
- A muted video names no cover: it goes as an animation.

### Fixed (the confirm box)

- A file put in the place of an item is held against the size limit as it is
  sent.
- Under a finger an item's buttons take the touches around them.

### Changed (a kept draft)

- A draft that could not be read is left alone: the open neither writes over it
  nor drops it.
- `AttachDraftSession.read` asks `remake` for a photo whose file is gone
  (`AttachSentEdits.makeOf`) and gives the items whose edit stays lost to
  `onEditsLost`. With `AttachEditor.lostEdits` the sheet and the box tell it,
  as `AttachInteraction.editsLost` (breaking for a host that switches over the
  interactions).

### Added (a photo with something moving)

- A photo with an animated sticker or emoji over it goes as a short video
  without sound: an animation in the limits, the albums and the confirm box.
  It is made from the edit's own files, so its original may be gone.
  `AttachEditResults.isMadeAsVideo` tells which items a publish job makes into
  a video.
- Without `AttachVideoEditing`, or where the selection takes no animations,
  what moves stands still in the photo.
  `AttachInteraction.motionLost` says so for the confirm box's editor
  (breaking for a host that switches over the interactions).
- `AttachEditor.onDisposed`: called once the editor is gone with its surfaces,
  for what the host made for it.

### Added (a lost edit)

- `AttachSentEdits` keeps the edits of what is sent until it is uploaded, so an
  edited photo whose rendered file is gone is made again from its recipe and
  its original: give its `make` to `AttachPreparation` as `remakeEdited`. Where
  it cannot be made it answers `lost`; ask for another photo only then, and say
  that the edit is gone.

### Added (the confirm box's pictures and titles)

- The confirm box draws the picture of what was picked, photos, GIFs and
  videos, sent as media or as files: give it an `IntakeItems` whose `route` is
  in the asset pipeline's fetcher chain. Without one it shows an icon.
- `ConfirmBoxController.isReplacing`: the title says what takes a sent item's
  place.

### Added (a chosen quality is shown)

- `AttachVideoEditing.excerpts` shows a video in the quality the user chooses,
  over the original while it plays; `AttachVideoFiles.route` finds its files.
- `AttachWorkFiles.sweep` deletes the files an earlier run left in a work
  folder, unless something names them.
- The still of an edited video is the thumbnail of the prepared file.
- `AttachEditor.onUnfinished` also tells of what was made in a tool still open
  when its page went: say that the change was not kept.

### Changed (a confirm box of one item)

- `ConfirmBoxController.addFiles` takes the first file where the limits allow
  one item, and takes a picture as a file where they allow no media.
- `ConfirmBox.show(onGone:)` tells when the box is off the screen: dispose its
  controller there. Disposed with the outcome, it could be drawn once more.

### Added (video editor)

- Videos are edited where they are picked too: an `AttachEditor` with
  `AttachVideoEditing` (the viewer's players and a probe) takes videos of the
  library, of the camera and of the confirm box (`AttachVideoFiles`).
- `AttachPreparation` prepares an edited video from its source with its edits,
  after a retry and a restart too, and fails it when they cannot be applied:
  it is never sent as it was picked. `AttachPreparation.started` and
  `startSource` tell the progress and take a cancel, and so does
  `AttachMediaPreparation`; edited videos are prepared there one at a time,
  beside the photos.
- The confirm box leaves edited videos to the publish jobs
  (`prepareAll(leavesEditedVideos: true)`): a host prepares the items that are
  not among `AttachOutcome$Send.prepared`.
- An edited item over the file size limit is refused at the send.
- `AttachInteraction.editNotFinished` (a new case for exhaustive switches).

### Changed

- A chat's rights are read by what an item is sent as: a video muted in the
  editor is an animation.

### Added (photo editor)

- Photos are edited where they are picked: in the Gallery's viewer, the
  camera's viewer and the confirm box, through the `AttachEditor` a host
  passes to `AttachSheet.show` or `ConfirmBoxController`. The grid, the
  selected preview, the viewer and the box show the edited photo, and the
  edited photo is what is sent.
- Send and close wait for an edit still being finished; a send whose edit
  failed does not go.
- `AttachEditFiles`, `AttachDraftSession`, `AttachEditResults`,
  `AttachEditOp`; `AttachPreparation.withPreparer(edits:)` and
  `AttachPreparation.fileNameOf`.
- `AttachInteraction.editNotOpened` (a new case for exhaustive switches).
- The captures of a restored draft are listed ahead of the library.


- A back with a menu over the sheet (the send menu, the overflow menu, the
  albums) closes the menu alone; it closed the sheet too.
- The attach sheet's route opts out of the chrome sheet's default pull
  (`draggable: false`): the sheet's own drag moves it, and no second owner
  translates it under the same finger.
- The Gallery page's album switcher opens its list in the sheet's classic
  chrome menu (`AttachMenu.presentAlbums`, through the library picker's
  `albumMenu` seam): dropped from the switcher at its start, a row per album
  with its 30 cover, its name and its count, by a tap or by a press slid
  down out of the switcher and lifted on an album. Before, it was mpx's own
  list in a pushed route.

- The sheet's menus (the send button's held menu, the overflow menu, the
  confirm box's menus) are the classic chrome menu instead of a pushed route
  of plain rows: the send menu stands above the button and opens as the
  context popup over a light dim, the others drop over their control. A
  row runs as the menu starts to close (it ran after the close), and its
  key is `ChromeMenuRow.keyOf('attach-menu-<id>')` (it was
  `ValueKey('attach-menu-<id>')`). `AttachMenu.show` takes a `look`.

- The Gallery's camera cell and the capture surface turn with the
  interface through the whole open: a camera opened in landscape stands
  upright after a turn to portrait, the half turns between the two
  landscapes included, and the cell shows the turn it is at when the
  surface closes. The camera session now follows the display (mpx_capture);
  it used to keep the rotation it opened in. Needs the mpx pin that carries
  it.

- The Gallery tells its picker how far the pinned bar covers the grid's top
  (`LibraryPicker.chromeOverGrid`). The picker's viewer then flies under
  the sheet's bars (the pinned bar, the caption and send bar) as the cells
  do, through the flight layer the picker mounts over its grid inside the
  sheet's glass source: a cell half under a bar opens and lands with no
  seam at the bar's edge.

### Fixed (library items sent from iOS)

- An item sent as it is (a video without compression, a photo kept as
  made) is copied into `AttachPreparation.outputDirectory` even when that
  folder is not there yet: the folder is made first. Before, the copy
  failed and the item was not sent.
- A library item's facts carry the original's file name and size
  (`LibraryAsset.name`, `byteSize`), so a send as a file names and sizes
  its row before the original is read. Before, a library item had no name
  and no size on any platform, and an iOS one no type either.
- `AttachPreparation.prepareSource`: `prepareInput` for a caller that
  must say why a library source could not be read, failing with a
  `PreparationFailed` of `sourceLost` (the asset is gone), `network` (a
  cloud original did not download) or `unavailable` (no library).
  `AttachMediaPreparation` fails a publish job's item with it, so the
  outbox reads a lost source or the network; before, every such item
  failed `unreadable`, read as `unknown`.

### Fixed (touches after a close)

- The screen under the sheet takes touches as soon as the sheet's close is
  out of sight. Before, an iOS close (a pull, a flick, a close the content
  asked for, a morph back into the attach button) kept its route and its
  barrier up for 1.2 to 2.5 s after the sheet had gone, while its spring
  crept the last fractions of a pixel, and every tap in that time was lost.
  A close spring now ends once the sheet is below the bottom edge, and the
  sheet's springs rest within a physical pixel of their end. A timed close
  (Android's) still runs its whole duration.

### Fixed (the camera page)

- A send from the camera no longer plays the camera's morph back into its
  cell: the camera goes the platform's way for a send
  (`CaptureSurfacePolicy.sendExit`), at once on Android, slid down on iOS.
  The close button still morphs back.
- The shots counter above the shutter counts the attach selection by kind,
  the shots and the strip's album picks alike, and changes with it. Before,
  it counted the kept shots only, so a pick from the strip changed nothing.

### Added (camera shots in the gallery)

- `GalleryCamera.gallerySaver` and `galleryAlbum`: a send also saves the
  camera's shots to the device's gallery, as the attach policy's
  `captureGallerySave` says (every shot of the open on a send from the
  camera on Android, the shots the send carries on iOS, none elsewhere),
  never a shot sent with a timer. Each shot's file is leased from the
  capture cache; an unsent shot's bytes go once its save is done. No
  saver, no save: a host whose chat keeps its media in the app passes
  none. A failure is journaled (`capturesSaving`, `capturesSaved` in the
  `attach` category), never shown: the send went through.

### Fixed (a send from the camera's viewer)

- Send in the viewer the camera opens on its shot now sends at once: the
  viewer, the camera and the sheet close together. Before, the sheet's close
  waited under the full-screen camera, where its motion does not tick, so
  Send seemed to do nothing. Back out of the viewer then took the shot back
  and deleted its bytes, and the send that went through when the camera
  closed carried a shot that could no longer be read. A close asked while a
  surface hides the sheet now closes the surfaces over it first, and a
  viewer that closes with a send no longer takes the camera's shots back.

### Added (the `attach` diagnostics events)

- `AttachSendOp`, the operations of the `attach` category
  ([ADR 050](../../docs/adr/050-diagnostics-events.md) amendment): a
  capture stored, selected and released, Send pressed and its result, the
  sheet's close (with how many surfaces it closed over it), and each sent
  item's source read at preparation (a warning when a capture's bytes are
  gone). Kinds, counts and outcomes only; a capture is correlated by its
  local key.

### Changed (change signals are Flutter foundation's)

- **Breaking:** `listen` is no longer a dependency. `AttachCapabilities.capabilities`
  is a `ChatCapabilitiesSource` (the same `package:listen` value, named by
  `chat_capabilities`), and `attachLimits` returns a Flutter foundation
  `ValueListenable<AttachLimits>`. Code that kept the limits as a `listen`
  type keeps them as foundation's; a host passing its capabilities changes
  nothing. The selection's changes reach the files page through
  `chrome_foundation`'s `ListenableBridge`, which replaces the internal
  `SelectionListenable`.

### Added (the sheet's and the library viewer's bars are surface bars)

- The sheet's bottom bar and the library viewer's caption slot report themselves as their surface's bottom bar (`ChromeSurfaceBar`). A host's notice raised while either is up then stands above that bar.

### Changed (keyboard across surfaces)

- `ConfirmBox.show`, `AttachMenu.show` and the files page's gallery close a
  raised keyboard as they open, and closing them gives nothing back
  (`SurfaceKeyboard.closeForOpen`). `AttachSheet.show` is unchanged: the
  sheet takes the keyboard's place through its host's hand-over.

### Fixed (open while the host's keyboard goes)

- Opened from a host whose keyboard is up, the sheet springs up from the
  bottom edge like any open. Before, it read the host's closing keyboard
  as its own: the rest rose over the window above it and the sheet jumped
  to it on the first frame. The sheet now answers only to a keyboard raised
  inside it; the inset that is up at open counts once it has gone or when
  it rises again. The rest follows the keyboard only while that keyboard
  is up.

### Fixed (selection header after the camera)

- The Gallery's selection header follows a selection cleared while a page
  covered the sheet. Before, a capture that landed and was discarded under
  the camera and its viewer left the header reading "1 photo selected"
  once they closed, until the next change of the selection.

### Added (send origins)

- `AttachOutcome.send` carries `origins`: the global rect of each item's
  grid thumbnail on screen as the user sent, the smaller picture of a
  picked cell where the platform draws one; a cell scrolled off, even if
  still built, has none. `originsOf(plannedSend)` lists them by the planned
  send's item order. `AttachSendController.sentOrigins` holds them from
  the send.

### Changed (review, breaking)

- The public top-level functions are members of their types:
  `deriveAttachLimits(capabilities)` is `capabilities.attachLimits`,
  `attachLimitsOf(listenable, chatId:)` is `listenable.attachLimits(chatId:)`
  (a `select` with `onValue`, no listenable of its own),
  `mediaKindOf(kind)` is `kind.mediaKind` and `attachKindOf(kind)` is
  `kind.attachKind`.
- `AttachOp` (`limitsDerived`, `pickerOneSend`) replaces the same names in
  `CapabilitiesOp`; category and names are unchanged.
- `AttachCapabilityGate.denialText(form:)` takes an `AttachDenialForm`
  (`galleryPage`, `filesPage`, `filesEmptyState`) in place of a string.
- A guarded repeat of a tap on a denied kind still reports `denied`, with
  `repeated: true`, and skips the host's hook.
- The trace section `chat_scroll_view.capabilities.deriveLimits`.
- `AttachDeniedPage` names its measures (`textSize`, `emptyStateSize`,
  `textPadding`, `emptyStatePadding`).

### Added (denied forms and one-send mode)

- `AttachCapabilities` (the chat's capabilities, the host's
  `CapabilityFeedback`, the chat id), taken by `AttachSheet.show`,
  `ConfirmBoxController` and `AttachSendController`. The open's
  `AttachCapabilityGate` (`AttachSendController.capabilities`) narrows the
  selection's limits live; `const ChatCapabilities()` changes nothing.
- Denied forms: the Gallery page shows `AttachDeniedPage` when photos and
  videos are both denied on a policy with `galleryDeniedPage` (Android), and
  keeps the grid with the denied kinds not selectable otherwise (iOS). The Files
  page shows the denial text when files are denied, in the policy's
  `deniedForm` (`AttachDeniedForm.text` / `emptyState`). A tap on a denied kind
  reports `onDenied` once per `AttachCapabilityGate.deniedGuard`; the confirm
  box reports each refused file.
- A kind denied mid-pick: the picks stay selected and are marked, and the send
  is refused through `onDenied` with the picker open and the caption kept.
- One-send mode under a slow mode: the selection caps at the album size, and a
  selection that would go as several sends is refused with the new
  `AttachInteraction.oneSendRefused`. `pickerOneSend` is reported on each
  change; `limitsDerived` gains `oneSend`.
- `AttachSendController.refused(item, reason)` raises a refusal to the right
  hook; `AttachPickerSelection.onItemRefused`.

### Changed

- `AttachInteraction` gains `oneSendRefused`: a host that switches over it
  exhaustively adds the case.

### Added (derived limits)

- `deriveAttachLimits` and `attachLimitsOf` build `AttachLimits` from a chat's
  capabilities; `const ChatCapabilities()` gives `const AttachLimits()`. The
  constructor and fields stay.

### Fixed (sheet polish, Android)

- The picker viewer's Send carries no count on Android, as the
  reference's viewer (`AttachPanelStyle.viewerSendShowsCount`,
  `AttachCaptionBar.showsCount`, `AttachSendButton.showsCount`). The
  sheet's Send keeps its count.

- With a pick at the sheet's top no strip shows under the page: the
  content's height grows with the header's upward growth, so its bottom
  stays on the screen's bottom.
- With a pick, the status bar band fills with the pinned bar once the
  line is crossed, on its time, not by the distance to the top.
- The open and close travel as the reference's container does
  (`AttachSheetPolicy.openFrom`, `closeTo`): the spring starts a whole
  height below the rest, and the close goes down a whole height, the
  keyboard's, 10 and the navigation bar's over its 250 ms.

### Changed (reaching the top, Android)

- The pinned bar turns on once the sheet's top is within 44 of the status
  bar (the list's first row within 68), either way, and plays out on its
  own 180 ms. The edge runs up to the status bar and the corners square
  with it, while the content keeps following the finger. It no longer
  needs the sheet fully raised.
- Docked, the first row stands 7 under the pinned bar (56): the sheet's
  top stands 39 under the status bar and its edge bleeds up to it
  (`AttachSheetPolicy.topBleed`, `pinnedWithin`). The dock zone is
  measured from the status bar, and the fast scroll's inset follows.

### Added (the dock at the top, Android)

- A sheet whose edge is left within 56 (the action bar's height) of the
  top, once its drag and fling are over, docks at the top by itself, as
  the list's smooth scroll: 300 ms and 300 more per viewport moved (at
  most 2000), easing out on a quintic. The edge drawn counts (a header's
  growth). `AttachSheetPolicy.dockMotion`, and `pinSnapZone` 56 on
  Android.
- `grabberCover` and `topExtension` take effect on the next frame even in
  an idle app.
- The Gallery's fast scroll starts its track under the bar pinned at the
  sheet's top: its thumb and date label no longer slide under it.

### Changed (the sheet's rest and the keyboard, Android)

- The resting top is taken over the window's whole height: the first row
  at 2/5 of it (1/3.5 in landscape) plus 4 under the status bar, the
  sheet's edge 24 above it. The band over the grid is 24 with nothing
  selected, with the handle 10 below the edge.
- `AttachSheetPolicy.restRisesWithKeyboard`. On Android the caption's
  keyboard no longer takes the sheet to its top
  (`expandsOnCaptionFocus` is false). The rest is taken over the window
  above the keyboard, and a sheet resting there, or below it, follows the
  keyboard up frame by frame. As the keyboard goes the rest returns and
  the sheet stays where it is. A sheet above the raised rest stays too.
- The selected-items preview keeps clear of the bar at the bottom, as the
  grid does.
- The selection header's band grows upward: the sheet's edge rises 26 as
  the words come and the grid under it holds still
  (`AttachSheetController.topExtension`; never above the sheet's top).
  The words (16, medium) and the menu stand centred in the 50 band.

### Fixed (the page switch)

- Each page on a switch is a sheet of its own: the sheet's background
  stands under its content, moving and fading with it. The page coming in
  covers the one going out as it fades in, instead of showing through
  over it until it vanishes.
- `AttachPageScope.presence`: how present a page is on a switch (the one
  going out gone by 0.7 of the out phase, the one coming in with it). The
  Gallery's live camera preview fades by it.

### Added (the selection header, breaking)

- `AttachSelectionHeaderController`, the selection header's behaviour with
  no widgets: its state (`AttachSelectionHeaderValue`: nothing selected,
  "N selected" by kind, the preview, the pinned bar) from the selection and
  the sheet, and the preview toggle (`togglePreview`, `closePreview`,
  `handleBack`), which ignores a toggle while the grid and preview swap
  still moves (`switchSettled`). The panel owns one
  (`AttachSendController.header`); it replaces `previewingSelection`,
  `selectionPreviewAvailable` and `toggleSelectionPreview`.
- `AttachSheetPolicy.selectionHeader` (`AttachSelectionHeaderStyle`, with
  `copyWith`) holds the host's choices: whether the preview exists
  (`previewEnabled`), from how many picks (`previewFrom`), where it opens
  from (`previewEntries`: the header, the send button's count), whether
  the header shows the selection and where the album switcher stands, the
  close button in the pinned bar, and the motion. `android` is the
  default on Android; `switcherHeader` (the previous header) elsewhere.
- On Android:
  - with nothing selected the header is empty;
  - with a selection it reads "3 photos selected" (videos, media),
    rising into place as it fades in, with the menu growing in beside it;
  - from two picks an arrow follows the words, and a tap on the header
    opens the selected-items preview under "Message preview", and a tap
    goes back;
  - the send button's count only sends;
  - the album switcher stands in the bar pinned at the sheet's top, after
    a close button and before the menu, and fades out while the preview
    shows;
  - the close button goes back from the preview first.
- `GalleryPage.create(headerBuilder:, pinnedItemsBuilder:,
  previewBuilder:)` and `GalleryHeaderParts`: a host's own header, pinned
  items and preview over the same behaviour. The stock skins are
  `AttachSelectionHeader`, `AttachPinnedItems` and `AttachPinnedBar`.
- `AttachSheetController.pinned`: the pinned bar's presence, 0 to 1.
- `AttachSheetController.grabberCover`: a header's share over the grabber.
  The grabber fades by its complement, so on Android it fades out as "N
  selected" fades in over its line.

### Changed (device round 1)

- On Android, with nothing selected, the band between the sheet's top and
  the grid is the handle's 13. It grows by 26 as the selection header
  rises in, and the handle fades out as the words come. The handle stands
  in the middle of the 13 band, 4.5 below the sheet's top (it was 20).
- The grid stays mounted under the selected-items preview, hidden and
  still: back from the preview it is as it was, with its loaded pages and
  its scroll. The preview scrolls on its own controller sharing the
  sheet's drag.
- A drag anywhere on the preview, its empty area below the picks too,
  moves the sheet as on the grid.

### Changed (the pinned bar)

- On Android the pinned bar fades in over 180 ms on the platform's ease in
  and out (it was 380 ms ease out quint), and a part of the way takes its
  share of that time.

### Added (the capture flow)

- The capture surface shows the shots this open keeps: its strip's own
  cells, numbered by the selection (`shotOrder`, `shotSelection`; a tap
  toggles, `onShotToggle`), and its shots counter reads "3 PHOTOS",
  "2 VIDEOS" or "5 MEDIA" from the strings. A camera session's shots join
  the strip only once the viewer's add-photo keeps them, so the first shot
  opens the viewer with no change to the camera's layout; after that, and
  while the strip shows kept shots, each shot joins it as it lands. A tap
  on the counter opens the viewer over the shots and the album, at the
  newest.
- A recording's poster is kept in the capture cache as a still under a key
  of its own and is its thumbnail in the grid (`PickerCapture.thumbnail`);
  it goes with the recording. The shots after a recording land after it.
- Back from the camera's viewer (the first shot's, or the counter's)
  takes the camera session's shots back, however many: they leave the
  captures, the strip, the selection and the capture cache. Shots of an
  earlier camera session stay. Only add-photo keeps them.
- The camera viewer's caption leads with add-photo while the keyboard is
  down (the panel button takes its place with the field focused or the
  panel up). A tap goes back to the camera and keeps the shot; a tap while
  the caption is open does nothing. There is no add-photo when one item is
  all the selection takes.
- `AttachCaptionBar.addMore`.

### Fixed (input guards)

- A tab switch is one motion until the new page rests: taps on tabs wait
  through its spring too, not only the out phase. The tab bar no longer
  drops with the sheet's switch drop (`AttachSheetController.jumpTop`
  takes `movesBar`).
- Send sends once per open: a spammed Send, or the send menu after it,
  does nothing more (`AttachSendController.send` answers false).

### Fixed (selection drag raises the sheet)

- A swipe selection held at the grid's bottom edge raises the sheet to its
  top first, then scrolls the grid, as a scroll of the page does. Held at
  the top edge it scrolls the grid back to its start and never moves the
  sheet: a drag while the page holds its own scroll (its physics turn user
  scrolling off) never lowers the sheet, and a selection's end leaves the
  sheet where it is. The grid's auto-scroll is a drag of the page, which
  the sheet's scroll position shares. A finger's drag back past the start
  still lowers the sheet. A jump (an album change, a fast scroll) only
  moves the page.

### Changed (the camera per platform)

- The capture surface takes the platform's policy
  (`CaptureSurfacePolicy.forPlatform` of the theme's platform): Android's
  as before, iOS's modes, lenses and results strip, with the mode names
  from `AttachStrings`.
- A shot removed from the results strip leaves the picker's captures and
  the selection, and its bytes are released; its tile is the capture's
  picture as the grid draws it.
- On the iOS sheet the grid's policy is `LibraryGridPolicy.$IOS`, so the
  viewer also opens on every 10th capture.

### Added (video refusals)

- `AttachInteraction.videoRefused(AttachVideoRefusal)`: a hold on the
  capture surface where only photos may be sent (`notAllowed`; the surface
  takes the kinds the limits allow), or whose microphone was refused
  (`microphone`; the surface asks for it first and records nothing). The
  host gives the bulletin.

### Changed (camera captures, breaking)

- `GalleryCamera.cache` (a `CaptureCache`, required): each shot moves into
  the host's bytes store under a `MediaKey.local`. The shots of an open are
  the picker's captures (`LibraryPicker.captures`): ahead of the library in
  the grid and the viewer, the first opening the viewer on it. Each joins
  the attach selection last, as `AttachSource.captured` of its key's stable
  form (it joined first, by its file path, before). A capture the selection
  refuses stays in the grid and the refusal goes to the host. The sheet
  going without a send releases its captures from the cache
  (`AttachSendController.sent` says what was sent).
- The grid's selection checks a capture by its local key.
- `AttachPreparation.capturedFile` (and `withPreparer(captures:)`) leases a
  capture's file from the cache to prepare it; a capture with no file is
  left out.
- A system camera capture is an `AttachSource.file` of its path.

### Changed (per-item captions)

- The sheet's caption field is the selection's shared caption, both ways:
  a reorder that hands the first item's caption on (Android) loads it.
  Sends carry each item's own caption (`AttachSelection.itemsToSend`).
- The picker viewer's caption is the shown item's: the field has its own
  text, loaded from `AttachSelection.captionOf` as the page changes and
  written through `setCaptionOf` (on Android typing on an item not
  selected selects it; on iOS a set sheet caption is every item's).

### Changed (fast scroll target)

- The gallery's fast scroll drives its grid through
  `ScrollControllerFastScrollTarget`, its month labels looked up at the
  offset of the progress asked; nothing changes on screen.

### Changed (tab press and switch, breaking)

- A held tab ripples instead of a flat wash: `AttachTabStyle.ripple`
  (`AttachTabRipple`: from 0.3 of the tab's longer side at the finger, it
  grows over 225 ms on `Cubic(0.4, 0, 0.2, 1)` to the tab's corners from its
  centre, fades in over 75 ms and, once lifted and grown, out over 150 ms),
  clipped to the tab's stadium. It replaces `pressFade`.
- The Android tab switch is the reference's: for 180 ms the sheet (its
  top, with both pages in it) moves toward the new page's top and drops 78
  while the new page fades in over the old (it paints above it); the old
  one goes and the sheet springs up to the new page's top. Before, the
  pages moved inside a sheet that held still and only then settled.
  `AttachSheetController` gains `topOf(expanded:)` and `jumpTop`. Before, the
  old page faded out alone and the new one faded in on the spring.

### Changed (sampled glass)

- The sheet is a glass source: its background and page (or the card) are
  the `GlassSource` of a `GlassSourceScope` around the sheet, and the bars
  over it, outside the source, sample it instead of filtering the scene on
  every frame. The caption island samples too, so it no longer shows
  see-through while the panel reveals under its fade. The gallery's fast
  scroll label, inside the page, samples a scope of its own around the
  grid. `AttachSheetHost.samplesGlass` (on by default) turns it off.

### Changed (tab bar, breaking)

- The Android tab bar is the reference's: a `GlassMaterial.tabs` stadium 56
  tall, 7 from the sides and above the bottom inset (was a 70 pill 11 from
  the sides); tabs 48 tall 4 inside it, clipped to the stadium; a 24 icon 4
  from the tab's top and an 11 label from 28.33, medium, extra bold when
  shown (measured at 12 for the tab's width, in whole pixels); the shown
  tab in `AttachTokens.tabSelected` on a 9 % stadium that grows from 0.6
  and fades in over 320 ms (decelerate) while the old one shrinks away,
  the others in `tabUnselected`; a held tab washed in `tabPressed`. It drops
  44 (was 36) while the sheet is at its top.
- The bar fades by its glass's own opacity (`GlassSurface.opacity`), the
  tabs and the iOS lens with it, so its glass reads the scene on every
  frame of a show or hide; before, an opacity layer over it left the glass
  see-through until the fade ended.
- `AttachTabBarStyle` gains `bottomPadding`, `pinnedDrop`, `glass`,
  `glassColors`, `colors` (an `AttachTabColorsOf`, by default
  `AttachTabColors.fromTokens`), `tab` (`AttachTabStyle`: icon and label
  layout, weights, the select motion, the `AttachTabIndicator` mark, the
  press wash) and `copyWith`. `height` is the glass's height and
  `innerPadding` the space between the glass and the tabs.
- `AttachPage.selectedIcon`: the tab's icon while its page is shown.
- The main button's sides line up with the tabs'.

### Changed (caption dock)

- The caption's panel is the host's: `AttachSheetHost.createCaptionDock`
  returns an `AttachCaptionDock` (the keyboard's place under the bar, the
  panel that can take it, the swap, back), replacing `buildCaptionPanel`.
  A bar on a dock stands at the bottom (`AttachSheet.bottomBarHoldsKeyboard`)
  and pads what the dock's place leaves; with no dock it stands on the safe
  area and the keyboard's inset. The sheet's own caption panel code
  (`AttachCaptionPanelSlot`, the toggle, the keyboard-height tracking) is
  gone.

### Changed (caption bar)

- The caption is the chat's composer island (`ComposerView` with the
  caption hint and limit) floating over the page in the composer's fade,
  with Send beside it, in the sheet, the viewer and the confirm box.

### Fixed (text style)

- The send menu, the overflow menu, the discard question, the gallery as
  files and the confirm box routes put a `ChromeTextRoot` at their root;
  every text style starts from `ChromeTypography`.

### Added (selected-items preview, library video)

- A tap on the panel's count swaps the Gallery's grid for the selected-items
  preview (`PickerSelectionPreview`): the picks in their order, a tap on a
  number deselects, a tap on a picture opens the viewer over the picks, a
  long press drags a pick to another place in the order (files and captures
  keep theirs). The count again, back, or an empty selection returns to the
  grid. `AttachSendController.previewingSelection`,
  `toggleSelectionPreview`; `AttachPickerSelection.move`.
- `GalleryPage.create(players:)` / `GalleryView.players`: the viewer's
  videos play on the host's players.

### Added (fast scroll)

- The Gallery grid has a fast scroll thumb with the month of the items in
  view beside it (`viewport_scroll`'s `FastScrollbar`): on Android it shows
  while the sheet is at its top over more than 30 items, on iOS while the
  grid scrolls. `AttachSheetPolicy.libraryFastScroll` and
  `libraryFastScrollMinCount` set it; `AttachStrings.libraryMonth` names
  the month.

### Fixed

- Text in the sheet, its pages, the panel and the confirm box takes the
  chrome face instead of the framework's underlined debug style: the sheet
  is a `ChromeSheetRoute` opened by its content, and the box's page has a
  `ChromeSheetRoot`.

### Added

- `AttachSheet` and `AttachSheet.show`: the mobile container with its scrim,
  resting height, open and close, a drag shared with the page's scroll
  (expand, pin, fling, snap, pull to dismiss), the discard guard, tap above
  to dismiss and the keyboard hand-off; `AttachSheetController` for the
  content below it.
- `AttachSheetPolicy` with the `$Android` and `$IOS` families: geometry,
  springs and timings, the release rule as a pure function, the iOS card on
  a wide screen.
- `AttachSheetHost`, `AttachSheetOpening`, `AttachDiscardQuestion`,
  `AttachOutcome.cancelled`.
- The page contract: `AttachPage`, `AttachPageId` (stock `gallery` and
  `files`), `AttachPageKind`, `AttachPagePermission`, `AttachMainButton`,
  `AttachPageRegistry` and the `AttachPageScope` hooks; `AttachSheet.show`
  takes the pages, keeps each one built for the open and switches them by
  the policy's motion; `AttachSheet.showContent` hosts any content.
- The tab bar per policy (`AttachTabBarStyle`, `AttachTabPopIn`,
  `AttachTabSwitch`): widths, pop-in, edge fade, auto-scroll, permission
  badge, hiding while the selection is not empty, a single tab collapsing it,
  a host page's main button in its place.
- `AttachOutcome.custom(page, payload)`; `AttachSheetController.restTop`,
  `dismissGuard` and `createScrollController`.
- iOS grows the sheet (or the wide-screen card) out of the attach button and
  back into it (`AttachSheetPolicy.morph`, `AttachSheetMorph`) when the host
  passes the button's rect; the tab bars are glass, and iOS marks the shown
  tab with a glass lens that slides and follows a drag (`AttachTabLens`).
- The fling the sheet carries between its rest and its top is
  `viewport_scroll`'s spline fling.
- The attach panel (`AttachSendController`, `AttachCaptionBar`,
  `AttachSendButton`, `AttachPanelReveal`, `AttachOverflowButton`,
  `AttachMenu`, `AttachPanelStyle`): the caption moved from the composer and
  returned on cancel, the counter send button with its bounce, the per-policy
  counter and over-limit refusal, the send menu and overflow entries over the
  model's visibility rules, the send option store read on open and written on
  send, and the swap with the tab bar.
- `AttachOutcome.send(request)`; `AttachOutcome.cancelled` carries the
  caption. `AttachSheetHost.interaction`, `pickSchedule`,
  `openExternalPicker`; `AttachInteraction`; `AttachPageScope.panel`;
  `AttachSheetController.maybeOf`.
- The Gallery page (`GalleryPage`, `GalleryView`, `AttachPickerSelection`)
  on `mpx_ui`'s library grid, the Files page (`FilesPage`,
  `RecentFilesSource`, `IntakeItems`) on `mpx_library`'s intake, and the
  desktop and web confirm box (`ConfirmBox`, `ConfirmBoxController`) with
  `AttachDropOverlay`; `AttachSheetPolicy.$Desktop` and `$Web`
  (`ConfirmBoxStyle`, `ConfirmBoxReorder`), `AttachSheetPolicy.libraryGrid`.
- `AttachSheetHost.pickTimer`; send menu entries for high quality and
  spoiler; Send opens its menu on a right click too.
