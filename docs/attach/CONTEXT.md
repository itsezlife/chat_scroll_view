# Attach

How the user picks photos, videos and files to send: the sheet and its pages
on mobile, the confirm box on desktop and web, and the selection, limits and
send plan under both. Covers `attach_model` and `attach_sheet`; the device
library, the file intake and the file browser are the media set's (mpx) and
are named here because the pages host them.

Decisions: [ADR 046](../adr/046-media-picker.md).

## Language

### Sheet and box

**Attach sheet**:
The mobile container the host opens over a chat: pages behind tabs, with the **attach panel** over them.
_Avoid_: Attach menu, attachment alert, picker sheet

**Attach page**:
One tab's content in the **attach sheet**, registered by the host per open. A selection page adds to the **attach selection**; a host page finishes with its own payload.
_Avoid_: Tab, layout, attach screen

**Attach panel**:
The caption field and the counter send button shown while the **attach selection** is non-empty, whichever **attach page** is shown.
_Avoid_: Bottom bar, send bar

**Files page**:
The stock **attach page** that hosts the **file browser** and joins its picks to the **attach selection**.
_Avoid_: File picker, documents tab, file browser (that is the hosted screen)

**Confirm box**:
The desktop and web surface that shows the picked items with the caption and send options before sending. The **system file picker**, a drop and a paste all lead to it.
_Avoid_: Send files dialog, preview popup

### Selection and send

**Attach item**:
One thing picked to send: its kind (photo, video, animation, audio, file), its source and its facts. The kind is the item's own: a library photo picked to go uncompressed is an attach item of kind file.
_Avoid_: Attachment, picked file, media entry

**Attach selection**:
The one ordered set of **attach items** of an open sheet or box, shared by every selection page.
_Avoid_: Picked list, selected files, per-page selection

**Attach limits**:
What this open allows, injected by the host: kinds, single select, file size, caption length and the send options offered. The picker never looks rights up.
_Avoid_: Permissions, restrictions

**Send plan**:
The **attach selection** and the send options turned into ordered send units: groups, forms, caption placement.
_Avoid_: Send request, batch

### Files

**Intake**:
The media set's entry for files from outside the app: the **system file picker**, a drop, a paste, a system camera capture.
_Avoid_: Import, file dialog (one route of it)

**System file picker**:
The operating system's own file dialog. On desktop and web it is the only way to pick files.
_Avoid_: File browser, file picker (ambiguous)

**File browser**:
The media set's screen for picking files inside the app: **file action rows**, **file roots** walked level by level, **recent files** and search. It works without an attach sheet.
_Avoid_: Library picker (the photo and video grid), file picker, document picker, storage browser

**File root**:
An entry point the file source or the host provides: a storage volume, the app's folder, the gallery as files, a host's own tree. A root is either walked inside the **file browser** or opens the **system file picker**.
_Avoid_: Folder (any level under a root), drive, location

**File level**:
What the **file browser** shows at one moment: the root list, one folder, or the gallery as files.
_Avoid_: Directory screen, sub-page

**File action row**:
A row of the root **file level** that starts something rather than naming a file: a stock one (a **file root**, the system file picker) or one the host adds.
_Avoid_: Menu row, shortcut

**Recent files**:
The root level's section of files offered without browsing. Its source is **local** (found on the device) or **sent** (files the user sent before, provided by the host).
_Avoid_: Downloads, history, recently sent (one of the two sources)

**File search source**:
The host's optional seam for file results from beyond the device, shown under the file browser's own local matches.
_Avoid_: Global search, server search

**File badge**:
A file's picture in a row: a thumbnail when there is one, otherwise a coloured tile with the extension. One drawing for the file browser and the confirm box.
_Avoid_: File icon, document disc (the single-colour disc of a message's file)
