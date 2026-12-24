# ADR 060: The file browser on the Files page

The **Files page** stops being two rows over the system dialog. On Android
and iOS it hosts mpx's **file browser** (mpx ADR 0014): **file action rows**,
**file roots** walked level by level, **recent files** and search. The page
adds only what is a chat's: it joins the browser's selection to the **attach
selection**, places the browser's header and search field in the sheet, turns
refusals into attach interactions, and supplies the sent-files and search
sources from the host. On desktop and web nothing opens in the app: the
**system file picker**, a drop and a paste still lead to the **confirm box**,
whose file rows are drawn with the browser's file row and **file badge**.

**Status**: Accepted (decided with the maintainer 2026-12-24)  
**Date**: 2026-12-24  
**Amends**: [ADR 046](046-media-picker.md) (the Files page row of *The
Gallery and Files pages*; "send as file" also as an item's own kind; the
in-app storage browser and recent files leave *Later*)  
**Relates to**: [ADR 020](020-package-topology.md) (no new package, no new
edge), [ADR 030](030-testing-policy.md) (table test of the tap rules),
[ADR 031](031-localization-accessibility-and-input.md) (strings, semantics),
[ADR 045](045-bulletins.md) (refusals on the sheet's own host),
[ADR 049](049-chat-capabilities.md) (files denied in a chat),
mpx ADR 0011 (library, intake), mpx ADR 0014 (the file browser)

## Context

ADR 046 shipped the Files page as "Choose from gallery", "Choose from files"
and a recent-files section fed by a host source that the example left empty.
Its spec cut the in-app storage browser because scoped storage sends most of
it to the system picker. What was left has no file picture, no search, no
folders and no press feedback, and the gallery it opens is a route over the
sheet whose Send forces every picked item, media picks included, to go as
files.

The reference clients were read again for this screen alone
(`.scratch/file-browser/research/`). The mechanism is one on both mobile
platforms and belongs to no chat, so it moved to mpx. What differs is listed
in the table below, and three of the differences are the reference's limits
rather than its design.

## Decided

### Where things live

| Part | Owner |
| --- | --- |
| File source, recent files seam and local source, search seam, browser controller, policy, list, header, search field, file row, file badge | mpx (`mpx_library`, `mpx_ui`) |
| The Files page: hosting, selection adapter, placement in the sheet, refusals, strings and tokens adapters | `attach_sheet` |
| Sent files and file search over the chat's messages | the host (the example reads its message cache) |
| The confirm box's file rows | `attach_sheet`, drawn with mpx's file row |

### Behaviour by platform

| Situation | `$Android` | `$IOS` | `$Desktop`, `$Web` |
| --- | --- | --- | --- |
| Entry | The Files tab | The Files tab | The attach button or its menu opens the system file picker |
| Permission on entry | None | None | None |
| Roots shown | Device storage and removable storage (system picker, or walked where the OS allows), the app's folder when the host names one, Gallery | "Choose from gallery", "Choose from files" | None |
| Recent files | Local (Downloads), then sent when local has none | Sent | None |
| Sort | By date or name, a header button | None | None |
| Tap on a file | Toggles it in the attach selection | Sends it at once; long-press, "Select", then taps toggle | In the box: nothing; the row has a remove button |
| Result of the system file picker | Joins the attach selection | Joins the attach selection | Opens or extends the confirm box |
| Gallery root | A level of the browser; picks join as files | The same | None |
| Search field | In the sheet's header | A bottom field over the keyboard; the tab bar hides, the sheet expands | None |
| Search button | At the root, or in a folder with files | Above ten recent files, or while they load | None |
| Selected mark | A check, no order number | A check, no order number | None |
| Files denied in the chat | The denial text in place of the content | The denial empty state | The menu entry's denied form |

### The page

| Area | Decision |
| --- | --- |
| Selection | The browser's selection seam is implemented over the open's **attach selection**, as the Gallery page does for the grid. Picks on Files, Gallery and captures are one ordered set. The tab bar is hidden while something is selected (both references), so a tab switch is not reachable with a selection; within the Files page its levels, the gallery one included, and the system file picker add to one set |
| Tap with a selection | On `$IOS` any selection, made on any level, makes a tap on a file toggle it; a tap sends at once only while nothing is selected |
| Picked elsewhere | A selected file that no recent list shows (a system pick, a file of a folder) is listed at the root in a section of its own, where a tap lets it go |
| An item's kind | A photo or video picked on the gallery level is an **attach item** of kind file with a library source. Media picked on the Gallery tab stays media. The send option "as files" still turns a whole send; the two do not interfere. An asset has one id, so a selection holds it once and the first pick decides its kind: picked as media on the Gallery tab, it shows as selected on the gallery level and goes as media, and the reverse |
| Deliver | When the browser delivers one file (the `$IOS` tap, a single-select open), the page selects it and sends through the panel's send path, so limits, slow mode and the outbox see one route |
| Placement | The browser's header goes into the page's pinned header; its back is the page's dismiss guard (search, then a level, then the sheet); the list takes the page's scroll controller. The `$IOS` search field is the page's bottom slot and hides the panel's tabs while open |
| Card layout | On a wide `$IOS` screen the sheet is a card. The sheet draws the page's header at the card's top and its bottom bar (tabs, bottom slot, attach panel) at the card's bottom edge, over the part of a keyboard that covers the card. It does so for every page, so the Files page has no form of its own there: header, back, album switcher, search field and Send are the narrow sheet's. `$Android` keeps the ordinary sheet at every width |
| Sheet contract | The **attach page** contract gains what this needs and the Gallery page can also use: a bottom slot over the keyboard (`bottomSlot`), a way to hide the tab bar (`tabBarHidden`), and header items that bring their own back button in place of the sheet's close button (`headerLeads`). No sub-page stack in the sheet: levels are the browser's |
| Sources | The page takes the file source, the recent sources in order and the optional search source from the host. The page builds none |
| Refusals | The browser's filter is asked first, then the page's gate over the attach limits and the capabilities: a file that does not open, a kind not allowed, an empty file, one too large, the cap. The gate's reason reaches the browser as the host's own and comes back unchanged. Each is refused per file and raised as an attach interaction; the host shows them on the sheet's host. A batch is never dropped for one bad file |
| Empty states | The page fills the browser's empty and no-results slots from the attach tokens and strings; the host may put its own picture over the words, or replace the whole state |
| Confirm box | Its file rows use mpx's file row and file badge with the box's metrics. Remove stays; nothing else is added |

### Deliberate differences from the reference

| Reference | Here | Why |
| --- | --- | --- |
| A system pick is sent at once, without a caption | It joins the attach selection | The panel with the caption and the count is already there; sending a batch blind helps nobody |
| The file selection is the tab's own and is cleared on a tab switch | One attach selection for every page | ADR 046's rule. The user meets no difference on a tab switch, since the tabs are hidden while something is selected; one set is what lets the gallery level, the folders and the system pick go in one send |
| The gallery row closes the sheet and opens another picker | The gallery is a level of the browser | It follows from the one selection, and removes a second caption and a second send button |
| Android asks for the media permission before the tab opens | No prompt on entry; the gallery level asks | Nothing on the root level needs it |
| iOS shows placeholders forever for a search with no hits | A no-results state | A defect of the reference |

## Why

- **The page hosts, mpx browses.** The same split as the Gallery page and the
  grid; a host outside a chat takes the browser without the sheet.
- **No in-app screen on desktop and web.** No reference client has one, the
  system's file manager is better at it, and a web page cannot read a tree.
- **A kind on the item.** Forcing "as files" on the whole send was the only
  way the old gallery row could work, and it changed picks it did not own.

## Rejected

- **A sub-page stack in the attach sheet.** The browser's levels would then
  exist twice. The page contract stays flat.
- **A separate selection for files**, as in the reference: it reverses ADR
  046 and splits a send that mixes files and items of the gallery level.
- **Rename, replace and a caption per file in the confirm box.** They make
  the name an editable fact of an attach item; a decision of their own.

## Consequences

- The chat moves its mpx pin once mpx ADR 0014's work lands.
- `files_page.dart` is rewritten; `RecentFilesSource` is replaced by mpx's
  recent files seam; the private file row of the confirm box goes.
- Preparation reads the original for a library item of kind file.
- `AttachStrings` and the attach token group gain the browser's entries;
  adapters map them to the browser's labels and tokens.
- The example gains a sent-files source and a file search source over its
  message cache.
- Glossary: [Attach](../attach/CONTEXT.md), written with this ADR.

## Later

Document scan (a host action row when a scanner exists), the audio page,
search filters by chat and date, rename and replace in the confirm box,
folder and archive sending.
