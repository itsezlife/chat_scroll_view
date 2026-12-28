# ADR 055: The chat list engine

The chat list is worked with the way the chat is: a **data source** that
owns the chats, their order and the fetch contract, a **controller** with
typed listeners that owns what the host drives (the folder shown, opening,
selection, scrolling), and a widget-free **row model** that decides what a
row shows. They live in the root package (`chat_scroll_view`,
`lib/src/chat_list/`), beside `ChatDataSource` and `ChatScrollController`.
`chat_ui` keeps only the skin: the list view, the cells, the preview line
in words, the presets and tokens. A message's preview is a structured
value (`MessagePreview`, `content_model`), put in words by the skin.

**Status**: Proposed (2026-12-09, chat list engine)  
**Date**: 2026-12-09  
**Amended by**: [ADR 059](059-chat-list-next.md) (the scope a list
shows)  
**Amends**: [ADR 053](053-account-sync.md) ("The chat list (S5, S7)": the
`control`-based `ChatListController` in `chat_ui` is gone; `ChatTopMessage.preview`
is a `MessagePreview`, not a line of text)  
**Relates to**: [ADR 020](020-package-topology.md) (no new edge: the root
package already depends on `content_model`; `chat_ui` on the root package),
[ADR 002](002-position-model.md) (the chat's data source and controller,
whose shape this follows), [ADR 031](031-localization-accessibility-and-input.md)
(the preview's words are chrome strings)

Notes: the reference survey of the dialog list (preview text per content
kind, prefix rules, drafts, order, every micro behaviour with file:line) is
`.scratch/sync/chat-list-micro.md`; the cell's metrics and motion are
`.scratch/sync/s7-dialog-cell.md`.

## Context

S7 put a `ChatListController` in `chat_ui`: a `control` `StateController`
whose state projected one folder of the headless `ChatList` with a paging
phase. It worked, but it was a different shape from everything else the
chat viewport does: an opaque state stream instead of typed intents, the
open guard in the view, no selection, no scroll position the host could
read or restore, and the list's behaviour (which chat opens, which is
selected, whether the list moves) reachable only through the skin. A host
that wanted its own list had nothing to build on.

The row's preview was a `String` made by each source's adapter: the first
line of the body's plain text. Every source wrote it differently (the demo
log `'Media'`, the backend the first line, the shipped history a made-up
line with no sender), so the device showed raw markdown for a sticker
(`![name](document:…)`), a colon with no name before a group's message, and
words that could not be translated after they were stored.

## Decision

### Layers

```
content_model   ChatList (the sync engine's consumer, the list's writer)   MessagePreview
                     │ followed by                                             │ carried by ChatTopMessage
root package    ChatListDataSource ── SyncChatListDataSource                 │
                ChatListController (typed listeners)                         │
                ChatListRow (widget-free row rules)  ◄─────────────────────────┘
                ChatListMotion, ChatListOpenGuard
chat_ui         ChatListView (the skin over both), ChatListRowCell / ChatListCell,
                ChatListPreviewLine (the preview in words), ChatListPreviewText (drawn)
host            the opener, the delivery marks, the commands (pin, mute, …)
```

The sync engine stays the only writer: `ChatList` (`content_model`) patches
the summaries per update and pages the server; `SyncChatListDataSource`
follows it. The data source never writes the account; a host's commands
(pin, mute, mark read, archive, delete) go to the host's backend, whose log
comes back through the engine.

### `ChatListDataSource` (root)

The chats in `ChatSummary.order` (pinned by rank, then the newest of the top
message's and the draft's date, then the chat id: no ties), the folder views
(`chatsIn`), `chatOf`, `loaded`, `hasMore`, and `paging` (sealed:
`idle`, `loading`, `failed(error)`). Fetch contract: `readCached()` and
`readPage()` (answers whether the server may have more); a subclass told of
changes by someone else calls `putChats`. `load()` is once-only; `loadMore()`
is dropped while a read runs, before `load`, or without more; a failure is
`paging`'s and asking again is the retry. Typed listeners
(`addChatsListener`, `addPagingListener`) with the repository's contract:
dedup on add, snapshot dispatch, an equal list notifies no one, silent after
`dispose`.

### `ChatListController` (root)

| Intent | API | Listener |
| --- | --- | --- |
| folder | `showFolder` | `addFolderListener` |
| open | `activate(chat)` (a tap: opens through `onOpen`, or toggles while selecting), `openArchive()` | `addOpenListener` |
| select | `hold(chat)` (a long press), `toggle`, `clearSelection`, `retainSelected` | `addSelectionListener` |
| scroll | `jumpTo`, `scrollToTop`; `correctOffset` (the view's silent corrector: a host MUST NOT navigate with it); `offset` for a view built again | `addJumpListener`, `addScrollToTopListener` |
| moving | `reportScrolling` (the view's) | `addScrollingListener` |

Opening is guarded (`ChatListOpenGuard`, the reference's refusal to present
a page while a transition runs): one open at a time, busy until the opener's
future completes, or to the end of the frame for one answering at once.

### The preview

`MessagePreview` (`content_model`) is what a row shows of a message before
it is put in words: its kind (text, photo, video, GIF, sticker, file, voice,
round video, music, mixed media, location, contact, poll, service), a count
for an album, its words as one line (blanks folded, cut at 150, inline
entities kept: styles, spoilers, links, mentions, inline emoji; block ones
dropped), up to three thumbs (photo, video, GIF; a sticker has none, it is
named by its emoji), a file's name, a sticker's emoji. `MessagePreview.of`
builds it from a body and its media; a host's describe tells a lone sticker
or GIF document. The sticker's emoji is the pack's (`ContentDescriptor.emoji`,
added here and carried by the media item codec), else the alt when it is an
emoji; the demo's sticker messages are now sent with the emoji as their alt.

Stored with the summary (`account_cache_drift`'s top message JSON, version
2; version 1, a plain line, reads as words). The skin puts it in words
(`ChatListPreviewLine`, chrome strings): a caption takes the label's place,
after 🖼 / 📹 / 🎤 / 🎧 / 📎 when no thumb names the kind; an album is
"N photos" or "N media"; a sticker "🦆 Sticker"; a media name and a service
line in the media colour; "Draft: " and "Name: " / "You: " prefixes in theirs.
Prefix rules (`ChatListRow`): groups only, none for a service line or a
message without a sender name.

The reference keeps only spoiler and strike entities in a preview; this
skin also draws bold, italic and underline, and inline custom emoji through
the content scope (the maintainer's request). Links and mentions read as
plain words, as in the reference.

### The preview drawn by the bodies' markdown engine (amended 2026-12-09)

The first skin drew the line with hand-made `InlineSpan`s: a spoiler was a
block of the line's colour, so it could not move the dust the chat's
spoilers move. The line is now drawn by `flutter_md`, the engine of the
message bodies, which `chat_ui` declares by the root's git tag (ADR 035;
the local `dependency_overrides` stays at the root only).
`ChatListPreviewMarkdown` builds the engine's spans straight from the rich
text (no markdown source, nothing to parse); `ChatListPreviewText` draws
them. As the reference's dialog cell does, the words are measured and cut
before they are drawn (the engine has no line limit): at the last
character that leaves room for "…" and a 12 point slack. The prefix is a
mention span whose colour is the theme's mention colour; with thumbs it is
a paragraph of its own, at most half the width, before them.

Every row under one content scope shares one spoiler controller fed by the
scope's clock (`ChatSpoilerDust`), one embed resolver and one theme per
style, so the dust of all hidden spoilers is one tile per dust frame and
the engine keeps each row's laid-out paragraph across rebuilds. A spoiler
is never revealed by a tap here (the reference opens the chat; the line
takes no pointer). A hidden thumb is blurred under the media spoiler's
particles (`MediaSpoilerParticles`, `chrome_foundation`) in white at 0.325
strength, without the play glyph, as in the reference; the thumbs' dust
follows the same clock through one subscription.

### Playback while the list moves

The reference's dialog list stops heavy operations while it scrolls
(`RecyclerListView.checkStopHeavyOperations` → `stopAllHeavyOperations`
with layer 512, switched on for the dialogs list). `ChatListView` holds the
content scope clock's `PlaybackPauseLayer.fastScroll` from a scroll's start
to its end, so inline emoji, thumbs and the spoiler dust in the rows pause,
and reports it
through `ChatListController.reportScrolling`.

### Commands

Pin, mute, mark read / unread, archive and delete are the host's commands,
not the data source's or the controller's: they write the account, whose
change comes back through the log. Their seam is `ChatListCommands` (root
package, beside the controller), called from the selection's actions and a
chat preview's menu with the controller's `selected` or one chat
(amendment 2026-12-09, P5 of `.scratch/chat-preview/spec.md`):

| Part | Role |
| --- | --- |
| `ChatListCommands` | the verbs: `markRead`, `markUnread`, `setPinned` (refused past the pin limit), `setMuted` (`ChatMute`), `setArchived`, `deleteChat` (a `ChatListDeletion` the caller commits when its Undo notice goes, or undoes), `clearUnreadMark` (a chat opened) |
| `OptimisticChatListCommands` | the commands over a host's writer: the account's rules (`ChatListActionPolicy`), the change shown at once, one `ChatListWrite` per changed chat |
| `ChatListController.dropTarget`, `chatAt` | the row lit for files dragged over it, and which chat's row is at a position; the drag itself (what lights, when a row opens, what a drop does) is `attach_sheet`'s `AttachDropTargets`, so the list knows no files |
| `ChatListLocalChanges` | the optimistic patch: the user's changes over the server's summaries (`SyncChatListDataSource(local:)`) until the server's answer settles each (applied: until the server's summary agrees or next moves; refused or dropped: at once) |
| `ChatListActions` | which form of each action the chats offer (the reference's selection mode: read when any is unread or marked, pin unless all are pinned, unmute when any is muted, unarchive when any is archived, no archive for the saved chat alone) |
| host | the writer: the example puts each write in `chat_outbox`'s action log (`ChatAction.markUnread`, `mute`, `pinChat`, `archive`, `deleteChat`, record version 3), whose sender reaches the demo log or the backend's RPCs (`update_chat_settings`, `pin_chat`, `delete_chat`, `read_history`) |

Delete follows the reference per kind of chat (spec D5): a direct chat asks
with "also delete for <name>" (`forMe` or `forEveryone`), Saved Messages
deletes its history (`forMe`), a group deletes and leaves, a channel
leaves; the question is `chat_ui`'s `ChatDeleteDialog` on the chrome's
alert, and the delete is sent only when the Undo notice goes. A chat
deleted for the user leaves the list until a new message comes.

Pending commands outlive a restart in the action log and are sent then;
the list shows them again only once the server has them (the local changes
are not rebuilt from the journal).

### Pinned chats moved by hand, the back, a message on its way (amended 2026-12-10)

Traced from the reference's dialog list: a pinned chat moves only while
chats are selected, by a long press on it (the same long press that
selects: tap timeout and long press, 500 ms, `PeekTiming.rowHold`, also the
preview's hold); its row follows the finger opaque and raised, the others
slide 180 ms decelerating, and the folder's order is sent with `force`.
Here the lift is the controller's (`lift`, `moveLifted`, `drop`,
`cancelLift`, a typed reorder channel) so a host's skin keeps it; a drop
hands the order to the host (`onReorderPinned`), whose
`ChatListCommands.reorderPinned` shows it at once
(`ChatListLocalChanges.putPinnedOrder`) and puts one `pinnedOrder` action
per folder in the action log (record version 4), which reaches the demo log
or the backend's `reorder_pinned_chats(p_folder, p_chat_ids)` (a move never
pins or unpins; the other folder's ranks stay). The reference sends the
order once, as its selection ends; here each drop writes, and the log's
latest-wins keeps one call per folder in flight.

A back with chats selected ends the selection (`ChatListController.back`,
the view's `PopScope`); the header's close is the same back.

The reference puts a message the user sends into the dialog as its top
message at once (a negative id, the clock) and swaps the server's id in
when it lands. Here the host puts the newest message on its way on the
local changes (`putOutgoing`); sent, it stays until the server's summary
shows the user's message as new (or changes), so the row never flicks back
to the older one; cancelled, it goes at once.

One row is pressed at a time (a second finger on another row presses
nothing) and no row takes a press while the rows slide, as the reference's
list ignores touches while its item animator runs. The reference has no
time-window debounce of taps; the open guard (one open at a time) stays
the tap guard. Deliberate deviation: the reference cancels both presses
when a second finger lands; here the first press goes on.

### A read inside the chat, in the list at once (amended 2026-12-10)

On a device the list's count dropped seconds after a chat was read and
closed: the read mark waited out the action log's hold (3 s), the server's
round trip and the update log's push before `ChatSummary.unreadCount`
moved. The reference drops the dialog's count on the UI thread right after
the read, before any request (`MessagesController.markDialogAsRead`,
`MessagesController.java:14727-14738`: 0 when the read reaches the top
message, else the count less the messages read, capped by
`top_message - maxId`; the manual unread mark cleared), and sends the read
5 s later (`:14838-14861`), at once on pause (`ChatActivity.onPause`,
`ChatActivity.java:30860-30868`).

Here the chat puts `ChatListLocalChange.readUpTo(upTo, read: ids)` on the
account's `ChatListLocalChanges` (the list's and the open chats' one
object) with each read mark it sends. The list shows the server's count
less the read incoming ids past the server's mark (0 at or past the top
message); a later read up to adds to the earlier (`over`), a whole read
from the list stays over it. It goes when the server's mark reaches
`upTo`, settled or not (a read mark only rises), or as a settled change
when the server's summary next moves; an older read mark's answer does not
settle a newer read (the example's action log checks the mark). The chat
flushes its held read mark when the app hides.

### What a list shows: a scope, not only a folder (amended 2026-12-11)

[ADR 059](059-chat-list-next.md) adds user folders, which are chat
filters: saved predicates with their own pins, and a chat is in many at
once. `ChatFolder` keeps its one meaning, the main list or the archive.
What one list shows becomes sealed: `ChatListScope$Folder(ChatFolder)`
or `ChatListScope$Filter(ChatFilterId)`. Here is how each part changes:

- **`ChatListDataSource.chatsIn`** caches per scope. A filter's order is
  its own pins, then `ChatSummary.order` without the main list's pinned
  ranks.
- **`ChatListController`**: `showFolder` / `addFolderListener` keep their
  names and meaning for `ChatFolder`. A filter is shown beside them
  through `showScope` / `addScopeListener`. A host that only ever shows
  folders changes nothing.
- **Pin, unpin and reorder** in a filter scope go through
  `ChatListCommands` to the filter's own pins.

The row model gains `ChatListRow.reacted`: the reaction badge, unless the
row is failed or the chat has no message. The skin leaves the saved chat
out.

## Consequences

- `chat_ui` no longer depends on `control` for the chat list (the media
  viewer's gallery still uses it). Hosts import the controller, data source,
  row, motion and open guard from `chat_scroll_view`.
- A source's adapter builds a `MessagePreview` from the message, never a
  string; changing the words is a strings change, with no rewrite of the
  device's copy.
- The account cache's stored top messages are version 2; a version 1 row
  still reads.

## Rejected

| Alternative | Why not |
| --- | --- |
| Keep the `control` controller in `chat_ui` | Not the shape of the chat's controllers; no typed intents, no selection or scroll for a host, behaviour only reachable through the skin |
| Replace `ChatList` with the data source | `ChatList` is the engine's consumer in pure Dart and keeps paging and patching testable without Flutter; the data source is the view's seam over it |
| The list view in the root package | It is a standard sliver list with a motion over it, not a layout engine; the row model, motion and guard that a host's own skin needs are in the root package |
| A preview string made by each adapter | Untranslatable once stored, and each source wrote it differently (raw markdown, empty senders) |
| Thumbs for stickers | The reference names a sticker by its emoji, never draws it in the row |
