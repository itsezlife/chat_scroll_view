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
| `ChatViewerChrome` | The chrome per entry: sender, date, caption, the entry's actions, the strip of its message's pictures. |
| `ChatMediaViewer` | The one entry a cell's tap calls. |

Fakes: `FakeChatMediaHistory` in `testing.dart`.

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

## The chat's history from the device

A chat already read opens and scrolls without a connection, and after a
restart: its source serves the history from the device's `MessageCache`
(`content_model`; `message_cache_drift` is the SQLite one) first and
refreshes it from the server behind. The source mixes in `CachedChatHistory`,
implements `fetchFromServer` in place of `fetchRange`, and turns the cache on
with the host's message codec:

```dart
class MyChatSource extends ChatDataSource with CachedChatHistory {
  @override
  Future<List<IChatMessage>> fetchFromServer({
    required int fromId,
    required int toId,
  }) => api.loadMessages(fromId, toId);
}

final source = MyChatSource()
  ..useMessageCache(cache, chat: CachedChatId('chat.42'), codec: codec);
```

| The cache holds the span | `fetchRange` |
| --- | --- |
| whole, every row decodes | answers from the cache at once; refreshes from the server behind, and a change rewrites the cache and refetches the span's loaded chunks from it |
| not whole, a row does not decode, the cache fails | asks the server and writes its answer back; a server failure fails the fetch |

The cache keeps only messages the server has: never a provisional or held
row. It follows the chat's own confirmed inserts, updates and removals; a
message the source upserts silently (a realtime one) goes through
`rememberMessages`. The known span is kept, and `restoreBoundsFromCache`
seeds it for a launch that cannot reach the server.

After a reconnect the host's `MessageCatchUp` (`content_model`) writes
what changed on the server into the cache; `followCatchUp(catchUp)` lets
the open chat show it (`applyCatchUp`): the loaded chunks holding a
changed id are refetched from the cache, and a catch-up too far behind
refetches every loaded chunk, which the refresh above revalidates.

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
