# ADR 060: Media editor wiring

The media editor is built in mpx
([mpx ADR 0014](https://github.com/itsezlife/mpx/blob/main/docs/adr/0014-media-editor.md)).
This repo wires it into the attach flow and gives it the chat's content:
`attach_model` keeps an editor's result without reading it, `attach_sheet`
mounts the editor where an item is looked at, and the host bridges stickers
and emoji. Replacing the media of a sent message takes an edit right and an
edit job that uploads.

**Status**: Accepted (decided with the maintainer 2026-12-24)  
**Date**: 2026-12-24  
**Relates to**: [ADR 020](020-package-topology.md) (no new package),
[ADR 040](040-chat-wallpaper.md) (the wallpaper demo),
[ADR 046](046-media-picker.md) (amended),
[ADR 048](048-outgoing-messages.md) (the edit job),
[ADR 049](049-chat-capabilities.md) (the edit group)

## Context

The editor is built in mpx (its ADR 0014). This repo owns the attach flow,
the outbox, capabilities and the example host.

## Decision

1. No new package here. `attach_sheet` wires the editor; `attach_model`
   stores its result; the host supplies content through slots.
2. `attach_model` holds the **encoded recipe as opaque bytes** with the
   export settings and owned files, and a **derived output** (size, duration,
   muted, animated, thumbnail, cover, the kind after the edit). It never
   decodes. Both persist with the attach draft.
3. Preparation reads the result: a photo's rendered file in place of the
   source; a video's source with the recipe and settings.
4. The editor mounts as a surface in the picker's viewer page, the camera's
   review and the confirm box. The host bridges entity picking and pictures
   to the panel and the content asset scope.
5. A muted video is sent as an animation and leaves its album.
6. Replacing media in a sent message: an edit group in `chat_capabilities`
   (edit text, edit media, the window), an edit job that carries items in
   `chat_outbox`, "send as new" beside Done. The behaviour table and the
   group are in the ADR 049 amendment of 2026-12-24. An mpx publish job
   carries an edit's items as it is; the job's rules are in the ADR 048
   amendment of 2026-12-24.
7. Avatar, sticker and wallpaper end at a file; the example demonstrates
   each. The flows around the file (sticker sets, a profile screen, a
   wallpaper gallery) are other efforts.

## Consequences

- ADR 046 is amended: edits, derived, the editor's entries.
- An accepted edit survives a restart because the draft's journal holds it;
  clearing an item's edits releases the files its result owns.
- The Content glossary gains *edited item* and *derived output*.

## Amendment: where the attach draft lives (2026-12-24)

Decision 2 assumed an attach draft that is already journaled. There was none:
a chat's composer text was kept, a picked selection was not, and it died with
its sheet.

- `attach_model` gains `AttachDraftStore`: one record per chat over the host's
  `KeyValueStore` (items, captions, edits, derived output), restored into the
  attach selection.
- **A recipe over 16 KB goes to a file; the record keeps its name.** 1000
  strokes encode to 626 KB, 855 KB of base64 in the record; ten such photos
  make 8.5 MB. The key-value store's adapter is the platform's preferences,
  shared by the whole app, and in a browser it has a quota of about 5 MB. With
  the fallback the same ten photos keep a record of 1.4 KB.
- A result names its files, never paths: the directory is the host's
  (`DraftFiles`) and may move between runs.
- **The store lets files go**: a file the draft named and names no more is
  deleted after the new record is written. A crash in between leaves a file
  for the sweep, never a draft that names a missing one. A sent draft hands
  its rendered files to the caller, who deletes them once uploaded.
- An item whose recipe file is missing is made again from its recipe and its
  original (`AttachSentEdits.makeOf`), or else read without its edits, which is
  told on the open picker (`editsLost`).
- **A record that cannot be read is left alone.** Every call but `discard`
  fails on it, so no sweep takes its files and no new draft replaces it. The
  picker opens without a draft, and that open neither writes nor ends one.

## Amendment: photos end to end (2026-12-24)

**One editor per open.** The host makes an `AttachEditor` (`attach_sheet`) for
each open of the sheet or the box and disposes it once what was sent is
journaled. The three entries edit through it, so an edit made in one is the
edit of the item everywhere. A deselected item keeps its edit for the open.

**Who deletes a file.** Nothing counts references. A side that lets a file go
asks the others at that moment; what cannot be answered deletes nothing.

| Lets go | Asks |
| ------- | ---- |
| an editor: a replaced or dropped result, its end | the chat's draft, the other editors, what was sent |
| the draft store: a write without the file, a discard | the editors, what was sent |
| the host, after a draft was handed over | the editors, what was sent |
| the sweep at start | every chat's draft, the editors, what was sent |

*What was sent* is the host's to answer: the files named by its publish jobs
and by its messages. A message whose own copy is the only one the device draws
from keeps its file for as long as it exists.

**An accepted edit is waited for.** Send and close wait for the file of an
edit just accepted. One that could not be made is told, sends nothing and
keeps the surface open.

**The draft session.** `AttachDraftSession` reads the chat's draft before the
picker opens and follows the selection. A cancel discards it. A send hands it
over only once every message is journaled: the process may end in between, and
then the picks come back, a message that had already gone among them. A send
the plan refuses keeps the draft.

**A rendered photo is final.** Preparation reads its file and does not encode
it again; a missing one fails as a lost source and never falls back to the
original.

**No lasting folder, no editing.** Where the host has no folder that outlives
the app (a browser), it makes no editor and keeps no draft: the browser host
prepares nothing for a send either, and a source picked there is gone after a
reload.

## Amendment: videos end to end (2026-12-24)

**The edit is applied in the publish job.** The one pass that compresses a
video applies its edit too, so an edited video has no file until its job made
it. Its item carries the recipe, the drawing and the cover as files, and what
will come of it (size, length, the most bytes). Every entry (library, camera,
picked file) reads the source where it was picked, under its lease, for all of
the job.

**Never as it was picked.** Edits that cannot be read, a file of theirs that is
gone and an asset that was deleted fail the item. A deleted asset is not asked
for again as a lost source is: another file would have none of the edits. An
edit with an empty recipe is a chosen quality, and counts.

**The files are found where they are.** The journal holds the folder of the
edits, which may have moved when the job goes on after a restart: the
preparation looks for them in the folder of now.

**A cover** is offered for the user's own chat and for a channel
(`AttachVideoEditing.allowsCover`), for a video that keeps its sound: without it
it goes as an animation, which has none.

**The limit.** The editor tells of a video that would be too large at each
change and keeps the edit; the send refuses it, and so does the outbox. All
hold the estimate with the encoder's margin against the limit.

**What was changed on the page is waited for.** The controls save a moment
after the last change. Send and close wait for it, also for a video already
swiped away; a change that is lost once its page is gone is told.

**The message.** Until the job made the file, the message is the chosen cover;
its content is waited for, not the original. The progress is one ring: the
preparation fills its first half, the upload the second. A cancel stops the
encoder, deletes what it wrote and gives the source back. Edited videos are
prepared one at a time, beside the photos.

**The files of a sent video.** Its job names all of them. Once it is
published its message names the cover alone.

## Amendment: what the editor makes for the app itself (2026-12-24)

Decision 7 left the pictures that no message carries to the example: a profile
picture, a wallpaper and a sticker, each a file of the edits' folder.

- **One record names them** (`KeptEdits`, one key-value record over a
  documented codec), and `AttachEditFiles.sent` answers its files beside those
  of the messages. A record that cannot be read fails that answer, so no file
  of it is deleted. A picture is stored before it is shown; one let go of keeps
  its file until the next start's sweep, since something may still draw it.
- **The picture alone is kept**, not its recipe or its source: it is not
  opened again. The other files of the edit go when the editor closes.
- **The wallpaper** is `chat_wallpaper`'s own picture kind
  ([ADR 040](040-chat-wallpaper.md)): its id is the file's name, its colour the
  picture's average, measured once.
- **A sticker** is a document key that names its file, described and fetched
  like a pack's, so the chat, the recents and the previews take it as any
  other. It is on this device only, so it is offered only in chats that are
  too.
- **Entries**: the first two in the settings, the sticker from the stickers
  page's bottom bar, as a `PageAction` the host adds to the page's
  capabilities.
- **The cutout by hand is everywhere.** The host turns the tool on where the
  platform's table has it off, so a system that finds no objects still makes a
  sticker.

## Amendment: the entries of an edit (2026-12-24)

Decision 6 left the entries to the host. What the example holds to:

- **One owner** (`ChatMediaEdit`) for the media half of an edit: what is
  offered, every way in (the strip, a paste, a drop, the viewer) and Done. One
  change at a time. The text half stays the input set's; both end as one edit.
- **The policy is asked twice**: as an entry shows, and at Done over the message
  as it is then. A message deleted meanwhile, a passed grace or a right taken
  away is told, and the caption typed goes back to the field.
- **A replacement is its own kind of open** of the attach host: one item, its
  own limits and capabilities, no attach draft and no kept send options, so it
  neither reads nor changes what waits to be sent.
- **"Send as new" is a send.** It stands beside Done as a part of the editor's
  skin, asks the rights to send and slow mode, and leaves the edited message
  alone. It sends an unchanged picture too; Done with nothing changed makes no
  edit.
- **Files.** The outbox lets no file go while an editor or the viewer is up;
  the message's own file is leased from the entry, and past Done until the
  edit's job has ended.
- **The keyboard** goes down as an entry opens and is not brought back.

## Amendment: a chosen quality is shown (2026-12-24)

The editor shows a video in the quality the user chose, in short files it makes
of the range that plays. They are of the moment: made beside the preparation
queue (the transcoder itself lets exports go first), read by the viewer's
players from a folder of the cache, released with the page, and named by no
draft, job or message. So the sweep at start takes whatever a killed run left
there. Where the platform encodes no video the quality is chosen without it.

The still an edit leaves is the thumbnail of the prepared file, so the message
looks the same before its job is done and after.

What was made in a tool that was still open when its page went is lost, and told
as a change that could not be saved is: "the change was not kept".

## Amendment: a sent photo's file is gone (2026-12-24)

An edited photo goes out as the file its edit made, and that file can go missing
before it is uploaded. Its retry asked for another file and sent that one
unedited, without a word.

- **The edit is kept with the send.** What a message's payload names is the
  rendered file; under that name the item is kept as a draft of one item is
  (its source, recipe and files), until the job is over. The payload and the
  server's copy still say nothing of the original.
- **The missing file is made again under its own name**, from the recipe and
  the original, by the job itself and by a retry, so whatever named it reads it
  as before.
- **Three answers, not two**: made, lost, and not now (an original still to be
  downloaded, no space). Only a lost one is asked for, and the prompt says that
  the edits are gone before anything is picked. The photo picked takes the
  file's place, at the size an edited photo has. Nothing goes unedited on its
  own.
- An edit on its way keeps its items the same way.

## Amendment: what the attach folder keeps (2026-12-24)

The prepared files, the shots and the pasted pictures are written to one folder
of the cache, each deleted by what made it. A crash in between left one for good.
`AttachWorkFiles.sweep` takes them at the next start, by the rule of the edits'
files: a file stays that a job, a message or a draft names, or that this run
wrote (what an open surface holds), and when one of them cannot be read nothing
goes. The host names paths, and only the file names are compared, since a
container can move between runs. The drafts are asked first, the jobs next, the
messages last: whatever moves on meanwhile is named by the next.

## Amendment: content that moves (2026-12-24)

A sticker or an emoji of the chat moves in the editor and in what comes of it.

- **Renderers of the editor's own.** The chat's playback shares frames between
  cells and drops what comes late; an export asks for every frame in turn. So
  each open of the editor has its own animation and video engines, started with
  the first content that needs them and ended with the last picture given back.
  Where an engine cannot start, that content stands still.
- **A photo with something moving is an animation.** The kind after the edit
  decides, as it does for a muted video: the limits, the albums, the confirm
  box, the bubble and a replacement ask for an animation. It is made by the
  publish job from the edit's own files, never from the original.
- **Where an animation has no place, nothing moves.** In an album, in a chat
  that takes no animations, or on a platform that makes no video, the photo
  stays a photo with the first frame of what moved, and the user is told. The
  other way round, the user would lose the edit at Done.
- **The loops are files of the edit** like its drawing: the draft, the job, the
  message and the kept edit of what was sent name them, so every sweep does.
- **A sticker that moves** is written by an encoder the app carries as a library
  of its own. Without it the sticker is a still, and the user is told.

## Amendment: the editor in a desktop's window (2026-12-25)

- **The chat's stickers float over their button** on macOS, Windows and Linux, in
  the popup of the chat's own panel, centred on `EditContentRequest.anchor` and
  278 high so that the picture stays in sight. The first pick, a press beside it,
  the pointer leaving it and Escape close it. The popup is a route of its own:
  while it is up the editor hears no key. Phones and the web keep the sheet.
  That route is an exception to the chrome menu family
  ([ADR 054](054-chrome-menu-family.md)): what floats is a panel with pages, a
  search and a grid of its own size, not a list of entries, and it closes as the
  pointer leaves it. It is no `ChromeBoxLayer` either, which dims the page and
  centres its box.
- **A paste goes through the app's clipboard seam** (`RichClipboard.readWithMedia`),
  as in the send box: the first picture on it, as data or as a file. What holds
  none, or cannot be read, does nothing, as in the reference.
