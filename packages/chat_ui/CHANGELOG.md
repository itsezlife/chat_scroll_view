# Changelog

## [Unreleased]

- `HeldOpen`, `HeldOpenRoute`, `HeldOpenScope`, `HeldOpenPolicy`: a page
  opened held is pushed at the tap, so it prepares itself at once, but its
  open transition waits at its start until the page calls
  `HeldOpenScope.ready` or `HeldOpenPolicy.timeout` (200 ms) passes. While
  one open is held or sliding in, `HeldOpen.push` refuses another (the
  same page or a different one) and the page refuses back. A route mixing
  in `HeldOpenRoute` that is pushed any other way opens as before.

- `CachedChatHistory.applyCatchUp` and `followCatchUp`: a catch-up of the
  chat (`MessageCatchUp` in `content_model`) brings the loaded window up to
  date. Applied changes refetch only the loaded chunks holding a changed
  id, from the cache and with no refresh, and a newer id at the chat's end
  moves it; too far refetches every loaded chunk, served from the cache
  (rows kept) and refreshed as shown; the other outcomes change nothing.

- `CachedChatHistory.showsUnconfirmed`: a row of the chat's own that shows
  a change the server has not confirmed (a pending edit) is not written to
  the cache when the chat updates it, so the cache keeps the server's
  version, which a refused or cancelled edit goes back to; the host hands
  the row to `rememberMessages` once the server applied the change. A
  server fetch or refresh is written as before. Before, a pending edit's row
  was cached as if the server held it.

- `CachedChatHistory`, a mixin on `ChatDataSource`: the source implements
  `fetchFromServer` and turns on a `MessageCache` with `useMessageCache`. A
  span the cache holds whole is answered from it at once (offline, after a
  restart) and refreshed from the server behind; a refresh that finds the
  server's span different rewrites it and refetches the span's loaded chunks
  from the cache, so edits show and missing ids go absent as deletes. Other
  spans go to the server and are written back. The cache keeps only what the
  server has (provisional and held rows never), follows the chat's own
  confirmed inserts, updates and removals, and the known span
  (`restoreBoundsFromCache`); `rememberMessages` for silent upserts,
  `cachedMessages` for an open window. A cache that fails is reported
  (`CachedChatHistoryOp`, category `navigation`) and never fails a fetch.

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
