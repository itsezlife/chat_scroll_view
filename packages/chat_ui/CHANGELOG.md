# Changelog

## [Unreleased]

- A host's own field of a recording's words (`ChatRecordButton.transcriptBuilder`) takes the time it wants to leave: it says so with `ChatRecordSkin.holdWords` and `releaseWords`. One that says nothing goes with the words.
- More of the look is the host's: the actions over that field (`RecordTranscriptSpec.action`), its send button and its notes, and in the speech settings the switch (`SpeechSettingsStyle.toggle`), the gaps of a row and a section, and the privacy text.
- `ChatRecordController` follows `RecordSession.dictationChanges`: its button dictates as soon as it can.
- The trim line of a take no longer fails to paint while its place grows.
- The field of a recording that is written down has every state of its recogniser: a model that arrives or waits to be asked for, nothing said yet, a failure with its reason, the wait for the last words with a skip and a way back. Over it are the language with its menu, the settings (`ChatRecordController.onSpeechSettings`) and a button that sends the words before the pause. What a platform shows is `RecordLiveTextPolicy` in `ChatRecordPolicy.liveText`; the strings are `RecordStrings.speech`.
- New words come in without moving the others, the field grows and scrolls with them (`RecordFieldMotion`). `RecordSpeechWords` says why nothing was written down. `ChatRecordController` has `pickLanguage`, `skipLastWords`, `takeTextBack` and `openSpeechSettings`, and `sendText` also works while it records.
- Ready settings of speech turned into text, over the `SpeechModels` of `mpx_core`: `SpeechSettingsSections` has the languages with their downloads, updates and deletion, the switch of text while recording, the device or a server, and what becomes of the sound. `SpeechSettingsController` is the same without widgets. Every size, colour and glyph is in `SpeechSettingsStyle`, every part can be your own (`SpeechSettingsSlots`), and the privacy text takes your points (`privacyPoints`). The words are `ChromeStrings.speech`.
- The text of a voice message or a round video is written on the device, by a server, or by both: `ClipTranscription` is a `Transcription` over `ClipRecogniser`s of `mpx_core`, with `TranscriptionRoutePolicy` for which of them hears a recording (the device alone by default, a secret chat never on a server) and `TranscriptStore` for what the host keeps. `FakeTranscriptStore` and `TranscriptStoreContract` are in `testing.dart`.
- Changing the camera of a round video is lighter: the last picture of the old camera is blurred once and stays until the new one is there. A `ChatRecordRound.pictureBuilder` of the host's is a still under that cover.
- A photo or a video opened once leaves its row and comes back smoothly: its cover fades itself (`MediaCoverFade`) instead of a layer as large as the screen; a cover of the host's own is faded as before. Hidden thumbs in the chat list are blurred once.
- A sent recording has one picture or control from the air into its row: `ChatRecordLanding` takes its child along and puts it back with the state it has, where it built a second one. A round video that began to play in the air plays on in the row.
- A sent round video has its picture in the air and in its row: the row's own comes over the flying one and stays over it until that is gone (`ChatRecordRoundSkin.arriving`, `ChatRecordLanding`). The skin draws `RecordedTake.cover` behind the preview's player (`cover`).
- The screen as the light of a front camera is as bright as on the platform: `RecordLightSpec` in `RecordRoundSpec.light`, over and under the circle on Android, over it on iOS. `ChatRecordRoundSkin(onScreenLight:)` tells the host when to raise the screen's brightness and when to put it back.
- Two fingers bring the camera of a round video nearer: `RecordRoundSpec.zoomArea`, `ChatRecordController.zoom` and `endZoom`, `ChatRecordRoundSkin.canZoom`.
- What is seen once and goes back to its row lands in it unseen, and leaves it so: a voice message, a round video, a photo and a video. The surface and the viewer take along what the row draws (`ViewOnceSurface.open(round:)`, `ViewOnceRoundRow`; `ViewOncePictureSurface.open(row:)`, `ViewOncePictureRow`), and a row that got its picture back shows its marks at once.
- Each kind has its own motion for a host to change: `ViewOnceStyle.motion`, `roundMotion` and `pictureMotion` (`ViewOncePictureMotion`: on Android 250 ms, slowing down). **Breaking**: `ViewOnceVoiceLook.reversed` is gone; the row's policy says which way the waveform runs (`MediaVoiceRowPolicy.once`).
- The folder tabs' look is a value with a preset per platform: `ChatListFilterTabsStyle` (`ChatListFilterTabs.style`), a pill on glass, a row of a card, words over a line, a plate. The indicator fills its tab, the spare width it got included. A slide to a tab further away goes straight there, a tab draws under a press or the mouse only what its style asks for (`ChatListFilterTabsStyle.press`: nothing on a phone, ink on a desktop, a hover fill on the web), and one shown close to an end of the strip is scrolled in. **Breaking**: the sizes that were constants of `ChatListFilterTabs` are the style's, and `fadeKey` is `backdropKey`.
- A host that lays more out by the folder tabs moves them itself (`ChatListFilterTabs.visibility`) and draws what is behind them (`drawsBackdrop`, `ChatListTopFade`). `ChatListFilterPager.slide` is the slide to a tapped tab.
- What shows the position of an item that plays moves with every frame of the screen, whatever its rate: a row (`ChatItemPlayback(interval:)`, zero by default), the player bar's and the full player's line, and the view-once surface. A timer of 16 ms was out of step with the screen.
- What is seen once leaves the row from where it is drawn there and comes back to it, under a sender's name or over a caption: `ViewOnceAnchor.between(part:)` is what travels, `ViewOnceRow.part` its shape. The rest of the bubble goes along and fades (`ViewOnceController.away`).
- A chat opened with unread messages reads the ones on screen, however many are below them and however tall they are; so are the rows that come into view with no scroll. **Breaking**: `PageDownReadPolicy.readUpTo` takes the place of `candidate` and `reads`.
- `ReactionChipsGeometry.of(time:)`: the row's size with the message's time after the chips.
- A sent recording flies into its row by where the chat is (`SendFlightScope` of `message_media`): to a row still on its way, or not at all from too far, where the control goes at once. **Breaking**: `ChatRecordLanding` takes its `kind` and no `away`, `RecordFlyer.land` takes `flies` for `away`, and `RecordFlightSpec.reach` is gone.
- A chat's page before the chat is there: `ChatOpeningPolicy` (what stands for the messages, and where a message sent meanwhile shows, per platform), `ChatOpeningController` and `ChatOpeningArea`.
- The viewer of a video seen once closes by itself at its end, where that takes its content or it went meanwhile; any other starts again (`ViewOncePictureRules.closesPlayedThrough`, `ViewOnceController(isGone:)`).
- The player bar, the full player and the floating round video show a position moved while the item is paused: `PlayerControls.addMoveListener`, `FloatingMediaController.addMoveListener`. **Breaking** for a host's own `PlayerControls`.
- A press on the speed, order or volume button of the player bar is no press on the row under it.
- A photo or a video that stays for some seconds: `ViewOnceController` starts its time once it is seen and opens it again until its end (`ViewOnceTimedRules`), `MediaDeadlines` tells the ends to rows and the chat list, and the viewer's bar shows what is left (`ViewOnceCountdownLook`).
- The message menu of what goes once it was opened, and of the line it leaves: `MessageMenuSubject.life`, `MessageMenuQuery.isGroup`, `MessageMenuPolicy.selects`.
- The chat list names a voice message and a round video opened once where the platform does (`ChatListView.namesViewOnce`).
- The full player's panel and list and the bar's play glyph keep their time when they are built again as they move. The panel is gone once.
- A photo or a video is viewed once in a viewer of its own: `ViewOncePictureSurface.open` over the same `ViewOnceController`, by `ViewOncePolicy.picture`. The chat's viewer and its media lists leave it out. **Breaking**: `ViewOnceHintStore` counts by `ViewOnceKind`.
- `ChatReactionsHost.takesReactionsAt`: a message that goes once it was opened takes no reactions. **Breaking** for a host's own `ChatReactionsHost`.
- A row that plays is told of its position every frame, not twenty times a second (`ChatItemPlayback(interval:)`).
- What is left of a message whose media went once it was opened: `MessageRowForm` says what its row is, `SpentMediaRow` turns the row into the line on the screen, and `StandaloneSenderRunLayout` takes it out of the sender runs. The chat list and a notice say it in the same words. A bubble in a `ViewOnceRow` stays away until the surface has left, also when the message is spent.
- `ViewOncePolicy.counts`: whose messages playing them here opens; received ones by default.
- The view-once surface does not cut the last sounds of a message that has ended.
- `ChatRecordStyle.levelKinds`: of which recordings the sound moves the button and its waves. A round video no longer does on a phone.
- The words of a recording or a dictation show over its row as they are said, where the session writes them down: `ChatRecordTranscript`, `RecordTranscriptSpec` in `ChatRecordStyle.transcript`, `ChatRecordButton.transcriptBuilder`, `ChatRecordSkin.transcript`. The take that waits can be sent as text (`ChatRecordController.sendText`), and `ChatRecordTrimStrip.onTrimming` tells what a held handle would keep.
- Raising the phone to the ear in a chat plays the first voice nobody heard or records one, and lowering it ends that: `ChatRaiseCoordinator` by a `ChatRaisePolicy` per platform. `ChatRecordController` has `start(raised:)`, `resumeRaised`, `lowered`, `isRaised` and `mayRecordVoice`.
- A volume key starts the round video on screen with its sound: `ChatVolumeKeyStart`.
- `ChatItemPlayback` gives the rows the player's own level, and `start(id, how:)` begins an item as a raise or a volume key does. **Breaking**: `ChatPlaybackQueueOf` also takes the start, to hand to the queue.
- The record control dictates where the host's session offers it (`RecordSession.dictationFor`): `ChatRecordState.dictation` is the offer, a dictation has the panel of a recording, and the button dictates in place of a voice message the chat forbids.
- `ViewOnceController.open` gives a `ViewOnceOpening`: opened, refused for a `ViewOnceRefusal`, or ignored while another one is open or on its way. **Breaking**: it gave the refusal or null.
- `ChatPlaybackStore` and `FloatingMediaPlacesStore` are made with their namespace and limit and read by `load(storage)`, before which they answer with what was kept since. What cannot be read or written is told to the diagnostics. **Breaking**: `load` was static.
- `PlayerBarController.hint` is a getter, asked at each press. The speed a tap goes back to is the player's own. **Breaking**: `hint` was a value; no controller takes or has an `otherSpeed`, and `PlayerBarSpeedTap.next` requires `other`.
- A listener added twice to a controller of this package hears once, and nothing is told after `dispose`. **Breaking**: `SoundPickerActions` implements `Listenable` and is no `ChangeNotifier`.
- `ChatListenedSink.policyOf` and `SoundPickerPolicy.toneRulesOf`: the preset of a `SoundPlatform`. `ChatPlaybackOp` is what the queue's reads and the unread marks tell the diagnostics.
- A recorded take that is heard before it is sent stands in the player bar, on the desktop: `RecordPreviewSlot.of` the record session, given to `PlayerBarController.preview`. The bar pauses, plays, moves and closes it, and has nothing else for it.
- A burst of presses on the mute button ends where the last one leads.
- `testing.dart` has `ChatPlaybackListContract`, `PlayerCastContract`, `ChatRecordInputContract`, `FloatingMediaPlacesContract` and `ViewOnceHintStoreContract`, with `FakeChatRecordInput` and `FakeFloatingMediaPlaces`. The painters of the record skin are not exported.
- A recording of the screen that begins closes the view-once surface where a screenshot does: `ViewOnceDevice.addScreenshotListener` tells of both. `ViewOnceDeviceContract` in `testing.dart` holds a host's own device to the seam, and `FakeViewOnceDevice` has `startRecording` and `stopRecording`.
- The on-screen keyboard and the text's focus through a recording: `ChatRecordFocus` over the host's `ChatRecordInput`, by `ChatRecordPolicy.focus` (`ChatRecordFocusPolicy`, a preset per platform, by the live width and input class). On a phone the keyboard stays as it was. `ChatRecordState.ending` tells how the last recording ended.
- The look of the sound picker: `SoundPickerPresenter` opens `SoundPickerSurface` over a `SoundPickerController`, on a page, a sheet or a box. Tones with a radio or a check, the upload row, the volume, deleting by a hold, a swipe or a menu. `SoundPickerStyle` has a preset per platform, `SoundPickerSlots` a builder for each part; `SoundPickerActions` holds what the surface does beside choosing.
- A notice plays the tone the user chose, from the host's `ToneCatalog` (`ChatCues.tones`): the default sound while its file is not on the device, and the choice's volume. `NoticeVibration` is how a notice vibrates: the device's own, short, long, a browser's, or only while the ringer is silent (`ChatCuePolicy.vibration`, `ChatCues` `vibration` and `isRingerSilent`).
- `ToneSaver`, "Save for notifications" of a message's audio, by the check an upload goes through; `MessageMenuEntry.saveTone` is its place in the menu (`MessageMenuSubject.canSaveTone`).
- The record control comes as soon as a recording starts, before the microphone or the camera answers, and locks then too (`ChatRecordStyle.comesAtStart`, on for Android; `ChatRecordState.isLocked`).
- The record control and the picture of a round video do not show under the system's question for the microphone or the camera, nor just before it: a start is drawn once the access is there (`ChatRecordPolicy.showsBeforeAccess`, `ChatRecordState.showsStart`). A press let go under the question tells no hint to hold.
- The buttons of a round video's camera are there while it still opens, where the session knows the camera by then (`ChatRecordState.camera`). They do nothing until it records, and a device with one camera offers no change.
- A recording let go before it was long enough, or cancelled while the control still came in, goes the way it came, with no bin (`RecordLeaving.takenBack`, `RecordMotion.takesBack`, `takesBackWithin`, `takeBack`, on for Android; `ChatRecordState.wasTooShort`). With hardly anything recorded the hint to hold is shown (`ChatRecordPolicy.hintsUnder`).
- The picture of a cancelled round video turns back from where it is, and goes to the bin only when more than `RecordRoundMotion.asideAfter` was recorded.
- The record button takes a press again at once after one that was let go before it recorded.
- The view-once surface on Android: the hint's lines start at its side for a voice message (`ViewOnceHintLook.textAlign`) and its arrow ends 11 over a voice, 14.4 over a round (`gap`, `roundGap`), the message goes to the middle of what the system's bars leave (`ViewOnceSpot.isBetweenBars`), and the time tells what is left to its last whole second (`ViewOnceStyle.dropsStartedSecond`).
- A round video on that surface comes through a hole that opens in its row's picture (`ViewOnceRoundCover`, `ViewOnceRoundLook.behind`), has the time and `ViewOnceRequest.timeLabel` at its foot (`ViewOnceRoundLine`, `ViewOnceRoundLook.row`), and crumbles into squares as small as a voice message's.
- `SoundPickerController`: choosing the sound of a chat's notices or of a kind of chat's, without its widgets. It lists the host's `ToneCatalog`, plays a row as it is chosen, sets the volume, adds a file as a tone through the one check and deletes one. `SoundPickerPolicy` has a preset per platform for when a choice is saved and what is offered; `onPreview` is bound to the host's sample player.
- The look of the full player: `FullPlayerPresenter` opens `FullPlayerSheet` or `FullPlayerPanel` over a `FullPlayerController`, by the form its policy gives the window. The list with its search, the block of controls, the cover shown large, menus of repeat, order, speed and the actions. `FullPlayerStyle` has a preset per platform, `FullPlayerSlots` a builder for each part.
- The player bar's clock, speed button, menus and seek area work over any `PlayerControls`; the bar and the full player share them.
- The speed menu of Android stands on two cards, the slider and the steps, with the digits of a step for its icon (`PlayerBarMenuSpec.stepIcon`, `hasSliderLabel`).
- A title that gives way to the next is wiped off by its own width, a short one as soon as a long one.
- The player bar has an order button on the desktop: a menu of the reversed and the shuffled order at a press or under a pointer (`PlayerBarKindRule.orders`, `PlayerBarController.chooseOrder`, `PlayerBarPart.order`, `PlayerBarStyle.orderMenu`, `PlayerBarSlots.orderEntries`).
- The round video that floats over the app while its row cannot show it. `FloatingMediaController` follows the shared player and the rows (`MediaRowPictures`) and gives one sealed `FloatingMediaState`; `FloatingMediaPolicy` has a preset per platform for its size, where it rests, what a throw does and how long its place is kept (`FloatingMediaPlacesStore`); the web has none. `FloatingMediaHost` goes once over the app and `FloatingRound` draws it: `FloatingRoundStyle`, `FloatingMediaMotion`, `FloatingRoundParts`. `FloatingMediaAreaBox` reports a column it may rest in.
- What can be played only once opens on a surface of its own. `ViewOnceController` plays it with a small player beside the shared one, by a `ViewOncePolicy` per platform: what refuses it, what closes it, when its content goes, what back does, the hint. `ViewOnceSurface` draws it: the message comes out of its row over the blurred chat, its waveform or ring burns down, and it goes back to its row or, spent, to dust. A flame burns in the control's ring (`ViewOnceFlame`, by a `ViewOnceFlameLook`; an icon with `ViewOnceControlLook.glyph`). `ViewOnceStyle` has a preset per platform, `ViewOnceSlots` a builder for each part, and `ViewOnceMedia.over` makes a host's own bubble drain. `ViewOnceDevice` is the seam to the volume and the screen's protection.
- A chat's voices, round videos and music in the app's shared player. `ChatItemPlayback` is the rows' `MediaItemPlayback` over it; `ChatHistoryQueueSource` gives a tapped item the queue beside it in the chat's history and outlives the chat's screen, `ChatListQueueSource` does so over a host's list (shared media, search results); `ChatListenedSink` tells the "content opened" flag what was played; `ChatPlaybackStore` keeps speeds and places in a `KeyValueStore`. `ChatPlaybackEntry` is what they know of an item.
- `FullPlayerController`: the full player for music, without its widgets. One sealed `FullPlayerState` for a sheet and a panel: the track, order, repeat, speed, the line with what is buffered, the queue's list with paging and search, and the actions a host's gates leave open. `FullPlayerPolicy` has a preset per platform and chooses the form by the window; the web has none. `PlayerCast` is the seam to other devices.
- `PlayerBarRow`, the look of the player bar: a play glyph that turns into pause, the lines with one title giving way to the next, a speed button with its menu and hint, close, the neighbours or a swipe to them, repeat, the volume and the line that seeks. `PlayerBarStyle` has a preset per platform, `PlayerBarSlots` a builder for each part. `PlayerBarPanel` makes it a row of a screen's header panel stack, `PlayerBarShell` puts it once over an app, `PlayerBarChatOpener` shows an item in the open chat.
- `PlayerBarController`: the player bar over the app's shared player, without its widgets. It gives one sealed `PlayerBarState` (the item, its lines, its controls) and takes what the user does: play, neighbours, speed and its menu, repeat, seek, close, open. `PlayerBarPolicy` has a preset per platform; the host gives the facts of an item, a filter and a veto.
- `ChatCues`: a sent message, one that arrives in the open chat and a notice of another chat as moments of the cue door, by `ChatCuePolicy` (a preset per platform). `ChatNoticeCueSink` puts them around a host's notification sink, and `ChatUiCues.gate` is the in-chat sound, "Sounds" and "Haptics" switches in front of the samples and haptics.
- In a browser a press on the chat beside a recording asks whether to throw it away: `ChatRecordOutside` around the page, `ChatRecordInside` around the composer, `ChatRecordPolicy.asksOnPressOutside` to turn it on or off on any platform.
- The record control with a pointer. `ChatRecordForms` holds a look for each kind of window, and `ChatRecordSkin` picks one by the live width and input class; `skin.style` still sets one for all.
- `ChatRecordKeys` and `ChatRecordKeyMap`: the record control's keys around the chat's page. While a question is open `ChatRecordController.key` does nothing.
- `ChatRecordKindMenu`, inside `ChatRecordButton`: voice or video from a secondary click or a long press where a click records (`kindMenuLook`, `kindMenuEntries`, `onOfferKinds`).
- The bar of a recording that a click started is a tinted pill with live level bars: `RecordBarSpec` in `RecordRowSpec.bar` has its sizes and icons, `RecordLiveWaveSpec` those of the bars, and `ChatRecordRow.waveBuilder` draws them.
- The desktop's lock is a pill of 40 that breathes until it is slid to (`RecordLockSpec.breathLift`, `breath`); outside the button the words and the waves stay as they are.
- `ChatRecordAlert.ask` has `isWaiting`: a take that waits is asked about in words of its own.
- The round video's buttons and its ring read the record session (`LiveRecording.camera`, `RecordSession.longestOf`), through `ChatRecordController.switchCamera`, `setFlash` and `longestOf`.
- A sent voice message's circle flies onto the control of its row, as a round video's picture does onto its own. Both skins are a `RecordFlyer` (`startFlight`, `land`), and `ChatRecordLanding` around a row's control or picture does the row's part by its send origin. `ChatRecordStyle.flight` (`RecordFlightSpec`) has a preset per platform, or none; `ChatRecordButton.flightBuilder` draws it.
- `RecordRoundMotion.flight` is a `MediaSendFlightPolicy`, which has `flightAside` in it.
- A recorded voice message waits in `ChatRecordPreview`: a trim line with its waveform that plays, seeks and cuts, a bin, and over the button the pause that goes on with the recording and the switch that lets it be opened only once. The circle flows out into the line as it is paused, and a line that is thrown away crumbles into the bin. `ChatRecordStyle.preview` (`RecordPreviewSpec`) has a preset per platform; each part has a builder.
- `ChatRecordController` drives that take: `trim`, `playPreview`, `pausePreview`, `togglePreview`, `seekPreview`. It counts the hints (`hintsShown`, `onHintShown`). Going on with a take that was cut asks `ChatRecordQuestion.trim`.
- Hints beside the lock, the pause and the switch (`ChatRecordSideHint`), and `ChatRecordAlert`, the control's questions in the chrome's alert.
- `ChatRecordTrimStrip` and `RecordTrimLine` take the session's `RecordTrimRules`, which say how short a cut may be and whether there is one; the strip draws pictures or a waveform.

- The key that plays or pauses a recorded take is carried out by the record session; `ChatRecordController.addRequestListener` does not hear `RecordIntent.togglePreview`.

- Round videos in the record control. `ChatRecordRoundSkin` beside a `ChatRecordSkin`, drawn by `ChatRecordRound`: the camera's circle over a dimmed chat, the ring that fills with the time, the buttons that change the camera and turn the light on, and a sent one's flight into its row (`flight`, `land`). `ChatRecordRoundPreview` is the composer's row for the take, with a trim line (`ChatRecordTrimStrip`, `RecordTrimLine`). `ChatRecordStyle.round` has the sizes and motions for each platform, and each part has a builder.
- A tap on the record button shows what holding it records: `ChatRecordKindHint`, inside `ChatRecordButton`, as often as the session's `RecordSkinPolicy` says; `ChatRecordStyle.hint` is its look. `ChatRecordState.offersKindSwitch` tells whether the kind can be switched now, `ChatRecordController.skinPolicy` gives the session's answers.

- The look of the record control: `ChatRecordSkin` over a `ChatRecordController`, drawn by `ChatRecordButton` (the circle with its level waves, the lock that travels, snaps and becomes the pause, a cancelled recording that crumbles into a bin) and `ChatRecordRow` (the dot, the rolling time, the words that slide and become the cancel action). `ChatRecordStyle` has a preset per platform and every size and motion in it; each part has a builder. Where a part is at a moment is a pure function (`RecordMoment`, `RecordCircleFrame`, `RecordLockFrame`, …). `RecordWave` draws a level blob around anything.

- The record control without its widgets: `ChatRecordController`, one per open chat over the app's record session, takes the raw presses of the composer's record action and gives one `ChatRecordState` (phase, slide, panel, denial). `ChatRecordDesk` answers the session for the chat on screen and hands its takes to the host; `ChatRecordPolicy` has a preset per platform; `ChatRecordPressArea` gives the button a tap for assistive technology and the keyboard and keeps its slide from the page. A host with no session makes no controller.

- The chat list, its swipe and tabs, and the reaction chips name `ChromeMoment`s to `ChromeCues`; what plays by default is the same. `ChatUiCues.bindViewport` joins the chat viewport's cues to the same door; a host calls it once as it starts.

- `UnreadBoundaryController` keeps the boundary when a background refresh finds rows of the chat gone (`CachedChatRemoval.missing`); one whose own row is gone moves to the next unread message. A delete the server tells of clears it as before.

- A row that leaves the list under a held finger ends its preview after the frame.

- `ChatListView` lights the row files are dragged over (`ChatListController.dropTarget`, colour `ChatListTokens.dropTarget`); `ChatListRowCell` and `ChatListCell` take `dropTarget`.

- `ChatViewerChrome.actionsFor` offers Edit with `onEdit` (and `editLabel`): the host gets the item and the open viewer, edits over it and closes it once the item was replaced.

- `MessageMenuPolicy` (`android`, `iOS`, `desktop`, `web(touch:)`), the one table of the message menu: `outcomeOf` says what a gesture does at a point (the menu, a selection, nothing), and `answer` gives the ordered entries (`MessageMenuEntry`) and whether the reaction row shows, for a message's state (`MessageMenuSubject`), the press, the live selections, the chat's write access and its protection. Pure Dart: the host picks the platform and draws the entries. Depends on `chat_capabilities` for the rights it reads.
- `ChatListFilterTabs` measures a tab's title at the text scale it is drawn at, `maxTextScale` at most; at a large text size the tabs overflowed.
- The rules of an open chat with no widget, each over a seam with a fake in `testing.dart`: `UnreadBoundaryController`, `ChatReadingPositionKeeper` (`ChatReadingPositionStore`), `ChatReadTracker` (`ChatReadSink`), `PageDownController` with `PageDownState` and `PageDownReadPolicy` (`PageDownViewport`, `PageDownFrames`), `ChatBackLadder` with `ChatBackPolicy` (`ChatBackSurfaces`), `ChatHeaderController` with `HeaderTapGuard`, and `EmojiInteractionBatcher` (`EmojiInteractionSink`).
- `ChatReadTracker.lookForUnread`: looks for the first unread message again, for an account that lost track of the chat while it was opening, before the tracker could hear `historyStale`.
- `ReactionPicker` closes into the strip from where it is scrolled, or from a search's results: the grid stays, cut by the shrinking surface, and fades as the strip's pictures come in on it. It jumped to its start first.
- `ReactionPicker` empties only the first cells while the strip's pictures are on their way; the same reaction in a section further down blinked.
- The media viewer: a back with its menu or the video settings open closes that alone, the next one the viewer; it closed both.
- `ChatListView`: a back with a menu or a preview over the list closes that alone; it ended the selection too.
- `ReactorsPopup` takes a back claimed before the keyboard too, over an open panel.
- `ReactionStripPicture` takes its picture back from a closing `ReactionPicker` as it is: the same playback goes on from its frame, plays its pass to the end and rests on the first frame. It jumped to the still picture.
- A custom emoji in the strip plays on and on while it is shown; it played once. `ReactionStripPicture.decoded` with `ReactionPickerLayout.pictureSideOn` makes the strip's and the picker's one playback.
- `ReactionPicker` plays every custom emoji in view, a recent one without a descriptor too: it stayed on its first frame, and kept its cell in the pack still with it.
- `ReactionPicker` shows a pack whole: `ReactionPickerLayout.packRows` is null by default. A host still folds packs by setting it.
- A reaction's flight lands on the chip's picture in place and size, and a custom emoji goes on in the chip from the moment of its animation it landed with; it jumped by a fifth and to another frame. An activation always plays from its first frame.
- `ReactionThrow`: the copies a phone throws around a chip, `burst` (twelve small ones, the default) or `spread` (seven large ones), set by `ReactionFlightPolicy.mobile(thrown:)`, which takes the place of `landing`.
- `ReactionPicker` opened by a pull goes back into the strip at rest: its control grows back as the disc, not as the pull had it stretched.
- `ChatListView`: a row that leaves the tree with the finger still down on it hands its preview the lift after that frame; it threw "setState() called when widget tree was locked".
- `ReactionPicker` draws the frames of `ReactionPickerPath` on its way out of the strip and back: over 450 ms, a little past its size, its rows and tabs coming in from nothing as the surface reaches them (`ReactionPickerLayout.cascade`, null for a page that fades in), and back over 350 ms with the page fading. A phone's stands 2 in from the strip's start, its pictures are painted 2.75 in from their cells, and a pack can be a few rows with a press for the rest (`packRows`).
- `ChatReactions` over a `ChatReactionsHost`: one chat's reactions without a transport. What each message shows with the user's pending choice over it, what a choice does (`react`, by the chat's `ReactionRules`), and how it ends (`taken`, `refused`).
- `ReactionStripPicture`: a strip slot's picture by the set's content roles: its appearance once as the slot comes in, its idle content once under a pointer, the still picture without them; one that `loops` plays as a picker's cell does.
- `ReactionPicker`: the full picker a message menu's strip expands into (`ChatMessageMenu.show`'s `pickerBuilder`): a search field, the strip's reactions in its first cells, the rest under a title, the host's packs of custom emoji; a chat's own list as one grid. The panels' catalogue page under a policy (`ReactionPickerPolicy`), placed and timed by `ReactionPickerLayout` for a phone and a desktop (the host's in `ReactionStyle`, with the strip's). A tab for each pack over it; every cell of the set plays what the set plays; the strip's pictures travel to their cells and back; a search keeps the page and its size until there are results; `keyboard` has it go with the keyboard frame by frame. A pick is the menu's result with where the picture was; a reaction the host's `ReactionTap` denies (`resultOf`) is locked and goes to `onDenied`, so a custom emoji already on the message stays open to everyone.
- A chat's unread reactions: `UnreadReactionsController` holds the real count, goes to the next one, reads them all, and reads a message's once its chips are in view (`UnreadReactionsSight`), with one effect in place. A read stays off the server's count until the server told that message's reactions (`UnreadReactionsHost.followReactions`) and counted again; a reaction that comes while "read all" is on its way is read too. `UnreadReactionsControl` is its side control, with a menu on a long press or a secondary click.
- `ReactionFlight.start` takes `people`: a phone throws their pictures out beside the effect (`ReactionPeopleThrow`), drawn by `ReactionFlightOverlay.personBuilder`.
- `ReactionFlight`: a chosen reaction goes from where it was chosen to its chip, and an effect plays around the chip; without an origin the effect plays in place. One session per chat: `start`, `cancel`, `cancelAll`, `clear`. On a phone a move of 350 ms that starts with the message's change, quick across and slower down, with the effect from 70 % of it, one run in the chat; a `quick` reaction's effect starts 50 ms after the change; on a desktop an arc of 300 ms, one run on a chip (`ReactionFlightPolicy`). The run follows its chip as the chat scrolls and ends with it.
- `QuickReactionController`, `QuickReactionLayer`, `QuickReactionArea`: a pointer's quick reaction control. It shows at a message's corner once the pointer rests in it for 300 ms, grows into a list of what the message may take, and a press chooses with the picture's place, for a flight. The layer has a switch, and none on a phone.
- `ReactionFlightOverlay` draws the runs over everything, a menu included; `ReactionFlightOrigin` leaves a picture out of its slot while it is on its way. `ReactionSwarm` is the effect of a reaction with no `around` content: copies of it, thrown.
- `ReactionActivatedPicture`: as a reaction lands, its chip's picture plays the set's `ReactionRole.activate` content once, then fades back into the still. `ReactionActivationMotion` has two presets: `swell`, the default, and `framed`, a box twice the picture.
- `ReactionStyle`, `ReactionStyleScope`: the measures and times of the chips, the flight, the menu's strip and picker, the played picture and the reactors popup, one value a host copies.
- `ReactionChips.flight`, `messageId`: the chips are the runs' landing places. A new chip has no picture until the landing; a desktop's pill grows with the way, and a chip that was there is chosen at the landing.
- `ReactionChips`: a message's reactions as chips under it. The host says the chat's kind, what the message is and whose; the forms (a count, or the pictures of who reacted), places and measures follow from the platform's `ReactionChipPolicy`, the colours from the theme's `ReactionChipTokens`. The row places a `time` after the last chip or under it. A chip is a labelled toggle; a desktop shows a shortened count in full under the mouse. A press and a long press are reported.
- `ReactionChips` on a phone runs a change with the message's own: chips appear, leave and move, the chosen colours blend, people's pictures come and go, counts roll, a pressed chip gives. Each part of a chip fades by itself, and people's pictures cut a ring out of the ones under them. A second change goes on from what is drawn. On a desktop, or under an instant motion speed, a change is one frame (`animatesIn`, `changeTimeIn`). `resizes` and `padding` are for a host that takes the row's size as it is.
- Who reacted, over a `ReactorsSource`: `MessageReactors` holds the rules (when the message menu has a row, which chips open, when there are tabs), `ReactorsController` one paged list, `ReactorsLists` those of an open menu. `ReactorsMenuRow` and `ReactorsMenuPage` go into the message menu, `ReactorsPopup` opens from a chip, its list edge to edge in the card; on a phone the chat behind it is blurred but for the chip, and the reaction plays large over it (`ReactorsPopupStyle`). A press on a person goes to the host.
- `ReactionChips.onLongPress` is called for a secondary click too; null leaves both to the message.
- `ReactionsBelow`: a message's body with its chips under it at the platform's distance; the body stays mounted as chips come and go.
- `ReactionChipsGeometry`: the row's size and each chip's rectangle before it is laid out, for a message without a bubble. `ReactionPicture` draws a reaction's picture alone.
- The archive pull turned back up: the band, then the row, go with the finger pixel for pixel, then the list scrolls. A lift past the row is the platform's fling (or rest), never a settle back to the row; a lift flung up with the row or band still out and not armed flings the list on while the band goes back, and only a fling too weak to pass the row settles under it. The list used to spring back to the row's height, the header re-opening, the fling lost.
- `ChatListFilterTabs` lays the list's background behind its pill as a fade (`fadeSolid`, `fadeHeight`, `fadeSolidAlpha`, `fadeKey`): rows scrolled under the strip, a pinned archive row among them, are no longer read above or beside the pill.
- `ChatListView.collapseExtent`: how far the host's header collapses with the rows. A list shorter than the screen keeps room to scroll that far past its top (plus the archive row's height while that row is in the list, pinned or hidden), so a search band always collapses whole; it used to stop a few pixels short, or not collapse at all. A fling toward the top over a hidden archive row stops with the header collapsed; a drag opens it, then pulls; a scroll to the top runs to the top.
- `ChatListView.onScrolled` hears an offset the list's new size corrected (rows went from under a scrolled list): the header no longer stays collapsed over rows back at the top, leaving a gap. The `offsetCorrected` diagnostics op logs it; `pullReleased` carries `shown` and `heldMs`.
- The archive pull keeps its clock across quick pulls that catch the row on its way back, and the band's release needs 200 ms (see `ChatListArchivePull`).

- `ChatReadGate`: a change made while the frame builds (the route back on top) notifies after that frame, so the read it moves can update other screens; it threw "setState during build" in the chat list and the read was lost.

- The archive pull, fixed against a device run: a hidden or pulled-in
  archive row draws only below the list's top padding (nothing of it
  shows under a host's header at rest); the pull's band
  (`ChatListArchivePullCover`) is one opaque layer over the list at its
  top padding, as tall as the row's visible share plus the pull past its
  top, with a pill track, the arrow's circle 17 over its bottom and the
  words centred (its `shown` and `style` are gone: it takes its parent's
  height); a release's settle survives a change of the list's size under
  it (an armed release no longer folds back); `onScrolled` counts from
  under the archive row while it is hidden or shown, so neither the
  reveal nor the conceal moves a host's header; a shown row is concealed
  only once the settle is over.
- `ChatListArchivePullOp`: the pull's `chatList` diagnostics events
  (armed, disarmed, released, settled, the row's state).
- `ChatListArchiveHelp`: the archive's help sheet (`show`), on a
  `ChromeSheetRoute` with pull-to-close, "Got it" closing it once.

- `ChatListFilterTabs`: the glass pill now stands 10.666 in from the
  screen's sides (the strip's 4 plus the pill's 6.666 inset), as it
  already did top and bottom; it ran 4 from the edges before. The tabs
  still start 15.5 in.
- `ChatListView.onScrolled`: how far the rows are scrolled past the
  list's top (the first chat under a hidden archive row), never below 0,
  heard as the list moves, after its first layout and when the archive
  row's state moves the top. A host's header that collapses with the
  rows follows it.
- `ChatListFilterTabs`: the folder tabs over the list. A glass strip 50
  tall with "All chats" and each folder, each with its count of unread
  chats (`ChromeCounterBadge`, the `tab` roll) after a bold 14 title; the
  titles blend between the active and inactive colours and a 28 tall pill
  under them moves and stretches by the pager's continuous position. A tap
  shows the folder (refused while the pager slides: one switch per slide),
  a tap on the tab shown scrolls its list to the top. A long press or a
  secondary click opens its menu through the chrome menu family, one at a
  time and never while chats are selected: Reorder, Edit folder / Edit
  folders, Mute all / Unmute all, Mark all as read, Delete (after a
  `ChromeAlert`), each the host's (`ChatListFilterTabActions`). Reorder
  starts the edit mode: the folders wiggle, a remove mark replaces their
  counters, a held tab moves among the others. The strip shows while
  there is a folder and takes no room otherwise.
- `ChatListFilterPager`: one `ChatListView` per page of `ChatListPages` in
  a `SwipePager` (the two most recent kept), following the pages both
  ways; the horizontal drag is the pager's only where
  `ChatSwipeActionOf.pagerSwipes` gives it, never in the tabs' edit mode.
  On desktop (and the web with a mouse) Ctrl (Cmd) with 1 to 8 shows that
  page, with 9 the last, with Shift and an arrow the previous or next.
- `ChatListFilterEmpty`: an empty folder's words.
- `ChatListView` reads the swipe with the account's folders and the
  place: with folders, change folder no longer reads as archive (the rows
  give the drag to the pager), and a read in a folder that leaves read
  chats out flies the row out. Existing lists without filters swipe as
  before.
- Depends on `swipe_pager`.

- `ChatListView` shows the controller's scope (`ChatListController.scope`):
  a filter's chats in its own order with its own pins, the archive row
  only on the main list, a lift among the scope's pins; the rows move when
  the filters change under a filter.
- `ChatListSwipePreview`: a row held still part way aside over what its
  swipe offer draws (the fill, the glyph, the words), for a setting that
  picks the list's swipe action. No offer shows the row at rest.

- The archive row follows `ChatListArchiveSummary`: it counts unread
  archived chats (grey, or in the mention style), shows no date, and bolds
  the unread chats' titles. `ChatListArchiveCell` takes the `summary` in
  place of the chats and moved to its own file; its avatar
  (`ChatListArchiveAvatar`) is blue while the archive is hidden, under a
  grey circle that grows over it while pinned. Existing code that passed
  `chats:` or `dateText:` builds it from `ChatListArchiveSummary.of`.
- `ChatListView`: a long press (or a secondary click) on the archive row
  opens its menu (`archiveMenuLook`, glass by default), felt once: "Mark
  all as read" (`onMarkArchiveRead`) and "Hide above the list" / "Pin in
  the list". A hidden archive stays above the list's top where
  `archivePull` pulls: the list starts under it, flings and scrolls to the
  top stop under it, and a pull into it follows the finger by the pull's
  share under `ChatListArchivePullCover` (grey, then a blue circle and the
  arrow turned once armed, "Swipe down for archive" / "Release for
  archive"); released armed, the row is revealed, and scrolled fully away
  it is hidden again. With no pull a hidden archive leaves the list.
- The chat list row's badges are a `ChatListBadgeStrip`. From the end:
  the unread count as a `ChromeCounterBadge` rolling under the row's
  motion, the "@" as the blue mention mark with no pill (muted or not),
  and the reaction heart (`ChatListBadges.reacted`). The heart is red,
  grey when muted, and scales in with overshoot and out. The badges sit
  the badge gap apart. The strip keeps its room until the last badge has
  scaled out. `ChatListCell.subject` (the row's chat) shows a new chat's
  count at once instead of rolling to it. `ChatListRowCell` leaves the
  heart off the saved chat and reads "unread reactions" to assistive
  technology.
- Tests that found the count or the "@" as a `ChatListBadge` now find a
  `ChromeCounterBadge` and the `ChromeIconId.mention` mark. The failed
  mark is still a `ChatListBadge`.

- `ChatListSwipeCell`: a chat list row swiped aside from its end edge to
  show the list's one swipe action under it. The row follows the finger;
  under it the action's fill, its glyph (a stock chrome icon, 36 box
  centred 43 from the edge) and its words (13, or 11 when they wrap).
  Past 0.45 of the width a circle of the reveal colour grows from the
  glyph over 300 ms, the glyph bounces 170 ms and the crossing is felt
  (`ChromeHaptics.threshold`); the row's trailing corners round to 8. A
  release past it (or a fling) commits through the controller: pin,
  read, mute and delete run at once and the row springs back (200 ms)
  still showing what it ran; archive and unarchive fly the row out
  (120 ms) and run when it is out. One row at a time, never while chats
  are selected, a preview is up, an open runs or the rows slide; mirrored
  in right-to-left text. `ChatListSwipeStyle` holds the geometry.
- `ChatListView` swipes its rows (`swipePolicy`: null takes the
  platform's `ChatListSwipePolicy`, the web's by width and input class;
  `swipeStyle`). A row flown out keeps its slot empty while the rows below
  rise into it, and comes back if its action left it listed.

- The in-app notice banner (ADR 058): `InAppNoticeController` (headless:
  one banner at a time, a newer one replaces it, five seconds untouched, a
  drag holds the time and a let-go gives it whole again, a tap or pull opens
  the chat once, its chat becoming visible takes it away),
  `InAppNoticeHost` (above the navigator, inside the top inset: slides in
  and out, swipe up dismisses, pull down opens, a short drag settles back;
  a live region), `InAppNoticeBanner` (the glass card: the chat's picture,
  a one-line title, two lines of words) in `InAppNoticeBannerMetrics.ios`.
  `NotificationStringsWords` words the notification rules from the chrome
  strings.

- `ChatListPresence`: the host's presence beside the chat list's rows (a
  chat's send actions, a direct chat's user status, a watch while the row
  is on screen); `ChatListView.presence` shows each row's action in its
  preview's place and the online dot, rebuilding that row alone.
  `ChatListPresenceRow` is the one row over it.

- `PresenceStringsWording`: the root package's presence rules
  (`ChatActivityLine`, `StatusLine`, `GroupStatusLine`) read in the chrome
  strings (`PresenceStrings` for the lines, `ChatListStrings` for times and
  dates); `labelOf(line)` gives the `ChatActivityLabel` a header or row
  draws, `animationOf` maps the rules' indicator kind to
  `SendActionAnimation`.

- Presence on screen, on plain inputs (words, a mark, a flag):
  - `SendActionIndicator`: the looping mark before a send action's words,
    one per `SendActionAnimation` (typing dots, recording arcs, upload
    chevrons, the round video dot, sticker eyes), each shape one path of
    its own; `SendActionPainter` paints any moment of a loop.
  - `ChatActivityText` (`ChatActivityLabel`): the mark and the words, in a
    header (mark centred, 4 before the words) or a row (18 slot at the
    line's top, 3 before the words).
  - `ChatStatusSubtitle` (`ChatSubtitle`): a chat header's subtitle, the
    connection status over a send action or a user's status; only the
    connection status is a live region.
  - `StatusLineSwitcher` and `StatusLineMotion`: how a header's status
    line changes. `android` (the default) swaps the words at once and
    eases the line's width over 380 ms (ease out quint); `ios` slides 4
    and fades over 200 ms; `crossfade` is the former look.
  - `ChatListPreviewSwap`, used by `ChatListCell.activity`: the preview
    gives way to a send action (fade and 14 shift, 200 ms linear; up and
    from below when typing starts, back down when it ends alone, pushed
    up when a new top message ends it, waiting 100 ms for that message).
  - `ChatListOnlineDot`, used by `ChatListCell.online`: a dot of 5 in a
    ring of 7 cut out of the avatar, 6 in from its end and 8 up from its
    bottom, scaling over 150 ms.
  - `ChatListRowCell.activity` and `online`: the row reads the send action
    in place of the preview, and "Online" after the title.
- **BREAKING**: `ConnectionStatusLine` changes by a `StatusLineMotion`
  (`motion`), the same as a chat's subtitle; its default no longer
  cross-fades but swaps at once with the line's width easing. Pass
  `StatusLineMotion.crossfade` for the former look.
  `ConnectionStatusLine.switchDuration` is gone (`ChromePresenceTiming`).

- A dropped pinned row glides from where the finger left it into its
  slot over 250 ms (`ChatListView.dropSettle`, `dropSettleCurve`: slow at
  both ends) instead of snapping; no row lifts until it is home.
- The pinned chat's date pill shows the filled `ChromeIconId.pinned` mark
  (14 square, 4 in from the pill's start) instead of the outlined pin.
- While the list is selecting, each pinned row shows its reorder handle
  (`ChromeIconId.reorder`, 23 square, 14 from the end edge; the preview
  under it fades out through its own alpha from 24 before the handle, so
  the row's press feedback shows through) in place of its badges: the handle fades
  in over 170 ms as the badges fade out, and back as the selection ends
  (`ChatListCell.reordering`, `ChatListRowCell.reordering`).
- **BREAKING**: `ChatListMark` and `ChatListMarkKind` are gone. A row's
  marks (muted, pin, clock, check, two checks, archive) are stock chrome
  icons (`ChromeIconId.muted`, `pin`, `sending`, `sent`, `read`,
  `archive`) at `ChatListMarks`' sizes: one glyph of one fill each, so no
  two strokes overlap into a darker spot where the colour is translucent.
- `ChatListSelectedCheck` moved to its own file and animates both ways over
  200 ms (ease-out 0, 0, 0.58, 1): the circle fills from the rim inward,
  then the tick grows as one stroke (`tickAt`); unselected, it runs back.
  The check sits 6 in from the avatar's end and 7 up from its bottom, in
  the new `ChatListTokens.selectedCheck` / `onSelectedCheck`.
- `ChatListView`: a row's long press takes `PeekTiming.rowHold` (500 ms)
  for selection, the preview and the lift alike; while selecting, a pinned
  row lifts and moves among the pinned chats (raised, opaque, the list
  scrolling at its edges, felt once); one row is pressed at a time, and no
  row takes a press while the rows slide; a back with chats selected ends
  the selection.

- `ChatIdentityScope`: the host says once which chat is the user's saved
  chat and how chat pictures are drawn, above its navigator. `ChatAvatar`
  asks it when `saved` is not given and draws the scope's picture
  (`avatarVersion`) over the placeholder (`picture: false` for the
  placeholder alone), so the row, the header, the preview and a question
  about a chat draw the same avatar. `ChatAvatar.saved` is now nullable
  (null asks the scope). The delete question shows the saved chat's
  bookmark (`alertSavedIconSize`, the row's at 0.6), not its initials. A
  row given its own `avatarBuilder` does not draw the scope's under it.
- A press on a previewed chat's header opens the chat fully, as a tap on
  the card does (no info hook: `onOpenInfo` / `openInfo` are gone). The
  preview ends as the expand starts (`ChatPreviewController.expand` is called when
  the card's bounce begins), so the screen becomes the full chat under the
  bounce.
- `ChatListView`: a long press that selects a chat, or flips one while
  selecting, is felt once (`ChromeHaptics.longPress`); a tap is not, and a
  long press that previews is felt by its card alone.

- `ChatListPreviewLine`: a poll reads as its question after 📊, and a poll
  and a song are in the media colour (what the media is, not words someone
  wrote); an album of files reads as its first file's name.

- `ChatListMediaWarmup`: warms the top messages' media of the list's first
  chats ahead of their rows (each thumb's descriptor told to the pipeline,
  its picture preloaded at the row thumb's size, at preload priority, once
  per top message). `ChatListView` runs one for its folder's first
  `warmMedia` chats (20; 0 for none). A row's thumb tells the scope its
  descriptor before it attaches, so it draws without its chat opened.
  `ChatListPreviewText.thumbPreset` is the thumb's preset.
- A chat list row's preview no longer moves when a badge shows: it sits at
  the line's top whatever the badges' height, and the badges keep their
  own top. Before, a badge taller than the line (a chat marked unread at a
  text scale of 1) pushed the line down by 1.3.

- `ChatMuteChoices` is a `ChromeSheet`: a pull down from its title or its
  choices closes it (answering null), as a tap on the dim does. Before, a
  pull did nothing.
- `ChatListPreview` (with `ChatPreviewMenu` `$Android` / `$IOS`,
  `ChatPreviewAction`, `ChatPreviewHit`): the chat preview from the chat
  list on the peek core. `ChatListView` takes `preview` and
  `actionPolicy`; a long press on a row's leading 60 (mirrored right to
  left) shows the chat in a card unless chats are selected or an open
  runs, and elsewhere selects as before. The row's long press is now the
  card's hold (400 ms, was Flutter's 500 ms) and is the view's, outside the
  cell, so a host's `cellBuilder` row keeps it. A menu row closes the card
  and then calls `onAction` with the list's context (a pin 100 ms later);
  opening fully moves the same screen under a global key into the route
  `onExpand` pushes, through `ChatListController.openWith`.
- `ChatAvatar.saved` (with `savedIconSize`): the user's own saved chat
  shows a bookmark on the chat list tokens' saved gradient; a row of the
  saved chat (`ChatListRowCell.saved`, from the view's `actionPolicy`)
  shows it in place of the host's picture.

- `ChatPreviewScope` / `ChatPreviewController`: a chat shown as a preview
  (a card over the chat list). The screen reads `previewingOf` (false
  outside one) and builds no composer, no bottom fade, a header without
  back or menu, takes no message gesture and marks nothing read; `expand`
  ends the preview for good; `ready` completes at the chat's first frame
  (`HeldOpenScope.ready`, now heard by a preview too) or after 200 ms.
- `ChatReadGate`: whether the chat is being read, one listenable of the app
  shown, the chat's route current and not in preview (a chat in a card over
  the list sees the list's route, which is current).
- `ChatDeletePrompt` / `ChatDeleteDialog`: the delete's question per kind of
  chat (direct with "also delete for", saved, group: delete and leave,
  channel: leave, several) on the chrome's alert, answering each chat's
  `ChatDeletion`. `ChatMuteChoices`: the mute durations as a chrome sheet.

- **BREAKING**: a row's preview is drawn by the markdown engine the message
  bodies use (`ChatListPreviewText`, over `ChatListPreviewMarkdown`), not by
  hand-made spans; `ChatListPreviewSpans` is gone and `ChatListCell.preview`
  is a widget in its own style. A spoiler moves the same dust as in the
  chat (paused while the list scrolls and under reduced motion) and is never
  revealed by a tap, which opens the row; an inline emoji is the bodies'
  embed; a line too long for the row is cut with an ellipsis. A hidden
  thumb is blurred under the media spoiler's dust, without the play glyph.
  `ChatListSelectedCheck` moved beside `ChatAvatar`. Depends on
  `flutter_md`.
- **BREAKING**: the chat list's `ChatListController` and `ChatListState`
  (a `control` state controller) are gone. The chat list engine is the root
  package's: `ChatListDataSource` / `SyncChatListDataSource`, a
  `ChatListController` with typed listeners, `ChatListRow`, `ChatListMotion`
  and `ChatListOpenGuard` (moved there). `ChatListView` takes `dataSource`
  and `controller`; the opener and the archive opener are the controller's
  (`onOpen`, `onOpenArchive`), and `scrollController` is gone (the
  controller keeps the offset and carries jumps and scrolls to the top).
- A row's preview is a `MessagePreview` put in words (`ChatListPreviewLine`)
  and drawn (`ChatListPreviewSpans`): a caption in place of the media's
  name, "3 photos" / "3 media", "🦆 Sticker", a file's name, the media name
  and a service line in the media colour, up to three thumbs, inline styles,
  masked spoilers and inline emoji. No more empty "Name: " before a message
  without a sender, and none before a service line.
- A long press selects a chat (`ChatListSelectedCheck` over its avatar); a
  tap then toggles it instead of opening.
- While the list scrolls, what plays in its rows pauses (the content
  scope clock's `fastScroll` layer).

- A chat list row presses with `ChromeInk` (the platform's ripple or
  highlight in the `pressed` token, under the row's content) instead of a
  flat fill while the finger is down.
- `ChatListView.padding`: room kept around the rows inside the scroll view
  (a host's glass header and the safe insets), which the rows scroll under.
  Zero by default: existing hosts see no change.
- The chat list's skin over `content_model`'s headless `ChatList`.
  `ChatListController` shows one folder (`showFolder`), keeps the archive
  apart for the main folder's archive row, reads the device's copy first
  (`load`) and pages the server (`loadMore`, one page at a time, a failed
  page asked again by the same call); its state is a sealed phase
  (`ChatListState` idle / processing / failed over `ChatListStateEntity`).
  `ChatListView` lists the rows, slides a row to its new place when the
  order changes (180 ms, decelerating; a removed row stays under the rows
  sliding over it), asks the next page as the end comes near, shows a
  retry row after a failed page, and opens one chat per burst of taps
  (`ChatListOpenGuard`: a pushed route's future keeps the rows guarded).
  `ChatListRow` decides a row without a widget (draft or top message,
  "You" or the sender's name in a group, the delivery mark, the badges);
  `ChatListCell` draws it in `ChatListCellStyle`'s geometry (`$Android`,
  `$AndroidSearch`) and the chrome's `ChatListTokens` colours, with the
  placeholder `ChatAvatar` (initials on the gradient the chat's id picks),
  the delivery marks, the unread, "@", dot and failed badges, the muted
  mark and the pinned pill. `ChatListDateForm` dates a row: the time
  today, the weekday this week, the day and month, the full date past a
  year. A host replaces the row (`cellBuilder`), the picture
  (`avatarBuilder`, keyed by `avatarVersion`), the delivery mark of a
  send on its way (`deliveryOf`) and the date's words (`dateText`).

- The viewer's top bar buttons (back, Forward, the settings, More) answer
  a press with the platform's feedback: `ChatViewerChrome.inkBarButton`, a
  `ChromeInk` in a circle of 20 (`barButtonInkRadius`) in white at a quarter
  (`barButtonInk`), through mpx's `ViewerChrome.barButton`.
  `ChatViewerChrome.of` takes `barButton` for a host's own.
- The viewer's menus opened by a press dragged down out of their button
  close when that press lifts past the rows (the classic look no longer pins
  on a lift; see `ChromeMenuLook.pinsOnLift`).

- The viewer's overflow menu has the media viewer's list for a chat item:
  Save, a gap, Show in chat, Reply, Share and Delete; Forward stays in the
  bar. Delete moved out of the bar into the menu.
  `ChatViewerChrome.actionsFor` takes `canShowInChat` and `canReply`; Show in
  chat and Reply close the viewer before the host's handler runs
  (`ChatViewerAction.closesViewer`). **Breaking:** `ChatViewerChrome.iconOf`
  returns the icon widget (a stock chrome icon, or `ChatViewerGlyph`'s for
  Show in chat), not a `ChromeIconId`.
- The video settings end with Loop, drawn in the accent while the video
  loops; choosing it turns the loop over and closes the settings.
- The play button morphs between play and pause
  (`ChatViewerChrome.playPauseGlyph`), and the settings button carries the
  speed playing in a badge that rolls as it changes
  (`ChatViewerSettingsIcon`, none at normal speed).
- The viewer's menus start their first row at the card's top edge (the
  classic popup has no room above or below its rows).

- The viewer's open overflow menu follows the item's actions (the mpx
  seam's `ViewerMoreMenu.liveActions`): a row the host takes away while it
  is up (a save that protection now denies) leaves it on the next frame, and
  the menu closes once no row is left. Before, it kept the rows it opened
  with.

- The viewer's overflow menu and video settings open in the classic chrome
  menu, dark over the viewer (`ChatViewerMenu`, set by
  `ChatViewerChrome.of(presentMenu:)` through the mpx viewer's menu seam):
  dropped over their button from its end corner, by a tap or by a press
  slid down out of the button and lifted on a row. The settings hold the
  speed slider (it sets the speed as it moves and keeps the menu open) over
  the five named speeds (Very slow 0.2x to Very fast 2x, the one playing
  checked), or over the qualities with the one playing checked when the
  video has a choice; a speed or a quality chosen closes them. Before, both
  were mpx's plain containers.

- The video controls' play and pause glyphs are chrome icons too:
  `ChatViewerChrome.of` gives the viewer `ChromeIconId.play` and `pause` for
  its centre button (through the mpx viewer's play and pause icon slots), so
  they come from the registry in scope like the bar's icons; the stock ones
  are stroke glyphs of the Lucide set.

- The viewer's icons are chrome icons: `ChatViewerChrome.of` gives the
  back, more and video settings buttons `ChromeIconId.back`, `more` and
  `settings` in place of the viewer's own drawn glyphs, and each action of
  `ChatViewerChrome.actionsFor` draws `ChatViewerChrome.iconOf(action)`
  (`forward`, `delete`, `save`, `share`) through the registry in scope, so
  a host's `ChromeIconScope` restyles them with the chat's other icons.

- `HeldOpen`, `HeldOpenRoute`, `HeldOpenScope`, `HeldOpenPolicy`: a page
  opened held is pushed at the tap, so it prepares itself at once, but its
  open transition waits at its start until the page calls
  `HeldOpenScope.ready` or `HeldOpenPolicy.timeout` (200 ms) passes. While
  one open is held or sliding in, `HeldOpen.push` refuses another (the
  same page or a different one) and the page refuses back. A route mixing
  in `HeldOpenRoute` that is pushed any other way opens as before.

- `CachedChatHistory` moved to `chat_scroll_view`, beside `ChatDataSource`
  (headless data-source behaviour); import it from there.

- `ConnectionStatusLine`: a header's line that says "Waiting for
  network…", "Connecting…" or "Updating…" (the chrome's
  `ConnectionStrings`) in place of its child, the chat's subtitle or the
  chat list's title, while the shown connection status is not online,
  crossfading as it changes and read out as a live region.
  `ConnectionStatusLine.labelOf` gives a host's own skin the same words.

- `ChatMediaViewerContext.flightLink`: the chat names the flight layer it
  mounts over its list and under its bars (`ViewerFlightLayer`, in the glass
  source). The viewer draws the flying picture there too, so a cell half
  under the composer or the header flies and lands with the bar over it,
  its glass blurring it, where the picture was cut at the bar's edge and
  the part under it showed only after the landing.

- `ChatMediaViewerContext.visibleBand`: the host says where the chat shows
  its messages, under its header and above its composer. `ChatMediaOrigins`
  cuts every origin to that band (`GalleryOrigin.clip`), so the flight no
  longer draws over the bars. It is read on every frame of the flight.
- `ChatMediaOrigins` gives the viewer each cell's corners and fit with its
  rectangle: the flight leaves a round cell round and lands on it round,
  where it started square and landed square.
- A photo, video or GIF sent as a file opens the media viewer
  (`ChatMediaFilter.shownAs`, from its descriptor's form) on the chat's
  list of pictures sent as files (`ChatMediaFilter.files`): its message's
  and every other message's, in the strip and paged, as shared media keeps
  documents with the files and not with the photos. Any other file still
  opens elsewhere. `ChatMediaFilter.of` and `admits` take the `MediaItem`
  (a file's list depends on its descriptor's form, not its kind alone).

- The chat-wide media viewer: a tap on a photo, video or GIF pages through
  the whole chat's list of its kind (`ChatMediaViewer.open`), over the chat's
  media lists (`ChatMediaHistory`, `ScanningChatMediaHistory`,
  `ChatMessageArchive`) and the gallery that windows them
  (`ChatMediaGallery`). A message on its way and a link preview's media page
  alone; the strip shows the pictures of the message shown.
- The viewer opens at once, on the tapped item alone, with no wait for the
  chat's list. Its neighbours and the list's count arrive as the history
  finds them and the item shown stays where it is; the "N of M" counter
  shows once the count is known. `ChatMediaGallery.budget` and
  `open(budget:)` are gone. `ChatMediaSlice.skippedBefore` and
  `skippedAfter` are null while not known (`ChatMediaSlice.counted`).
- `ScanningChatMediaHistory` no longer reads the whole chat on the first
  question. It reads the entry's chunk and the two beside it, answers from
  them, then indexes the rest in the background a chunk at a time, outward
  from the entry, and keeps the index; `whenIndexed` completes once the
  counts are known.
