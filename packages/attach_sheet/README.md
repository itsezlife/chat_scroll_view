# attach_sheet

The **attach sheet**: the mobile container a user picks media and files to
send from. It owns the window (scrim, geometry, open and close, drag, expand,
collapse, dismiss), the **discard guard** and the keyboard hand-off, each by
a per-platform policy; the content is a page that scrolls on the sheet's
scroll controller, so one drag moves the sheet and then scrolls the page.
On desktop and web the same model goes through the **confirm box**. Depends on `attach_model`, `chat_composer` (the caption field), `chrome_foundation`, `content_model`, `viewport_scroll` (the page's fling the sheet carries) and mpx's `mpx_core`, `mpx_library` (library, file intake, drop), `mpx_ui` (library grid, file browser, file row), `mpx_editor` (the photo editor) and `mpx_capture`.

Decisions: [ADR 046](../../docs/adr/046-media-picker.md).

## Types

| Type | Role |
| --- | --- |
| `AttachSheet` | The container. `AttachSheet.show(context, policy:, selection:, pages:, host:, opening:)` pushes it with its pages and tab bar and completes with an `AttachOutcome`; `AttachSheet.showContent(builder:, header:, bottomBar:)` pushes it around any content, whose `builder` gets the sheet's scroll controller (also the `PrimaryScrollController` below the sheet). |
| `AttachPage`, `AttachPageId`, `AttachPageKind` | One page: id, tab label and icon, builder, kind (`selection` adds to the attach selection; `host` finishes with its own payload), an optional `AttachPagePermission`. `AttachPageId.gallery` and `.files` are the stock ids. |
| `AttachPageRegistry` | The pages of one open, in tab order, and the one it opens on; built by the host from its rights. |
| `AttachPageScope` | A page's hooks: `isActive` (its `onShow` / `onHide`), `scrollController`, `requestExpansion`, `panEnabled`, `topOffset`, `headerItems`, `headerLeads` (they bring their own back button), `bottomSlot` (a widget over the keyboard, above the attach panel's place), `dismissGuard`, `onScrollToTop`, `mainButton` (`AttachMainButton`), `tabBarHidden`, `panelHidden`, `finish(payload)`. |
| `AttachTabBarStyle`, `AttachTabStyle`, `AttachTabColors`, `AttachTabIndicator`, `AttachTabRipple`, `AttachTabPopIn`, `AttachTabSwitch` | The tab bar's geometry, glass, colours (the theme's `AttachTokens` by default), tab layout and mark, hide motion, pop-in and badge rule, and the page switch motion, per policy; a policy subclass restyles it with `super.tabBar.copyWith(...)`. A page's `selectedIcon` is worn while it is shown. |
| `AttachSheetController` | `AttachSheetController.of(context)` below the sheet: `top`, `isExpanded`, `expand`, `collapse`, `requestDismiss` (asks first with a selection), `close`, `dismissesOnTapAbove`, `panEnabled`. |
| `AttachSheetPolicy` (`$Android`, `$IOS`, `$Desktop`, `$MacOS`, `$Web`) | Geometry, motion, release rule, snap, discard wording, keyboard rules; `forPlatform` / `current`. Not sealed: extend a stock family to change a value. `release` is a pure function of `AttachSheetReleaseInput`. |
| `AttachSheetMotion`, `AttachSheetMorph` | `spring(SpringDescription)` or `timed(MotionSpec)`; the morph's channels out of and back into the attach button. |
| `AttachSheetHost`, `AttachSheetOpening` | What the sheet tells its host (`opened`, `closed`, `restoreKeyboard`) and asks (`confirmDiscard`); the opening carries whether the keyboard was up and the attach button's rect. |
| `AttachDiscardQuestion` | The stock question in the policy's `AttachDiscardWording`. |
| `AttachSendController` | The **attach panel**'s state, one per open: the caption (`ComposerController`, the host's composer text at open), the `SendOptions` (restored from a `SendOptionStore`, saved on send), the send and overflow entries that show (`sendMenu`, `overflow`), `send`, `runSendMenu`, `runOverflow`. A page reaches it as `AttachPageScope.panel`. |
| `AttachCaptionBar`, `AttachSendButton`, `AttachPanelReveal`, `AttachOverflowButton`, `AttachMenu` | The caption field with its counter and the counter send button (tap sends, long press opens the send menu); the panel taking the tab bar's place while something is selected; the header's overflow button; the small menu both open, and the album switcher's list (`AttachMenu.presentAlbums`). |
| `AttachPanelStyle`, `AttachSendButtonStyle`, `AttachCountBounce`, `AttachSendMenuItem`, `AttachOverflowItem`, `AttachHaptic` | The panel's values per policy. |
| `AttachInteraction` | `captionTooLong(over:)`, `refused(reason)`, `oneSendRefused()`, `videoRefused(reason)`, `filesUnavailable()`, `editNotOpened()`, `editNotFinished()`, `editsLost(items:)`, `motionLost(loss)`: what the host gives feedback for. |
| `AttachCapabilities`, `AttachCapabilityGate` | The chat's rights over one open (capabilities, `CapabilityFeedback`, chat id), passed to `AttachSheet.show` or `ConfirmBoxController`; the gate (`AttachSendController.capabilities`) narrows the selection's limits live, reports attempts at a denied kind through `onDenied` (once per guard window for a tap) and gives the pages their denial texts. |
| `AttachDeniedPage`, `AttachDeniedForm` | A page's content in place of a denied kind: the host's text as a plain page or an empty state, by the policy's `deniedForm`. It scrolls with the sheet and stands where the sheet at rest shows it. |
| `AttachOutcome` | `cancelled(caption)`, `send(request)`, `custom(page, payload)`. A send carries the **send origins**: each item's thumbnail rect on screen as the user sent (`origins`), and `originsOf(plannedSend)` lists them by the planned send's item order, null for an item without one, for the outbox to key by its media item ids. |
| `AttachFloatingHeader`, `AttachFloatingHeaderStyle`, `AttachFloatingHeaderState`, `GalleryHeaderPage` | The Gallery header floating over the grid (iOS), its values and its state table: display, selection, scroll and album switch in, the parts shown out. |
| `AttachGalleryStyle` | The Gallery's banners, states, placeholder and camera icon per policy. |
| `GalleryPage`, `GalleryView`, `AttachPickerSelection` | The stock Gallery page: `mpx_ui`'s `LibraryGrid` over the device library, its picker selection over the attach selection (shared order numbers, the cap and kind gate, refusals raised as attach interactions), the overflow menu in the header, the host's camera slot, a fast scroll thumb with the month in view. While there is no grid (access asked for, denied or restricted, media not allowed, albums being read, a failed read, an empty album) one state takes its place: it scrolls with the sheet and stands clear of its bars. `GalleryStatePicture` (`statePicture` here, `galleryPicture` on the Files page) puts the host's picture over a state's words. |
| `FilesPage`, `IntakeItems` | The stock Files page: `mpx_ui`'s file browser in the policy's form (`AttachSheetPolicy.fileBrowser`) over the host's `FileSource`, recent sources in order, optional `FileSearchSource`, intake and library. Its header is the page's pinned header, its picks join the attach selection as files, a delivered file is selected and sent. Slots: host rows, thumbnails, empty states, the gallery level's state picture. `IntakeItems` maps intake files to attach items. |
| `AttachFileSelection` | The file browser's selection over the attach selection: one order, the limits' and the cap's refusals. |
| `AttachFileSkin` | The attach strings and tokens as `mpx_ui`'s file browser and file row take them (`of`, `rowTokensOf`, `sizesOf`, `press`). |
| `ConfirmBox`, `ConfirmBoxController`, `ConfirmBoxView`, `ConfirmBoxSlots` | The desktop and web modal: title, previews from the send plan (groups, single media, file rows), options (desktop checkboxes with Remember, web More menu), reorder (desktop), per-item actions, the caption, the send menu, keys. `addFiles`, `pickAndAdd`, a drop and a paste into the caption add to the open box. A host's own box sets `onOutcome` while it is up, and has `submit`, `cancel` and `preparing`. |
| `ConfirmBoxAlbum`, `ConfirmBoxAlbumDrag` | The pictures of a media group and the hand that moves them, without widgets: places at each moment, the clock, scrolling at the edge of the list, the drop into the selection. |
| `ConfirmBoxGroupLayout`, `ConfirmBoxGroup` | Where the pictures of a group are; `ConfirmBoxGroup.squares` is the stock strip. Give the layout of your messages for an album that looks as it will be sent. |
| `AttachCaptionPopup` | The host's emoji panel over the box's caption. |
| `AttachEditor` | The editor of one open over its selection: passed to `AttachSheet.show` or `ConfirmBoxController`, it edits in the viewer, the camera's viewer and the confirm box. An accepted edit goes onto the item (`edits`, `derived`), and the item joins the selection; `settled` is what a send and a close wait for. Without a `skin` it opens in the platform's own form; a skin of yours starts from `EditorLook.forEnvironment`. |
| `AttachVideoEditing` | What an `AttachEditor` edits videos with: the viewer's players and a reader of video files; without it videos go as picked, and nothing moves over a photo. Its `excerpts`, optional, show a chosen quality over the original. `AttachVideoFiles` tells the players where a video picked as a file, or an excerpt, is. |
| `AttachWorkFiles` | A folder of the cache the attach flow writes into: `sweep` at start deletes what a killed run left and nothing names. |
| `AttachSentEdits` | The edits of what is being sent: `keep` at the send, `drop` once uploaded. `make` renders an edited photo's missing file again, or says that it is lost; `replace` puts a photo the user chose in its place. |
| `AttachEditFiles` | The files of the edits, one per app over one lasting directory: `drafts` for the `AttachDraftStore`, `hold` for an editor, `letGo` after a send, `sweep` at start. A file goes when no editor, draft or sent item names it. |
| `AttachDraftSession` | One chat's attach draft over one open: `read` (without what is gone; a photo's missing file is made again, an edit that is lost is reported), `follow` the selection, then `handOver` or `discard`. |
| `AttachEditResults` | An editor's result as the item's fields, and back. |
| `AttachDropOverlay` | The drop zones over the chat region on `mpx_library`'s `IntakeDropRegion`: the cards that fit what is dragged. |
| `DropZonePolicy`, `DropZoneStyle` | Which cards a drag gets, and how they look, lie and move. Presets for the desktop, the web, an open box and an edited message; `DropZonePolicy.none()` where nothing may be sent. |
| `DropZoneLayout`, `DropContent` | The same without widgets, for a host that draws the cards itself. |
| `AttachDropTargets`, `DropTargetsPolicy` | Files dragged over places that lead to a chat (a chat list's rows): one is lit, opens when a drag rests on it, takes a drop. Desktop only by preset. `DropTargetsSession` is the same without widgets. |
| `ConfirmBoxStyle` and its parts, `ConfirmBoxColors` | The box's values per family (`$Desktop`, `$Web`), each with `copyWith`. |

## Changing the drop cards

```dart
AttachDropOverlay(
  source: dropSource,
  policy: policy,
  // Which cards: a preset, or one of its cases overridden.
  zones: mayNotSend ? const DropZonePolicy.none() : policy.dropZones,
  // How they look, lie and move.
  style: policy.dropZoneStyle.copyWith(radius: 16, gap: 12),
  // A whole card of your own.
  cardBuilder: (context, zone, {required isTarget, required textScale}) =>
      MyCard(zone.title, isLit: isTarget),
  onDrop: (files, zone) => openBox(files, asFiles: zone.meaning.asFiles),
  child: chat,
)
```

Colours are `AttachTokens.dropCard`, `dropText`, `dropTextTarget` and
`dropShadow`; words are `AttachStrings.drop`. Not there: cards that change with
a keyboard modifier, and one that sends a folder or several files as an archive.

## Changing the send box

The box reads its sizes, colours and motion from `ConfirmBoxStyle`. Give your
own from the policy:

```dart
base class MyDesktop extends AttachSheetPolicy$Desktop {
  const MyDesktop();

  @override
  ConfirmBoxStyle get confirmBox => ConfirmBoxStyle.$Desktop.copyWith(
    radius: 12,
    pill: ConfirmBoxPillStyle.$Desktop.copyWith(inset: 8),
    // How an album is put in another order; reorders: false for never.
    group: ConfirmBoxGroupStyle.$Desktop.copyWith(
      settle: const MotionSpec(Duration(milliseconds: 300), Curves.easeOut),
    ),
    badges: () => null, // no play, length, GIF, quality and timer
    footer: ConfirmBoxFooter.island, // the composer island for the line field
  );
}
```

Your own parts go in `slots`:

```dart
await ConfirmBox.show(
  context,
  controller: box,
  slots: ConfirmBoxSlots(
    header: (context) => const ReplyPill(),
    itemEntries: (context, item) => [
      AttachMenuEntry(id: 'tag', label: 'Tag', onSelected: (_) => tag(item)),
    ],
    // One place for each picture; the box draws them, their buttons and menus.
    groupLayout: (sizes, width) => ConfirmBoxGroup(
      places: [
        for (var i = 0; i < sizes.length; i++)
          Rect.fromLTWH(0, i * 104, width, 100),
      ],
      height: sizes.length * 104 - 4,
    ),
  ),
);
```

The controller takes a `dropSource` of its own for files dropped on the box.
The host brings the clipboard, the files of pasted media and the emoji panel
(`AttachSheetHost.captionClipboard`, `filesOfPasted`, `createCaptionPopup`).

## Dropping on a chat list

```dart
AttachDropTargets<CachedChatId>(
  source: listDropSource, // its own, not the chat's
  policy: policy,
  // Another wait, or DropTargetsPolicy.none for no drops on rows.
  targets: policy.dropTargets.copyWith(
    opensAfter: () => const Duration(milliseconds: 600),
  ),
  targetAt: rowAt,
  takes: mayGetFiles,
  onLit: list.lightDropTarget,
  onOpen: openChat,
  onRelease: openChat, // before the files are read
  onDrop: (files, chat) => giveTo(chat, files),
  onRefused: (reason, chat) => tell(reason),
  child: ChatListView(...),
)
```

The lit row's colour is `ChatListTokens.dropTarget`.

## Host contract

| Step | What the host does |
| --- | --- |
| Scopes | A `ChromeThemeScope` (the `attach` token group), a `ChromeStringsScope` (`ChromeStrings.attach`) above the navigator; a `ChromeMotionScope` with `ChromeMotionSpeed.instant` for reduce motion. |
| Open | Parks its keyboard and panel, then `AttachSheet.show` with `AttachSheetOpening(keyboardWasUp:, anchor:)` and the open's `AttachSelection`. |
| Keyboard | Raises the keyboard in `restoreKeyboard` when the policy brings it back. |
| Pages | Builds an `AttachPageRegistry` per open from its rights; each page builds a vertical scrollable on `scope.scrollController`. Pages are built the first time their tab shows and kept for the open. |
| Caption move | Passes its composer text as `initialCaption`; on `cancelled(caption)` puts the caption back in the composer; on `send(request)` clears the composer and plans the request (`planSend`). |
| Options | Passes a `SendOptionStore` built for the selection's attach policy. |
| Feedback | `AttachSheetHost.interaction` (a caption over the limit, a refused item), `pickSchedule`, `openExternalPicker`; `timers` are the times after opening it offers. |
| Chat rights | Passes `AttachCapabilities` with its own limits on the selection (not limits already derived from the chat, which would not widen again when a right is lifted). A denied kind's text comes from its `CapabilityFeedback.denialText`, an attempt reaches its `onDenied`. |
| Library | An `AssetCacheProvider` above the sheet whose fetcher sends library keys to `LibraryFetcher(library)`; the `MediaLibrary`, `FileIntake` and `FileSource` for the stock pages; the host disposes them. |
| Confirm box | One `ConfirmBoxController` per box; while `isOpen`, every route (dialog, drop, paste) goes to it. Its `dropSource` is its own, not the chat's. One `IntakeItems` for the app, its `route` in the asset pipeline's fetcher chain, draws what was picked. `readFacts` (`AttachFactsReader`) tells the size and the length of what was dropped or pasted. `isReplacing` for an item that takes a sent one's place; `saveDenial` says why it cannot be saved now. |
| Photo editor | Keeps one `AttachEditFiles` over a directory the system does not empty, with a `sent` that names every file a job or a message still reads, also after a restart; sweeps it at start. Per open: an `AttachEditor` over the selection, with the host's words in its skin; `dispose` once what was sent is journaled. Its asset pipeline routes `EditedFetcher.handles` keys to `EditedFetcher(files.directory)`, and `AttachPreparation.withPreparer(edits:)` sends the rendered file as it is. For videos: `AttachVideoEditing` on the pool the viewer plays on, its sources through `AttachVideoFiles.route`; and a publish job that prepares each item not prepared yet through `AttachMediaPreparation`, whose progress and cancel are the message's. |
| Draft | Per open an `AttachDraftSession`: `read` into `AttachSelection.restoreDraft` before the editor is made, `follow`, then `handOver` once the send is journaled, or `discard`. |
| Outcome | Reads `AttachOutcome.custom(page, payload)` from a host page. |

## Diagnostics

Events through `ChatDiagnostics.current`, category `capabilities`, operations
in `AttachOp` (no user content):

| Op | Level | Fields |
| --- | --- | --- |
| `limitsDerived` | debug | the allowed attach kinds, grouping, single select, the caption, file and album limits, one-send mode |
| `pickerOneSend` | debug | `on`, and the album cap one send unit holds |

The seam's own events (`denied`, `denialTextMissing` with an
`AttachDenialForm`, `feedbackFailed`) come from `chat_capabilities`. The
photo editor's (`itemEdited`, `filesSwept`, `fileNotDeleted`, `draftNotKept`,
`draftRestored`) are `AttachEditOp`, category `attach`. The
timeline section `chat_scroll_view.capabilities.deriveLimits` (the limits
derived from a chat's value) is compiled in with
`--dart-define=chat_scroll_view.trace=phase`.

## Rules and values

| Rule | Android | iOS |
| --- | --- | --- |
| Rest | top at 2/5 of the height under the status bar (1/3.5 landscape), less the pinned bar's part | top at `floor(max(w, h) * 0.2488)` + 10 + the status bar (0.15 at width ≤ 320, 0 in landscape), drawn 5 in from the sides and 2 lower, its bottom corners round; at its top it fills the width |
| Top | under the status bar, the header fades in over 380 ms (ease out quint), corners square off; the pinned bar is 56, 48 in a phone's landscape, 58 on a tablet | 10 under the status bar |
| Corners, grabber | 24; 36 x 4 at 20, fades with the header | 38 (0 in landscape); 36 x 5 at 5 |
| Scrim | 51/255, in 400 ms overshoot (0.7) after 20 ms, out 250 ms | 25 %, in 0.3 s linear, out 0.25 s ease in out |
| Open, close | slides up on a spring of damping ratio 0.75, stiffness 350; close 250 ms ease out | grows out of the attach button (`AttachSheetOpening.anchor`): position on a spring of damping 110 from 1.1, bounds damping 110, corners 0.2 s, content in over 0.2 s; back in: position 110, bounds and corners 124, content out over 0.12 s. Without a button rect: a slide on damping 110. Springs are mass 5, stiffness 900 |
| Drag | rises with the page's scroll; pulled down at the page's start | the same hand-off; off while the keyboard is up |
| Release | below rest: dismiss past 0.8 cm or at 3500 physical px/s, else back over 250 ms per 0.8 cm; between rest and top: fling with the page, snap to the top inside 56 | from rest: dismiss past 60 or down at 300 pt/s, expand up at 300 pt/s or past half the inset, else back over 0.3 s; from the top: dismiss at 1800 pt/s, collapse at 300 pt/s or past half the inset; springs of damping 124 (dismiss 180) |
| Tap above | dismisses (a page can turn it off) | dismisses |
| Discard guard | "Discard selection?" on any dismiss with a selection | "Cancel selection?"; a pan past 40 is cancelled into it |
| Keyboard | back 200 ms after close when it was up | not brought back; caption focus expands |
| Wide screen | none | a 390 x min(620, available) card above the attach button, scrim 10 %; the page's header at its top, the tabs, the bottom slot and the panel at its bottom, over a keyboard that reaches it |
| Tab bar | `tabs` glass stadium 56 tall, 7 from the sides and above the bottom inset; tabs 48 tall 4 inside it, clipped to the stadium: a 24 icon 4 from the top, an 11 label from 28.33 (medium, extra bold when shown); the shown tab in the accent on a 9 % accent stadium growing from 0.6 over 320 ms, the others in the text colour; a held tab ripples at 6 % from the finger, clipped to its stadium (225 ms growth, 75 ms in, 150 ms out); tab = label + 16 a side (8 from a 56 label), at most 84, spare room shared; 8 edge fade; a tapped tab scrolled 70 clear | glass capsule 62, 20 from the sides, 240 / 300 wide for 3 / 4 tabs, else the full width; a 30 icon at 9, a 10 medium label at 39.5; a glass lens 3 inside the shown tab (radius 28) slides between tabs on a spring of damping 88 and follows a drag across them |
| Tab pop-in | staggered 32 ms (the fourth tab first), 0 to 1.1 in 200 ms, 1.1 to 1 in 100 ms, after 20 ms | none |
| With a selection | the bar drops 36 and fades over 180 ms (44 over 380 ms while the sheet is at its top) | fades over 0.1 s as it shrinks to 0.85 and moves 27 toward the start; back over 0.25 s |
| Photos and videos both denied | the Gallery shows the denial text in place of the grid | the grid stays, no item selectable |
| Files denied | the tab stays, its content is the denial text | the tab stays, an empty state with the denial text |
| A kind denied mid-pick | picks stay selected and marked; the send is refused through `onDenied`, the sheet open and the caption kept | the same |
| Slow mode | one-send mode: at most the album size (10) selected, grouped, a selection of several sends refused | the same |
| Tab switch | the sheet moves as one with its pages: over 180 ms its top goes toward the new page's top (its rest, or its top if it was left there) and drops 78 while the new page fades in over the old; then it springs up to that top (ratio 0.75, stiffness 500); taps wait | 0.23 s cross-fade, the new page rising 10 on a spring of damping 70 |
| Re-tap, single tab | scrolls the page to the top and expands; one tab collapses the bar | same |
| Permission badge | "!" on a tab whose page lacks its permission; a tap asks for it | none |
| Gallery header | none selected: a 24 band; picks: "3 photos selected" in it, a tap opens the preview from two; at the top the pinned bar with the album switcher | floats 68 high over the grid (`AttachFloatingHeaderStyle`, its state table in `stateOf`): a 44 glass close button 16 in, the album's name in the middle (semibold 17, at most 210), with picks the count after the button and the menu at the end, growing in over 0.25 s. The grid fades out under it from an offset of 5, into a dark shade from 30, the name light over it. A tap on the count opens the preview, the close button turning to back |
| Caption field | island 44, text 18, at most 4 lines | island 40, 16 from the sides, text 17, at most 12 lines |
| Send button | a 52 x 38 capsule in the field, 3 from its end and bottom; the count on its top-start corner, cut out of it | a 40 x 34 capsule in the field, 3 from its end and bottom, shrinking to 0.75 under a press; no count |
| Panel swap | the caption fades in and Send grows from 0.2 over 180 ms (decelerate) | the caption fades in over 0.25 s and Send grows from nothing |
| Caption counter | at 100 left | under 5 left |
| Over the limit | shake, key-tap haptic, `captionTooLong`, nothing sent | shake, error haptic, `captionTooLong`, nothing sent |
| Count bounce | from 0.9 over 180 ms (overshoot) | none: the floating header has the count, its digits rolling |
| Send menu (long press) | without sound, schedule, caption above; an icon on each | without sound, schedule, when online, caption above; an icon on each |
| A hidden pick (`AttachGalleryStyle.hidden`) | blurred under particles; the veil fades over 250 ms, and before the viewer opens from a tap on it; back 150 ms after the viewer closed | the same look; fades over 200 ms, a tap opens at once |
| Overflow | show preview (from two); open in external app (nothing selected), send as file(s), without grouping; spoiler, high / standard quality, caption above: an icon on each, a gap between the groups | send as file(s) (no spoiler), send in HD, without grouping; caption up / down, spoiler: the same |
| Hidden | schedule with any timer or without the right; caption above without a caption or with a file | same |
| Confirm box | desktop: 364 wide, previews 308, blocks 10 apart, at most 1280 tall, click outside inert, 200 ms; web: 420 wide, radius 40, previews 384, 30 % overlay, a 48 rise over 0.15 s | |
| Box file rows | mpx's `FileRow`: badge, name cut in the middle, size, remove; desktop 64 tall with a 44 badge, web 56 with 48 | |
| Box options | desktop: Group items, Send as documents, Remember (after a change, app-wide); web: More menu (Add, as media / as files, group / ungroup all, spoilers, caption) | |
| Box keys (`ConfirmBoxStyle.shortcuts`) | Enter sends (not while composing), Escape cancels with the caption, Ctrl+O adds (Cmd+O on a Mac); web: a printable key focuses the caption | |
