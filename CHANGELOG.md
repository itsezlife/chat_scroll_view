## Unreleased

- **FIXED**: entering and leaving message selection built every row in view anew
  and laid it out narrower on each frame. A row is laid out once and stays the
  same element: the check's slide only moves what is painted.
- **ADDED**: `ChatSelectionAllowed.stays`: a row that makes no room for the check
  (the user's own, at the end of its line); any other moves by the check's slot,
  whatever it holds. `ChatSelectionChromeState.staysInPlace` has it for a chrome
  of the host's.
- **ADDED**: `ChatMarkdownBody.widthOf`: the width a body's text takes, for what
  is laid out beside it.
- **ADDED**: `ChatScrollView.selfInsertFollow` (`ChatSelfInsertFollow`): how a
  list that is scrolled up goes to the user's own new message, by default the
  farther the longer.
- **ADDED**: `ChatScrollController.travelLeft`: how far the rows still have to
  come. `animateTo(keepsTiming: true)` takes the time it is given.
- **FIXED**: a second own message sent while the list was on its way to the
  first one stayed below the edge.
- **FIXED**: a row tells its place as it is drawn while the list goes to one far
  away.
- **FIXED**: a message's change on its way (a reaction taking its place) keeps
  its pace when the message is told again: it started over with its whole
  duration, and slowed down at the end.
- **ADDED**: `ChatMetaPacking`: whether a message's meta stands on the last line
  of a text, the rule of the message's body for a text beside it.
- **ADDED**: `ChatDataSource.loadedMessages`: the messages held now.
- **ADDED**: `ChatDataSource.isConfirmedAbsent`: whether there is certainly no
  message at an id, as against one not read yet.

### Body parts: a press, and a press that stays
- **ADDED**: `ChatBodyPartHold`, a body part's claim on a press that stays on
  it, carried by its hit (`ChatInlineHit.bodyPart(hold:)`). It goes before the
  message's long press; a claim that declines leaves it. Not offered in
  message selection.
- **ADDED**: `ChatBodyPartDrag.startsAtPress`: every pointer's press on the
  part is the drag at once, in any direction. **Breaking** for a class that
  implements the claim.
- **ADDED**: `ChatBodyPartOutcome.hold`. **Breaking** for an exhaustive switch.

### Body parts: a horizontal drag
- **FIXED**: a part whose slop is longer than the device's lost its drag to a
  page that closes by one. The pointer is the part's from the device's slop on.
- **ADDED**: `ChatBodyPartDrag`, a body part's claim on the horizontal drag
  that starts on it, carried by its hit (`ChatInlineHit.bodyPart(drag:)`).
  Past the slop the drag is the body's: no scroll, span, drag selection, tap
  or long press comes of the pointer. Not offered in message selection.
- **ADDED**: `ChatBodyPartGesture.drag` and `ChatBodyPartOutcome.drag` in the
  hit's diagnostics event. **Breaking** for an exhaustive switch over either.

### Text selection: a second text body
- **ADDED**: `ChatTextBody`. A message may register a transcript beside its
  own text (`ChatSelectionController.putBody(body:)`, and the same argument on
  the other body members). The subject is still the message; a range never
  crosses from one body to the other. `textSelectionBody` and
  `ChatTextCopy.body` say which one it is in.
- **ADDED**: `ChatPlainTextBody`, plain text laid out by the text engine that
  registers itself; `ChatTextUnderlay`, a tint drawn under the text of a body
  (`ChatMarkdownBody.underlay`).
- **ADDED**: `ChatBodyPartRole.text`, for a part that is text of the message.
  **Breaking** for an exhaustive switch over the role.
- **FIXED**: a text drag that passed back over its start lost its range and
  could begin another in the next text it reached.

### Haptics: one hook
- **ADDED**: `ChatViewportCues.play`, what plays a held message and the
  message menu's reaction strip (`ChatViewportCue`). The default is the
  system's haptics, as before; a host points it at its own door.

### Message cache: content opened
- **ADDED**: `CachedChatHistory.applyUpdates` refetches a loaded row whose
  content was opened (`SyncChatChanges.opened`), so its message brings the
  flag.

### Chunk loading: a failed first load
- **FIXED**: a chunk whose first load failed is asked for again when its
  backoff ends and not before: the fetch poll ran without a pause until then.

### Message cache: an open chat on account sync
- **FIXED**: `CachedChatHistory` removes a loaded row the server deleted; it
  stayed on the screen. The mutation's `reason` is a `CachedChatRemoval`:
  `reported` (the server told of the delete) or `missing` (a refresh found the
  row gone).
- **FIXED**: a new message shows in a chat whose last chunk is loaded, and in
  an empty chat; only the chat's end moved.
- **FIXED**: a message that arrives while a span is being read from the server
  is no longer lost when the answer is written, and one deleted meanwhile does
  not come back with it.
- **FIXED**: a row changed while its span is being read no longer disappears
  when the cache does not hold it, cannot be read or could not store it.
- **CHANGED**: `CachedChatHistory.askSpan` takes the place of `rememberSpan`:
  it is given the request, not its answer, so a change made while the server
  is asked wins there too.
- **FIXED**: a history too long to list refreshes every loaded span, those a
  change had just refetched too.

### Chat list: files dragged over the rows
- **ADDED**: `ChatListController.dropTarget` (`lightDropTarget`, its
  listeners), the one row lit for a drag, and `chatAt`, the chat whose row is
  at a position on the screen (a skin gives its rows with `attachRows`).

### Message cache: reads beside the viewport's
- **ADDED**: `CachedChatHistory.cachedSpan` answers a span the cache holds
  whole, else null, and `rememberSpan` keeps the server's answer for one: a
  search or a media list reads through the same copy the chat does.

### Message reactions
- **ADDED**: `ChatMessageMenuReturn`: a full picker says as it is `hidden` which
  pictures it gives back to the strip and how their content is decoded; a
  slot's picture reads it from its context in the frame the picker goes.
- **CHANGED (breaking)**: `ChatMessageMenuStripControl` says how far the strip
  was pulled (`pull`) and its `picture` is built for one. A strip pulled open
  gets its control back as the disc it is at rest; it came back stretched and
  jumped.
- **CHANGED**: a phone's strip draws what `ChatMessageMenuStripFrame` says for
  the pull: 8 in at either end, pictures painted 29, an even pitch that
  shrinks evenly, the next picture growing from a dot, the control's disc
  growing with the surface. `ChatMessageMenuStripPull` has `slotRoom`,
  `nextInset` and `nextRoom` in place of `endInset`.
- **CHANGED (breaking)**: a menu with a `surfaceBuilder` has it fade its own
  surfaces: `ChatMessageMenuSurface.shown` is how opaque one is, on every
  frame (a phone's card goes as the full picker comes). The menu puts no
  opacity over a host's glass any more. `ChatMessageMenuFade` says it to a
  menu builder's own cards.
- **FIXED**: a tall sheet menu stood 8 too low.
- **CHANGED (breaking)**: the message menu's strip takes `Reaction`s
  (`content_model`) in place of strings: `ChatMessageMenu.show`,
  `ChatMessageMenuPresentConfig`, `ChatMessageMenuSlots` and
  `ChatMessageMenuReactions`. A choice also reports where its slot was on
  the screen: `ChatMessageMenuResult.reaction(reaction, slot:)`,
  `ChatMessageMenuReactionSelect`. A custom emoji shows only through the
  host's `reactionBuilder`.
- **ADDED**: `ChatMessageMenuReactions.guardWindow`: a press within 300 ms
  of a choice is dropped, whichever slot it lands on.
- **CHANGED**: a phone's message menu stays for 50 ms after a reaction is
  chosen (`ChatMessageMenuReactions.stay`), for the picture to leave its slot;
  the choice is still reported at the press.
- **ADDED**: `ChatScrollView.onDoublePress`, `hasDoublePress`: a double
  press on a message by the platform's `ChatDoublePressPolicy`. Where the
  host says one does something, a phone's single press waits 220 ms for the
  second; everywhere else it is reported at once, as before. A press that
  the row takes itself, a selection, and on a desktop a click over text are
  none.
- **CHANGED (breaking)**: the menu's strip is measured by
  `ChatMessageMenuStripLayout` (`$Sheet`, `$Popup`), in place of the
  constants of `ChatMessageMenuReactions`. A phone's slot is 36 × 48 with a
  picture of 34; a popup's strip is 40 high over its card, 21 before it and
  39 past it, its slots grow under the pointer, and the popup's card, not
  the strip, opens at the pointer.
- **ADDED**: the full reaction picker's side of the message menu.
  `ChatMessageMenu.show(pickerBuilder:)` ends the strip in a control
  the host draws (`expandBuilder`, a `ChatMessageMenuExpandSlot`; a menu
  with a picker needs one) that opens it: by a press,
  and on a phone by pulling the strip. The picker gets a
  `ChatMessageMenuPicker`: the strip's slots it grows out of, its place in
  the menu's session (one `ChatMessageMenuPickerPhase`), its own answer to
  Back (`answerBack`), and `choose`, which ends the menu with where the
  picture was and how it was found (`ChatMessageMenuResult.reaction`'s
  `picture` and `source`).
- **CHANGED**: pulling a phone's strip brings the next reaction in by the
  control and grows the strip by the pull (`ChatMessageMenuStripPull`); a lift
  near its end opens the picker, an earlier one lets it back.
- **ADDED**: `ChatMessageMenu.show(stripLayout:)`: a host's own measures of
  the strip, every one a field of `ChatMessageMenuStripLayout`.
  `ChatMessageMenuPicker.origin` is a `ChatMessageMenuStripSlots`: the
  strip, its slots and its control, and the same at rest. The host's piece
  under the action card is `ChatMessageMenuColumn.below`.
- **ADDED**: `chosenReactions` marks the user's own in a phone's strip.
- **ADDED**: `rootBuilder`, the host's layer around the menu and its picker:
  where feedback raised over either shows.
- **CHANGED**: the strip shows the slots its width holds, a phone's at most
  seven beside the control; a phone's slots come in one after another.
- **FIXED**: `ChatListLocalChange.read` and `readUpTo` leave a chat's unread
  reactions: they are read apart from the messages.
- **ADDED**: `ChatMessageLastLine`: a render box in a message's content that
  says where its last line ends, for the meta to pack after; one with no
  line (null) is passed over.
- **CHANGED**: while only a bubble's bounds change (its reactions came or
  went) the body is cut at the painted bottom alone, not 4 inside every
  edge, and at rest not at all (`ChatMessageChangeParams.bodyClipRect`).
- **ADDED**: the rules of a message's reaction chips, without widgets:
  `ReactionChipForm` (a count, or the pictures of who reacted, by the chat's
  kind), `ReactionChipLayout` (each chip's place, the lines, the time) and
  `ReactionChipPolicy` (`$Mobile`, `$Desktop`; the web by width and input
  class). A host gives a family other measures
  (`ReactionChipPolicy.mobile(metrics:)`, `ReactionChipMetrics.copyWith`);
  a phone's row starts 2 before the text and 5 under it.
- **ADDED**: `ChatMessageChangeTransition.boundsIdentity`: a message that
  changes size with its text the same (its reactions) moves its bubble and
  its time to their new place, with no crossfade.
- **ADDED**: `ChatMessageMenuItem.page`: a row whose page takes the menu's
  place inside the same card. The page slides in over the leaving rows while
  the card goes to its size; back, Escape or a swipe returns to the rows. The
  page gets a `ChatMessageMenuPageHandle` (`back`, `close`).
- **ADDED**: `CachedChatHistory.applyUpdates` refetches the loaded rows of
  `SyncChatChanges.reacted` from the cache.

### Chat list: the archive pull's clock
- **CHANGED**: `ChatListArchivePull` times a pull with one clock from the
  moment the row is `holdFrom` into view; it stops only once the row is
  under that again. Going back over the arm line no longer restarts it,
  and a release that sends the row back leaves it running, so a finger
  that catches the row on its way back pulls on from the first pull's
  time (quick pulls one after another add up). `drift` feeds the row's
  share while the list moves with no finger on it; `held` is the clock at
  the last release.
- **ADDED**: `ArchivePullPolicy.releaseHold`, the clock a release past the
  line needs to reveal (200 ms on `$Android`, beside the 220 ms `hold`
  that arms while the finger is down, now strictly over it).

### Chat list: folder pages and the tabs' edit mode
- **ADDED**: `ChatListPages`, the pages of a list that pages between
  folders: "All chats", then each of the user's filters in order
  (`showFilters`), one `ChatListController` per page made by the host's
  `create` on the first ask, so each page keeps its own offset, selection
  and swipe. `select` / `selectAt` show a page and end the selection of the
  page left; `backStep` / `back` end a selection, then go to the first
  page, then leave the back to the host. A list whose `first` is not the
  main list (the archive) has one page. Typed `addCurrentListener` and
  `addScopesListener`; `swipeAction` sets every page's.
- **ADDED**: `ChatListFilterTabsEditing`, the folder tabs' edit mode,
  headless: `enter` the order, `lift` / `moveTo` / `drop` a tab, `sync`
  with filters changed meanwhile, `finish` (the order when it moved) or
  `cancel`; `ChatListFilterTabsEdit` is its state, heard on
  `addEditListener`.
- **ADDED**: `ChatSwipeActionOf.pagerSwipes`, the pager's side of the swipe
  table: change folder (or no action) pages everywhere, archive pages in a
  user folder and swipes rows on "All chats", pin, read, mute and delete
  swipe rows and leave folders to the tabs. Where the pager takes the drag
  no row offers a swipe, so the two never compete.

### Chat list: user folders (chat filters)
- **ADDED**: `ChatListScope`, what one list shows: `ChatListScope.folder`
  (the main list or the archive) or `ChatListScope.filter` (one of the
  user's chat filters, a folder tab). `select` gives a scope's chats in
  its order; a filter's chats carry the filter's own pinned ranks in
  `pinnedRank`, so a row, a pin form and a lift read its pins as they
  read a folder's.
- **ADDED**: `ChatFilterCounter`, a tab's count: unread chats, not
  messages. "All chats" leaves out archived chats, and muted ones unless
  they mention the user or `countMuted` is on; a filter counts what it
  includes.
- **ADDED**: `ChatListDataSource.filters`, `chatsOf(scope)` and the typed
  `addFiltersListener`; `chatsIn(folder)` is `chatsOf` of the folder.
  `SyncChatListDataSource` follows `ChatList.filters`.
- **ADDED**: `ChatListController.scope`, `showScope` and the typed
  `addScopeListener`; `showFolder` is its shorthand and the folder
  listeners hear a change of `folder` (the main list for a filter). A
  back on a filter shows "All chats" (`ChatListBackStep.allChats`) before
  it leaves the page. A filter's rows swipe as a filter's
  (`ChatSwipePlace.filter`).
- **ADDED**: the filters' commands on `ChatListCommands`: `saveFilter`,
  `deleteFilter`, `reorderFilters`, `addToFilter`, `removeFromFilter`, and
  `setPinned` / `reorderPinned` with a `scope` (a filter's own pins, new
  ones on top, at most `filterChatLimit` less its always shown chats).
  `ChatListCommandResult.filterLimit` and `filterChatLimit` refuse past
  the account's limits (`ChatListActionPolicy.filterLimit`, 10, and
  `filterChatLimit`, 100). `OptimisticChatListCommands.writeFilter` takes
  one `ChatFilterWrite` per change (`save`, `delete`, `order`, `pin`,
  `pinnedOrder`); without it the filters' commands change nothing.
  **Breaking** for an implementation of `ChatListCommands`: it implements
  the new members, and an exhaustive switch over `ChatListCommandResult`
  handles the two new results.
- **ADDED**: `ChatListLocalChanges.putFilters`, `settleFilters`,
  `applyFilters` and `pendingFilters`: the filters shown before the server
  has them, kept until every write put is answered, then until the
  server's filters agree or next change; a refusal shows the server's at
  once.

### Chat list: the archive
- **ADDED**: `ChatListArchiveSummary.of(chats)`: what the archive row
  shows, without a widget. Its count is the number of unread archived
  chats (muted ones and chats marked unread included), not the sum of
  their messages; the count takes the mention style when every unread
  archived chat has an unread mention; the row has no date (`newest` is
  for an order); the titles run in order, joined by ", ", until the line
  passes 150 characters, a chat with unread messages bold. `unread` is
  what "mark all as read" reads.
- **ADDED**: the archive row's state on `ChatListController`:
  `archiveRow` (`ChatListArchiveRow.pinned`, `hidden`, `shown`),
  `hideArchive`, `pinArchive`, `revealArchive`, `concealArchive`, the
  typed `addArchiveListener`, and `archiveHidden` at construction (the
  host keeps the flag across launches).
- **ADDED**: `ChatListArchivePull`, the hidden archive's pull without a
  widget: the share of the finger the list follows over the row and past
  it, arming past a line held long enough (felt on arm and disarm), and
  the release's outcome (`reveal` or `conceal`, once per pull).
  `ArchivePullPolicy` holds its numbers: `$Android` (0.85 of the row held
  220 ms, resistance `0.45 - 0.25k`, a band of 72), `$IOS` (40 points, no
  wait), `$Web` and `none` (no pull: a hidden archive leaves the list for
  the host's menu); `forPlatform` picks the web's by its live input and
  width, never the desktop's.
### Chat list badges
- **ADDED**: `ChatListRow.reacted`, which shows the reaction badge. It
  needs unread reactions and a top message, and the failed mark hides it.

### Chat list swipe actions
- **ADDED**: the rules of a row's swipe action, headless.
  `ChatSwipeAction` is the user's one action for the list (none, archive,
  pin, read, mute, delete, change folder). `ChatSwipeActionOf.chat` /
  `.archiveRow` give what a row offers (`ChatSwipeOffer`: a
  `ChatSwipeForm` and a `ChatSwipeCommit`, spring back or fly out) from the
  setting, the row's state and where it is listed (`ChatSwipePlace`): the
  archive's rows always unarchive, the saved chat and a folder's rows never
  archive, change folder leaves the drag to the folder pager.
  `ChatListSwipePolicy` holds the gesture rules (threshold 0.45 of the
  width, a 3500 px/s fling, trackpad, the mirror in right-to-left text,
  the default action) with `$Android`, `$IOS`, `$Desktop` (off by default,
  trackpad), `none` and `$Web` (picked by width and input class).
  `ChatListSwipe` is one touch's session (`ChatListSwipePhase`,
  `ChatListSwipeBlock`, `ChatListSwipeEffect`: claim, decline, feel,
  commit).
- **ADDED**: `ChatListController` swipes one row at a time:
  `swipeAction` (null: the policy's default), `swipeActionUnder`,
  `swipeOf`, `canSwipe`, `swipeBlocks`, `startSwipe`, `reportSwipe`,
  `commitSwipe` (the host's `onSwipe`), `swipe`, `swiping` and the typed
  `addSwipeListener` (`ChatListSwipeState`). While a row follows the
  finger, `hold`, `lift` and `openWith` are refused.

### Presence
- **ADDED**: widget-free rules for presence lines (`lib/src/presence/`):
  `ChatActivityLine.of` (none, a direct chat's kind alone, one named
  member, two, "two and N more"; a channel and a game show none),
  `SendActionIndicatorKind.of` (dots, record, round, upload, eyes),
  `StatusLine.of` (online, last seen today / yesterday / on a date / with
  the year, the four buckets) with `nextChange` for one timer per line, and
  `GroupStatusLine.of` ("N members, M online" when M > 1). Each puts its
  line in words through `PresenceWording`, which the host implements.

### Message selection
- **FIXED**: a second finger that lands during a press on the chat no
  longer takes it over. The first pointer keeps the press until it lifts:
  its tap, long-press and span act on the message it went down on, and the
  other finger starts no gesture of its own.

### Chat list polish
- **ADDED**: `ChatListLocalChange.readUpTo(upTo, read: ids)`: a read made
  inside the chat shows in the list at once. The count drops by the read
  incoming ids the server still counts (to 0 once the read reaches the top
  message), the manual unread mark goes, and it stays until the server's
  read mark reaches `upTo`. A later read up to adds to the one before it
  (`ChatListLocalChange.over`); a whole read stays over it. A
  `ChatListLocalChanges.put` that changes nothing no longer notifies.
- **ADDED**: pinned chats moved by hand. `ChatListController.lift` (a long
  press on a pinned chat while selecting), `moveLifted`, `drop`,
  `cancelLift`, `reorder` and `addReorderListener` (`ChatListReorder`);
  a drop hands the folder's new pinned order to `onReorderPinned` before
  the lift ends. Ending the selection drops a lifted chat where it is.
- **ADDED**: `ChatListCommands.reorderPinned(chats)`. Implementers must add
  it. `OptimisticChatListCommands` now takes a required `writePinnedOrder`
  (the folder and its order): code that built it without one no longer
  compiles. `ChatListLocalChanges.putPinnedOrder` / `settlePinnedOrder`
  show the order until the server agrees (or refuses).
- **ADDED**: `ChatListLocalChanges.putOutgoing`, `settleOutgoing` and
  `withdrawOutgoing`: a chat's newest message on its way is its row's top
  message (dating the chat) while the server's is not newer; once sent it
  stays until the server's copy shows, so the row never flicks back.
- **ADDED**: `ChatListController.backStep` / `back()` (`ChatListBackStep`):
  a back with chats selected ends the selection.

### Chat preview
- **CHANGED**: `ChatListController.hold` flips its chat while selection is
  on (a long press unselects a selected chat, as a tap does) and answers
  whether it changed the selection, so the view plays the long press's
  feedback; it only ever added before.
- **ADDED**: `ChatListController.openWith(chat, open)`: opens a chat another
  way (a chat preview opening fully) under the same one-open guard and open
  listeners as a tap.

### Chat list commands
- **ADDED**: `ChatListCommands`, the host's seam for what the user does to
  whole chats (ADR 055, "Commands"): `markRead`, `markUnread`, `setPinned`
  (refused past the folder's pin limit as
  `ChatListCommandResult.pinLimit`), `setMuted` (a `ChatMute`),
  `setArchived`, `deleteChat` (a `ChatListDeletion` the caller commits after
  its Undo or undoes) and `clearUnreadMark` (a chat opened). Called with
  `ChatListController.selected` or one chat.
- **ADDED**: `OptimisticChatListCommands`, the commands over a host's
  writer: the account's rules (`ChatListActionPolicy`: the saved chat, 5
  pinned chats in the main list, 100 in the archive), the change shown at
  once, one `ChatListWrite` per chat for the host's way to the server.
- **ADDED**: `ChatListLocalChanges`, the optimistic patch of the list: the
  user's changes shown over the server's summaries until the server's
  answer settles them; `SyncChatListDataSource(list, local:)` shows them.
  Without `local` the data source is as before.
- **ADDED**: `ChatListActions.of(chats)`: which form of each action the
  selection (or a chat preview's menu) offers (read or unread, pin or
  unpin, mute or unmute, archive or unarchive or none).
- **ADDED**: `package:chat_scroll_view/testing.dart` with
  `FakeChatListCommands` and `ChatListCommandsContract`; the package now
  depends on `flutter_test` for that library alone.

### Chat list engine
- **ADDED**: the chat list's data and controller, shaped as the chat's
  (ADR 055): `ChatListDataSource` (the chats in order, folder views, the
  fetch contract `readCached` / `readPage`, `load` and `loadMore` with a
  sealed `ChatListPaging`, typed chats and paging listeners) and
  `SyncChatListDataSource` over `content_model`'s `ChatList`;
  `ChatListController` (typed listeners for open, folder, selection, jump,
  scroll to top and scrolling; `activate` and `hold` for a row's tap and
  long press; the silent `correctOffset`). `ChatListRow`, `ChatListMotion`
  and `ChatListOpenGuard` moved here from `chat_ui`; `ChatListRow.preview`
  is a `MessagePreview`, and a group's prefix is left out for a service line
  or a sender with no name.

### Sticker messages
- **CHANGED**: a sticker message (`ChatEmojiBody` with a sticker) shows no
  raster preview: it rises over its outline or nothing, never over a
  blurred square of itself.

### Cache-first history
- **ADDED**: `CachedChatHistory.applyUpdates(SyncChatChanges)` and
  `followSync(SyncEngine)`: the open chat on account sync. A new message
  past the chat's known end moves it there (no jump for a reader scrolled
  up: the viewport keeps its anchor), an edited or deleted loaded row is
  refetched from the cache with no refresh, too long refetches every loaded
  chunk with its rows kept; read marks and a chat left change nothing here.
  A row the outbox still holds is not refetched. `applyCatchUp` shares the
  same rule for its applied outcome, unchanged in effect.
- **ADDED**: `CachedChatHistory.applyCatchUp` and `followCatchUp`: a catch-up of the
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
  Moved from `chat_ui`.

### Refreshing part of the data
- **ADDED**: `ChatDataSource.invalidateRange(fromId, toId)` marks only the
  loaded chunks of the range stale, as `invalidate` does for all of them:
  for a source that learned one span changed (a background refresh of a
  span it served from a local copy). Unlike `invalidate` it cancels no
  fetch in flight, keeps the retry backoff, and leaves a chunk being
  fetched alone.

### Saving the reading position
- **DOCS**: `ChatScrollController.centerBand` states that it reads `null`
  once the viewport detaches. A host that saved the Center Band from its
  screen's `dispose` read `null` there and saved nothing on leave; it keeps
  the last value seen while the viewport was attached instead.

### The chat's end after a jump far into the history
- **FIXED**: rows the engine wrote at the tail (sent messages placed through
  `insertMessage` / `updateMessage`) that the source does not serve back
  once their chunk is evicted no longer stay placeholder rows for good. A
  fetch that asked for them after they were written is final: their
  positions go absent, the newest known id moves back to the last row that
  is not, and the refetch every poll is gone. Before, a jump through many
  chunks and back showed placeholder rows at the chat's end and a scroll to
  the newest waited on them without moving. A fetch that went out before the
  rows were written still leaves them unloaded, as before.
- **FIXED**: a fetch that confirms the newest position empty moves
  `newestKnownId` back to the last position that is not confirmed absent, as
  a removal does, so the tail pin has a row to hold.
- **FIXED**: a navigation animated to the newest follows the newest when it
  moves back under the flight, instead of waiting on the empty position.
- **ADDED**: navigation diagnostics under the new `navigation` category
  (`ChatNavigationOp`): chunk requested, served, failed and evicted with
  their ranges, rows a source no longer serves (`rowsUnserved`, a warning),
  placeholder rows shown, stuck (a warning after three seconds) and cleared,
  navigations requested and settled (a warning for one to the newest that
  did not end at the tail), and the scrollbar grab. Ids, counts and
  durations only.

### Long press on a message
- **ADDED**: `ChatScrollView.onMessageLongPress`
  (`ChatMessageLongPressCallback`), asked as a long press is recognized on a
  message before the selection span starts. A host that answers true takes
  the press, and no span starts: its platform's long press opens the
  message menu (on every message, or only on one that failed to send), or
  does nothing beside the bubble. The request is the one an idle tap at that
  point gets. Without a handler, or on false, the long press selects as
  before.
- **ADDED**: `ChatMessageMenuRequest.gesture` (`ChatMessageMenuGesture`): the
  primary tap, secondary tap or long press that made the request. A click on
  a `menu` body part reaches `onSecondaryMessageTap` under a policy with no
  idle primary tap, and is now told apart from a right click there. Code
  that compares requests by value sees the new field.

### Tail follow past the built rows
- **FIXED**: several tall messages added at once while the list shows its
  newest message keep the list on the newest. Before, the newest row lay
  past the rows the layout builds below the old bottom, the tail pin had no
  row to pin, the list read off its tail from then on and the new rows
  stayed below the viewport. The layout now seats the newest on the bottom
  edge and fans the rows from it, as a jump to the tail does.

### Row slide
- **ADDED**: `ChatScrollView.rowSlide`, a host's paint-only displacement of
  every message row. The viewport draws and hit-tests the rows at the slide
  and keeps the rows it shows built and painted. Before it, a host that
  slid the rows itself (each row translated in its own widget) lost the
  rows above the viewport top for the slide: the tail pin had laid them out
  above the viewport, where the viewport stopped painting and building
  them.

### Restored rows
- **ADDED**: `insertMessage` and `insertMessages` take `followSelf` (true by
  default), carried on `InsertMutation` and `InsertBatchMutation`. False
  inserts a self-authored row that is not a new send (an outgoing row placed
  again after a restart): a reader scrolled into history is not pulled to
  the tail. Code that compares these mutations by value sees the new field.

### Caption links
- **FIXED**: a link in the caption of a media message activates as a link.
  `resolveInlineHit` asks the message's non-text body first and its text body
  where the non-text body answers null: a non-text body answers only for its
  own parts.

### Body part hit
- **ADDED** (breaking for exhaustive switches): `ChatInlineHit.bodyPart`
  (`ChatInlineHit$BodyPart`), a hit on a part of a body that paints no text,
  with an opaque `partId`, a `ChatBodyPartRole` (`activate` or `menu`) and
  the part's global `rect`. In message selection every part toggles its
  message; over a live text selection a tap dismisses it; otherwise an
  `activate` part is reported and a `menu` part opens the message menu
  through the policy's menu entry (the idle message tap on mobile, the
  secondary message tap on desktop). A long press on a part is the
  message's.
- **ADDED** (breaking for exhaustive switches): `ChatBodyPartActivated`, the
  interaction an `activate` part's tap reports.
- **ADDED**: `ChatMessageMenuRequest.partId`, the touched part's id (null off
  a body part), read from `inlineHit`.
- **ADDED**: `ChatSelectionOp.hit`, a `media` debug event per arbitrated tap,
  secondary click or long press on a part (role, `ChatBodyPartGesture`,
  mode, `ChatBodyPartOutcome`), and `ChatDiagnosablePart`, which a part id
  implements to name its part and media item in it.

### Copy refusal
- **ADDED**: `ChatSelectionController.canCopy`, the host's answer to whether a
  message may be copied (default: every message), with `isCopyAllowed`,
  `reapplyCanCopy` and `refusesCopy` for a host's message-selection copy.
  A refused message is copied by no path: the text selection's Copy (its
  toolbar button is gone), inline code, and the fenced code block's copy
  chrome, which is not drawn.
- **ADDED** (breaking for exhaustive switches): `ChatCopyRefused`, the
  interaction a refusal reports, once per attempt.
- **ADDED**: `ChatSelectionOp.copyRefused`, a `capabilities` diagnostics
  event with the copy path, the scroll id and the facade's new `chatId`.
- **ADDED**: `ChatCodeKind` and `ChatInlineHit$Code.kind` (`inline` by
  default, `block` for a fenced block's copy chrome), set by the body where
  the hit is found. A refused code copy names its path from it, so an inline
  span whose text equals a fenced block's in the same message reports
  `inlineCode`, not `codeBlock`. A host that builds a fenced block's hit
  itself passes `kind: ChatCodeKind.block`.
- **ADDED**: `ChatCopyPath` (exported), the `copyRefused` event's path, which
  carries the `ChatCopyOrigin` a `ChatCopyRefused` reports (`origin`).
- **CHANGED** (breaking): `refusesCopy` takes `path: ChatCopyPath` (default
  `messageSelection`) in place of `origin: ChatCopyOrigin`; the origin is read
  from the path. Before, `origin: codeTap` always reported `inlineCode`.

### Outline shimmer
- **CHANGED**: an emoji or sticker body tells its embeds where the screen
  is, so their outline shimmer crosses it as one band.

### Fast scroll target
- **ADDED**: `ChatFastScrollTarget`, the chat as a `viewport_scroll`
  `FastScrollTarget`, so a `FastScrollbar` can drive the anchor viewport by
  its estimated progress over the known span (no pixel extent).
- **ADDED**: `ChatScrollController.scrollProgress`
  (`ChatScrollProgress`: progress and visible share, the estimate the
  viewport's own scrollbar paints, computed only while listened) and
  `ChatScrollController.jumpToProgress`, its inverse; the viewport's own
  scrollbar grab now seats the band through it.

### Media on mpx
- **CHANGED** (breaking): the embed adapter and the emoji bodies draw through
  `content_assets`' `ContentAssetScope` over `mpx_core`'s asset cache (from
  github.com/itsezlife/mpx); `catalog_assets` and the decoder packages are
  gone from this repository.
- **ADDED**: `ChatEmojiBody.mediaOverlay` (`ChatMediaOverlayBuilder`): what a
  host lays over the art of a lone sticker or GIF, given the media item and
  the embed the body paints (a status control and a badge,
  `mpx_core`'s `ContentStatusOverlay` over the embed's binding).

### Scroll physics
- **CHANGED** (breaking): the scroll physics live in the `viewport_scroll`
  package and lose the chat prefix: `ChatScrollPhysics` is
  `ViewportScrollPhysics`, `ChatFling` is `ViewportFling`, `ChatEdgeEffect` is
  `ViewportEdgeEffect` (with the same variants and presets). A host imports
  `package:viewport_scroll/viewport_scroll.dart` for them; this package no
  longer exports them. The panel catalogue viewport takes the same physics.
- **ADDED**: `ViewportScrollKeys`, the arrow, page and Home / End scroll keys
  `ChatKeyboardShortcuts` binds, shared with the panel catalogue.
- **ADDED**: `ChatKeyboardShortcuts` registers the chat as the primary
  viewport of a `ViewportScrollRouter` above it: a host that mounts one
  over the chat, its composer and a panel gets every scroll key routed
  (the panel under the mouse, else the chat; a focused field keeps the keys
  it edits with), and on a desktop a focus that never rests on nobody.

### Selection policy
- **CHANGED** (breaking): `ChatSelectionPolicy.forPlatform` and
  `ChatMessageMenuPresentation.forPlatform` drop `isWeb`. A browser takes the
  policy of the device under it: on Android or iOS `$Mobile` (a tap opens the
  message menu, a long press selects), elsewhere `$Desktop`, as in an app.
  Before, every browser took `$Desktop`, so a phone's browser was given the
  mouse's gestures (a drag selects text, a secondary click opens the message
  menu) on a touch screen. A caller that passed `isWeb` drops the argument.

### `flutter_md` 0.9.3
- **CHANGED**: `flutter_md` is pinned to `itsezlife/md` tag `v0.9.3`. Its
  code highlighter tokenizes in linear time: a long fenced block (50,000 lines
  of JSON) highlights in about a second instead of a minute, with the same
  spans.

### `flutter_md` 0.9.2
- **CHANGED**: `flutter_md` is pinned to `itsezlife/md` tag `v0.9.2` in every
  pubspec and workflow. It adds `MarkdownPainterCache`: a host that puts a
  `MarkdownPainterCacheScope` above the list keeps the laid-out text of bodies
  that scroll away, and a body that scrolls back paints from it.
  `MarkdownPainterCache.prepare` lays a body out before its row is built, a
  block at a time across as many short slices as a long body takes.

### Example
- **CHANGED**: with `CHAT_SOURCE=backend` the backend's chats follow
  account sync: the engine over the backend's update log
  (`BackendSyncSource`: the account sync Edge Functions and the Realtime
  inserts of `user_updates`, as the anonymously signed-in user joined as
  the demo's user 1), the chat list is the backend's chats, and the open
  backend chat follows the engine instead of its own Realtime channel; its
  reconnect re-read (`RealtimeReconnectGap`) and the init step "Catch up
  the message cache" are gone (the per-chat catch-up runs only when the log
  answers too long). Read marks go through `read_history`. The chat list is
  `chat_ui`'s `ChatListView` for the demo chats and the backend alike, with
  the outbox's clock and failed marks.
- **ADDED**: `tool/scroll_lab/`, the device scripts behind the scroll lab:
  record the user's gestures as a tape, replay it under a trace, run one A/B
  arm with the battery temperature per run, trace a cold open or a jump, and
  count the visible hitches per refresh by cause. The analysis prints its
  denominator and fails on an empty window. The lab gains a `jump` command.
- **ADDED**: on desktop the mouse's back button is the platform's back: a
  press closes an open menu, the panel or a selection, or pops the page, in
  the order the system back does.
- **CHANGED**: the comments chat parses a chunk of messages (JSON, entity
  detection, markdown) in a background isolate; on the web, where there are
  none, as before.

### Bodies
- **CHANGED**: a press on a fenced code block reads the boxes of its first
  and last lines only to place the copy chrome, not the boxes of every line.
- **ADDED**: `ChatMarkdownBody.resolvedTheme` and
  `ChatMarkdownBody.adaptedEmbedResolver` return the theme and resolver a
  body with those inputs uses, the same instances. A host that lays bodies
  out ahead of their rows (`MarkdownPainterCache.prepare`) passes them, so the
  row that scrolls in keeps the laid-out text.
- **CHANGED**: `ChatMarkdownBody` shares its resolved theme, and its adapted
  inline embed resolver, among every body with the same inputs. The engine
  keeps a body's shaped text only while its theme is the same instance, so a
  theme per body laid every rebuilt or returning body out again; the body's
  cursor, which knows its message, moves from the theme to
  `MarkdownWidget.cursorResolver`.

### Rows
- **CHANGED**: a message row costs less to build and to drop. The selection
  wrapper of every row makes its two animation controllers on the first
  selection animation instead of when the row mounts (two tickers per row,
  each joining the shared ticker mode); `ChatMessageChangeTransition` makes
  its controller on the first change and reads the laid-out bubble and meta
  from its render object instead of through two global keys and a post-frame
  callback on every build.

### Scroll
- **FIXED**: the frame after a fling release no longer stands still. The
  fling counted its time from its first tick, so that frame moved by zero and
  the next one by two frames' worth; it now counts from the last frame the
  drag showed and carries on at the release velocity.
- **CHANGED**: a fling builds rows as they come due. The viewport laid out
  only once the `cacheExtent` band ran out, then built the lead in one burst;
  it now lays out as soon as the directional lead runs short, one or two rows
  at a time within the prefetch budget.
- **CHANGED**: a row entering or leaving the build range costs less.
  `ChatSelectionController` keeps its listeners in an insertion-ordered set
  (every row subscribes; a list scanned the others' callbacks on each add and
  remove), and rows read only the selection tokens.

### Theme
- **ADDED**: `ChatScrollTheme.selectionOf(context)`: the selection tokens from
  the same sources as `ChatScrollTheme.resolve`, without resolving the rest.

### `flutter_md` 0.8.2
- **CHANGED**: `flutter_md` is pinned to `itsezlife/md` tag `v0.8.2` in every
  pubspec and workflow. A selection scope that attached no handle leaders no
  longer walks every mounted surface to clear them on each scroll frame (with
  one scope per body that was 7–8% of the UI thread while scrolling).

### `flutter_md` 0.8.1
- **CHANGED**: `flutter_md` is pinned to `itsezlife/md` tag `v0.8.1` in every
  pubspec and workflow. 0.7 merged upstream `DoctorinaAI/md` 0.3.0: inline
  pictures and link icons (opt-in through `MarkdownThemeData.imageResolver`;
  without one an image stays its alt text), right-to-left bodies laid out
  against the right edge, highlighter and nested quote fixes, and no throw when
  a body clears the selection from its `dispose`. 0.8.0 merges upstream 0.3.1:
  linear parsing of hostile input, `Markdown.fromStringAsync`, and lists and
  tables that keep their text painters across layouts. Copy, spoilers, embeds,
  chips and the line clamp are unchanged.
- **CHANGED**: the markdown body sets `disposeBuiltPainters` on its theme: the
  scrollable table and code block painters its `builder` makes are new on
  every call, so an update disposes the ones it replaces (0.8.0 left painters
  a `builder` made to the host). A theme with a `builder` skips 0.8's reuse of
  unchanged leading blocks, so streaming lays out every block as before.
- **FIXED**: that flag no longer covers a theme with a host `builder`: the
  body disposed painters the host made and might keep. With a host `builder`
  the body follows the theme's own `disposeBuiltPainters` (off by default), so
  a host whose builder makes a new painter per call sets it.
- **CHANGED**: the emoji-only body (`RenderChatEmojiBody`) reports its
  `textDirection` to the selection controller, which the 0.7 surface contract
  requires; it is the direction its lines start from, so handles orient by it.

## 0.4.0

### Text selection chrome
- **FIXED**: the text selection toolbar did not follow the text when the list
  scrolled, nor hide when the text left the viewport, unless the viewport sat
  under a `Scaffold` (the only source of the scroll observer the scope listened
  to), as in a sheet or dialog route. The body that owns the chrome is now told
  on every scroll frame, and the toolbar is hidden while no part of the range
  is inside the viewport (it returns with the text). Selection handles are
  unchanged: they ride their surfaces and are not clipped to the viewport.

### Overscroll hand-over
- **ADDED**: `ChatScrollView.overscrollSink` (`ChatOverscrollSink`,
  `ChatOverscrollEdges`): hands the part of a user drag the viewport cannot
  scroll to the host, so an ancestor that moves (a draggable bottom sheet)
  takes it instead of the stretch / rubber-band edge effect. `onDelta` is
  offered the unconsumed pixels at a handed edge (default: the oldest, top
  edge) and returns how many it took, offered both directions while content
  rests on the edge so the receiver can unwind first; `onEnd(velocity)` takes
  the release (no content fling) or declines it. A declined offer falls back
  to the edge effect. An empty / loading viewport forwards its drags too.
  Drag path only; wheel, keyboard, scrollbar and flings are unchanged.

### Smooth pixel scroll
- **ADDED**: `ChatScrollController.animateBy(pixels, {duration, curve,
  busyPolicy})`: `scrollBy` without the teleport. Same sign as `scrollBy`;
  travels exactly `pixels` through the viewport's own ticker; a user drag,
  wheel, `scrollBy`, `jumpTo` or a conversation boundary cancels it (what it
  travelled stays). Returns an `AnimateToDisposition` (`ignored` for zero or
  non-finite pixels and while another `animateTo` / `animateBy` runs under the
  default `AnimateToBusyPolicy.ignore`; `coalesced` for the same pixels in
  flight). `duration <= 0` is `scrollBy`, which is how a host honours reduce
  motion. `isAnimatingBy` reports a flight; `animateTo` under
  `AnimateToBusyPolicy.replace` takes over a flight.

### Tail fold
- **ADDED**: `ChatTailFold`: a zero-size marker a host places inside the
  newest row between its text part and a tall continuation (cards). Follow-tail
  keeps the reader on the end of the text instead of pulling the row's bottom
  up when the continuation grows; text growth above the fold is still
  followed; once the reader scrolls into the continuation (or reaches the real
  end) the row's bottom is the tail again. `isAtTail`, scroll limits and the
  scrollbar keep using the real bottom. A row without the marker is unchanged.

### Tests
- **FIXED**: `test/unit_test.dart` did not compile (a malformed `group` for the
  background-tap and copy-shortcut tests).

## 0.3.4

### Selection
- **FIXED**: the copy key over a body's text selection (Cmd+C / Ctrl+C) was
  fixed for the platform of the first body built in the process; it now follows
  the platform when each body builds.

## 0.3.3

### Top padding
- **FIXED**: with `topPadding`, the oldest message rests on the `topPadding` line, not at the viewport's top edge: pinning the oldest row and the overscroll limit at the oldest end compared against 0, so chrome stacked over the top (a floating app bar) hid the first rows for good.

### Background tap
- **ADDED**: `ChatScrollView.onBackgroundTap`: called when a tap on the viewport
  activated nothing (outside every message slot, on a message under
  `ChatSelectionPolicy.textOnly()`, or on a message with no `onIdleMessageTap`).
  Not called for links, pills, spoilers, widgets inside rows, text-selection
  dismissal, barred presses, fling-cancel taps or drags. Hosts hide the soft
  keyboard on it.

## 0.3.2

### `flutter_md` 0.6.0
- **CHANGED**: `flutter_md` is pinned to `itsezlife/md` tag `v0.6.0` in every
  pubspec and workflow. The inline span a `ChatInlineHook` returns for a chip
  is `MD$Style.chip` / `MD$Span.chip`; the plain-mode docs, the example and the
  tests use neutral `[N1]` marks.

## 0.3.1

### Composer: one-line smaller hint, host-drawn send disc
- **ADDED**: `chat_composer`: `ComposerView.hintFontSize` and `hintMaxLines`
  (a smaller hint on one line, ellipsised; the line box stays the field's),
  `ComposerView.primaryDiameter`, and `ActionDescriptor.fill` / `onFill` /
  `iconSize` (a disc primary action drawn in the host's colours at the host's
  glyph size, not dimmed when disabled). Defaults leave the chat unchanged.

## 0.3.0

### Text-only selection policy
- **ADDED**: `ChatSelectionPolicy.textOnly()` (`ChatSelectionPolicy$TextOnly`):
  touch text selection with no message selection. A long press on a body's
  text starts a character/word range directly (handles, toolbar); no check
  gutter, bubble shift or message menu on tap; links and pills work while no
  range is live; Copy clears the range. New getter
  `ChatSelectionPolicy.allowsMessageSelection` (false only here). Sealed:
  hosts that `switch` exhaustively on the policy need a `$TextOnly` case
  (ADR 012). The policy alone suffices: no `ChatSelectionAllowed.none`.
- **ADDED**: `chat_composer`: `ComposerView.fieldStartInset` (see its
  changelog).

## 0.2.0

The streaming-message release (phase 1). Additive: the human chat
changes only through the viewport fix. The release tag is `v0.2.0`.

### Composer: counter threshold and attachment header
- **ADDED**: `chat_composer`: `ComposerSpec.messageLengthCounterFrom` sets the
  length from which the counter shows (null keeps the stock last-100-remaining
  threshold), and `ComposerHeader.attachment` is a chip above the field with an
  icon, a title and a host-labelled remove action (see the `chat_composer`
  changelog).

### `flutter_md` 0.5.0
- **CHANGED**: `flutter_md` is pinned to `itsezlife/md` tag `v0.5.0` in every
  pubspec and workflow (the inline chip span, `MD$Style.chip` since 0.6.0).

### Follow tail
- **FIXED**: following the tail survives the viewport shrinking while at the
  tail (keyboard opening, the host resizing the chat). The newest row used to
  end up below the new band edge, `isAtTail` turned false and new messages or
  a growing last row stopped being followed. The anchor now shifts by the
  height delta while at the tail; off the tail history stays put.
- **CHANGED**: Follow tail now covers the last row growing in place; scrolling
  up mid-stream stops following and history moves 0 px.

### Streaming text in a row
- **ADDED**: `ChatStreamingBodyController` and `ChatStreamingBody`: the text of
  a row that grows while its message object stays fixed (an LLM reply over any
  transport). `append(delta)` buffers; every delta of a frame is one parse and
  one notification (`ValueListenable<Markdown>`); `settle(finalText)` replaces
  the text and emits once, after which the host swaps the row with one
  `updateMessage`. `append` after `settle` or `dispose` does nothing. The body
  registers each text with the selection facade, so selection and copy work on
  a live and a settled row. The package promotes no provisional ids: a removed
  live row's id stays absent. Example: `lib/streaming_main.dart`.

### Plain mode and inline hook
- **ADDED**: `ChatStreamingBodyController(plain: true)` skips the parser: the
  text splits on `\n` into paragraphs of plain spans, so `*`, `#`, `**` and
  `_` stay literal. `inlineHook: ChatInlineHook(pattern, build)` (plain mode
  only) swaps each match for any `MD$Span`; the whole accumulated line is
  re-scanned per frame, so a mark split across deltas (`[N` + `1]`) resolves
  to one span. Still one update per frame. The example demo gains a Plain
  toggle with a `[Nn]` hook.

### Monospace in the composer
- **FIXED**: `chat_composer` draws code and the Mono label in a real
  monospace face on every platform (`chrome_foundation`'s `ChromeMonospace`).
  Over a host font from a package the face resolved as
  `packages/<package>/monospace` and fell back to the body face.

### The field in a form; `flutter_md` 0.4.5
- **ADDED**: `chrome_foundation`: a font icon can be turned and scaled and
  still morphs; `chat_composer`: `ComposerView.primaryStyle` draws the send
  as a bare glyph (see the package changelogs).
- **ADDED**: `chat_composer`'s `ComposerFormField`, the composer's field with
  its selection menu and lists in a host's form (see the `chat_composer`
  changelog).
- **CHANGED**: `flutter_md` is pinned to `itsezlife/md` tag `v0.4.5`
  (`MarkdownThemeData.copyWith` can clear a callback through `clear*` flags;
  a selection edge steps one grapheme, never into an emoji) in every pubspec
  and workflow (ADR 035).
- **CHANGED**: `chat_composer`: a word typed against a styled run continues
  it until whitespace (see the `chat_composer` changelog).
- **ADDED**: `ChatSpoilerDust` is public, so a host's own markdown outside the
  viewport (a chat list's one-line preview) moves its dust on the asset
  cache's clock and pause layers, as the bubbles do. Nothing changes for a
  host that only passes `spoilerClock` to `ChatSelectionController`.

### Two selection-handle crashes
- **Fixed**: `composer_editable`: dragging in an empty field, or dragging its
  caret handle, threw `'selection.isValid': is not true` building the
  magnifier. An empty paragraph has no line (its line is `-1..-1`), and the
  magnifier asked for the glyph boxes of that range. It now falls back to the
  caret's rectangle when there is no line.
- **Fixed**: dragging the start handle of an emoji-only message onto the end of
  its last emoji threw a `RangeError` placing the handle. `flutter_md` steps
  the dropped edge one UTF-16 code unit off the fixed one, into the emoji's
  surrogate pair, and `ChatEmojiTextLayout.caretRect` had no answer for an
  offset inside an item. It is now that item's edge on the affinity's side.
  The step itself is fixed in `itsezlife/md` (a grapheme step), not yet pinned.

### Edit crossfade of a body that paints on a layer of its own
- **Fixed**: the old and new text of an edited message crossfaded with a canvas
  `saveLayer` and `clipRect`, which do not reach a body that is a repaint
  boundary. The markdown body became one for every message when it got a
  selection controller to key spoilers on, so the old text lost its fade and
  clip and the new text showed at full opacity, which read as a broken
  animation. The transition now fades on opacity layers and clips on a clip
  layer while the text crossfade runs, and asks for compositing only then, so a
  settled bubble costs nothing more.

### Message menu keeps the chat playing; the status of a selected emoji-only message
- **ADDED**: `ChatMessageMenu.routeName`, the `RouteSettings.name` of the route
  a menu session is presented on. A `NavigatorObserver` that treats modal
  routes as covering the chat tells the menu apart by it: the menu leaves the
  message in view, so the chat's animations go on under it. The example's
  overlay observer skips it; before, the menu held the pause of a dialog.
- **Fixed**: on desktop the status pill of a selected emoji-only message kept
  its resting service colour while the glyphs took the selection tint. The
  pill now takes the same tint (the selected service background), and gives it up with the selection.

### Pause policies: focus lost, a dialog over the chat, low power; the spoiler dust keeps its phase
- **Changed (behaviour)**: the spoiler dust (`ChatSelectionController(spoilerClock:)`)
  is told the time it ran, not the time that passed. A gap of more than three
  dust frames between two clock frames is a pause, and all of it beyond one
  frame is cut out, so after a pause the dust goes on from where it stopped;
  before, it jumped by the whole pause. A hitch of a few frames is not a
  pause. Nothing else changed in the viewport: the layers that pause the dust
  are the shared clock's (ADR 022, amendment *pause policies*).
- **Host contract**: the clock now pauses on focus lost, a window minimised,
  overlays held by the host and low power through one `PlaybackActivity` in
  `catalog_assets`; a host that fed `ChatEmojiBody.isActive` from the app
  lifecycle stops doing so (the row's visibility stays the input). See the
  `catalog_assets` changelog for the breaking change in the layer enum.

### Message menu scrim on a message without a bubble
- **Fixed**: the mobile sheet opened on an emoji-only message dimmed the chat
  around one rounded rectangle over the whole chrome box (reply panel, items,
  pill, reactions): a bubble outline the message does not have, with the gaps
  between its parts lit. The message is drawn again above a
  flat dim, so only what it paints stays bright. The example now reports each
  painted part: the glyph run's or the sticker's art (square, from
  `ChatEmojiGeometry.content`, without the strip the chrome reserves), the
  pill, the reply panel and each reaction chip, in the placement of the
  Android and iOS emoji chrome, left-to-right and right-to-left. A bubble's
  menu is unchanged.
- **ADDED**: `ChatMessageSurfaceParts` and `ChatMessageSurfacePart`, a
  `ShapeBorder` that is the union of rectangles, each in an outline of its
  own, in the coordinates of the reported box. Pass it as
  `ChatMessageSurfaceBounds.shape` for a body without one outline (a sticker,
  an enlarged emoji run, a round video); the scrim hole follows it and the
  request is unchanged. See ADR 016 and ADR 036.
- **EXAMPLE**: `EmojiReactionsRow.chipRects` (the row's chips), and
  `emojiSurfaceParts` in `emoji_message/`.

### Selection highlight: one look for text, emoji and embeds
- **Fixed**: a text selection painted a box for every run at the run's own
  height (a drawn-larger emoji, a text run and an inline embed were three
  heights, with gaps on a stretched line), tinted an embed it covered a second
  time over the embed, and over a hidden spoiler drew a patch at the emoji's
  positions that differed from the text's, showing where they were. It is now
  one rectangle per line, the line's height, behind glyphs, emoji and embeds,
  with no tint over an embed and the same rectangle at every position of a
  hidden spoiler, on Android, iOS and Desktop; the rules and
  divergences are in the fork's `docs/rendering.md`). The tap highlight of a
  link or inline code reads the same rectangles, so its contour is the line's
  height too. Needs the `flutter_md` change that makes `boxesForRange` per line
  (not released yet).

### Emoji-only text messages are text-selectable
- **BREAKING (behaviour)**: the text layout of `ChatEmojiBody` is no longer "no
  text selection". It registers its text with the facade and its render object
  is a `MarkdownSelectionSurface`, so drag, double click (one emoji), long
  press on mobile, select-all, shift-select, handles, the toolbar and Copy work
  on it as on a markdown body, under the host's selection policy. A host or
  test that relied on a long press on a selected emoji-only message doing
  nothing, or on `hasBody(id)` being false for it, sees text selection instead:
  pass `selectableText: false` for the previous behaviour (also the rule on Desktop and
  iOS; only Android selects its large emoji, see
  ADR 036). The sticker layout (one emoji resolved to a document) is unchanged
  and never text.
- Copy of a selection is the emoji and the line breaks, plain, and structured
  through `ChatTextCopy.content` (a custom emoji is an image span with its
  document in `extra['src']`). The spaces and tabs `EmojiOnly` drops are not in
  it.
- **ADDED** (`content_model`): `EmojiOnlyItem.alt`, the text under a custom
  emoji's entity (what a copy writes); empty for a unicode item and for a host
  that builds the value by hand, which then copies as U+FFFC.
- **ADDED**: `ChatEmojiBody(selectableText:, autoscroll:)`. The per-item boxes
  of a selection are `RenderChatEmojiBody.selectedItemBoxes`; the highlight is
  one box per line under the items, never over an embed.
- **Fixed**: a press on an inline embed the host does not handle
  (`handlesEmbedHits` off) no longer blocks a text selection from starting
  there, in the markdown body too: it is part of the text.

### Status chrome of an emoji-only message: hover is the row's, a click selects (docs and example)
- **Changed (host contract, no API change)**: the desktop shows an
  emoji-only message's time while the pointer is anywhere on its row and selects
  the message on a click on the time (ADR 012, Status chrome). `ChatMessageTapBarrier` is unchanged and still keeps the press
  from the viewport; the example's emoji-only pill now answers a mouse click
  itself with `ChatSelectionController.toggle` and its hover region is the
  whole row. Existing hosts that wrap their pill in the barrier see no change
  until they add a handler; ordinary bubbles' time still does nothing on click.

### Emoji in a bubble: set at the font's height; the desktop cap is configurable
- **Fixed**: a unicode emoji in an ordinary markdown body was drawn at the font
  size (15 px text, 15 px emoji), while Android draws it at the font's height
  (ascent plus descent, about 1.18 times the size for SF) and a custom emoji
  in the same text at 1.2 times that. Beside a custom emoji it was 40 % smaller,
  and on desktop the whole line read as undersized. `ChatMarkdownBody` now sets
  each colour emoji sequence (a skin tone, a ZWJ family, a flag, a keycap, a
  presentation-selector emoji) as a run of its own at the font's height times
  `MarkdownThemeData.emojiScale`, with the line height of the text around it.
  A text glyph (`©`, a bare `❤`, a digit) stays at the font size. A
  theme that sets `emojiRuns` itself is left alone (`(_) => const []` turns the
  enlargement off). Needs `flutter_md` with `MarkdownThemeData.emojiRuns`.
- **ADDED**: `ChatEmojiPolicy.inTextEmojiScale` (1 on Android and iOS, 1.2 on
  desktop, for the host's `MarkdownThemeData.emojiScale`);
  `ChatEmojiPolicy.desktop(regularLimit:)` and
  `ChatEmojiPolicy.forPlatform(desktopRegularLimit:)`, the maximum number of
  enlarged regular emoji on desktop and the web (3 by
  default; Android and iOS have no cap and ignore it).
- **BREAKING for a host that read the constant**: `ChatEmojiPolicy$Desktop.regularLimit`
  is now the instance's cap; the default 3 is
  `ChatEmojiPolicy$Desktop.defaultRegularLimit`.
- **ADDED** (`content_model`): `EmojiRuns.of(text)`, the ranges of the emoji a
  text draws in colour, for a renderer that enlarges them.

### Emoji-only body: one policy per platform family
- `ChatEmojiPolicy` (`$Android`, `$Ios`, `$Desktop`, chosen with
  `ChatEmojiPolicy.forPlatform`) owns what was one Android table: font steps,
  the sticker's extent and **inset**, the count cap, the sticker-permission
  gate, the wrap under a header, where a header goes and whether a
  right-to-left chat mirrors. `ChatEmojiBody(policy:)` takes it (Android's by
  default).
- **BREAKING**: `ChatEmojiSizes.stickerInset` and `headerWrapFraction` are gone;
  the inset is the policy's (none on Android and desktop, 10 pt on iOS) and the
  wrap under a header is `ChatEmojiPolicy.wrapLimitUnderHeader` (Android: 65 %
  of the **parent** width, not of the row's maximum). A host that relied on the
  old 10 dp inset around an Android-sized sticker passes `ChatEmojiPolicy.ios()`
  or sets its chrome around the art. `ChatEmojiBody(sizes:)` is
  `policy: ChatEmojiPolicy.android(sizes: ...)`. `ChatEmojiLayoutKind` moved
  files; the import is unchanged.
- **ADDED**: `ChatEmojiBody.geometryFor` and `ChatEmojiGeometry`: the box, the
  text rectangle and trailing edge, the last line, the sticker's art rectangle
  and a reservable `bottomReserve` strip, so a host places the time, header
  and reactions before the body is built. `parentWidth` names the width a
  header's wrap is a share of.
- Corrected: the reply is above the text layout and beside the sticker on
  Android only; and an enlarged run is capped at three regular emoji on desktop
  only (ADR 036).

### Inline layer: embeds, mentions, hashtags, spoilers
- `ChatMarkdownBody(embedResolver:)` takes a `catalog_assets`
  `InlineEmbedResolver`; an image `![alt](scheme:id)` it resolves is painted in
  the text, and the alt text is what copy and selection use. The root package
  now depends on `catalog_assets` and `content_model` (ADR 020).
- **BREAKING for hosts that switch exhaustively**: `ChatInlineHit` gains
  `.embed`, `.hashtag` and the mention pair `.resolvedMention` and
  `.usernameMention`, and `ChatSelectionInteraction` gains
  `ChatEmbedActivated`, `ChatHashtagActivated` and the mention pair
  `ChatResolvedMentionActivated` and `ChatUsernameMentionActivated` (both
  under the sealed `ChatMentionActivated`). A
  mention-class span (`[@x](mention:id)`, `username:`, `hashtag:`) is no
  longer reported as a link, and an image span is no longer reported as a
  link: a host that opened `ChatLinkActivated` urls for mentions or embeds
  handles the new kinds instead. A `switch` over either sealed type needs the
  new cases.
- The mention hit and interaction are two variants, not a kind plus a
  nullable id: a resolved mention (`ChatInlineHit$Mention$Resolved`,
  `ChatResolvedMentionActivated`) always has its `id`, and a typed username
  (`ChatInlineHit$Mention$Username`, `ChatUsernameMentionActivated`) has none,
  so the combination of a username with an id cannot be built. This is a
  breaking change to a hierarchy that is not yet released: there is no
  `ChatMentionKind` and no `ChatInlineHit.mention`. A host matches
  `ChatMentionActivated` for both, or the pair to tell them apart.
- `ChatSelectionController(handlesEmbedHits:)`: an embed tap is reported (and
  shows the click cursor and press highlight) only when the host opts in;
  default off.
- `ChatSelectionController.spoilers`: the `MarkdownSpoilerController` of the
  viewport, keyed by message id, so a revealed message stays revealed when its
  row is mounted again. A tap on a spoiler reveals the message; a tap on a
  link, mention or embed inside a hidden spoiler reveals and reports no hit.
  `ChatSelectionController(spoilerClock:)` feeds the dust from the asset
  cache's `PlaybackClock`; without it the dust stands still.
- **BREAKING**: a text selection over a hidden spoiler no longer reveals it,
  and `ChatTextSelection.revealSpoilersCoveredBy` is gone. The selection is
  made and painted with the spoiler still hidden (the tint under the
  particles), as on Android and Desktop; the copy carries the spoiler style
  (`ChatTextCopy.content`), so a host that writes `EntityKind.spoiler` to the
  rich clipboard pastes a spoiler into the composer, and `plainText` carries
  the characters under it. A host that followed iOS (select to reveal) calls
  `spoilers.reveal(messageId)` from its own `onInteraction`. Existing tests
  that asserted `isRevealed` after a selection will see `false`. ADR 037.
- While a message selection is live (committed, or a drag-selection preview) a
  tap on a hidden spoiler toggles the row and leaves the spoiler hidden, as on
  Android; the facade writes `spoilers.tapReveals` from `isSelectionMode`.
  A host that wrote `tapReveals` itself will see its value replaced at the next
  membership change. A press held longer than `spoilers.tapTimeout` (500 ms)
  no longer reveals on release: a user who held a spoiler and let go must tap,
  and a desktop host with a mouse sets `spoilers.tapTimeout = null` to keep the
  click behaviour. Needs `flutter_md` v0.4.1.
- Link labels and destinations take their backslash escapes back (`flutter_md`
  v0.4.1), so the encoder's line-start workaround for a label (it leaves a
  block-marker escape out when a line starts in a label,
  `_startsInLabel` in `content_model`) is no longer needed once every consumer
  is on v0.4.1 or later; it is harmless until then and stays.
- A text selection's `plainText` stays plain text (the engine now copies
  markdown by default; the viewport asks it for plain).
- `ChatMarkdownBody` without a `MarkdownTheme` above it keeps one fallback
  theme while its inputs hold, where it used to build a new one per build (the
  engine rebuilds its painter, and resolves every embed again, for each new
  theme).

### Body linkify removed
- **BREAKING**: `ChatBodyLinkify` and `ChatLinkifyPolicy` are deleted. The
  markdown-string rewrite of bare URLs and mentions is replaced by
  `EntityDetection` and `DetectionPolicy` in `content_model`, which work on
  `RichText` and are invoked by the host (ADR 017, amended). The viewport
  still never detects on paint. No data migration: a stored `[url](url)` body
  decodes as a link, and the receive-time fallback detects in a body that has
  none. A host that used `strip` must pass `strip` the same policy as `apply`.

### Selection copy
- `ChatSelectionController(copyWriter:)`: a host that writes the clipboard
  itself (rich text, ADR 032) is handed each copy as a `ChatTextCopy`: the
  plain text, the origin, the message id, the selected
  `MarkdownSelectedContent` for a text selection, and the language of a
  tapped code block. Without a writer the viewport writes plain text, as
  before; `ChatCopied` follows a copy either way.
- `ChatCopied` follows a copy once it is written, a code tap's included (it
  used to come at once, before the clipboard answered). A write that fails
  is reported to `FlutterError.reportError` and is no copy: nothing is
  notified and the selection stays. The structured content is built only
  for a host writer.
- `ChatSelectionController.textSelectionContent()`: the live selection as
  `MarkdownSelectedContent`, for a host menu that copies the selection.

### Package architecture
- **BREAKING**: `packages/chat_chrome` is deleted and has no successor: no
  package re-exports another package's API, so a host imports what it uses.
  The panel, composer, theme, glass and emoji code it held moved to the
  packages below. Nothing is shimmed; hosts migrate to the new types.

  | Was (`chat_chrome`) | Now |
  | --- | --- |
  | `KeyboardPanel`, `KeyboardPanelController`, `KeyboardPanelAllow`, `KeyboardPanelTab` | `panel_shell`: `PanelShell`, `PanelShellController`, `PanelPage` registry; visibility and kind in `panel_presentation`'s `PanelPresentationController` |
  | `KeyboardPanelStore`, `keyboard_panel_*` preferences | `content_model` `PreferenceStore` and `KeyValueStore` (string page id); `panel_presentation` `KeyboardHeightStore` |
  | `KeyboardPanelLabels`, `KeyboardPanelCallbacks` | `chrome_foundation` `ChromeStrings`; one `PanelEvent` family from `panel_shell` |
  | `ChatBottomInsetController`, `KeyboardPanel` motion | `panel_presentation`: `PanelOccupancy` and the keyboard-replacement strategy; the host aggregates composer extent and occupancy into the viewport padding |
  | `ChatEnterView`, `ChatComposerController`, `ChatComposerMode`, `ChatEnterTopView`, `ChatInputMetrics` | `chat_composer`: `ComposerView`, `ComposerSpec`, `ComposerController`, `ComposerTextController` |
  | `ChatContentBottomFade` | `chat_composer` `ComposerBottomFade` |
  | `ChatChromeTheme`, `ChatChromeColors` | `chrome_foundation` `ChromePalette`, token groups and `ChromeThemeScope` |
  | `ScalePressable`, `OvershootCurve`, glass stack | `chrome_foundation` |
  | `EmojiPage`, `EmojiCategoryStrip`, `EmojiColorPicker`, `EmojiGlyphAtlasHost` | `panel_pages`: `EmojiPage`, `EmojiCategoryStrip`, `EmojiVariantPicker`, `GlyphAtlasHost` |
  | `SentinelGlyphArtVersion`, `GlyphProbeBakeObserver` | `emoji_data` `computeGlyphArtFingerprint` and the glyph probe; `catalog_assets` `CallbackGlyphBakeObserver`; wired by the host (`example/lib/src/common/emoji_glyph_probe.dart`) |
  | `DefaultEmojiDataSource`, `EmojiDataSource`, locale catalogue tables, recents and skin-tone preferences, `chat_chrome` re-export of `emoji_data` | `emoji_data` collection and search sources over `content_model` seams; `emoji_catalog_pack` assets |
- **BREAKING**: `emoji_data` is pure Dart. Its native plugin (method channel
  `emoji_data`, platform directories) and the `emojiCatalogForLocale` tables
  are gone.
- **BREAKING**: `catalog_assets` loses `CatalogAssetCache`, `CatalogAssetKey`,
  `CatalogAssetBinding`, `CatalogAssetReadiness`, `CatalogAssetCacheType`,
  `MemoryCatalogAssetCache` and `FakeCatalogAssetCache`. Use the asset cache
  scope and `AssetBinding`.
- **REMOVED**: `warmAhead` and its offscreen raster helper. Emoji are drawn
  from the baked glyph atlas, or from a bounded paragraph cache where nothing
  is baked.
- **ADDED**: `content_model`, `chrome_foundation`, `emoji_catalog_pack`,
  `kv_shared_preferences`, `panel_shell`, `panel_pages`, `panel_presentation`
  and `chat_composer`; the dependency direction is in
  [ADR 020](docs/adr/020-package-topology.md).

### Library scope
- **BREAKING**: `chat_scroll_view` exports no top-level functions, constants
  or variables. Each one moved onto the type it serves:

  | Before | After |
  | --- | --- |
  | `showChatMessageMenu(...)` | `ChatMessageMenu.show(...)` |
  | `kChatMessageMenuEdgeInset` | `ChatMessageMenuPlacement.edgeInset` |
  | `kChatMessageMenuMinWidth`, `kChatMessageMenuMaxWidth` | `ChatMessageMenuCard.defaultMinWidth`, `ChatMessageMenuCard.defaultMaxWidth` |
  | `kChatMessageMenuReactionsPad`, `…PadVertical`, `…GapSlots`, `…Gap`, `…Height`, `…StartOverhang`, `…EndOverhang` | `ChatMessageMenuReactions.pad`, `.padVertical`, `.gapSlots`, `.gap`, `.height`, `.startOverhang`, `.endOverhang` |
  | `kChatMessageMenuScrimOpacity`, `kChatMessageMenuScrimDuration` | `ChatMessageMenuScrim.opacity`, `ChatMessageMenuScrim.duration` |
  | `visibleRowFillsBand(row.height, range.paintBandHeight)` | `range.rowFillsBand(row)` |
  | `chatCodeBlockBuilder(...)` | `ChatCodeBlockPainter.builder(...)` |
  | `kChatMessageChangeDuration`, `kChatMessageChangeCurve`, `kChatMessageChangeClipInset` | `ChatMessageChangeParams.duration`, `.curve`, `.clipInset` |
  | `beginChatMessageChange(...)` | `ChatMessageChangeParams.begin(...)` |
  | `chatMessageChangeAtProgress(params, p)` | `params.atProgress(p)` |
  | `debugChatMessageChangeRecordPaints` | `RenderChatMessageChangeTransition.debugRecordPaints` |

### Day separators
- **ADDED**: `ChatFloatingHeaderMarker`. The viewport now builds the
  floating header under this marker, and `ChatFloatingHeaderMarker.isInside`
  tells a widget returned by `dateSeparatorBuilder` whether it is the
  floating header or an inline date separator, so one builder can style the
  two differently. Read it from a widget the builder returns; the builder's
  own `context` always answers `false`. Existing builders see no change.

### Scrollbar
- **BREAKING**: `ChatScrollbar` no longer names the scrollbar's internal
  geometry and drag helper; that helper is private and gone from the
  barrel, along with `ChatScrollbar.hitWidth`, `minThumbHeight`,
  `defaultThumbHeight`, `inHitArea`, `tryStartDrag`, `progressFromY`,
  `resolveThumbHeight`, and `paint`. Code that instantiated it or read its
  constants no longer compiles. `ChatScrollbar` is now the scrollbar
  preset (below).
- **ADDED**: `ChatScrollView.scrollbar` takes a `ChatScrollbar`, an
  immutable, value-equal **scrollbar preset**: `ChatScrollbar.mobile()`,
  `ChatScrollbar.desktop()`, a custom `ChatScrollbar(painter:,
  visibility:, grab:)`, or `ChatScrollbar.none()`. The unnamed
  `ChatScrollbar()` keeps the previous look at rest, always shown.
  `ChatScrollbar.none()` paints nothing and grabs nothing, so presses along
  the trailing edge tap messages and drag the list instead. An equal
  preset on rebuild changes nothing; an unequal one ends an active grab,
  and the grabbing pointer then scrolls nothing until it lifts.
- **CHANGED**: Leaving `ChatScrollView.scrollbar` unset now resolves to
  `ChatScrollbar.forPlatform()` on every build: `ChatScrollbar.mobile()` on
  Android, iOS, and Fuchsia, `ChatScrollbar.desktop()` on macOS, Windows,
  and Linux. The platform is read from `defaultTargetPlatform`, not the
  theme, so a browser follows its OS; `forPlatform(platform:)` pins a row.
  Before, an unset scrollbar was an always-shown 4 px track and thumb. Now
  both presets auto-hide, so it opens hidden and shows while the list
  moves.
  - Mobile: a 4 px thumb, 8 px while grabbed, with no track, at least
    36 px long, 3 px in from every edge; the default auto-hide timing; a
    touch grabs the shown thumb through a target 20 px in from the edge
    and at least 96 px tall; a mouse press on the track beside the thumb
    reaches the message.
  - Desktop: a 6 px track and thumb whose colours, not width, answer hover
    and grab; the thumb at least 40 px long, 3 px in from every edge;
    150 ms linear fades; a mouse entering the viewport shows the scrollbar
    and leaving starts its fade at once; a track press centres the thumb
    and keeps dragging.
  `flutter_test` reports Android, so an unset scrollbar in a widget test is
  the mobile preset: hidden at rest, and a mouse tap on its track reaches
  the message. Tests that jumped by tapping the track pass
  `ChatScrollbar.desktop()`, or `ChatScrollbar()` for the previous look.
- **ADDED**: `ChatScrollbarVisibility.autoHide(followsPointer:)`, `false`
  by default and `true` in the desktop preset. A mouse or trackpad pointer
  entering the viewport pulses visibility with the idle delay; moving
  inside does not pulse again; leaving starts the fade-out at once,
  skipping any pending delay, unless list motion or a grab holds the
  scrollbar. A stylus or touch never counts. Entering never brings a
  pending hide forward: after a jump or an animated scroll it waits the
  navigation delay again. A viewport with nothing to scroll ignores the
  pointer.
- **ADDED**: `ChatScrollbarThemeData.thumbHoverColor` and `trackHoverColor`
  beside the idle and dragging colours: black at 50 % and 17 % in `light`,
  the same alphas in white in `dark`. `copyWith`, `lerp`, and `mergeTheme`
  take them. A theme built with only the three earlier colours gets the
  light hover defaults, so a dark theme that sets its own colours should
  set both new ones too.
- **ADDED**: `ChatPillScrollbarPainter.mobile()` and `.desktop()` hold the
  presets' sizes, and a `hoveredThickness` parameter joins `thickness` and
  `grabbedThickness` (defaults to `thickness`, so hover alone keeps the
  width). The pill's width runs `thickness` → `hoveredThickness` by the
  hover factor → `grabbedThickness` by the grab factor. Its thumb runs
  `thumbColor` → `thumbHoverColor` → `thumbDraggingColor` the same way,
  and its track turns `trackHoverColor` by the larger of the two factors.
  The unnamed painter now shows those colours where it painted the idle
  ones before.
- **CHANGED**: `ChatScrollbarFrame.hoverFactor` and `grabFactor` ease
  instead of switching between `0` and `1`. Each rises over the auto-hide
  `fadeIn` and falls over its `fadeOut`, along its `curve` (250 ms
  `easeOut` under always); a reversal mid-ease runs from the current value.
  A grab ended by the viewport leaving the tree drops the grab factor to
  `0` at once. Custom painters now see values between `0` and `1`, and a
  test that read `1` right after a press must pump past the fade-in.
- **ADDED**: `ChatScrollbarPainter`, the open **scrollbar painter**
  contract. The viewport resolves a `ChatScrollbarFrame` once per paint
  (track rect, thumb rect, visibility, hover and grab factors, text
  direction) from the painter's `trackThickness`, `crossAxisMargin`,
  `mainAxisMargin`, and `minThumbLength`, then calls `paint` with it and
  the resolved `ChatScrollbarThemeData`. Grab hit-testing reads that same
  frame, never the painter's output, so a custom look cannot move where
  presses land. The default `ChatPillScrollbarPainter` draws the previous
  pixels and colours at rest; its sizes are constructor parameters
  (`paintsTrack`, `thickness`, `hoveredThickness`, `grabbedThickness`,
  `minThumbLength`, `crossAxisMargin`, `mainAxisMargin`).
- **ADDED**: `ChatScrollbar(visibility:)` takes a `ChatScrollbarVisibility`,
  its own **scrollbar visibility** apart from the day header's scroll
  activity. `ChatScrollbarVisibility.always()` is the default and keeps
  today's always-shown scrollbar. `ChatScrollbarVisibility.autoHide()`
  opens hidden, fades in (250 ms) when the reader's position changes and
  fades out (250 ms, `easeOut`) after `idleDelay` (1000 ms) — or
  `navigationIdleDelay` (1500 ms) after a jump, an animated scroll, or a
  self-send pulling to the tail. A drag, fling, wheel, keyboard step,
  grab, or span auto-scroll keeps it shown until the list stops. Changes
  that only reshape the thumb stay silent: follow-tail on arrival, history
  loads, deletes, inset and keyboard changes, row chrome. A held day
  header does not keep it shown. While hidden the painter is not called
  (`ChatScrollbarFrame.visibility` is `0`); the mouse strip still takes
  presses, touch does not.
  `TickerMode` off pauses the fades. Both variants are value-equal: an
  equal preset on rebuild changes nothing, an unequal one takes over from
  the visibility currently shown.
- **CHANGED**: Which presses grab the scrollbar now follows the pointer
  kind, tuned by `ChatScrollbar(grab:)`, a value-equal `ChatScrollbarGrab`.
  Before, any press within 20 px of the trailing edge grabbed it — touch
  included, hidden or not — so a swipe starting near the edge jumped
  through history and taps and long-presses there never reached the
  message. Now touch and stylus grab only a shown thumb, through a target
  32 px in from the edge and at least 48 px tall around the thumb
  (`touchTargetWidth`, `touchTargetMinHeight`); every other touch near the
  edge scrolls, taps, or long-presses messages. A mouse or trackpad uses a
  12 px strip (`stripWidth`) that stays live while hidden: hovering it
  reveals and holds an auto-hide scrollbar, eases
  `ChatScrollbarFrame.hoverFactor` to `1`, and shows the arrow cursor over
  message cursors; the wheel over it scrolls messages. Only the primary
  button grabs; a right-click there reaches the message. A mouse press on
  the track beside the thumb centres the thumb and keeps dragging
  (`ChatScrollbarTrackPress.centerThumb`, the default) or reaches the
  message (`fallThrough`). A press that goes down while another pointer is
  down on the viewport — a list drag, a span gesture, a fling catch — never
  grabs. Both targets reach at least across the painter's track, so a wide
  custom painter stays grabbable and a thin one never shrinks them. Code or
  widget tests that jumped by tapping the track with a touch now tap the
  message instead; press the thumb, or use a mouse pointer.
- **ADDED**: `ChatScrollbarGrab.none()`, a scrollbar that shows position
  and takes nothing: every press along the trailing edge reaches messages
  as with no scrollbar, and a mouse over the edge keeps the cursor
  beneath, holds no visibility, and leaves the hover and grab factors at
  `0`. List motion and `followsPointer` still show an auto-hide scrollbar.
  `ChatScrollbarGrab` is a sealed set of two: the unnamed constructor
  builds `ChatScrollbarGrab$Targets`, which carries `stripWidth`,
  `touchTargetWidth`, `touchTargetMinHeight`, and `trackPress`; `.none()`
  builds `ChatScrollbarGrab$None`. Code that read those fields off a
  `ChatScrollbarGrab` switches on the variant.
- **ADDED**: `ChatScrollbar.mobile()`, `.desktop()`, and `.forPlatform()`
  take an optional `grab:` that replaces the preset's grab and keeps its
  painter and visibility; `null` keeps the preset's own. The platform
  defaults with no scrollbar interaction are
  `ChatScrollbar.forPlatform(grab: const ChatScrollbarGrab.none())`.
- **CHANGED**: The thumb length a press maps through is the painted one.
  Before, the drag could use a different length from the paint when no
  row was laid out (a fixed 48 px), and a thumb as long as the track still
  painted an empty track and took presses that jumped to the oldest
  message. Now such a thumb paints no scrollbar and takes no presses.
- **CHANGED**: A scrollbar grab keeps the thumb under the pointer. Before,
  a press snapped the thumb's centre to the pointer (a jump near either
  end), the painted thumb and the drag used different mappings so the
  thumb drifted from the finger, and the list stepped one whole message at
  a time. Now a press on the thumb keeps the grab point and moves nothing
  until the pointer does; a press on the track beside it still centres the
  thumb there. While grabbed the thumb is painted exactly under the
  pointer at the length it had at the press, and the scroll band's top
  lands on the matching fractional position in the known span — inside a
  message when it falls inside one, so tall messages scroll smoothly. On
  release the thumb eases back to the list's own position over the
  visibility's fade-out and curve (250 ms `easeOut` by default).
  Hosts see more `ChatProgrammaticJump` events and jump-listener calls
  during a grab (one per pointer move, including moves within one
  message), and the anchor lands mid-message with a negative
  `anchorPixelOffset` instead of on a message top. Code that expected a
  grab to land on whole messages will see fractional positions.
- **CHANGED**: `ChatScrollbarThemeData` moved to its own library file; it is
  still exported from `package:chat_scroll_view/chat_scroll_view.dart`.
  Imports of `src/chat_widgets/chat_scrollbar.dart` for the theme must
  switch to `src/chat_widgets/chat_scrollbar_theme.dart`.
- **ADDED**: Hosts can steer scrollbar visibility for conditions the
  viewport cannot see, through `ChatScrollController`:
  - `holdScrollbar()` returns a `ChatScrollbarHold`. While any hold is
    alive, an auto-hide scrollbar stays shown (a hidden one fades in).
  - `suppressScrollbar()` returns a `ChatScrollbarSuppression`. While any
    suppression is alive, the scrollbar fades out, always-shown included,
    and ignores every show trigger (list motion, navigation, hover,
    holds, flashes). Triggers are dropped, not queued, so none of them
    shows the scrollbar once the suppression ends. It also claims no
    presses: touch and mouse presses along the trailing edge reach
    messages, a mouse over the strip keeps the message cursor, and a grab
    in progress ends.
  - `flashScrollbar()` shows an auto-hide scrollbar once and hides it
    after the idle delay, unless something holds it.

  Suppression beats hold. Releasing the last suppression while a hold
  lives shows the scrollbar again. Each handle (a `ChatScrollbarHandle`)
  releases only itself, so independent features never undo each other,
  and `release()` is idempotent. Handles taken before the viewport
  attaches apply once it does; a flash with no viewport attached is
  dropped. Every live handle is released, and reports `isReleased`, when
  the viewport leaves the tree, switches to another controller, or the
  controller is disposed.

### Diagnostics
- **CHANGED**: The per-concern `ChatScrollDevLog` instances are replaced by
  one internal logger (`fine` / `config` / `info` / `warning` / `severe`)
  that takes a category: `animate`, `anchor`, `fetch`, `overscroll` or
  `scrollbar`. Enable one with
  `--dart-define=chat_scroll_view.debug.<category>=true` or a
  `#chat_scroll_view.debug.<category>: true` zone value, or all of them with
  `chat_scroll_view.debug`. Console name is `chat_scroll_view`; each line
  starts with `[<category>]`.

### Scroll physics
- **ADDED**: `ChatScrollView.physics` takes a `ChatScrollPhysics`, an
  immutable, value-equal pair of one **fling** and one **edge effect**.
  Flings: `ChatFling.spline(friction:)` (the previous curve, with a long
  tail) and `ChatFling.decay(decelerationRate:)` (exponential decay via
  Flutter's `FrictionSimulation`). Edge effects:
  `ChatEdgeEffect.stretch(…)` (the previous stretch),
  `ChatEdgeEffect.rubberBand(resistance:, naturalFrequency:, dampingRatio:)`,
  and `ChatEdgeEffect.none()`. Presets are named after their edge effect:
  `ChatScrollPhysics.stretch()` (spline + stretch), `.rubberBand()` (decay
  + rubber-band) and `.clamped()` (spline + none); any other pairing is
  `ChatScrollPhysics(fling:, edgeEffect:)`.
- **ADDED**: **Rubber-band** translates the message layer past a reached
  edge along a resistance curve that stiffens with displacement. Dragging
  back first unwinds that translate, and content scrolls only once the
  layer is back at the edge. A flick back toward content while displaced
  carries into a content fling, which unwinds the translate the same way
  before content moves. Any other release while displaced springs back
  from the layer's own speed, not the finger's, so letting go mid-pull
  does not throw the layer further out; it starts no fling.
  A fling that reaches the edge overshoots by an amount set by its leftover
  velocity (uncapped, so a faster fling always bounces further), then
  settles on a critically damped spring (`dampingRatio: 1`). Like stretch, it is paint-only: layout stays
  pinned, and hit-testing, `applyPaintTransform`, and row chrome
  `paintTop` follow the translate. The scrollbar does not move. The
  floating day header never rests above the oldest row: past the oldest
  edge it travels down with that row and stands in for its inline
  separator, instead of staying at the top as a second chip.
- **CHANGED**: `physics: null` now resolves to
  `ChatScrollPhysics.forPlatform()` from `defaultTargetPlatform` (not the
  theme): Android / Fuchsia → `.stretch()`, iOS / macOS → `.rubberBand()`,
  Windows / Linux → `.clamped()`; a browser follows its OS. Before, every
  platform ran spline + stretch. An iOS or macOS app that passes nothing
  now flings with the decay and rubber-bands instead of stretching. A
  Windows or Linux app now stops hard at edges. Pass
  `physics: const ChatScrollPhysics.stretch()` to keep the old feel
  everywhere. Tests that assert stretch under a pinned non-Android
  `debugDefaultTargetPlatformOverride` must pin the physics too.
- **CHANGED**: Only the drag path (touch, stylus, trackpad pan) drives the
  fling and the edge effect. Wheel, keyboard, scrollbar, and programmatic
  scrolling stay hard-clamped on every pairing. A press that lands while
  an edge effect springs back catches it and fires no tap or long-press,
  the same as catching a fling.
- **CHANGED**: Passing an unequal physics value to a live viewport cancels
  the fling in flight (emitting `ChatFlingEnd`) and drops the edge effect
  to rest. An equal value changes nothing, so rebuilding with the same
  preset does not interrupt motion.

### Row chrome and day header policy
- **ADDED**: `ChatRowChrome` stacks viewport-owned chrome items above a
  message body in one slot. `messageBodyTop` holds the summed chrome height,
  and a press above it counts as chrome, not message. Each
  `ChatRowChromeItem` resolves its opacity and input every frame through a
  `ChatRowChromeDelegate`, an open protocol that receives
  `ChatRowChromeMetrics` (paint top, extent, floating header zone, scroll
  activity). The built-ins are `.opaque()` (the default),
  `.fadeUnderHeader(band:)` and `.hideUnderHeader()`. Chrome keeps its
  laid-out height whatever it resolves to.
- **ADDED**: `ChatScrollView.dayHeaderDelegate` (`ChatDayHeaderDelegate`)
  sets the floating header's push offset, opacity and input, and picks the row
  chrome delegate for every inline day separator. `ChatFadingDayHeader`, the
  default, keeps the header still and fades separators under it.
  `ChatPushingDayHeader` lets the next day's separator push the header up, and
  hides the inline separator once the header stands in for it.
- **ADDED**: Opt-in `ChatScrollView.scrollActivityTiming` runs a viewport
  clock and passes its activity, a value in `[0, 1]`, to every delegate.
  `ChatScrollActivityTiming` defaults to a 500 ms idle delay, 1000 ms after
  navigation, and 150 ms sine fades. The built-in day header policies hide the
  floating header once scrolling is idle (`hidesWhenIdle`), except while it
  stands in for an inline separator. The clock starts idle, so the list opens
  with the floating header hidden unless it stands in. The default `null` runs
  no clock, and activity stays at `1`.
- **CHANGED**: Flings follow the native Android spline instead of
  `ClampingScrollSimulation`. Distance and initial velocity are unchanged,
  but a fling now lasts the full native duration (about 20% longer) with a
  slow tail, so the idle delay starts as late as on a native Android list.
- **BREAKING**: `DatedMessage` and `RenderDatedMessage` are removed. Code
  that built `DatedMessage(separator:, body:)` no longer compiles; build a
  `ChatRowChrome` with one `ChatRowChromeItem` whose delegate is
  `ChatRowChromeDelegate.fadeUnderHeader()`, and use `RenderChatRowChrome`
  for the render object. The inline separator fade now lives in
  `ChatRowChromeDelegate.fadeUnderHeader` instead of internal header-controller
  math.

### Message menu scrim
- **CHANGED**: The sheet scrim leaves only the message surface undimmed,
  instead of the whole row. `ChatMessageSurfaceBounds.shape` (a
  `ShapeBorder`) reports the bubble outline. The hole takes that outline,
  including per-corner radii, and is clipped to the scroll band, so a
  bubble partly under host chrome does not uncover the chrome. Without a
  reported surface, the hole is still the slot, rounded by
  `ChatMessageMenuThemeData.holeRadius`. Placement is unchanged.
- **ADDED**: `ChatMessageMenuRequest.surfaceGlobal`, `.surfaceShape` and
  `.bandGlobal`. `showChatMessageMenu` takes them as `surfaceRect`,
  `surfaceShape` and `visibleRect`. `ChatMessageMenuScrim` gains `holeShape`
  and `holeClip`. `ChatSelectionController.reportMessageSurfaceBounds`
  takes an optional `shape`, and `messageSurfaceGlobal` reads the live
  surface rect and outline.
- **EXAMPLE**: The demo bubble reports its run-aware rounded outline, and
  `MessageMenu` forwards the request geometry.

### Unread separator
- **ADDED**: `ChatScrollView.unreadBoundary` (a `ValueListenable<int?>`) and
  `ChatScrollView.unreadSeparatorBuilder` (a `WidgetBuilder`). The viewport
  stacks the built separator as row chrome in the boundary row, below the
  inline date separator when that row starts a day and above the body, with or
  without day grouping. It paints only on a loaded message row, always opaque
  while the date above it fades, outside selection chrome and the
  secondary-tap scope. A tap, secondary tap, or long press on it produces no
  message menu request and no selection. The viewport listens to the
  boundary: setting, moving, or clearing it rebuilds only the old and the new
  boundary row, and swapping the listenable counts as a value change. The
  row at the bottom of the scroll band keeps its screen position across the
  change: a boundary row on screen grows or shrinks upward, and at the tail
  the newest row stays pinned above the bottom inset. A boundary row that
  loads later gets the separator when it is built. Swapping the builder
  rebuilds every built row. A `null` boundary paints nothing.
- **CHANGED**: The separator animates in and out instead of appearing and
  disappearing in one frame, with the timings of the chat list item
  animator. Leaving, it fades out over 120 ms while its slot collapses
  over 250 ms, so the neighbouring rows slide closed. Arriving, its slot
  grows over 250 ms while it fades in and scales up from 0.9. A moved
  boundary runs both at once. A change mid-transition reverses from the
  current frame without a jump. The reading-position rule now holds on every
  frame, not only on the frame of the change: the row at the bottom of the
  scroll band keeps its screen Y, and at the tail the newest row stays
  pinned. A held `jumpTo` target that gains or loses the separator is
  re-placed on every frame. Only the old and the new boundary row rebuild:
  the new row at once, the old row when its exit ends. A separator
  mid-transition takes no input. Rows that were not laid out on the previous
  frame, a change made by a tail-or-target listener, and any change while
  `TickerMode` is off still land in one frame.
- **CHANGED**: A held `jumpTo` target no longer keeps its screen Y when a
  top inset change and a separator on another row arrive in the same frame.
  The placement owns that first frame only. The later transition frames
  hold the rows below the separator, as for any separator change on
  another row.
- **EXAMPLE**: The demo reads the stored last-read id on open again, for the
  server-backed source. When a message from someone else follows it, that
  message becomes the unread boundary: the chat opens with
  `jumpTo(boundary, alignment: 0)` and shows a placeholder bar above it,
  labelled in Russian like the demo's day pill. Without one, the open path is
  unchanged, and so is the scroll-to-bottom pill count.
  `ChatDataSourceX.resolveOpenPosition` / `resolveUnreadBoundary` pick the
  boundary from cached messages; at the first uncached id they fetch that
  whole chunk once, so an open makes at most one fetch. A failed fetch is
  logged and the chat opens at last-read without the bar.
- **EXAMPLE**: `UnreadBoundaryController` holds the boundary for one open.
  The bar stays put while the reader
  scrolls through unread messages; only the scroll-to-bottom pill's read
  baseline advances. Incoming messages never remove it: at the tail the list
  follows them and the bar scrolls away with the rows above. A send from
  this device removes it, and so does an own message from another device
  that arrives loaded. The host can `setBoundary`, `setPendingBoundary` and
  `clear` any number of times per open; each change notifies once and
  same-value writes are silent. A pending boundary becomes the first loaded
  message from someone else at or after its id, checked on every data
  change. It lapses if there is no such message up to the newest one, and
  later arrivals never resolve it. `separatorSeen` turns `true` on the first
  visible range push that shows the loaded boundary row, and resets when the
  boundary changes.
- **EXAMPLE**: Any deletion removes the bar: every remove batch from the data source clears the boundary, pending or not,
  including ids that were never loaded. Edits keep it. A read on another
  client removes it too: `UnreadBoundaryController` takes an optional
  `readElsewhere` listenable and clears on each notification, whatever read
  id the other client stored. This device's own read-progress writes never
  clear it.
- **EXAMPLE**: A page-down that stitches to the tail removes the bar, since
  the rows in between were never scrolled through. When an `animateTo` whose
  target was the newest known message when it started ends with
  `ChatAnimateEnd.path == AnimateToPath.stitch`, `UnreadBoundaryController`
  clears the boundary. A page-down near the tail that scrolls through built
  rows keeps it, and navigations to any other target never clear it.
- **EXAMPLE**: The demo backend syncs read state. `chat_read_state` joins
  the Realtime publication and gains a `write_tag` column, which
  `update_read_state` fills from an optional `write_tag` field and the
  delete trigger clears when it moves the cursor. `BackendChatDataSource`
  tags every read write with its per-instance `writeTag`, follows
  `chat_read_state` changes for its chat and `userId`, and notifies
  `readElsewhere` for each change it did not write. It unsubscribes and
  goes silent on `dispose`.
- **EXAMPLE**: A chat reopens where the reader left off. Leaving the demo
  chat (the screen is disposed or the app hides)
  saves its Center Band per chat in `ChatCenterBandStore`
  (`shared_preferences`). Leaving at the tail drops it, and so does leaving
  with an unread message from someone else as the newest visible row and
  another one among the next four loaded messages. With a saved Center
  Band, `resolveOpenPosition` returns `ChatOpenPosition.centerBand`; the
  screen restores it with `jumpToCenterBand` and makes the boundary pending
  right after last-read, with no boundary fetch. The bar appears when the
  reader reaches that row. `resolveOpenPosition` now returns the sealed
  `ChatOpenPosition`; the open at a message (`MessageOpenPosition`) is
  unchanged. Page-down goes to the unread boundary until its bar has been
  seen (`UnreadBoundaryController.unseenFromId`), landing the bar at the
  band top, and to the newest message afterwards.
  `ChatScrollToBottomButton.interceptTap` lets the host take over a tap.
- **EXAMPLE**: Messages that arrive while the app is in the background
  move the bar. `UnreadBoundaryController` treats
  hide to show (`AppLifecycleListener.onHide` / `onShow`) as one pause. The
  first incoming message that lands at a loaded tail during the pause
  becomes the boundary, replacing a placed or pending one, and later
  arrivals in the same pause leave it. An arrival while the tail row below
  it is not loaded (the reader far up) moves nothing. On show, a reader who
  was at the tail when the app hid jumps to the moved boundary at
  `ChatDataSourceX.unreadBoundaryAlignment`; a reader scrolled up keeps the
  position. The controller now needs an initialized `WidgetsBinding`.
- **EXAMPLE**: A realtime reconnect that missed messages marks the gap.
  `BackendChatDataSource` notices a resubscribe after a channel error,
  close, or timeout, re-reads the newest message id and the stored read
  mark, seeds the new newest id, and reports a `RealtimeReconnectGap` to
  `addReconnectGapListener` listeners when the newest id moved. The screen
  passes it to `UnreadBoundaryController.markReconnectGap`, which makes the
  boundary pending at the later of the first id after the newest one
  before the drop and the read mark, so the bar lands on the first missed
  message from someone else once it loads. A chat that was empty at the
  drop is reseeded like a fresh connect, and its bar lands on the chat's
  first message from someone else. A reconnect with nothing new changes
  nothing. A pending boundary now also skips ids below the oldest message
  once the chat's start is reached.
- **EXAMPLE**: `UnreadBoundarySenderRunLayout` breaks the sender run at the
  bar. The message below it starts a new bubble cluster (full top corners,
  unclustered top inset) and the message above it ends one; every other row
  keeps the wrapped policy's layout. The policy is a `Listenable` over the
  same boundary listenable as the bar, so clearing or moving the bar rebuilds
  only the rows whose run flags flip. The package default policy is
  unchanged.
- **EXAMPLE**: The placeholder bar becomes a fixed-height strip with a
  centered label and a trailing down arrow. The label ignores the text scale
  and the ambient text style, so the row never grows. `UnreadSeparatorColors`
  (a `ThemeExtension` with `light` and `dark` palettes) carries the strip,
  label and arrow colors; without a registered extension the palette follows
  the theme brightness.
- **EXAMPLE**: Short unread content opens at the bottom (half-screen rule).
  An open at the unread boundary passes
  `tailFitFraction: ChatDataSourceX.unreadBoundaryTailFitFraction` (`0.5`,
  carried on `MessageOpenPosition.tailFitFraction`). When the unread
  messages fit in half the viewport, the chat opens at the tail and
  `UnreadBoundaryController` clears the boundary on the `tail` outcome, so
  the bar never shows. Longer unread content opens at the bar as before.
- **EXAMPLE**: Opening at the unread bar, resuming onto it, and paging down to
  it all pass `pixelOffset: ChatDataSourceX.unreadBoundaryPixelOffset`
  (`−11 + 50 = 39`). The separator sits 39 logical pixels below the
  scroll-band top instead of flush at alignment `0`.

### Navigation
- **ADDED**: Additive `pixelOffset` on `jumpTo` / `animateTo` and
  `AlignmentPlacement`. After the alignment seat
  (`topPad + alignment * free travel`), the viewport adds `pixelOffset`
  (positive moves the target down the band). The default `0` leaves existing
  calls unchanged. The alignment hold re-applies the same offset when the
  band top moves or the target's row chrome changes. Free travel depends on
  row and viewport height, so alignment alone cannot hold a fixed inset below
  the band top. Hosts that need one pass it here.
- **CHANGED**: Alignment hold. A `jumpTo` / `animateTo` alignment or a
  `jumpToCenterBand` placement stays held on its target once it lands on a
  loaded row. It lasts until the first user scroll (drag, fling, wheel,
  scrollbar drag), `scrollBy`, or the next navigation. While held, a
  `topPadding` change or a row chrome change on the target row (such as the
  unread separator appearing on it) re-applies the placement. After
  `jumpTo(boundary, alignment: 0)`, top chrome that grows before the reader
  scrolls no longer covers the boundary row, and a separator added to that
  row lands at the band top with the body below it. Before, the alignment
  was dropped as soon as it was reached: a top inset change left the row
  under the new chrome, and the separator grew upward past the band top.
  Everything else behaves as before. Bottom inset changes are still
  compensated, row chrome changes on other rows still keep the band bottom
  row in place, and a jump to the known newest is still owned by the tail
  pin. The hold ends without moving anything when the target becomes absent
  or the list follows the tail. `scrollBy` now also cancels a placement
  that has not landed yet, so a `scrollBy` right after `jumpTo` sticks
  instead of being snapped back.
- **ADDED**: `ChatAnimateEnd.path` (`AnimateToPath`) reports how an
  `animateTo` flight reached its target: `close` when the target was a built
  row and the list scrolled through the rows in between (a target already
  in place included), `stitch` when it was not built and the viewport
  teleported and slid the destination band in (a load-gate wait that ends
  in a stitch included), `instant` for `duration <= 0`, and `none` when the
  flight was cancelled on the load-gate before choosing. A flight
  cancelled after it began reports the path it began. Path selection, load
  policies and the load-gate are unchanged, and so are the events: a
  coalesced or ignored call, or an `animateTo` with no viewport bound (a
  plain `jumpTo`), still emits no `ChatAnimateEnd`. The return value of
  `animateTo` is still `AnimateToDisposition`.
- **ADDED**: Tail-or-target jump. `jumpTo` takes an optional
  `tailFitFraction` (`0..1`). The jump decides once, in the first layout
  that lays out the target as a loaded row, so a jump issued before the view
  mounts or onto a loading row works too. When the newest message is known
  (`reachedNewest`) and loaded, and the span from the target's body top
  (its row chrome, such as the unread separator, excluded) to the newest message's
  bottom is at most that fraction of the viewport height, the chat opens
  pinned at the tail. Otherwise the target is placed at `alignment` as a
  plain `jumpTo` would place it. The span counts only rows laid out in that
  layout, so rows still sized as skeletons from before their chunk loaded
  never shrink it. Skeleton layouts before the decision never pre-empt it:
  a jump onto the newest message still decides once that row loads, and a
  target outcome stays seated even when short skeletons had pinned the list
  to the tail. `addTailOrTargetListener` /
  `removeTailOrTargetListener` report the `TailOrTargetOutcome` (`tail` or
  `target`) synchronously inside that layout, with the usual listener
  contract (dedup, snapshot dispatch, silent after `dispose`); a callback
  that navigates fails an assert in debug builds. An unread boundary change
  made in the callback is laid out in the same pass, so clearing it on
  `tail` paints no separator in any frame. A jump released
  before it decides (user scroll, `scrollBy`, next navigation) reports
  nothing. Calls without the fraction are unchanged.

### Breaking changes

Source-breaking for hosts that built against earlier revisions of this
repository. Each entry says what to change.

- **CHANGED**: `ChatScrollAnimator.animate` returns `Future<AnimateToPath>`
  instead of `Future<void>`. The viewport binds its own animator; only a
  custom implementation needs to complete with the path it took.

- **REMOVED**: `onCopySuccess`, `onLinkTap`, `onLinkLongPress`, `onCodeTap` and
  the matching typed `add*Listener` APIs on `ChatSelectionController`. Use
  `ChatSelectionController(onInteraction: …)` or `addInteractionListener` (see
  Text selection).
- **CHANGED**: `ChatSelectionController.spanYield` is now
  `(int messageId, Offset globalOffset) → bool`. When it returns `true`, the
  viewport doesn't start a span or change membership from that press, and
  `addSpanYieldedListener` / `removeSpanYieldedListener` fire once with the
  same payload (`claimSpanYield`). The predicate MUST stay side-effect free;
  start text selection from the typed notification. See ADR 003 and CONTEXT
  (_Span yield_).
- **CHANGED**: `ChatMessageBuilder` now takes
  `(context, id, message, status, runLayout)`. Update all call sites. Use
  `runLayout.isLastInSenderRun` / `isFirstInSenderRun` for avatar, sender
  label, tail and tight padding; don't walk neighbors in the builder.
- **CHANGED**: `ChatGroupSeparatorBuilder` replaces
  `ChatDateSeparatorBuilder`. The `dateSeparatorBuilder` callback now receives
  `(context, bucket, firstMessageDate)`. `bucket` is the raw `groupBy` key,
  and `firstMessageDate` is the `createdAt` of the section's first message.
  With the default local-day bucket nothing changes; format from
  `firstMessageDate` as before. Custom non-`DateTime` buckets, such as week
  labels or records, now reach the builder instead of being dropped.
- **CHANGED**: `ChatVisibleRange` groups boundary and anchor metrics into
  `ChatVisibleRow` records (`firstRow`, `lastRow`, optional `anchorNextRow`)
  instead of flat `*Fraction` / `*Height` / `*Id` fields.
  `anyVisibleFillsBand` is renamed `anyRowFillsBand`. `anchorId` was removed
  earlier; use `ChatScrollController.anchorMessageId`. Per-row `*FillsBand`
  flags stay removed; derive them with `visibleRowFillsBand`.

  | Before (flat)                     | After (nested)                         |
  | --------------------------------- | -------------------------------------- |
  | `range.firstVisibleFraction`      | `range.firstRow.visibleFraction`       |
  | `range.firstRowHeight`            | `range.firstRow.height`                |
  | `range.lastVisibleFraction`       | `range.lastRow.visibleFraction`        |
  | `range.lastFractionId`            | `range.lastRow.id`                     |
  | `range.lastFractionHeight`        | `range.lastRow.height`                 |
  | `range.anchorNextId`              | `range.anchorNextRow?.id`              |
  | `range.anchorNextVisibleFraction` | `range.anchorNextRow?.visibleFraction` |
  | `range.anchorNextHeight`          | `range.anchorNextRow?.height`          |
  | `range.anyVisibleFillsBand`       | `range.anyRowFillsBand`                |

  `firstId`, `lastId` and `paintBandHeight` are unchanged. `lastId` can still
  exceed `lastRow.id` when the chunk boundary extends past the last measured
  child.
- **REMOVED**: `ChatKeyboardShortcuts.dataSource`. Home and End read
  `oldestKnownId` / `newestKnownId` from the shared [ChatScrollController],
  which mirrors the viewport's data source through `RenderChatScrollView`. Pass
  only `controller` and `child`. Boundary ids stay in sync after data-source
  swaps.
- **CHANGED**: `AnimateToLoadPolicy` keeps its enum names, but the behavior
  changed. Neither `immediate` nor `preferBuilt` falls back to animating over
  unresolved placeholders anymore. An unready destination waits in the
  load-gate until the target is a real row. A built target then gets a
  close-path scroll, and an unbuilt one gets a stitch (outgoing capture,
  teleport, dual-translate). `preferBuilt` only adds a short window in which a
  row already entering the build range (self-insert, follow-tail) can take
  close-path. Read `docs/architecture/11-animation-integration.md` and ADR 005
  before wiring search, deep links or send-follow.
- **REMOVED**: Bounceback and overscroll resistance in `ChatScrollPhysics`
  (`BouncebackSide`, `kOverscrollBounceDuration`, `applyOverscrollResistance`,
  `maybeStartBounceback`, `tickBounceback`). Fling-only clamping remains.
  `ChatAnimator` takes `cancelOverscroll` instead of `cancelBounceback`. Hosts
  that relied on the layout rubber band MUST migrate to paint stretch (see
  Overscroll and boundaries).
- **CHANGED**: The chat_chrome public panel, allow, tab, labels, callbacks,
  bottom bar and actions, and type-tabs pill are renamed from `EmojiPanel*` to
  `KeyboardPanel*`. Unicode page, glyph and `emoji_data` names stay `Emoji*`.
  The prefs store [KeyboardHeightStore] is renamed [KeyboardPanelStore] and
  uses only `keyboard_panel_*` keys (selected page and heights, no legacy
  dual-read). Hosts start from the controller; see the package README and
  public dartdoc.

### Markdown bodies and links
- **ADDED**: `ChatMarkdownBody` selects `BlockPainter$ScrollableTable`, so
  wide tables pan horizontally inside the bubble. This is a catalog painter
  opt-in, not a theme flag. `MarkdownSelectionController` keeps the pan
  position across theme rebuilds and engine row recycling.
- **CHANGED**: Selected bodies refuse nested table pan. `ChatMarkdownBody`
  builds `BlockPainter$ScrollableTable(enabled: !isSelected(messageId))`. An
  overflowing table keeps its clipped layout but ignores horizontal drag and
  wheel pan while its message is in **message selection**. The theme cache
  keys on membership, so `enabled` rebuilds when membership flips. Selected
  rows stay hittable for text entry (ADR 015).
- **ADDED**: Opt-in, host-invoked body linkify. `ChatBodyLinkify.apply` takes a
  combinable `ChatLinkifyPolicy` bitmask: `webUrls`, `mentions`, and the
  default `webAndMentions`, combined with `|`, `add` and `remove`. It rewrites
  bare `http`, `https` and `www` URLs and `@username` into markdown links.
  Mentions become `[@username](mention:<username>)` and use the existing link
  **inline hit** channel. It skips fenced code, inline code and existing
  `[…](…)` links. The viewport's paint and build path never calls it
  ([ADR 017](docs/adr/017-body-linkify-host-invoked.md)). Link previews remain
  out of scope. The example host calls the helper at send and materialize
  time, and branches activation on `http`/`https` vs `mention:`.

### Tap highlight
- **ADDED**: `ChatTapHighlight` wraps any child with contour ink that follows
  the press. The ink expands, holds and releases, and a cancel aborts it.
  Travel past touch slop also aborts it, because scrollables rarely deliver
  `PointerCancel` to a `Listener` during a mobile list pan. Desktop and mouse
  presses keep the pointer out of viewport message pan. On touch with a null
  `onLongPress`, mobile **message selection** can claim the press. Pointer
  handlers tolerate an unmount mid-gesture. The widget doesn't need the
  selection facade, but under `ChatSelectionStateScope` it respects
  `canPerformActions`. The label [color] uses diluted ink alpha
  (`labelInkAlpha`), and [padding] grows the paint and hit area without
  changing layout size. The example's sender name uses it.
- **FIXED**: Inline press ink in `ChatMarkdownBody` aborts past touch slop,
  like `ChatTapHighlight`. When the pointer moves past slop it calls
  `abortSpanFeedback`, so a list pan or a horizontal table pan clears the
  highlight at once. Waiting for a `PointerCancel` left the ink on.

### Text selection
- **CHANGED**: The viewport owns markdown **text selection** (ADR 013). ADR 013
  supersedes ADR 011's optional bridge and markdown-agnostic core. ADR 012
  records these policy amendments:
  - the engine routes mobile long-presses, and the public **span yield** is
    not the long-term entry point;
  - collapse-to-subject is this viewport's mobile rule;
  - mobile retarget is policy;
  - **inline hit** is its own path, separate from idle dismiss;
  - desktop drag-out promotion to **message selection** is accepted and
    deferred until after the foundation work.
- **CHANGED**: `ChatSelectionController` is the selection facade. Membership,
  the **text selection** subject and range, the **selection policy**, and Copy
  observation all live on one controller. New call sites don't add a second
  host text controller.
- **ADDED**: `chat_scroll_view` depends on `flutter_md` and owns an internal
  text-selection module that reuses that library's selection model
  (documents, positions, copy formatting). The facade takes a
  `ChatSelectionPolicy` (`$Mobile` / `$Desktop`, `forPlatform` by default).
  The public text API is `enterTextSelection` / `clearTextSelection` /
  `copyTextSelection`, `putBody` / `removeBody`, and Copy-success listeners
  plus an optional `onCopySuccess`.
- **ADDED**: Sealed `ChatSelectionInteraction` (`ChatCopied`,
  `ChatLinkActivated`, `ChatCodeActivated`) arrives through
  `ChatSelectionController.onInteraction` / `addInteractionListener`. It
  replaces the separate `onCopySuccess`, `onLinkTap`, `onLinkLongPress` and
  `onCodeTap` callbacks and their typed listeners. Code click-to-copy
  (`copyCodeOnClick: true`) emits a single `ChatCopied(origin: codeTap)` and no
  second code event, so "Copied" chrome can key on `ChatCopied` alone. With
  auto-copy off, only `ChatCodeActivated` fires. Message-menu requests stay on
  `ChatScrollView`, because they carry slot geometry.
- **ADDED**: `ChatSelectableMessage` sets `canPerformActions` to false while
  mobile **message selection** or **text selection** is active, which turns
  off host chrome such as `ChatTapHighlight`. `IgnorePointer` still covers only
  **unselected** bodies that aren't the subject. Selected rows stay hittable,
  so a yielded long-press can enter **text selection** (ADR 015). Desktop keeps
  host chrome hittable.
- **ADDED**: Edge autoscroll for markdown text selection. `ChatMarkdownBody`
  drives the anchor viewport through `ChatMarkdownAutoscroll`. Hosts pass
  `ChatMarkdownAutoscrollOptions` (enabled, maxVelocity, edgeZone) instead of
  the raw markdown autoscroll config. The default speed on mobile is about
  half a line (~9 px) per frame at the display refresh rate; desktop derives it
  from a fixed ~15 ms step near the edge. Scrolling stops when the text subject
  is flush with the pad. Desktop promotion from text to message selection at
  that edge is not implemented yet.
- **ADDED**: `chat_md_selection` package: message-then-text markdown selection
  on top of `ChatSelectionController`. It registers bodies by Message ID and
  keeps markdown selection inert until `enterTextSelection`. Entering
  collapses membership to the text-selection subject, arms only that document,
  and starts either a word range at a global point or select-all, with default
  Copy and Select all chrome. It owns `spanYield`, which claims a press only
  when the id is already selected and the global point hits that body's
  selectable text; the yield notification enters text selection. Selected
  bodies mount hit-test surfaces while inactive. While text is active, only
  the subject mounts a surface and is armed. Exit rules under the mobile
  policy:
  - dismissing text keeps the subject selected;
  - `copyTextSelection` or the default toolbar Copy clears text and message
    selection;
  - clearing message selection clears text;
  - entering on a new subject moves the range and collapses membership.
- **ADDED**: Sealed `ChatMdSelectionPolicy` (`mobile` / `desktop`) in
  `chat_md_selection` (ADR 012), with a host override and a `forPlatform`
  default: iOS and Android get mobile, desktop OSes and web get desktop.
  `ChatMdSelectionController` delegates entry, nesting, the span-yield claim
  and Copy-success effects to the policy. Mobile keeps message-then-text and
  clears the mode on Copy. Desktop clears membership on enter and keeps the
  range on Copy. Copy success notifies typed listeners and the optional
  `onCopySuccess`; the feedback UI stays in the app.
- **FIXED**: The adaptive toolbar no longer appears mid-drag during
  autoscroll. With message multi-select and a live text expand drag,
  hit-targeting a nearby selected body briefly committed a cross-document
  range. The facade then restored the last on-subject range through the public
  markdown `selection` setter, which set `toolbarWanted`, and edge autoscroll
  notifications showed the toolbar before the drag ended. The restore now
  clears `toolbarWanted` after the clamp, and drag end sets it again through
  `showToolbar`. This pairs with the markdown scope's mid-drag scroll guard.
- **FIXED**: Mobile retarget of a continuous text gesture. With message
  multi-select and text active on subject A, a long-press on another selected
  body's text now yields to that body's markdown scope, the same path as first
  entry, so drag-extend and scope haptics work. Before, the viewport kept the
  press and called `enterTextSelection` once, which settled immediately.
  Selected siblings mount surfaces while text is live; adopt and Select All
  still prune the registry to the subject (ADR 015). A handle drag that walks
  onto a sibling mount restores the last on-subject range. It used to clear
  text or pin to the document edges, which flashed the full body or reversed
  the selection mid-gesture. Retarget clears `toolbarWanted`, so the previous
  adaptive toolbar doesn't linger during the gesture.
- **FIXED**: One rule for mobile inline hits during selection. When idle,
  links, inline code and COPY CODE all fire. During **message selection** or
  with a live **character range**, all three are suppressed. Previously,
  fixing one of them (COPY) kept breaking another (inline code). On desktop,
  message membership and arm-for-entry keep inline hits live, and a live range
  suppresses them everywhere.
- **FIXED**: Desktop message pan no longer wins on the empty line gutter or
  body surface padding, because `containsGlobal` now uses the surface bounds.
  While **text selection** is active, a click off the text dismisses it
  instead of starting a message drag-select.
- **FIXED**: Suppressing Flutter's text context menu when
  `onSecondaryMessageTap` is set now applies to `$Desktop` only
  (`secondaryMessageTapOwnsFullSlot`). `$Mobile` keeps the adaptive toolbar
  even when the host also wires secondary tap.

### Message menu
- **ADDED**: `showChatMessageMenu` opens a package-owned session: a dimmed
  scrim with an undimmed hole over a captured slot rect, an optional reaction
  strip, and host-defined action rows. Choosing an action or reaction
  completes the session once. A scrim tap, Escape, overlay back or presence
  abort completes it with `null`. IME visibility stays frozen through restored
  focus. Pre-IME back is a LIFO claim stack (`ChatPreImeBackBinding`); native
  `acquire`/`release` runs only while the stack is non-empty.
- **ADDED**: `ChatMessageMenuPresentation` (`sheet` / `popup`, ADR 016) takes
  its default from the **selection policy**. `$Mobile` shows a scrim sheet with
  the slot left undimmed. `$Desktop` shows a popup at the pointer with no
  viewport dim and no slot outline or lift. Pass `presentation:` to override
  one call. The optional `selectionPolicy:` sets the default when
  `presentation` is omitted. Both presentations share one session, which
  handles presence abort, dismissal by Escape, back or an outside tap, and
  action or reaction results. Reactions stay optional on either.
- **ADDED**: The session is a focus-preserving dialog route, so system back
  dismisses the menu before a page `PopScope`. The example registers an
  overlay-priority `OnBackInvokedCallback`, so gesture Back is claimed before
  the IME.
- **ADDED**: `ChatMessageMenuItem` is a sealed list entry: an action, an
  explicit `divider()`, or `custom()`. Destructive coloring no longer inserts a
  separator.
- **ADDED**: Restyle the menu with `ChatMessageMenuThemeData` (or
  `ChatScrollThemeData.menu`). Swap rows or the floating column through
  `itemBuilder` / `reactionBuilder` / `menuBuilder` without forking the
  session, scrim, placement or back handling. The default chrome widgets are
  public for composition.
- **ADDED**: When `onSecondaryMessageTap` is set, the viewport claims
  right-click on the entire **slot**, markdown glyphs included, and per-body
  text yields so Flutter's text context menu doesn't open on top. When the
  callback is null, selectable markdown keeps Flutter's text menu.
- **CHANGED**: `ChatScrollView.onIdleMessageTap` and `onSecondaryMessageTap`
  receive a [ChatMessageMenuRequest] (ADR 016) with:
  - the id, slot and tap;
  - the **point state**, Inside the body or Outside it in the slot, measured
    against the host-reported message surface (bubble);
  - **membership**: idle, upon-selected (**over-selection**) or elsewhere;
  - `hasTextSelection`, true when the subject has a live non-collapsed range;
  - `overlapsTextSelection`, tested against the highlight rects at the tap
    rather than the whole subject, plus an optional plain-text snapshot;
  - `selectUpToIds` when the tap is elsewhere and under the selection cap;
  - an optional **inline hit** (link or code).

  Opening the menu doesn't clear membership or text selection. The example
  catalogs drop both Copy and Copy Selected Text when text is selected but the
  press isn't on the range. Upon-selected rows use bulk labels, and elsewhere
  rows can offer Select up to. Hosts can pass `excludeActionIds` to the example
  `MessageMenu` or catalog without forking the presenter.
- **FIXED**: Surface and body paint registration stores the mounted
  [RenderBox] and resolves `localToGlobal` at hit time.
  `reportMessageSurfaceBounds` and `reportBodyPaintBounds` now take
  `RenderBox?` instead of a cached global [Rect]. Cached rects went stale when
  the list scrolled without rebuilding, so secondary taps registered as
  Outside. On desktop that opened a Select-only menu, which was easy to mistake
  for "elsewhere".
- **EXAMPLE**: An idle message tap opens the package presenter with a sample
  action and reaction set. Presence follows the demo data source (loaded id).
  The example assigns `ChatPreImeBackBinding.native` at startup, and
  `MainActivity` intercepts Back before the IME while a claim is active, so the
  first back dismisses the menu and leaves the keyboard up. Dart overlay back
  still works when native is missing (desktop). The package has no `android/`
  directory.

### Message selection
- **ADDED**: Message span selection. Long-press a present message and keep
  dragging past slop to grow or shrink a contiguous run of present neighbors.
  Select vs unselect polarity locks at the start, from the origin's membership
  after that press's own toggle. Moving back toward the origin drops or
  restores only this gesture's changes; members selected before the gesture
  stay put. The origin stays selected during a select span. Lifting ends the
  span and leaves the set as it is. A vertical drag that didn't start from this
  long-press still scrolls, and a press that never passes slop stays a
  single-message select.

  The span hit is the laid-out message row under the pointer, clamped into the
  scroll band. Date separators, gaps, shimmer, chunk errors, overlays and
  selection-disallowed rows are not hits, so the far end freezes over them.
  Absent ids take no height and never join the chain. Holding in the edge band
  auto-scrolls, and auto-scroll is then the only origin writer (follow-tail and
  close-path animate yield to it). The delta is zero when content fits or a
  boundary pin is active.

  `ChatSelectionController.spanYield` claims a long-press at
  `(messageId, globalOffset)`. When it claims, no span starts and
  `addSpanYieldedListener` fires, so the host can start text selection
  programmatically. The pinned floating date header is not a hit; tap and
  long-press go through to the message underneath.
- **ADDED**: Optional `ChatSelectionController.selectionAllowed` (default
  `null`, meaning [ChatSelectionAllowed.full]). A non-selectable id is never a
  span hit, never joins the selected set, and is left out of the
  present-neighbor span. The chrome wrapper follows `showsChrome`: `none` skips
  it, and `gutterOnly` wraps without a check. Assigning the predicate, or
  calling `reapplySelectionAllowed`, refilters the selected set and notifies
  `addSelectionAllowedListener`. If the gesture origin becomes absent during a
  live span, the span ends. The selected set is kept and the origin isn't
  retargeted, so delete recovery can write the origin again.
- **ADDED**: Optional `ChatSelectionController.selectionCap` (default `null`,
  unlimited). A select span doesn't grow past the cap, and auto-scroll in the
  grow direction stops. Shrinking toward the origin and unselect spans still
  work. Hosts that want a limit, such as 100, set it themselves. `capHits`
  increments on a refused add, so chrome can shake and play an error haptic
  without the selected set changing.
- **CHANGED**: The viewport owns long-press and tap instead of per-row
  detectors. Rows keep tap and long-press chrome only while no span is live.
  Fling-cancel still suppresses the long-press that would start a span.
- **FIXED**: `ChatSelectionController.selectionAllowed` returns
  [ChatSelectionAllowed]: `full`, `gutterOnly`, `none`, or custom
  `selectable`∪`chrome` bits, with the check shown only when both are set.
  Loaded rows with `showsChrome` mount `SelectableMessage`. `none` skips the
  wrapper. `gutterOnly` shifts for mode without a check and can't join the set.
  Assigning the predicate, or calling `reapplySelectionAllowed`, drops selected
  ids that are no longer selectable, notifies `addSelectionAllowedListener`,
  and invalidates the selection-allowed skip cache. This replaces the former
  `selectionAllowed` bool API.
- **FIXED**: `SelectableMessage` chrome rebuilds on facade notifications, not
  only on mode and select animation ticks. Clearing a drag preview while mode
  is entering no longer leaves `ChatMessageChangeTransition` painted in
  `selectedColor` with empty membership.
- **FIXED**: `DefaultSelectionChrome` paints the selected-row tint outside the
  checkbox `ClipRect`. Clipping the tint cut its anti-aliased edges and left a
  1-device-pixel seam of chat background between adjacent selected rows.

### Sender runs and message layout
- **ADDED**: `MessageRunLayout` and the sender-run resolver. First/last-in-run
  flags come from live present neighbors and reach `ChatMessageBuilder` as a
  fifth parameter, so position-specific chrome takes part in the skip-rebuild
  cache.
- **ADDED**: `ChatSenderRunLayout` is an `abstract interface class` passed as
  `ChatScrollView.senderRunLayout`. The package default,
  `DefaultChatSenderRunLayout`, clusters by sender, an optional `groupBy`
  bucket, and an optional `|createdAt|` window of 5 minutes (`maxClusterGap`).
  Pass a `null` gap to turn off the time window, or replace the whole policy
  without forking the viewport.
- **CHANGED**: `MessageRunLayout` resolution used to be a static
  `ChatSenderRunLayout.resolve` and is now an instance policy on
  `ChatScrollView.senderRunLayout` (default
  `DefaultChatSenderRunLayout.instance`). Same-sender neighbors farther apart
  than `maxClusterGap` end a run (large corners, unclustered top inset).
- **ADDED**: `MessageRunLayout.extras`, an optional host chrome bag on the
  run-layout snapshot (`Object?`, default `null`). It counts in skip-rebuild
  value equality, so a custom `ChatSenderRunLayout` can change per-id chrome
  without changing first/last clustering. The package default and degenerate
  layouts leave `extras` null, and the engine never reads it. To use it, wrap
  `DefaultChatSenderRunLayout`, close over host state, set `extras`, and cast
  it in `messageBuilder`. To invalidate, pass a new unequal policy instance, or
  keep one `Listenable` / `ChangeNotifier` policy and notify
  (`RenderChatScrollView` listens). Don't use
  `ChatDataSource.notifyDataChanged` for chrome-only updates.
- **FIXED**: Deleting the first of two same-sender messages no longer leaves
  the survivor without avatar and author when the message instance is
  unchanged.
- **ADDED**: `ChatMessageBody`, a slotted in-bubble layout (`content` +
  `meta`) with last-line packing and shrink-wrap. Meta sits on the last text
  line when it fits and wraps to the next row when it doesn't. The body is a
  real child, with no internal `TextPainter` and no type-marker discovery.
  Reply and media stay outside; compose them above it in the host bubble.
- **ADDED**: `ChatMessageBody.header`, an optional in-bubble band above the
  content that counts toward shrink-wrap width. When the header is wider than
  the text, meta trails at the body end. The inline-vs-wrap decision still uses
  the padded max width, not the header width.
- **ADDED**: `ChatMessageChangeTransition`, the message edit morph. Layout
  jumps to the incoming settled size while the background bounds animate
  through paint deltas (`ChatMessageChangeParams`). Old and new text crossfade
  inside a clip of the painted bubble, and the "edited" meta enters on the same
  250 ms list-item cubic.
- **ADDED**: `ChatBubbleMetrics`, pure resolvers from `ChatMessageThemeData` +
  `MessageRunLayout` to clustered `BorderRadius` and content insets. Hosts
  resolve chrome here instead of walking neighbors in `messageBuilder`.
- **ADDED**: `ChatMessageThemeData.bubbleRadius`, `cornerNearCap`, and the
  derived `nearRadius` and media radii give clustered outer corners on mid-run
  messages.
- **EXAMPLE**: Demo bubbles use `ChatMessageBody` to pack text with time and
  status, and `ChatBubbleMetrics` for run-clustered radii. Meta stays
  intrinsic-width, with no `Align` that would defeat shrink-wrap. The incoming
  avatar, sender name and bubble tail stay on the **last** message of a
  same-sender run. `ChatMessageChangeTransition` replaces the demo's
  OverflowBox/ClipRect size lerp.

### Navigation, alignment and highlight
- **ADDED**: `alignment` on `jumpTo` / `animateTo`, a vertical alignment in
  `0..1`. `0` is the top (the default), and `0.5` centers in the scroll band
  above the bottom inset. Boundary pins clamp when there isn't enough content,
  and tail navigation stays bottom-pinned.
- **FIXED**: The alignment band runs from `topPadding` to the bottom inset.
  `0` is the band top below chrome and `1` is the band bottom above the
  composer. `alignment: 0` no longer parks the message under the app bar or
  selection bar.
- **ADDED**: Center Band leave and reopen. Hosts observe a deferred
  `ValueListenable<ChatCenterBand?>` on [ChatScrollController], which holds the
  Message under the fixed 50% paint-band ray and `offsetFromMessageTop`. They
  restore with `jumpToCenterBand(messageId, offsetFromMessageTop)`, one layout
  navigation instead of a host-composed `jumpTo` + `scrollBy`. The Anchor
  origin stays engine-only. The ray hit is geometric, so it handles a tall
  message hit mid-bubble and mixed row heights. Listener safety matches
  `visibleRange`. See ADR 009 and `CONTEXT.md` (_Center Band_,
  _ChatCenterBand_).
- **FIXED**: The mouse wheel cancelled a pending tail pin but not a pending
  Center Band or alignment settle, so layout kept re-seating the restore ray
  under early wheel input after `jumpToCenterBand`. The wheel now clears those
  pending writers the same way drag does.
- **ADDED**: A translucent tint over the target message fades to zero after a
  successful `animateTo` lands. Configure it with
  `ChatScrollView.highlightColor` and `ChatScrollView.highlightDuration`. The
  tint is on by default; pass `highlightDuration: Duration.zero` to turn it
  off globally.
- **ADDED**: Pass `highlight: false` to `animateTo` to scroll with animation
  but without the post-settle tint, for example when returning to the newest
  message. The default stays `true`.
- **ADDED**: `ChatScrollController.highlight(id)` requests a one-slot
  attention wash without moving the Anchor origin, for open-at-message.
  `jumpTo(..., highlight: true)` writes the origin and then requests the
  highlight, so the jump's hard clear can't drop the wash. The default
  `highlight: false` stays geometry-only, and unbound `animateTo` forwards the
  same flag. A deferred highlight waits until the Message is loaded **and**
  built, with no TTL and no pending-only ticker. An absent or errored message
  drops the controller slot. Clearing rules:
  - a new request replaces the old one;
  - default `jumpTo`, `jumpToCenterBand`, overlay, controller swap and dispose
    hard-clear;
  - drag and `scrollBy` fade an armed wash and hard-clear a pending one;
  - detaching and remounting with the same controller keeps the request;
  - stitch-owned jumps still don't steal an in-flight navigate-select.

  `jumpToCenterBand` has no highlight flag (ADR 009). See
  `docs/architecture/11-animation-integration.md` and `CONTEXT.md`
  (_Message highlight_, _Deferred highlight_).
- **CHANGED**: Navigate-select highlight. With `highlight: true` (the default),
  a full-width underlay arms at flight start, holds through settle plus
  `ChatScrollThemeData.highlightDuration` (1 s by default), then fades over
  about 300 ms. It shares the controller attention slot with `highlight()` and
  `jumpTo(highlight: true)`. Drag and `scrollBy` fade an armed wash and
  hard-clear a pending one; default `jumpTo`, overlay, swap and dispose
  hard-clear. Stitch-owned teleports no longer wipe the tint mid-flight. The
  bubble's selected fill stays host-owned.
- **FIXED**: Jumping to an unloaded chunk no longer flashes the highlight tint
  on a skeleton row. The tint arms only after the message is in the data source
  and its row is built.
- **FIXED**: `_onJump` clears any active post-`animateTo` highlight, so a
  programmatic `jumpTo` doesn't leave a ticker tinting a target that's no
  longer visible.
- **TESTS**: `test/widgets/chat_navigation_alignment_test.dart` covers
  alignment centering, bottom inset, oldest clamp, tail override and
  `animateTo` settle.

### Animated navigation
- **CHANGED**: Close-path and stitch share a travel-scaled duration,
  `((travel / viewportHeight) + 1) * 200` ms clamped to 300–1300, with
  `Curves.easeOutQuint`. Caller `duration` and `curve` stay API-compatible.
  `duration ≤ 0` is still an instant `jumpTo`. Otherwise the path timing
  ignores short caller durations, so tall on-screen hops and matching stitches
  take the same time. Defaults are `300ms` / `easeOutQuint`.
- **ADDED**: `AnimateToBusyPolicy` / `AnimateToDisposition` control re-entry
  while an animate is in flight (`ignore` by default, or `replace`).
  `animateTo` returns a disposition, so a host such as search next/prev can
  advance its selection only when the call was accepted or coalesced, not when
  it was ignored.
- **ADDED**: Stitch settle commits at the current progress. On normal
  completion and on user cancel, dual-translate paint offsets bake into layout
  offsets through `StitchCancelSnapshot` (`stitch.commit`). Outgoing rows no
  longer snap back for one frame when paint stops applying stitch dy.
- **FIXED**: `animateTo` with an `alignment` other than `0`, for example to
  center a search result, no longer micro-jumps mid-animation. Close-path
  animation now owns offset interpolation for the whole duration. The
  layout-time alignment snap waits until settle, and until the real message is
  built if the target row is still loading. The animator rebases its aligned
  end offset when layout geometry changes mid-flight (bottom inset, message
  height, date-header relayout), so the viewport no longer jumps after the
  animation ends. Settle runs after the final tick reposition instead of
  fighting a stale end offset.
- **FIXED**: While a close-path animation is in flight, layout no longer
  renormalizes the anchor away from the target or garbage-collects the animate
  and navigation-alignment rows. This fixes drift, a wrong landing position,
  and the target row vanishing when skeleton placeholders are visible at the
  fetch boundary.
- **FIXED**: Landing on a message taller than the build zone no longer drops
  the adjacent neighbor from the built set, so the reverse `animateTo` stays on
  close-path instead of stitching as "not built".
- **FIXED**: The far path no longer relayouts every ticker frame because of
  range-coverage checks against the intentionally short stitch strip.
- **FIXED**: The layout freeze applies only after `stitchMeasured`, so the
  post-jump measure pass can still run `pinNewest` and a tall scroll-to-bottom
  starts from the message bottom. Freezing earlier pinned from the row top and
  caused a hitch mid-flight.
- **FIXED**: While jumped, fan-out skips outgoing capture ids
  (`_skipStitchOutgoingReposition`), so paint dual-translate doesn't stack on a
  layout walk that already moved those rows.
- **FIXED**: A tall scroll-to-bottom no longer stalls while the keyboard
  animates. Bottom-pad compensate shifts close-path start and end together
  (`shiftClosePathByInset`) by the same delta as the anchor, so
  `rebaseClosePathEnd` doesn't restart the travel clock on every inset frame.
  During close-path, compensate runs as soon as the pad changes, ahead of the
  next tick.
- **FIXED**: Cancelling an in-flight far-path stitch from
  `RenderChatScrollView.detach` no longer calls `markNeedsLayout` from
  `_onStitchCancelled` / `_onStitchComplete`. This happened on a route pop or
  Overlay rebuild while scroll-to-bottom or any other stitch was running, and
  it asserted under a host `_RenderLayoutBuilder.performLayout`
  ("RenderObject was mutated when none of its ancestors is actively performing
  layout"). Detach still clears stitch capture and navigation pins, without
  baking dual-translate into a tree that is leaving.

### Tail and follow-tail
- **ADDED**: Follow-tail auto-scroll and the `ChatScrollController.isAtTail`
  listenable. When the viewport is pinned to the newest message and a new one
  arrives, it scrolls so the new message stays at the bottom edge. When the
  user has scrolled away to read history, the anchor is left alone.
- **FIXED**: Opening at or jumping to the newest message no longer lands one
  message short of the tail. Tail-targeted `jumpTo` / `animateTo` force a
  one-shot bottom repin on the first layout, even when the viewport wasn't at
  the tail before. They keep repinning until the newest message is loaded and
  settled, including after a lazy backend fetch and composer inset changes.
- **FIXED**: Jump targets past `newestKnownId`, such as a message count passed
  instead of the last id, are clamped to the known tail, so no shimmer
  placeholder row appears below the real newest message. A `jumpTo(newest)`
  issued before mount is seeded on viewport attach, so the first layout
  matches a mounted tail jump.
- **FIXED**: Close-path scroll to the known conversation end animates to
  tail-pin geometry (message bottom on the bottom inset), instead of to the
  band top followed by a layout snap.
- **FIXED**: Scrolling up through history right after the viewport mounts no
  longer snaps back to the newest message. A user drag cancels the deferred
  tail settle from open-at-newest, and the boundary pin stays off while
  off-tail until an explicit jump to the newest message.
- **FIXED**: Scrolling off the newest message no longer yanks the viewport back
  while a pending tail pin is active. Repinning continues only for a tall or
  lazy tail settle, not after the user has left the tail.
- **FIXED**: Unlike drag, the mouse wheel didn't call `_cancelPendingTailPin`,
  so a pending tail pin or lazy load after jump-to-newest pulled wheel deltas
  back to the bottom edge. The wheel now preempts the pending pin like drag.
- **FIXED**: `_publishIsAtTail` skips snapshot writes while the viewport is in
  overlay mode, so follow-tail survives an overlay-to-normal transition.
- **TESTS**: `test/widgets/chat_jump_to_tail_test.dart` covers tail pin on
  open, jump and animate to newest, clamp past the tail, overscroll at the
  tail, lazy-fetch repin, scroll-away without snap-back, and a tall newest
  message with `bottomPadding`.

### Overscroll and boundaries
- **ADDED**: Paint-time edge stretch overscroll. A clamped-layout stretch
  (`ChatStretchOverscroll`) replaces the layout rubber band and bounceback
  below. Unconsumed dy at a reached oldest or newest pin paints a scale from
  the edge, on **messages only**; the floating date header and scrollbar stay
  fixed to the viewport. It handles drag pull, fling into the edge
  (`absorbImpact`), reverse fling into content, and a soft spring return. Short
  content still stretches (`OVER_SCROLL_ALWAYS`). Wheel, keyboard and
  `scrollBy` stay hard-clamped. See `docs/architecture/05-tier1-scroll.md` and
  `06-boundaries.md`.
- **ADDED**: Short-content no-scroll mode. When all loaded messages fit in the
  viewport, drag, fling and bounceback are suppressed, the two boundary pins no
  longer fight, and the scrollbar is hidden, as in a non-scrollable list.
- **ADDED**: Rubber-band overscroll at conversation boundaries, later replaced
  by the paint stretch above. Pulling past the oldest or newest message applied
  damping, and on release a short spring pulled the anchor back. Mouse wheel,
  keyboard, fling and `animateTo` kept the hard clamp. Tests that asserted a
  hard clamp on direct drag saw a ~200 ms bounceback instead and needed
  `pumpAndSettle()`.
- **FIXED**: While edge stretch kept the ticker alive, a tick-path
  `pinNewest` against the live pad ran before layout compensated. On keyboard
  dismiss that shifted the newest message twice, leaving it under the
  composer. A dirty pad now skips the tick pin, and stretch clears on a pad
  change.
- **FIXED**: `_layoutOverlayMode` resets `_dragInProgress` and clears any
  bounceback state, so `_clampBoundaries` is no longer silently suspended after
  an overlay transition.
- **FIXED**: `_onScrollBy` cancels any in-flight bounceback, so a programmatic
  scroll wins over the passive spring back.
- **FIXED**: `_signedOverscroll` returns the larger violation when both
  boundaries are violated at once (a short conversation pulled past both
  edges), so the bounceback pulls toward the dominant side.
- **PERFORMANCE**: `_applyOverscrollResistance` returns early when neither
  boundary is reached, which skips the per-drag-tick `_signedOverscroll` walk
  for the common mid-conversation drag.

### Insets
- **FIXED**: When the keyboard or composer inset grows or shrinks while
  scrolled in history, visible content shifts by the inset delta (anchor
  compensation) instead of only repinning the tail. Opening the keyboard
  mid-history no longer yanks the viewport as if the user were at the newest
  message.
- **FIXED**: A `bottomPadding` listenable swap repins the newest message at the
  new inset even when a concurrent `dataSource` update cleared
  `_wasAtTailLastLayout` in the same `updateRenderObject` cascade.

### Data loading and absent ids
- **ADDED**: Chunk prefetch during scroll. While the user flings or drags,
  `ChatChunkFetchScheduler` starts network fetches without waiting for the
  scroll to settle. It requests one leading chunk page in the direction of
  scroll velocity, with an optional one-chunk look-ahead past the laid-out
  band. It passes `allowWiden: false`, so a growing layout span can't cancel
  and restart a page in flight. After settle, the poll still requests the full
  laid-out band, which covers holes and any missed chunks. The
  destination-window load-gate and hole-only interval gating are unchanged.
  See `docs/architecture/04-layout-pipeline.md` §13.
- **ADDED**: `ChatDataSource.invalidate()` marks all loaded chunks stale so the
  viewport refetches on the next pass. It is lazy: in-range chunks get a fresh
  fetch from the existing poll, and off-range chunks stay dirty until visited.
  Use it after an SSE or WebSocket reconnect, on `AppLifecycleState.resumed`,
  or for pull-to-refresh.
- **ADDED**: `ChatScrollController.oldestKnownId` / `newestKnownId`, a
  read-only passthrough of the wired source's boundary ids, updated on attach,
  on boundary listener callbacks, and on each layout publish.
- **ADDED**: `ChatMessageStatus.absent`. `statusOf(id)` returns this flag when
  a message id is confirmed permanently absent within the conversation's known
  bounds.
- **CHANGED**: Confirmed-absent message ids never reach `messageBuilder`; they
  are excluded before `buildChild` and selection chrome. Deleting the layout
  anchor reassigns it to a present neighbor instead of leaving a shimmer or an
  empty selectable row. Integrators must not rely on returning zero-size
  widgets for absent status; returning `SizedBox.shrink()` is no longer
  needed.
- **ADDED**: Deleting a tall anchor message while scrolled into its interior no
  longer jumps the viewport. The reading position near the composer holds
  within 8 logical pixels.
- **CHANGED**: Chunk LRU eviction runs in two passes. At the `maxChunks`
  budget, off-layout chunks go first, so a `jumpTo` can admit the destination
  range. Under budget, off-screen chunks are kept, so `jumpTo` and scrolling
  back can reuse cached data without a refetch.
- **CHANGED**: Lazy-pagination fan-out no longer clamps upward layout to
  `oldestKnownId` while `reachedOldest` is false. `oldestKnownId` is the oldest
  _loaded_ page, not the conversation floor.
- **CHANGED**: The fetch poll no longer treats errored chunks as pending layout
  work. `ChatDataSource` backoff and `retryChunk` own retries instead.
- **FIXED**: When a batch of messages is deleted, ids in the deleted range are
  confirmed permanently absent after the first successful fetch. Layout skips
  absent ids entirely, so no shimmer or placeholder row appears for them.
  Absent slots contribute zero height, which keeps the scrollbar position
  proportional to real content across large deletion gaps.
- **FIXED**: Fan-out skips runs of absent ids in O(chunk) time instead of
  visiting every id, and skips fully-absent 64-slot chunks in O(1). A
  conversation with one real message at id 1 and one at id 10,001 renders
  exactly two rows with no stall.
- **FIXED**: The per-frame scroll reposition (`_repositionMessagesOnly`) used
  to stop at the first absent id. Absent ids are never in the render children
  map, so the `null` check ended the walk and left real messages past the gap
  with stale y-offsets. Messages now snap back into place every frame across
  any absent zone.
- **FIXED**: The post-fetch absent-marking pass used to skip null slots outside
  the initial `[oldestKnownId, newestKnownId]` range. Fetches triggered by
  paging older messages now mark absent any slot the server didn't return,
  wherever the slot falls relative to the initial boundaries.
- **FIXED**: `upsertMessage` and `upsertMessages` call a new
  `ChatScrollChunk.clearAbsentSlot`, so a server-pushed message at a previously
  deleted slot clears the absent flag and appears on the next frame without a
  chunk invalidation.
- **FIXED**: `invalidate()` clears the absent bitmask on every chunk, so the
  next fetch can re-confirm or restore each slot without a stale absent flag
  blocking it.
- **FIXED**: `invalidate()` no longer fires two `notifyDataChanged` events on a
  source with running fetches. The cancel-fetch and dirty-marking passes are
  coalesced.
- **FIXED**: The absent-skip helpers (`_nextNonAbsentIdDown` /
  `_nextNonAbsentIdUp`) return one past the boundary when every id in the range
  is absent, so fan-out always terminates.
- **FIXED**: The snap that brings the anchor back into view after a large
  absent collapse now fires only after scroll velocity reaches zero. It no
  longer fights fling physics, and the viewport doesn't stay blank after the
  scroll settles.
- **FIXED**: Each chunk stores confirmed-absent slots as per-slot flags
  (`0`/`1`) plus an absent-slot count, instead of a packed 64-bit integer mask.
  Slot 63, the O(1) fully-absent fan-out skip, and the invalidate/upsert clear
  paths now work on every platform, including dart2js/web.
- **FIXED**: `seedBoundaries` accepts explicit `null` ids, so removing the
  final message clears `oldestKnownId` / `newestKnownId` and the empty-chat
  overlay can appear.
- **FIXED**: After connect seeds only `newestKnownId` (lazy oldest),
  `insertMessage` / `insertMessages` no longer set `oldestKnownId = insertId`
  when the new id is at or past the tip. That broke the `oldest ≤ newest`
  assert on tail send. An insert now seeds the oldest id only when the id is
  strictly older than the known newest, or when it shrinks an existing oldest.
- **FIXED**: Scrolling up before the oldest page loads no longer leaves blank
  space. Layout fan-out and range-coverage checks use a floor of `0` until
  `reachedOldest` is true.
- **FIXED**: At `maxChunks`, `jumpTo` evicts stale chunks outside the new
  layout range before the destination chunk is fetched. Stale render children
  are dropped at the start of the jump layout, so renormalize and clamp don't
  fan across the old id span.
- **FIXED**: A `chunkErrorBuilder` swap always schedules a relayout, not only
  when chunk-error tiles are already mounted, so turning the builder on
  mid-flight replaces per-id shimmers with chunk tiles.
- **TESTS**: `chat_widgets_test`: **a failed fetch flips chunks to error and
  retries** is temporarily skipped (`skip: true`). The poll/backoff
  interaction still hangs under test; the other widget tests pass.
- **TESTS**: `test/widgets/chat_lazy_pagination_test.dart` covers
  partial-oldest-boundary pagination.
- **DOCS**: An architecture decision record for the position model documents
  the per-chat sequential id guarantee, the full-chunk `fetchRange` invariant,
  and why the fetch API is not cursor-based.

### Visible range, scrollbar and RTL
- **ADDED**: `ChatVisibleRange` boundary fractions, `firstVisibleFraction` and
  `lastVisibleFraction` (now `firstRow` / `lastRow.visibleFraction`, see
  Breaking changes): the share of each boundary message's exposable height
  inside the scrollable paint band. The denominator
  is `min(messageHeight, bandHeight)`, so a tall message reports `1.0` when it
  fills the band. They are published on every layout and scroll update,
  including when the ids don't change.
- **ADDED**: Chat scrollbar thumb and track colors come from
  `ChatScrollbarThemeData` on `ThemeData.extensions` or a nested `Theme`
  widget. Thumb position and drag-to-jump behavior are unchanged.
- **CHANGED**: Thumb position is height-weighted: the pixel offset at the top
  scroll-band edge over `(estimatedExtent − viewportBandHeight)`, using the
  average built row height to extrapolate unloaded ids. Thumb size scales with
  `viewportBandHeight / estimatedExtent`, as native scrollbars do. It clamps
  hard at the tail (`1.0`) and the oldest head (`0.0`). This replaces the
  id-linear band-edge mapping, which weighted every message id equally
  regardless of row height, so the thumb stuck or jumped at the tail when
  message sizes varied. `ChatScrollScrollbar` logs still include the legacy
  anchor and id-linear values for comparison.
- **FIXED**: Track, thumb travel, hit strip and drag progress mapping respect
  `ChatScrollView` `topPadding` and `bottomPadding`, the same scroll band used
  for message alignment. Thumb id mapping (Variant A) is unchanged.
- **ADDED**: `ChatScrollView` follows the ambient `Directionality` and accepts
  an explicit `textDirection` override. The scrollbar mirrors to the leading
  edge. With an override set, a `Directionality` widget wraps the message
  subtree, so `messageBuilder` reads the same direction the chrome uses.
- **CHANGED**: Ambient `Directionality.rtl` moves the scrollbar to the left
  edge. RTL hosts used to get it on the right. Force LTR with
  `ChatScrollView.textDirection: TextDirection.ltr` if needed.

### Input and keyboard shortcuts
- **ADDED**: `ChatKeyboardShortcuts`, a wrapper widget for desktop keyboard
  navigation (PageUp/Down, Home/End, ArrowUp/Down). It defaults to
  `autofocus: false`, so a sibling composer `TextField` keeps focus. Set
  `ChatKeyboardShortcuts.autofocus` to `true` if the wrapper should claim
  focus on mount.
- **ADDED**: `ChatScrollController.scrollBy(double pixels)`, a programmatic
  scroll API with `addScrollByListener` callbacks and a new
  `ChatProgrammaticScroll` typed event.
- **FIXED**: Tapping or pressing the viewport during a fling stops inertial
  scroll at once. A tap or long-press during a fling cancels the scroll without
  toggling or entering selection. Selection gestures on a still list are
  unchanged.
- **FIXED**: A controller swap during a drag re-creates the gesture recognizer
  and clears `_dragInProgress` instead of leaking drag state into the new
  controller.
- **PERFORMANCE**: `ChatKeyboardShortcuts` hoists its `Shortcuts` / `Actions`
  maps out of the per-rebuild `LayoutBuilder`, so a keyboard show or hide no
  longer reallocates the six action callbacks.

### Keyboard panel and panel catalog
- **ADDED**: `KeyboardPanelController` (chat_chrome), the host-owned source of
  truth for the keyboard-replacement panel. It provides typed listeners for
  open, search and tab; `open` / `close` / `openSearch` / `closeSearch` /
  `selectTab` / `handleBack`; inset claim and release through
  [ChatBottomInsetController]; and projection into [KeyboardPanel] motion
  without a GlobalKey on the panel State. See ADR 007 and
  `docs/panel-catalog/CONTEXT.md` (_KeyboardPanel_, _KeyboardPanelController_).
- **ADDED**: Panel Catalog Viewport. Keyboard-panel emoji, stickers and GIFs
  get an extent-scroll paint-leaf engine, instead of a permanent
  `SuperSliverList` body or a fork of Chat Scroll's message-id/anchor model.
  New repo-root packages:
  - **`packages/catalog_assets`** is a process-wide catalog asset cache
    (`CatalogAssetCache` / `MemoryCatalogAssetCache` /
    `FakeCatalogAssetCache`). It tracks key plus cache type and size class,
    readiness (`loading` / `ready` / `failed`), and attach/refcount retention;
    fetch and decode stay outside. Settled ready or failed entries survive the
    last detach, so a pager can leave and return. Loading-only orphans are
    dropped.
  - **`packages/panel_catalog`** has `PanelCatalogViewport` and the
    package-private `RenderPanelCatalog`. It provides absolute extent scroll,
    recycled paint leaves, section headers in the extent, and ballistic fling
    that suppresses the tap or long-press used to cancel it. Hit-testing is
    viewport-owned (`onLeafTap`, long-press start/move/end, optional
    `leafLongPressEligible`), presses get a scale and list-selector highlight,
    and theming goes through `PanelCatalogTheme` / `PanelCatalogThemeData`.
    `PanelCatalogController.jumpToSection` takes a near path (≤ 9 flat rows,
    `kFarPathDistanceGateFactor`) or a far path through `CatalogFarStitch`
    (capture, teleport, dual-translate; not a bare `jumpTo`). KeyboardPanel
    chrome stays in `chat_chrome`. Data-source notifications mirror chat
    (`addDataListener` / `notifyDataChanged`). See ADR 006 and
    `docs/panel-catalog/CONTEXT.md`.
  - The example KeyboardPanel hosts the viewport. Sticky search and the bottom
    bar follow catalog scroll events, and reselecting a type tab lands through
    `jumpToSection`.
  - A correctness suite and A/B benchmarks against SuperSliverList and
    SliverGrid live in `packages/panel_catalog/test/benchmark/`.
- **CHANGED**: A cold open of `KeyboardPanel` no longer mounts the whole emoji
  page in one frame. On the test phone that single frame took 8.6 to
  11.9 ms of build time against an 8.33 ms budget at 120 Hz (and about 8.7 ms
  on a warm reopen). The page now mounts the grid, then the search field, then
  the category strip, one frame each, inside the existing
  `KeyboardPanelMotion.startDelay` while the panel is still at zero height, so
  the slide starts with the full page and nothing pops in. The measured
  mount frames are 3.5 to 4.7 ms. A panel that replaces the keyboard is on
  screen at once and still mounts everything in one frame. `EmojiPage` gains
  `deferChrome` (default `false`, so a page embedded on its own is unchanged);
  code that finds `EmojiSearchField` or `EmojiCategoryStripOverlay` in the
  first frame after a cold open now finds them two frames later.
- **REMOVED**: The legacy `chat_chrome_emoji_*` recents migration and dual-read
  in emoji_data. Only `emoji_data_use_history` is persisted.
- **FIXED**: Sticky emoji search keeps focus and the cursor when keyword
  results flip between empty and non-empty. The empty-results overlay keeps a
  stable [Stack] slot ahead of the search field, so a null-aware insert or
  remove can't remount [EmojiSearchField].
- **FIXED**: Cold-start `rasterizeGlyphsForWarmup` yield timers are cancelled
  on detach and dispose (`cancelWarmup` + `shouldContinue: () => attached`), so
  widget-test teardown no longer finds a pending `Timer`.

### Internal refactors
No public API change in this group.

- **CHANGED**: Floating day-header state, the top-day scan, inline divider fade
  math and layout rebuild decisions moved to `ChatFloatingHeaderController` in
  `lib/src/chat_scroll/chat_floating_header_controller.dart`.
  `RenderChatScrollView` delegates to it and keeps `RenderBox` ownership and
  `buildFloatingHeader` inflation.
- **CHANGED**: `animateTo` close-path scroll, far-path crossfade and the
  post-settle highlight tint moved to `lib/src/chat_scroll/chat_animator.dart`.
  `ChatAnimator` implements `ChatScrollAnimator`, and `fadeLayer` stays on the
  render object. Debug asserts and doc comments spell out the
  `ChatChildManager` / `invokeLayoutCallback` contract on `ChatScrollElement`.
- **CHANGED**: The range-fetch state machine (token cancellation,
  exponential-backoff retry, `fetchingChunks` tracking) moved to
  `ChatRangeFetch` in `lib/src/chat_scroll/chat_range_fetch.dart`. `ChatDataSource` delegates
  `requestChunks`, `cancelFetch`, `retryChunk` and the fetch half of
  `invalidate` to it. Behavior is unchanged; the split makes the state machine
  unit-testable.

### Repository
- **CHANGED**: Shared libraries live under repo-root `packages/`:
  `catalog_assets`, `panel_catalog`, `emoji_data` and `chat_chrome`. The
  example app resolves chrome and data through path deps, and
  `keyboard_insets*` stay under `example/packages`. `chat_scroll_view` remains
  at the repo root. See `CONTEXT-MAP.md` and ADR 006.
- **DOCS**: The scroll runtime constitution lives under `docs/architecture/` as
  an OKF concept set, from the coordinate model through known limitations.
  `docs/chat_viewport_architecture.md` now points there.
- **TESTS**: Golden baselines for the demo widgets (bubbles, shimmer,
  chunk-error tile, empty state, initial skeleton, date separator). Linux only;
  see `test/golden/demo_widgets_golden_test.dart`.

### Example app
- **EXAMPLE**: The demo chat resumes at the stored last-read position instead
  of always jumping to the newest message. A first visit still opens at the
  tail. The read position is stored in memory when the user reaches the
  conversation tail, including through the new-messages pill. Off-tail open
  uses `kDemoLastReadOpenAlignment` (`0.5`).
- **EXAMPLE**: `DemoLastReadStore` and `resolveOpenAnchor`, demo-only helpers
  for per-conversation last-read persistence and open-anchor resolution. A
  stale id resolves to the previous surviving message, and an out-of-range id
  clamps to the oldest or newest.
- **EXAMPLE**: `NewMessagesPill.lastSeenNewestId`, a `ValueNotifier` baseline
  for the unread counter. It advances while scrolling toward newer messages and
  at the tail, and replaces `initialLastSeenNewestId`.
- **EXAMPLE**: `NewMessagesPill` advances the read baseline during scroll only
  when `lastVisibleFraction` crosses `visibilityThreshold` (default `0.5`) on a
  rising edge, so a one-pixel sliver no longer marks a message as read.
- **EXAMPLE**: The new-messages pill uses `animateTo(..., highlight: false)`,
  so the tail bubble isn't highlighted after a tap.
- **EXAMPLE**: System back or pop while in message selection mode clears the
  selection instead of leaving the screen.
- **EXAMPLE**: Entering selection drives `ChatScrollView.topPadding` from the
  `SelectionAppBar` slide animation, so the floating day header moves with the
  overlay instead of sitting behind it.
- **EXAMPLE**: `ChatComposer` takes optional `bottomInset` and
  `onSizeChanged`. Keyboard height is applied outside the composer's measure
  tree, so layout reports content height only.
- **FIXED**: Opening with only a few unread messages and large bubbles no
  longer flashes the new-messages pill away or zeroes the unread count when
  `isAtTail` flickers for a frame during layout settling. The pill applies
  stable at-tail hysteresis before dismissing or advancing the read baseline,
  and demo last-read persistence follows baseline changes instead of raw tail
  edges.
- **FIXED**: Tapping jump-to-newest no longer flashes "0 new messages" during
  the pill's fade-out. The last non-zero count stays until the opacity reaches
  zero.
- **FIXED**: The scroll-to-bottom badge keeps the unread count through the
  FAB's hide fade after tap-to-newest. The baseline may drop to zero
  mid-flight, but the badge doesn't clear before the opacity reaches 0.
- **FIXED**: A drag that aborts `animateTo(newest)` no longer latches
  stable-at-tail on the scroll-to-bottom FAB. Settle writes the read baseline
  only when layout confirms `isAtTail`.
- **FIXED**: `resolveOpenAnchor` trusts a stored id within known bounds even
  when the message isn't cached yet (metadata-only connect). The backward walk
  applies only to confirmed deletions. The backend `connect()` now seeds
  `oldestKnownId`, so an off-tail open doesn't fall back to id `0`.
- **FIXED**: `WidgetChatScreen` jumps to `newestKnownId` on connect instead of
  deriving the anchor from `totalMessages`.
- **FIXED**: `CommentsDataSource` and `GeneratedChatDataSource` skip ids marked
  removed in memory when they assemble `fetchRange` results.
- **TESTS**: `test/widgets/chat_open_at_last_read_test.dart` covers off-tail
  open, unread count, pill jump-to-newest (no zero flash), tail persistence,
  live arrivals and stale last-read recovery.
- **TESTS**: `test/widgets/chat_new_messages_pill_test.dart` covers progressive
  unread count on scroll, arrival into an empty source, and at-tail baseline
  updates.

### Demo backend
- **EXAMPLE**: A `supabase/` stack you can copy into a project replaces the
  Dart Shelf `backend/`. It has a Postgres schema aligned to `chat_protocol`,
  Edge Functions (`load_chats`, `load_chat`, `load_messages`, `send_message`,
  `get_read_state`, `update_read_state`), Realtime on `messages` (≥10k
  messages, id remap +1), and server-backed last-read through
  `chat_read_state` (seeded at message id **9951**). `BackendChatDataSource`
  calls the Edge Functions with lazy boundary discovery, without
  `GET /api/conversation` or `totalMessages`. Run `./scripts/dev.sh`, then
  `flutter run --dart-define-from-file=config/development.supabase.json`.
- **EXAMPLE**: `ChatComposer` is wired to `BackendChatDataSource.sendMessage`.
  The tail follows on send through the existing `notifyDataChanged`. A failure
  shows a SnackBar and keeps the composer text. Connect seeds `newestKnownId`
  from `load_chat`'s `ChatEntry.last_message.id`, not from `load_messages` or a
  total count.
- **EXAMPLE**: `ChatKeyboardShortcuts.preserveExternalFocus` keeps the soft
  keyboard up during viewport scroll and tap while composing. The demo screen
  enables it on `WidgetChatScreen`.
- **EXAMPLE**: A `chat_last_message` Postgres table plus an `AFTER INSERT`
  trigger on `messages` maintains `LastMessagePreview`. A backfill runs after
  the bulk demo seed. `load_chat` / `load_chats` read the denormalized row
  instead of scanning the tail.
- **DOCS**: Migrations carry three-layer SQL docs (`--` above tables and
  columns, plus `COMMENT ON`). `supabase/functions/_shared/` and the handler
  modules carry JSDoc with inline enum and error-slug tables.
- **EXAMPLE**: `protocol_enums.ts` holds canonical ChatKind, MessageKind,
  MessageFlags, UserFlags, Permission and RichStyle tables with hex values,
  reserved bit ranges, parse helpers and documented side effects (for example
  the DELETED tombstone).
- **REMOVED**: The `health` Edge Function, replaced by the protocol-shaped
  `load_chats` / `load_chat`.
- **REMOVED**: The Dart `backend/` package, replaced by the Supabase stack.
  It was a Dart HTTP server with SQLite storage, paginated
  `GET /api/messages`, conversation metadata, a seed script and tests.
- **EXAMPLE**: `BackendChatDataSource`, an HTTP-backed `ChatDataSource` for the
  demo backend. It loads conversation metadata on `connect()`, applies
  `rangeMeta` boundary updates from each fetch, and throws
  `BackendConnectionException` with a hint on what to check when the server is
  unreachable. `WidgetChatScreen` loads through
  `BackendChatDataSource.connect()`, and `DemoBackendError`
  shows connection failures with a retry button.
- **EXAMPLE**: `UserChatMessage.fromJson` decodes backend message payloads.
- **EXAMPLE**: `DemoConfig.backendUrl`, resolved from
  `--dart-define-from-file` (`config/development.json`,
  `config/development.android.json`, or the generated
  `config/development.android.device.json`).
- **EXAMPLE**: `scripts/dev.sh` seeds the database, starts the backend, and
  writes `config/development.android.device.json` with the host machine's LAN
  IP for physical-device debugging.
- **EXAMPLE**: VS Code launch configs for desktop, the Android emulator
  (`10.0.2.2`) and a USB Android device (Mac LAN IP).
- **FIXED**: `UserChatMessage.fromJson` no longer calls `DateTime.parse('')`
  when `updatedAt` is missing. The resulting `FormatException` marked every
  fetched chunk as errored and showed `DemoChunkErrorTile` for every message.
- **FIXED**: Debug and profile Android manifests allow cleartext HTTP for USB
  devices, and `dev.sh` writes the Mac LAN IP config automatically
  (gitignored).
- **TESTS**: `test/backend_chat_data_source_test.dart` covers backend parsing.
