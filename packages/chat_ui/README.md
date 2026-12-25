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
| `ChatListPreviewSpans` | Draws it: prefix colours, 18 × 18 thumbs (blurred under a spoiler, a play glyph on what plays), inline styles, spoilers masked, inline emoji through the content scope. |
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

`testing.dart` has a fake for each seam (`PageDownViewport$Fake`,
`ChatReadSink$Fake`, `ChatBackSurfaces$Fake`, …), hand-run frames
(`PageDownFrames$Fake`) and `ChatHeaderRecorder`.
