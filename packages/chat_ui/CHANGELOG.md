# Changelog

## [Unreleased]

- `ChatMediaOrigins` gives the viewer each cell's corners and fit with its
  rectangle: the flight leaves a round cell round and lands on it round,
  where it started square and landed square.
- A photo, video or GIF sent as a file opens the media viewer
  (`ChatMediaFilter.shownAs`, from its descriptor's form), paged with its
  message's pictures alone; any other file still opens elsewhere.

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
