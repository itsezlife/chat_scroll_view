# chat_ui

The chat's own UI over its packages, in one package. It starts with the
chat-wide media viewer; the chat's other UI and the headless behaviour a host
would want join it over time ([ADR 020](../../docs/adr/020-package-topology.md),
amendment 2026-11-29).

## The chat-wide media viewer

A tap on a photo, video or GIF opens the viewer on the whole chat's list of
that kind, at the item's place in it, as a media search would page it. A
picture sent as a file pages through the chat's pictures sent as files
(`ChatMediaFilter.files`), as shared media keeps documents with the files. It
opens on the frame of the tap, on the item alone; the neighbours and the
"N of M" count arrive as the history finds them, without moving the item.

```dart
final history = ScanningChatMediaHistory(
  source: dataSource,
  entriesOf: (message) => [/* one ChatMediaEntry per media item */],
);

// In the media host's onOpenViewer:
ChatMediaViewer.open(
  context,
  request,
  items,
  chat: ChatMediaViewerContext.forSource(
    dataSource,
    chatId: chatId,
    entriesOf: entriesOf,
    history: history,
    state: mediaState,
    actionsOf: (entry) => [/* the entry's ViewerActions */],
  ),
);
```

| Type | Role |
| --- | --- |
| `ChatMediaHistory` | The chat's media lists as a search answers them: `around`, `before`, `after` an entry, with exact counts once known (null until then). A server search fits it. |
| `ScanningChatMediaHistory` | The history read from the chat's own messages through a `ChatMessageArchive`: the entry's chunk and its two neighbours first, the rest in the background, a chunk at a time, kept and current through the data source's mutations. |
| `ChatMessageArchive` | A chat's history by id range; `ChatMessageArchive.of(source)` is the source itself when it holds its history, else its range fetch in full chunks. |
| `ChatMediaGallery` | The viewer's `GallerySource`: a window over one list, loading neighbours as the reader nears an edge, following the list as it changes. Pages the message alone for a message on its way, a link preview's media, or a list with no place for the item. |
| `ChatMediaOrigins` | The viewer's bridge to the chat's cells, by item id. |
| `ChatViewerChrome` | The chrome per entry: sender, date, caption, the entry's actions (Forward in the bar; Save, Show in chat, Reply, Share and Delete in the menu), the strip of its message's pictures, the play button morphing between play and pause. |
| `ChatViewerSettingsIcon`, `ChatViewerGlyph` | The settings button's icon with the speed playing in a rolling badge, and the viewer's own stroke glyphs (loop, message). |
| `ChatMediaViewer` | The one entry a cell's tap calls. |

Fakes: `FakeChatMediaHistory` in `testing.dart`.

## The chat list

The chat list's skin over the root package's chat list engine: a
`ChatListDataSource` (`SyncChatListDataSource` over `content_model`'s
`ChatList`, kept by the sync engine), a `ChatListController` (open, select,
folder, scroll) and the widget-free `ChatListRow`. The host makes them and a
`ChatListView` under the chrome's theme, strings and text root:

```dart
final data = SyncChatListDataSource(chatList)..load();
final controller = ChatListController(
  onOpen: (chat) => Navigator.of(context).push(chatRoute(chat)),
  onOpenArchive: () => controller.showFolder(ChatFolder.archive),
);

ChatListView(
  dataSource: data,
  controller: controller,
  deliveryOf: (chat) => outbox.sending(chat.chat) ? ChatDeliveryMark.sending : null,
);
```

| Type | Role |
| --- | --- |
| `ChatListView` | The rows, moving when the order changes, the archive row, paging near the end, the retry row; taps and long presses go to the controller (a long press on the avatar to the `preview` when one is given), the `actionPolicy` names the saved chat (its avatar is a bookmark on the tokens' saved gradient) and the pin limits, the offset is kept in it, and what plays in the rows pauses while the list scrolls (the content scope clock's `fastScroll` layer). |
| `ChatListPreview`, `ChatPreviewMenu`, `ChatPreviewAction`, `ChatPreviewHit` | The **chat preview** from the list (`ChatListView.preview`): a long press on a row's leading 60 (the trailing 60 right to left) shows the chat's real screen in a card over the list (the peek core's card), while nothing is selected and no open runs; elsewhere the long press selects. Portrait: the lift keeps the card with its menu (`ChatPreviewMenu.$Android`: read or unread, pin or unpin (none past the folder's pin limit), mute or unmute (not for the saved chat), delete; `$IOS` adds archive), a row closes the card and then hands its action to the host (a pin 100 ms later), a tap on the card opens the chat fully. Landscape: no menu, a pull of 60 opens it, the lift closes it. Opening fully moves the same screen, under one global key, into the route the host pushes with no transition: its state, source and loaded rows stay, and the preview ends there. |
| `ChatListPreviewLine` | A row's second line in words: the prefix ("Draft", "You", a name), the thumbs, the body (a caption, a media name such as "3 photos" or "🦆 Sticker", the words), and whether it is in the media colour. |
| `ChatListPreviewText` | Draws it: prefix colours, 18 × 18 thumbs (blurred under a spoiler, a play glyph on what plays), inline styles, spoilers masked, inline emoji through the content scope. |
| `ChatListMediaWarmup` | Warms the media of the list's first chats' top messages ahead of their rows: each thumb's descriptor told to the pipeline, its picture preloaded at the row thumb's size (`ChatListPreviewText.thumbPreset`), at preload priority, once per top message. `ChatListView` runs one (`warmMedia`, 20 chats). |
| `ChatListCell` | One row from its parts; `ChatListRowCell` and `ChatListArchiveCell` fill it from a chat and from the archive; `ChatListSelectedCheck` marks a selected chat. |
| `ChatListCellStyle` | Geometry, type sizes and which parts show; `$Android` for the main list, the archive and pickers, `$AndroidSearch` for results. |
| `ChatListDateForm` | Which date form a row shows; the words are the chrome's `ChatListStrings`. |

Colours are the chrome's `ChatListTokens`; words are its `ChatListStrings`.
A picker uses `$Android` with a `cellBuilder` that adds its check.

## The connection status

A header tells the user where the connection stands while the app is not
online: `ConnectionStatusLine` says "Waiting for network…", "Connecting…" or
"Updating…" (the chrome's `ConnectionStrings`) in place of the chat's
subtitle or the chat list's title. It reads the status a header shows,
`ShownConnectionStatus` from `content_model`, which the host makes once for
the app over its `ConnectionMonitor` with the platform's `ConnectionGrace`:

```dart
final monitor = ConnectionMonitor(network: online);
final shown = ShownConnectionStatus(monitor, grace: ConnectionGrace.mobile);

ConnectionStatusLine(
  status: ValueListenableBridge(shown),
  child: Text(subtitle),
);
```

## Reactions under a message

`ReactionChips` draws a message's effective reactions (`content_model`): the
server's picture with the user's pending choice over it. It changes nothing
itself.

| The host | The row |
| --- | --- |
| Gives the effective reactions, the `ReactionSet`, the chat's kind, what the message is (`ReactionMessageKind`) and whether it is the user's | Orders the chips, chooses a count or people's pictures, wraps, colours by the theme's `ReactionChipTokens` |
| Draws a person (`personBuilder`) | Asks for one per picture, at the size the platform draws |
| Runs `ReactionTap` on a press and puts the set in its action log | Reports every press, unguarded, and a long press with the chip's rectangle |
| Passes no `onPressed` while messages are being selected | Leaves the press to the message |
| Wraps the text and the row in `ReactionsBelow` | Keeps the platform's distance; the text stays mounted |
| Keeps the row mounted with no reactions | Lets the first chip appear and the last one leave |
| Gives its bubble the reactions as `ChatMessageChangeTransition.boundsIdentity` (null unless `ReactionChips.animatesIn`), or sets `resizes` | Takes its final size at once, or goes to it along the change |
| Puts the row last in the message's content (`ChatMessageBody`), or gives it the `time` | Says where its last line ends, or places the time itself |
| Places a row outside a bubble with `ReactionChipsGeometry` | Has the same size and chip rectangles |
| Draws a reaction elsewhere (the menu's strip) with `ReactionPicture` | |

`ChatReactions` holds what a message shows and what a choice does:

| The host | The package |
| --- | --- |
| Implements `ChatReactionsHost`: the server's reactions, the chat's `ReactionRules`, the log a choice waits in | Lays the pending set over the server's (`effectiveAt`); runs `ReactionTap` and sends the whole set, or tells the denial (`react`) |
| Says how a choice ended: `taken`, or `refused` with the `ReactionDenial` its server's answer stands for | Keeps a taken set on the message until the server's own picture; shows the server's again after a refusal |

A chosen reaction flies to its chip through the chat's `ReactionFlight`:

| The host | The package |
| --- | --- |
| Owns one `ReactionFlight` a chat, and wraps the chat in a `ReactionFlightOverlay` | Follows the platform and the motion speed; draws over menus and bubbles |
| Gives each row the flight and its message's id (`ReactionChips.flight`, `messageId`) | Lands at the chip wherever the chat has scrolled it; leaves out of the chip what is on its way |
| Calls `start` when a reaction was added, with the picture's rectangle, or without one to play in place | Runs one in a chat on a phone, one on a chip on a desktop; shows the set's `around` content or a `ReactionSwarm`; the chip's picture plays the set's `activate` content once. A `quick` one waits for the message to change first |
| Wraps the picture chosen from in a `ReactionFlightOrigin` | Leaves it out while it is on its way |
| Calls `cancelAll` when a message is sent | Fades what runs; nothing stays hidden |

Under a pointer a message has a quick reaction control at its corner:

| The host | The package |
| --- | --- |
| Owns one `QuickReactionController` a chat, and wraps the chat in a `QuickReactionLayer` | Shows, grows, scrolls and hides the control; none on a phone or while `enabled` is false |
| Wraps each bubble in a `QuickReactionArea`, with what it offers now (nothing for a message not sent, or during a selection) | Follows the bubble as the chat scrolls |
| Sets the reaction in `onChosen`, and starts a flight from the picture | Goes at the press, so a second one finds nothing |

The menu's strip expands into the full picker:

| The host | The package |
| --- | --- |
| Returns a `ReactionPicker` from the menu's `pickerBuilder`, with the strip's order, its content and its packs | Lays out the sections, grows from the strip, its cells coming in as it reaches them, and goes back into it, keeps over the keyboard |
| May pass `keyboard`, how far the soft keyboard reaches up on every frame, and a `layout` where the `ReactionStyleScope` is not above the menu | Moves with it and keeps its size; without it takes the view's insets |
| Gives a search of emoji no other surface asks | Narrows it to the set and custom emoji (`ReactionSearch`) |
| Passes `flat` for a chat with a list of its own | Shows one grid, without a search or packs |
| Says what a choice would do (`resultOf`, its `ReactionTap`), and shows a denial in `onDenied` | Locks what it denies, and stays open at the press |
| Reads the menu's result: the reaction, its picture's rectangle, how it was found | Fades with the menu and leaves the cell empty while the picture flies |

### Who reacted

| The host | The package |
| --- | --- |
| Gives `MessageReactors`: the `ReactorsSource`, the server's message id, the effective reactions, the chat's kind | Answers `hasMenuRow`, `opensFrom` and `hasTabs`; asks for nothing when the recent reactors are all there are |
| Says who people are with `ReactorPeople` (names, pictures) | Draws `ReactorsList`: pages, a retry line, a placeholder while it waits |
| Puts `ReactorsMenuRow` and `ReactorsMenuPage` in a `ChatMessageMenuItem.page`, over a `ReactorsLists` it disposes with the menu | Tabs past ten reactions of more than one kind; the page takes the height of the tab shown |
| Calls `ReactorsPopup.show` from `ReactionChips.onLongPress` | One reaction's list by the chip, without tabs; on a phone over the blurred chat, with the reaction large (needs a `BackdropSnapshotSource` above the app; without one the chat is dimmed) |
| Opens the person told to `onOpenUser` | Tells one press, opens nothing |

A chat's unread reactions are read by sight:

| The host | The package |
| --- | --- |
| Owns one `UnreadReactionsController` a chat, over the server's count, an `UnreadReactionsSource`, its `ChatReadGate` and flight | Counts, less what was read here and the server does not know of yet; ends as the server's count |
| Implements `UnreadReactionsHost`: what shows of the chat, whether it moves, the reads on their way, what the server tells of each message's reactions, the read calls, the way to a message | Sends one read a frame with every message seen; asks for the next one once at a time |
| Wraps each chips row in an `UnreadReactionsSight` with the message's server id | Reads it once in view and plays its effect once; in a group a phone throws the reactors' pictures (`ReactionFlightOverlay.personBuilder`) |
| Calls `settled` when its log settled a read, `restored` when it read back an earlier run's | Lets go of a read the count never answered |
| Puts `UnreadReactionsControl` in its side controls while the count is above 0 | Goes to the next one at a press; its menu reads them all |

The rules themselves (`ReactionChipForm`, `ReactionChipLayout`,
`ReactionChipPolicy`) have no widgets and are in `chat_scroll_view`.
`ReactionChipsGeometry.policyOf` picks the platform's: a phone's or a
desktop's; on the web, by the window's width and input classes.
`ReactionChipPolicy.inBubble` says whether a kind of message has its chips in
the bubble.

A host changes measures and times by a `ReactionStyleScope` above the chat:
`ReactionStyle` holds both families' chips, flights and pickers (with the
menu's strip: `stripOf` is the menu's `stripLayout`), how a chosen picture
plays in its chip (`mobileActivation`, `desktopActivation`) and the reactors
popup. The colours are the theme's. Two choices have presets:

| Choice | Presets |
| --- | --- |
| `mobileActivation`, `desktopActivation` | `ReactionActivationMotion.swell()`, the default: the picture grows 1.45 times and settles. `.framed()`: content with a margin of its own in a box twice the picture; `.framed(artwork: 0.5)` for content without one |
| `mobileFlight`'s `thrown` | `ReactionThrow.burst`, the default: twelve small copies of a set emoji. `ReactionThrow.spread`: seven large ones of any reaction |

## Opening a page with its content

A chat should slide in with its messages already laid out, never as an
empty page that fills in. `HeldOpen` pushes the page at the tap, so it
starts preparing at once, and holds its open transition at its start until
the page says its first frame is ready, or a short timeout passes, after
which it slides in with whatever it has.

```dart
class ChatRoute<T> extends PageRoute<T>
    with CupertinoRouteTransitionMixin<T>, HeldOpenRoute<T> { /* ... */ }

final opens = HeldOpen(); // one per opening page, disposed with it

onTap: () => opens.push(Navigator.of(context), ChatRoute(builder: ...)),

// In the chat, once its rows are in hand:
HeldOpenScope.ready(context);
```

| Phase | Open | Ready / timeout | Back | Transition ends |
| --- | --- | --- | --- | --- |
| idle | pushes, held | — | — | — |
| holding | refused | starts the transition | refused | idle (page gone) |
| opening | refused | — | refused | idle |

`HeldOpenPolicy` holds the table. A route mixing in `HeldOpenRoute` but
pushed another way (a deep link, a restored route) opens at once.

### While the chat is not there yet

The header and the composer never wait for the messages: a host builds them
from what it knows of the chat, and only the message area has a loading form.
`ChatOpeningController` says which; `ChatOpeningArea` draws it.

```dart
final opening = ChatOpeningController(
  policy: ChatOpeningPolicy.forPlatform(defaultTargetPlatform, isWeb: kIsWeb),
  kind: ChatKind.group,
);

ChatOpeningArea(
  controller: opening,
  skeleton: ..., // shapes of messages
  sent: ...,     // the messages the user sent meanwhile
  failure: ...,
  ...
);

opening.send(); // a message was sent before the chat was there
opening.land(); // the chat is there
opening.fail(); // or it could not be read; open() reads again
```

| Preset | Private chat | Group, channel | The same in a wide window | A message sent meanwhile |
| --- | --- | --- | --- | --- |
| `android` | spinner | shapes of messages | spinner | at once, under the shapes or in the spinner's place |
| `iOS` | spinner | shapes of messages | shapes of messages | at once, alone |
| `desktop` | nothing | nothing | nothing | with the chat |
| `web` | spinner | spinner | spinner | with the chat |

Every control works from the first frame. A chat that failed keeps its back
and its menu; `ChatOpeningController.has` answers for each.

A form shows once `ChatOpeningPolicy.delay` has passed, by default the time
`HeldOpen` waits; `copyWith` changes it. `ChatOpeningStyle` holds each
platform's sizes and motion.

## Sounds and haptics of messages

```dart
final cues = ChatCues(policy: ChatCuePolicy.forPlatform(defaultTargetPlatform));

// Once, before the first frame. The switches stand in front of the sink.
ChromeCues.bind(ChromeCues(
  sink: ChatUiCues.gate(
    samplesAndHaptics,
    settings: () => notificationSettings.value, // inChatSound: both ticks
    sounds: () => app.sounds,
    haptics: () => app.haptics,
  ),
));

// ChatOutbox.onSent, an album as one:
cues.sent(isOpen: sent.chatId == openChat, isSilent: isSilent(sent.payload));

// Around the sink that draws the notifications and the banner:
MessageNotifications(sink: ChatNoticeCueSink(drawing, cues: cues), ...);
```

| Moment | When | Its sound slot |
| --- | --- | --- |
| `messageSent` | the server confirmed a message | `sent` |
| `messageReceived` | one arrived in the open chat | `received`; `notice` on iOS |
| `noticeArrived` | one arrived in another chat, the app in front | `notice` |

The host has a file for each slot and plays `notice` as a notification. What
a moment plays is a row of `ChromeCueTable`; when it is one, and which, is
`ChatCuePolicy`: a null moment is never raised. A notification the system
posts has its channel's sound, unless `playsPostedNotices`. The model gives no
alert for the open chat with `inChatSound` off, so `messageReceived` is then
not felt either.

### Choosing the sound of notices

```dart
final picker = SoundPickerController(
  scope: SoundPickerScope.chat(chat.id, chat.kind), // or .kind(ChatKind.group)
  policy: SoundPickerPolicy.of(platform),
  catalog: tones,                                   // the host's ToneCatalog
  sounds: () => settings.value.sounds,
  onSave: settings.saveSounds,
  onPreview: (preview) => switch (preview) {
    SoundPreview$Play(:final sound) => samples.playAskedFor(sound),
    SoundPreview$Stop() => samples.stop(),
  },
)..addNoticeListener(showOnThePicker);
```

It has no widgets: one `SoundPickerState` (the choice, the tones, a phase)
and what the user does. A row plays as it is chosen and stops on another row
and on leaving; a burst of taps on a row is heard once. A tone whose file is
not on the device is asked for and not played.

| | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- |
| Saved | on leaving | on `confirm` | on `confirm` | at once |
| The volume | no | no | yes | no |
| Tones, adding one | yes | yes | yes | no |
| An added tone is chosen | no | no | yes | — |
| A chat's default | the app's sound | what its kind has | the app's sound | the app's sound |

`add` takes the file the host let the user pick and holds it to the
catalogue's `ToneRules`; one that is refused adds nothing, and the notice
names the reason and the rules. A deleted tone that was chosen gives way to
the default.

Its surface is opened by a presenter, which disposes the picker as it is left:

```dart
final sounds = SoundPickerPresenter(
  style: SoundPickerStyle.of(platform),
  pickFile: files.pickTone,           // null: nothing can be added
  onNotice: (context, notice, words) => // the context is on the picker
      bulletins.of(context).show(words),
);
sounds.open(context, create: () => SoundPickerController(...));
```

| | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- |
| Opens on | a page | a sheet | a box | a box; a sheet in a narrow window |
| The mark of the choice | a radio | a check | a radio | a radio |
| Deleting an own tone | hold, select | swipe | secondary click | — |

Sizes, motions and the order of the sections are values of
`SoundPickerStyle`; the header, titles, notes, rows, marks and the footer are
`SoundPickerSlots`. The words are `ChromeStrings.soundPicker`.

### Who plays a chosen sound

```dart
ChatCues(
  policy: ChatCuePolicy.forPlatform(defaultTargetPlatform),
  tones: tones,                              // the host's ToneCatalog
  vibration: () => settings.vibration,       // a NoticeVibration, or null
  isRingerSilent: () => device.ringer.isSilent,
);
```

The tone reaches the door's sink as `ChromeCue.sample`, in the `notice` slot,
so the guards, the switches and the ringer hold for it. A tone whose file is
not on the device plays the default sound and is asked for; the next notice
plays it. The host's sink reads the file, and plays the slot's own when it
cannot. `ChromeCue.pattern` is for a sink whose device takes one; another
plays the haptic kind.

### Save for notifications

`ToneSaver.offers(MessageTone(...))` is `MessageMenuSubject.canSaveTone`:
true when the file passes the catalogue's `ToneRules`, it is no tone yet, it is
neither view-once nor protected, and the host's `isAllowed` says so. `save`
gives a `ToneSaving`: the tone, or the notice to show in the words of
`SoundPickerWords`.

## The message menu

The viewport (`chat_scroll_view`) reports a menu gesture as a
`ChatMessageMenuRequest`, and `ChatMessageMenu.show` presents rows over the
message. Between them,
`MessageMenuPolicy` decides, with no widget, what the menu offers:

```dart
const policy = MessageMenuPolicy.android();
final query = MessageMenuQuery(
  subject: const MessageMenuSubject(hasText: true, editable: true),
  point: MessageMenuPoint.bubble,
  writeAccess: capabilities.writeAccess,
);

if (policy.outcomeOf(MessageMenuGesture.tap, query) ==
    MessageMenuGestureOutcome.menu) {
  final answer = policy.answer(query);
  // answer.entries in order, answer.reactions: draw them as you like.
}
```

| Platform | Pick it by |
| --- | --- |
| `android()`, `iOS()`, `desktop()` | the app's platform |
| `web(touch:)` | the input the user drives the browser with now, never the desktop preset |

`answer` with no entries opens no menu. Labels, icons, the rows of a pressed
media item (`MessageMenuEntry.media` marks their place) and what a chosen
entry does are the host's.

## An open chat without its widgets

The rules of an open chat's screen, each a plain Dart type over the host's
seam: a skin draws the state and calls the methods.

| Type | Role | Host's seam |
| --- | --- | --- |
| `UnreadBoundaryController` | Where the unread messages start in one open: the row the "unread" line goes above, and where the list opens to show it. | the chat's data source and scroll controller |
| `ChatReadingPositionKeeper` | Keeps where the reader stood in a chat, for its next open. | `ChatReadingPositionStore` |
| `ChatReadTracker` | Tells the server what was read: the user's own newest and the incoming messages up to the baseline, while `ChatReadGate` says the chat can be seen. | `ChatReadSink` |
| `PageDownController` | The page-down control: when it shows, its unread badge, which rows count as read (`PageDownReadPolicy`), a press. | `PageDownViewport` |
| `ChatBackLadder` | One back closes one layer of the chat, the innermost first, then leaves (`ChatBackPolicy`). | `ChatBackSurfaces` |
| `ChatHeaderController` | The header's modes (chat, search, selection), the selection it still draws as it fades out, one action at a time (`HeaderTapGuard`). | — |
| `ChatRecordController` | Recording in the chat: what a press, a slide, a key or a tap of the record button does, what the composer's panel shows, who may record, what is asked before leaving (`ChatRecordPolicy`). | the app's `RecordSession` and its `ChatRecordDesk` |
| `FullPlayerController` | The full player for music: order, repeat, speed, seek, the queue's list and its search, the actions, and the form for a window (`FullPlayerPolicy`). | the app's `SharedPlayer`, `PlayerBarFactsOf`, a `FullPlayerGate` per action |
| `PlayerBarController` | The player bar: which item shows, its lines and controls, the speed, close, seek, where its text leads (`PlayerBarPolicy`). | the app's `SharedPlayer` and `PlayerBarFactsOf` |
| `EmojiInteractionBatcher` | Taps on a message's large emoji, sent to the other user in batches of a second at most. | `EmojiInteractionSink` |

```dart
final pageDown = PageDownController(
  viewport: PageDownViewport.of(scrollController),
  dataSource: source,
  baseline: baseline, // shared with the ChatReadTracker
  reading: readGate,
);

ValueListenableBuilder(
  valueListenable: pageDown,
  builder: (context, state, _) => MyButton(
    visible: state.isShown,
    count: state.count,
    onTap: pageDown.press,
  ),
);
```

### The player bar

One item on every screen, the voice before the music. The host looks up what
it knows of an item by its key and goes where the text leads. A notice is a
bulletin, but for `PlayerBarNotice.holdForSpeeds`: a hint beside the button.

```dart
final bar = PlayerBarController(
  player: player, // the app's one
  policy: PlayerBarPolicy.of(platform, hasTouch: hasTouch),
  factsOf: (item) => messages.playerFactsOf(item.key),
  mayAct: (action, item) => chat.mayLeave(), // refuses a close or a jump
)
  ..addOpenListener((to) => switch (to) {
    PlayerBarDestination$Item(:final item) => router.reveal(item.key),
    PlayerBarDestination$Player(:final item) => router.openPlayer(item.key),
  })
  ..addNoticeListener((notice) {
    if (notice is PlayerBarNotice$HoldForSpeeds) return; // the row's own
    bulletins.show(notice.say(ChromeStringsScope.playerOf(context)));
  });
```

| To change | Give |
| --- | --- |
| what a kind of item is called | `PlayerBarKindRule.text`, a `PlayerBarTextRule` of your own |
| which controls it has, its line, where its text leads | the rest of `PlayerBarKindRule` |
| the speeds, a press on the button, the menu, its hint | `PlayerBarSpeedRule` |
| what a change of speed tells | `PlayerBarSpeedNotices` of your own |
| what close ends, what the host is asked before | `PlayerBarPolicy.closes`, `asks` |
| when loading shows | `PlayerBarPolicy.loadingAfter` |
| which items a screen shows, when it has no bar | `filter`, `isSuppressed` |
| the words | `ChromeStrings.player` |

The stock look is `PlayerBarRow`, a row of a header panel stack:

```dart
// A screen with a stack of its own.
final player = PlayerBarPanel(bar: bar, style: PlayerBarStyle.of(platform));
final stack = HeaderPanelController(
  vsync: this,
  policy: HeaderPanelPolicy.chat(defaultTargetPlatform),
  rows: player.rows, // open on the first frame while something plays
);
player.addListener(() => stack.update(player.rows));

// Or once over a window or a browser's app.
PlayerBarShell(bar: bar, style: style, panels: HeaderPanelPolicy.desktop, child: app);
```

`PlayerBarChatOpener` answers `addOpenListener` for one open chat: its own
items it reveals, the rest it hands on. The row needs
`ChromeStrings.playerControls` beside `player`. A row of your own needs the
controller only.

| To change | Give |
| --- | --- |
| a size, the order of the parts, a motion | `PlayerBarStyle` (`copyWith`, `withPart`) |
| the colours | `PlayerBarTokens` in the theme |
| a part, the text, the line, the hint, the menus' rows | `PlayerBarSlots` |
| the orders in the menu of the order button | `PlayerBarKindRule.orders` |
| the menu's look, digits or dials for icons, the slider's name | `PlayerBarMenuSpec` |
| where the bar stands in an app | `PlayerBarShell.builder` |

### The floating round video

A round video goes on over the app while its row cannot show it: scrolled away,
under another screen, or with its chat left. The controller is made once for the
app and the host goes once over the navigator, never into a screen. It follows
playback and never owns it.

```dart
final float = FloatingMediaController(
  player: player, // the app's one
  rows: rowPictures, // the MediaRowPictures the chats have in scope
  policy: FloatingMediaPolicy.of(platform),
  places: FloatingMediaPlacesStore(namespace: 'float')..load(storage),
  recording: isRecordingRound, // hides it; the item plays on
)..addRevealListener((item) => router.reveal(item.key)); // a double tap

MaterialApp(
  builder: (context, child) => FloatingMediaHost(
    floats: [
      FloatingRound(
        controller: float,
        style: FloatingRoundStyle.of(platform),
        areas: areas, // desktop: what each FloatingMediaAreaBox reports
      ),
    ],
    child: child!,
  ),
);
```

With several windows each has a host whose `FloatingRound.window` names it; call
`attach`, `activate` and `detach` as they come, are used and go.

| To change | Give |
| --- | --- |
| whether there is one, its size, how long its place is kept | `FloatingMediaPolicy` |
| where it rests, what letting go does | a `FloatingMediaRest`, a `FloatingMediaRelease` of your own |
| how it comes and goes, a flight out of the row | `FloatingMediaMotion.passage` (`FloatingMediaPassage$Flight`) |
| the drag's fade, the spring, the throw | the rest of `FloatingMediaMotion` |
| the ring, the shadow, the disc | `FloatingRoundStyle` |
| a part, or all of its look | `FloatingRoundParts` |
| something else that floats | another widget in `FloatingMediaHost.floats` |

### The full player

`FullPlayerController` stands under a sheet and a panel alike, over the music
of the shared player. The policy says which one a window gets, or none:

```dart
final policy = FullPlayerPolicy.of(platform);
final full = FullPlayerController(
  player: player,
  policy: policy,
  factsOf: (item) => messages.playerFactsOf(item.key),
  gates: {FullPlayerAction.forward: rights.mayForward},
  onAction: (action, item) => router.actOn(action, item),
);

final form = policy.form.of(widthClass, inputClass);
```

An action without a gate is not shown. The surface tells `showRows` which rows
are in view, and the queue loads on near an end.

| To change | Give |
| --- | --- |
| the form of a window | `FullPlayerFormRule` |
| the controls, the actions, the speeds | `FullPlayerPolicy.copyWith` |
| the list's order, its size, its search | `FullPlayerListRule`, `FullPlayerSearchRule` |
| what a search finds | `FullPlayerMatch` |
| the list of a queue of your own | `windowOf` with a `FullPlayerWindow` |
| other devices | `PlayerCast` |

The stock look opens over it, as a sheet or as a panel at the bar, by the
policy's form for the window. Opening it puts the keyboard away; closing it does
not bring it back.

```dart
final presenter = FullPlayerPresenter(
  full: full,
  style: FullPlayerStyle.of(platform),
);

presenter.open(context, anchor: barRect);
```

| To change | Give |
| --- | --- |
| a size, a motion, the order of the buttons | `FullPlayerStyle` (`copyWith`) |
| how high the sheet rests | a `FullPlayerRestRule` in `FullPlayerSheetSpec.rest` |
| the colours | `FullPlayerTokens` in the theme |
| the words | `ChromeStrings.fullPlayer`, `ChromeStrings.playerControls` |
| a part, a row, a picture, the header | `FullPlayerSlots` |
| a wide button under the controls | `FullPlayerSlots.below` |
| more rows in a menu | `FullPlayerSlots.actionEntries`, `modeEntries`, `speedEntries` |

`FullPlayerSheet`, `FullPlayerPanel` and `FullPlayerControls` can each be
mounted on their own.

### Playing a chat's items

The app has one `SharedPlayer`; a chat gives it what its rows show. A
`ChatPlaybackEntry` is one voice, round video or piece of music of a message;
the host reads them from its messages.

```dart
final store = ChatPlaybackStore(namespace: 'player')..load(keyValues);
final player = PolicySharedPlayer(
  // …
  store: store,
  listened: ChatListenedSink(contentOpened), // its policy says what counts
);

// With the chat's screen; what plays goes on without it.
final playback = ChatItemPlayback(
  player: player,
  owner: chatId,
  entryOf: rows.playbackEntryOf,
  startOf: (entry) => store.positionOf(entry.key),
  queueOf: (entry, start) => PlaybackSourceQueue(
    ChatHistoryQueueSource(
      start: entry,
      shown: source,
      open: () => histories.open(chatId), // a ChatPlaybackHistory of its own
      entriesOf: playbackEntriesOf,
    ),
    start: start, // a tap, a raise, a volume key
    policy: queuePolicy,
  ),
);
MediaItemPlaybackScope(playback: playback, child: chat);
```

| To change | Give |
| --- | --- |
| what a tap starts | `queueOf`: any `PlaybackQueue`; over a list of your own, `ChatListQueueSource` |
| what counts as listened to | the `ContentOpenedPolicy` of `ContentOpened`, `ChatListenedSink.kinds` |
| what plays, and as what | the entries you read from a message |
| how loud an item is, its transcript | `level` (the player's own by default), `onTranscript` |

A phone at the ear, and the volume keys. Both are made with the open chat; set
`isInFront` as it comes to the front and is covered, and dispose them when it
closes:

```dart
final raise = ChatRaiseCoordinator(
  detector: ear, // the one the sound arbiter has
  policy: ChatRaisePolicy.of(platform),
  record: record,
  playback: playback,
  entries: () => loadedOldestFirst,
  facts: () => ChatRaiseFacts(hasText: composer.hasText),
);
final volumeStart = ChatVolumeKeyStart(
  keys: volumeKeys,
  playback: playback,
  candidates: mediaState.startCandidates,
  record: record,
);
```

A raise goes on with a paused recording, plays the first voice nobody heard, or
records one; lowering the phone turns that recording into a take that waits.
`ChatRaisePolicy` says which of these a platform does and what is in the way
(`copyWith`, or `off`); the user's switches are the arbiter's `SoundInputs`. A
volume key starts the round video on screen with its sound.

### Transcribing recordings

`ClipTranscription` writes down voice messages and round videos behind the
`Transcription` seam, for the rows of `message_media`. Make one for the account,
above the chats: a recording is heard on when its chat is closed.

```dart
final transcription = ClipTranscription(
  device: deviceRecogniser, // give it also where its library may be missing
  server: serverRecogniser, // or none
  policy: TranscriptionRoutePolicy.device,
  store: transcripts,
  recordingOf: (item) => switch (mediaOf(item)) {
    final media? => TranscribedRecording(
      key: media.descriptor.key,
      mimeType: media.descriptor.mimeType ?? 'audio/ogg',
      open: () => lend(media),
      isSecret: isSecret(item.chat),
      mayBeKept: !media.lifetime.isLimited,
    ),
    null => null,
  },
);
```

| `TranscriptionRoutePolicy` | Hears a recording |
| --- | --- |
| `device` | the device alone |
| `deviceThenServer` | the device; a server for what the device cannot hear at all |
| `serverThenDevice` | a server; the device for what may not go there or is refused |

A secret chat's recording never goes to a server, by any policy, and nothing
goes to one after the device failed. A server hears nothing by being wired: with
no recogniser on the device, give `serverThenDevice` too. Set `policy` at any
time, as from a setting.

`accessOf` adds rules of your own (a plan, a longest recording); tell
`accessChanges` when they change. `TranscriptStore` keeps texts between
launches: answer a `read` at once where you can, and a row has its text in its
first frame. Hold your store to `TranscriptStoreContract`. Close the recognisers
after `dispose`.

### Settings of speech

What a person decides about speech turned into text: which languages are on the
device and used, text while recording, the device or a server.

```dart
final settings = SpeechSettingsController(
  models: models, // a SpeechModels of mpx_core
  liveText: SpeechSwitchSetting(value: liveText, onChanged: keepLiveText),
  preferred: [SpokenLanguage(appLanguage)], // shown first
);

// On a page of yours that scrolls.
SpeechSettingsSections(settings: settings, openedAt: missingLanguage);
```

- A tap on a language chooses it, and fetches it when it is not here. With none
  chosen the language is told from the sound
- One file may serve several languages: they are fetched together, and the
  question before a deletion names the ones that go too
- `openedAt` brings a language into view and lights it, for a transcript whose
  model is missing (`MediaTranscripts.onModelMissing`)
- Give `place` only where you have a server and allow it. The privacy text then
  no longer says that speech stays on the device
- "Learn more" opens `SpeechPrivacySurface`. It asks for no consent

| To change | Use |
| --- | --- |
| what a tap does, pausing, deleting without a question | `SpeechSettingsPolicy` |
| sizes, colours, glyphs, motion, the menu's look | `SpeechSettingsStyle` |
| one part, or how sections are laid out | `SpeechSettingsSlots` |
| where models come from, for the privacy text | `origin`, or your own `privacyPoints` |
| the words | `ChromeStrings.speech` |

`FakeSpeechModels` (`package:mpx_core/testing.dart`) is enough to build and test
a page: no recogniser and no native library are needed.

### What plays once

A voice message or a round video of `MediaLifetime.once` never plays in its
row. A tap opens it on a surface of its own, with a small player that the
shared one, its queues and the player bar never hear of. Where a platform
does not play it the tap is refused, and the row says to open it elsewhere.

```dart
final once = ViewOnceController(
  backend: backend, // the app's
  arbiter: arbiter, // the app's
  policy: ViewOncePolicy.of(platform),
  opened: contentOpened,
  onSpent: (request) => chat.dropContent(request.entry), // map it again
  device: device, // volume, screenshots, screen recording: the host's
);

// The row leaves its place while its item is away. The name and the caption
// around the part that travels go along with it and fade.
ViewOnceRow(once: once, itemId: item.id, part: voiceShape, child: bubble);

// The media view's onOpenViewer, for such an item:
ViewOnceSurface.open(
  context,
  once: once,
  request: ViewOnceRequest(entry: entry, peerName: firstName),
  style: ViewOnceStyle.of(platform),
  // Exactly what `message` draws: `RenderMediaBubbleBox.mediaRect`, with the
  // bubble's inset around it.
  anchor: () => ViewOnceAnchor.between(rowBox(), chatBox(), part: voiceRect()),
  message: (context, surface) => VoiceBubble(
    message,
    policy: ViewOnceMedia.over(chatPolicy, surface.style),
  ), // for a round video: its still picture
  onRefused: denials.show,
);
```

It needs `ChromeStrings.viewOnce`, and a `BackdropSnapshotSource` around the
app's navigator for the blurred chat; without one the chat is dimmed.

| To change | Give |
| --- | --- |
| when it opens, closes, asks and is spent | `ViewOncePolicy` |
| whether a video's viewer closes at the end of the pass that takes it | `ViewOncePolicy.picture`, `closesPlayedThrough` (not on iOS); `ViewOnceController(isGone:)` tells that it went meanwhile |
| whose messages being played here opens | `ViewOncePolicy.counts` (received ones; the user's own stay until the receiver opened them) |
| whether screenshots and recordings are blocked | `ViewOncePolicy.hidesFromScreenshots` (on for Android and the desktop); it needs a `ViewOnceDevice`, whose `guard` says what each platform can do |
| which other sounds make room | `ViewOncePolicy.voiceSound`, `roundSound` |
| a size, a colour, a curve, the sparks, the flame, the dust | `ViewOnceStyle` |
| one part | `ViewOnceSlots`: backdrop, round, ring, waveform, control, hint, close |
| the bubble | `message`; it is the host's |
| all of it | your own widgets over `ViewOnceController`; call `left` once they have gone |

Once a message is opened its content is gone, for both sides, and its row is a
line ("Expired voice message"). It turns into it on the screen:

```dart
SpentMediaRow(
  form: MessageRowForm.of(message.media, isGone: isGone(message)),
  style: SpentMediaStyle(fill: pill.fill, text: pill.text),
  child: wholeRow, // the bubble, in its ViewOnceRow, with its avatar
);
```

The line stands alone among the sender runs: give the viewport a
`StandaloneSenderRunLayout`. `lineBuilder` draws another line. The chat list
says the same words for a `MessagePreview.spent`.

### Recording

The host brings the record session; `chat_ui` knows only its contract. With no
session, make no controller and leave the action out.

```dart
// Once for the app.
final desk = ChatRecordDesk(onTake: (chatId, take) => sendTake(chatId, take));
final session = createRecordSession(rules: desk.rules, sender: desk);

// Once for an open chat.
late final ChatRecordController record;
record = ChatRecordController(
  session: session,
  desk: desk,
  ownerKey: chatId,
  policy: ChatRecordPolicy.of(platform),
  confirm: (question) => ChatRecordAlert.ask(
    context,
    question,
    kind: record.value.kind,
    isWaiting: record.value.phase is RecordPhase$Preview,
  ),
  hintsShown: (hint) => settings.shown(hint),
  onHintShown: (hint, times) => settings.keepShown(hint, times),
  capabilities: capabilities,
  feedback: feedback,
);

// The composer's action.
ActionDescriptor(
  id: 'record',
  icon: icon,
  semanticLabel: label,
  onPointer: record.onPointer,
  wrap: (context, button) =>
      ChatRecordPressArea(controller: record, child: button),
);
```

That is the control with no look. The stock one is a skin over the same
controller: the circle with its level waves, the lock, the row with the time and
the words that slide, and a cancelled recording on its way into the bin.

```dart
final skin = ChatRecordSkin(
  record: record,
  vsync: this,
  forms: ChatRecordForms.of(platform),
);

// The action's wrap, in place of the bare press area.
ChatRecordButton(skin: skin, child: button);

// The composer's panel slot.
ValueListenableBuilder(
  valueListenable: skin.panel,
  builder: (context, panel, _) => switch (panel) {
    ChatRecordPanel.recording => ChatRecordRow(skin: skin),
    ChatRecordPanel.preview => ChatRecordPreview(skin: skin),
    ChatRecordPanel.none => Row(children: [
      ChatRecordLeading(skin: skin, child: emojiButton),
      Expanded(child: ChatRecordField(skin: skin, child: input)),
    ]),
  },
);
```

Take the panel from the skin, not from the controller: it holds the row until
it has left. What a host changes, from small to large:

| To change | Use |
| --- | --- |
| a colour | `RecordTokens` of the chrome theme |
| the words | `RecordStrings` of the chrome strings |
| a size, a curve, a time, the waves, no lock, how a cancel looks | `ChatRecordStyle`, `copyWith` on a preset; `skin.style` may change at any time |
| whether it comes before it records, and how one that had hardly begun goes | `ChatRecordStyle.comesAtStart`; `takesBack`, `takesBackWithin` and `takeBack` of `RecordMotion`; `ChatRecordPolicy.hintsUnder` for the hint after it |
| whether it may come before the microphone and the camera are allowed | `ChatRecordPolicy.showsBeforeAccess`, off everywhere: it is never under the system's question; a skin of your own reads `ChatRecordState.showsStart`, and `camera` for the buttons of a round video |
| the look of one kind of window | `ChatRecordForms`: one style each for touch and mouse, wide and narrow; the skin picks by the live window |
| the bar of a recording that a click started | `RecordBarSpec` in `RecordRowSpec.bar`, its level bars `RecordLiveWaveSpec` or none; `waveBuilder` and `pauseBuilder` of `ChatRecordRow` |
| the menu that chooses voice or video | `kindMenuLook`, `kindMenuEntries` or `onOfferKinds` of `ChatRecordButton` |
| the keys | `ChatRecordKeyMap` |
| the keyboard and the text's focus while recording and after | `ChatRecordPolicy.focus`, a `ChatRecordFocusPolicy` |
| one part | a builder of `ChatRecordRow` or `ChatRecordButton`; `RecordMoment` and the `…Frame` classes say where the stock part is |
| all of it | no skin: widgets of your own on `ChatRecordController` and `ChatRecordPressArea`; set `record.layout` |

On a desktop the control has keys while the focus is in the chat. Put them
around its page; a platform whose gesture policy has none takes none.

```dart
ChatRecordKeys(
  controller: record,
  keys: ChatRecordKeyMap.standard(
    platform: defaultTargetPlatform,
    submitsWithModifier: settings.sendsWithModifier,
  ),
  child: chatPage,
);
```

On the web a browser opens its own menu on a secondary click; the
host turns that off (`BrowserContextMenu`) where it wants the menu of kinds.

The on-screen keyboard and the text's focus go by `ChatRecordPolicy.focus`. On a
phone a keyboard that is up stays up, so the list does not move; what is typed
under the recording is dropped. A desktop gives the keys to the recording and
puts the focus into the text after it, a browser lets go of both at the start.
`ChatRecordFocusRules` holds each value, by the live width and input class: how
long the text keeps the focus, where it goes after each `ChatRecordEnding`,
whether that raises the keyboard. The host gives its text field:

```dart
final focus = ChatRecordFocus(
  record: record,
  input: MyComposerInput(composer), // implements ChatRecordInput
  mayMove: () => isOnTop,
  isAssisted: () => accessibility.accessibleNavigation,
);
```

The field has to stay in the tree under the row: in a `ComposerView` that is
`ComposerSpec.keepsField`, with `ComposerView.wrapField` for `ChatRecordField`.

In a browser a press on the chat beside a recording asks whether to throw the
recording away (`ChatRecordPolicy.asksOnPressOutside`, off on the other
presets). Two widgets say what is beside it:

```dart
ChatRecordOutside(
  controller: record,
  child: Column(children: [
    Expanded(child: chat),
    ChatRecordInside(controller: record, child: composer),
  ]),
);
```

A mouse asks as it goes down, a finger as it taps, so the chat still scrolls.
Around more of the window, such as the list beside the chat, all of that is
outside too; keep it inside the route, under its dialogs. A host that draws its
own asks `record.isPressOutside(position)` and calls `record.pressOutside()`.

#### A take that waits

Paused, a recording becomes a take that is heard, cut, sent or thrown away.
`ChatRecordPreview` is its row; the buttons that go on with it and let it be
opened only once are over the record button, inside `ChatRecordButton`. The
second one shows where the session's rules offer it. The composer's own button
sends: its icon is the host's, by `record.value.panel`.

| To change | Use |
| --- | --- |
| a colour | `RecordTokens.preview` |
| a size, a time, no drop, no button for once, how a delete looks, the end played after a cut | `RecordPreviewSpec` in `ChatRecordStyle.preview` |
| how a take may be cut | the session's trim rules |
| one part | `deleteBuilder`, `stripBuilder`, `resumeBuilder` of `ChatRecordPreview`; `dropBuilder`, `onceBuilder`, `sideHintBuilder` of `ChatRecordButton` |
| the questions | `confirm`; `ChatRecordAlert` is the stock one |
| all of it | widgets of your own on `ChatRecordController`: `trim`, `playPreview`, `pausePreview`, `seekPreview`, `setViewOnce` |

#### The words of a recording

A session made with `RecordSpeech` writes down what is said. Then
`ChatRecordButton` shows the words over the row as they come, for a locked
recording and for a dictation. Once the take waits a button in that field sends
the words in place of the voice (`ChatRecordController.sendText`), and the trim
takes away the words it cuts. Without `RecordSpeech` nothing shows.

Over the field are the language with a menu of the others, the settings of
speech where you give `ChatRecordController.onSpeechSettings`, and a button that
sends the words at once. A model that has to be asked for has a button too, and
the wait for the last words can be skipped. All of these need
`RecordStrings.speech`; without it the field shows the words alone. A
recogniser that fails never stops the recording.

Tell a refused dictation in the same words:

```dart
onRefused: (refusal) => switch (refusal) {
  RecordRefusal$Speech(:final reason) => showNotice(
    RecordSpeechWords.of(context).failure(reason),
  ),
  _ => ...,
},
```

| To change | Use |
| --- | --- |
| what a platform says and offers | `RecordLiveTextPolicy` in `ChatRecordPolicy.liveText` |
| a size, a time, the number of lines | `RecordTranscriptSpec` in `ChatRecordStyle.transcript` |
| an action, the menu of languages | `actionBuilder`, `languageMenuLook`, `languageMenuEntries` of `ChatRecordTranscript` |
| the field | `transcriptBuilder` of `ChatRecordButton`, over `skin.transcript` |
| all of it | a widget of your own on `skin.transcript`, with `RecordFieldMotion` for the motion and `ChatRecordController`'s `pickLanguage`, `sendText`, `skipLastWords`, `takeTextBack`, `openSpeechSettings` |

#### Round videos

With `RecordKind.round` among the controller's `kinds` a tap on the button
switches the kind and shows a hint. The picture of the camera is a skin beside
the first one, over the chat and its header and under the composer:

```dart
final round = ChatRecordRoundSkin(skin: skin, vsync: this);

Stack(children: [
  chat,
  Positioned.fill(
    child: ChatRecordRound(skin: round, covered: composerHeight),
  ),
  composer,
]);

// The composer's panel slot, for ChatRecordPanel.preview:
round.take == null
    ? ChatRecordPreview(skin: skin)
    : ChatRecordRoundPreview(skin: round);
```

The buttons that change the camera and turn the light on follow what the
session says of its camera (`LiveRecording.camera`); one that can do neither
has none. The ring fills by the session's `longestOf`.

Two fingers on the circle bring the camera nearer where it does that. The light
of a front camera is the screen: the skin draws the glow, and
`ChatRecordRoundSkin(onScreenLight:)` is told when to raise the screen's
brightness and when to put it back.

A sent recording flies into its message's row: the circle of a voice message
onto the row's control, the picture of a round video onto the row's. Both skins
are a `RecordFlyer`. Give the outbox its origin as the take is handed on, and
put a `ChatRecordLanding` around the control and the picture of every row:

```dart
// ChatRecordDesk.onTake; flyer is skin, or round for a round video:
outbox.sendTake(chatId, take, payload: ..., origin: flyer.startFlight());

// MediaVoiceRowSlots.control; MediaRoundRowSlots.picture is the same with round:
control: (context, data, stock) => ChatRecordLanding(
  kind: SendFlightKind.voice,
  flyer: skin,
  itemId: data.item.id,
  color: data.fileRowColors.disc,
  child: stock,
),
```

The row's own picture comes over the flying one. Have `RecordedTake.cover`
decoded before the row goes in, or that picture is empty at first.

The chat's `MessageMediaState` needs `sendOrigin: outbox.takeSendOrigin`. Put
`message_media`'s `SendFlightScope` around the chat's list: its
`SendFlightPolicy` says from how far a recording flies, and where to while the
list moves. A row that is too far shows itself, and the control goes at once.
Without
`startFlight` a circle grows and fades where it is, and a round picture fades
after a few seconds.

| To change | Use |
| --- | --- |
| a colour | `RecordTokens.round` |
| the hint's and the buttons' words | `RecordStrings` |
| a size, the ring, the time of a motion, no turn, no flight, no buttons | `RecordRoundSpec`, `RecordCameraSpec`, `RecordTrimSpec`, `RecordRoundMotion` in `ChatRecordStyle.round` |
| the screen's glow; where two fingers count, or nowhere | `RecordRoundSpec.light` (`RecordLightSpec`), `zoomArea` |
| the voice message's flight, or none | `ChatRecordStyle.flight` (`RecordFlightSpec`), `copyWith(withoutFlight: true)`; its picture is `ChatRecordButton.flightBuilder` |
| the hint's box and how long it stays | `ChatRecordStyle.hint` |
| how often a hint is shown | the session's `RecordSkinPolicy`; keep the counts with `hintsShown` and `onHintShown` of `ChatRecordController` |
| one part | a builder of `ChatRecordRound`, `ChatRecordRoundPreview` or `ChatRecordButton` |
| all of it | widgets of your own on `ChatRecordRoundSkin`, or on the controller alone |

Leave the action's `capability` null: the controller reports a denial itself,
and a tap may still switch to the kind that is allowed. Ask
`await record.letGo()` before the chat is left, a player bar is closed or a
jump leads away; false means stay. A raised start plays its tone through the
session's own start sound (`ChromeMoment.recordRaised`), not through a cue.

`testing.dart` has a fake for each seam (`PageDownViewport$Fake`,
`ChatReadSink$Fake`, `ChatBackSurfaces$Fake`, …), hand-run frames
(`PageDownFrames$Fake`) and `ChatHeaderRecorder`.
