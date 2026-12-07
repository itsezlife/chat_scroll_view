# Changelog

## [Unreleased]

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
