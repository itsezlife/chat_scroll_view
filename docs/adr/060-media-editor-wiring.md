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
   `chat_outbox`, "send as new" beside Done. Provisional until mpx's publish
   jobs are read for it: whether one can carry items for an edit.
7. Avatar, sticker and wallpaper end at a file; the example demonstrates
   each. The flows around the file (sticker sets, a profile screen, a
   wallpaper gallery) are other efforts.

## Consequences

- ADR 046 is amended: edits, derived, the editor's entries.
- An accepted edit survives a restart because the draft's journal holds it;
  clearing an item's edits releases the files its result owns.
- The Content glossary gains *edited item* and *derived output*.
