# ADR 061: Message reactions

What users answer a message with, end to end: the **reaction** and a
message's **message reactions** as the server gives them (`content_model`),
the user's pending choice laid over them (**effective reactions**), one tap
policy with the chat's limits (`chat_capabilities`), the pending choice in
the action log (`chat_outbox`), and the skin (`chat_ui`): **reaction
chips**, the **reaction flight**, the picker, the list of reactors and the
unread reactions control. The message menu's strip stays in the root
package and holds **reactions** instead of strings.

**Status**: Proposed (2026-12-24, message reactions)  
**Date**: 2026-12-24, amended 2026-12-25 (first device round, see Amendment)  
**Amends**: [ADR 053](053-account-sync.md) (a new update kind; the
summary's unread reactions count gets a source),
[ADR 049](049-chat-capabilities.md) (the reactions group leaves "later
groups"), [ADR 048](048-outgoing-messages.md) (the reaction action carries a
typed set; a new action for read reactions),
[ADR 051](051-local-message-cache.md) (the cached message holds its
reactions), [ADR 016](016-cross-platform-message-menu.md) (a **message menu
reaction** is a **reaction**, and choosing one reports its slot's rectangle)  
**Relates to**: [ADR 059](059-chat-list-next.md) (the reaction badge and
the counter roll), [ADR 054](054-chrome-menu-family.md) (the reactors page
and popup), [ADR 020](020-package-topology.md) (no new package; three
new edges from `chat_ui`, see Layers), [ADR 030](030-testing-policy.md) (fakes and contracts),
[ADR 031](031-localization-accessibility-and-input.md) (words, RTL,
semantics)

Notes: the reference survey is `.scratch/message-reactions/research-mobile.md`
(phone clients) and `research-desktop-web.md` (desktop and web clients); the
spec with every table and number is `.scratch/message-reactions/spec.md`.
Citations below use the research files' short names (`RLB`, `REO`, `RCL`,
`MO`, `CA`, `CV`, `CLIA`, `AEE`, `CERW`, `SAED` for the Android client;
`iRMA`, `iMR`, `iTop`, `iRCN` for the iOS client; `DMR`, `HVR`, `BTN`,
`SEL`, `FLY`, `HIW` for the desktop client; `ARM`, `RF` for the web client).

## Context

The repo had three loose ends and no model. The message menu had a strip of
host strings. The example drew a demo row of chips with unverified metrics.
`ChatSummary.unreadReactions` reached the chat list's heart, fed by a demo
counter. Nothing said what a reaction on a message is, how a choice is sent
or how another user's choice arrives.

The four reference clients agree on the wire: the server sends the whole
picture of a message's reactions, and a client sends its whole chosen set.
They disagree on nearly everything a user can feel: how a pending choice is
shown and what a refusal does, which of the user's reactions a new one
pushes out, whether chips animate at all, what a double press does, how the
list of reactors opens. The research found no claim that holds on all four.
So this ADR picks one behaviour per platform family and names each place
where it leaves its reference.

## Decision

### Rules

1. **Whole picture, never a delta.** The server gives **message reactions**
   whole, per receiving user (which reactions are theirs differs per user).
   A new update kind carries it. It is not an edit of the message and sets
   no "edited" mark. A device sends the user's whole chosen set, not "+1"
   (every client: `MO:12720-12851`, `iMR:340-373`, `DMR:1507-1520`,
   `ARM:988-992`).
2. **The overlay.** The cache holds only what the server said. The user's
   pending set lives in the action log. **Effective reactions** are the
   server's picture with the pending set laid over it, counts adjusted, by
   one pure function (the iOS client's merge, `iRMA:123-169`). A picture
   that arrives while a choice is pending replaces the server's picture and
   the overlay is applied again. A confirmed or refused choice removes the
   overlay, so a refusal needs no revert code.
3. **Chip order is the client's.** The server's order is kept in the
   picture and is not the drawn one. Direct chat: the user's own first in
   the order chosen, then by the place last drawn. Group and channel: count
   descending, ties by the place last drawn, so a chip keeps its place
   across updates (`RLB:1593-1622`, `RLB:327-333`).
4. **One tap policy.** State and trigger give the user's new set or a
   denial. Chip, strip, picker, double press and the hover control all call
   it. The user's own limit and the limit of distinct reactions on a
   message are numbers in the chat's capabilities, defaults 1 and 11
   (`reactions_user_max_default`, `reactions_uniq_max`; the chat's own
   limit overrides the second, `MC:919-924`). At the own limit the oldest
   own reaction goes (`MO:12782-12808`, `iMR:157-164`, `ARM:773-787`).
5. **At the distinct limit a new reaction is not offered.** The strip and
   picker then hold only the reactions already on the message
   (`iTop:47-49`, `RCL:1154`). A trigger that still reaches the policy
   with a new reaction (a double press) changes nothing.
6. **What can be a reaction.** An emoji of the host's **reaction set**, or
   a custom emoji. No other unicode emoji. The picker has no emoji
   categories (`SAED:3859-3915`, `iCMenu:186`).
7. **Custom reactions are a capability.** The packages know no account
   tier. A custom reaction not yet on the message needs the chat's
   capability; one already on the message may be chosen by anyone
   (`MO:12720-12851`, `window/section_widget.cpp:617-642` in the desktop
   client). An item of the chat's own list is always allowed (`CERW:206-209`).
8. **Animations are roles of content.** A seam answers, for a reaction,
   optional content keys by role: still, strip appear, strip idle, around
   effect. A missing role degrades: no around effect gives a swarm of
   seven copies of the emoji drawn in code (`AEE:73, 223-290`), no strip
   animation gives the still. With motion off nothing flies and no effect
   plays, the chip appears (`REO:757-760`).
9. **Recent reactions live on the device.** A list of their own in the
   recents store, ordered by frequency then recency. There is no server
   list of top reactions.
10. **No polling.** The update log gives each receiver the new picture, and
    a chat too big for the log gets it in its catch-up. The clients' timer
    that asks again for visible messages (10 to 20 s) is not ported.
11. **Double press is the viewport's event, the host's action.** The
    viewport reports a double press on a message where the platform's rule
    allows it. A device setting picks react, reply or nothing; defaults are
    react on phones, reply on desktop and web. A single press waits for the
    double press window only while the setting has an action that is
    possible on this message. The event is a callback of the viewport
    beside its single press, not a selection interaction: it selects
    nothing. It is told as the second press ends, so a link, a chip or
    media that takes the press is respected without the viewport knowing
    of it. The desktop window is 400 ms, since the framework does not say
    what the system's is.
12. **The flight is a session.** One headless session per chat owns the run
    from the chosen slot to the chip's picture. The strip reports the
    slot's rectangle and knows nothing more; chips register where their
    pictures are; the host joins them. The landing place follows the chip
    while the chat scrolls. The flight ends when its chip is gone.
13. **Platform families.** Phones follow the Android client's motion and
    metrics on both phone platforms. Desktop follows the desktop client.
    Web picks one of the two by input class and width class, never a third
    look.

### Layers

```
host (example)      reaction set and its content, backend adapter, demo log, settings
                    (quick reaction, double press action), the join of menu, policy,
                    action log and flight
chat_ui             ChatReactions (overlay, choice, how it ends), ReactionChips (row),
                    ReactionFlight (session + overlay), the swarm,
                    ReactionPicker, ReactorsList (page, popup), UnreadReactionsControl,
                    QuickReactionControl (pointer)
root package        the menu strip over Reaction; the double press event and its
                    $Mobile / $Desktop rule; ReactionChipLayout (widget-free geometry)
chat_outbox         ChatAction.reactions (the typed set), ChatAction.readReactions
chat_capabilities   reactions mode, the two limits, custom reactions, denial reasons
account_cache_drift the cached message's reactions, one drift step
chrome_foundation   reaction chip tokens, strings, the unread reactions glyph
content_model       Reaction, MessageReactions, EffectiveReactions.of, ReactionTap,
                    ReactionChipOrder, ReactionStripOrder, ReactionSet (seam),
                    ReactorsSource (seam), UnreadReactionsSource (seam),
                    SyncUpdate$MessageReactions
```

`ReactionPicker` is a page of the panel packages, so `chat_ui` depends on
`panel_shell`, `panel_pages` and `panel_catalog` ([ADR 020](020-package-topology.md),
amendment of 2026-12-25).

The menu's pages turn by two mechanisms: `ChatMessageMenuPages` in the root
package and `ChromeMenuPager` in `chrome_foundation`, since the root package
cannot depend on `chrome_foundation`.

`ReactionChipLayout` sits in the root package because the bubble's layout
needs the row's size before anything is drawn, and `message_media`'s bubble
composition already reads `reactionsBelow`.

### Domain (`content_model`)

| Type | Shape |
| --- | --- |
| `Reaction` | sealed: `emoji(String)`, `custom(ContentKey)`; equal when they name the same emoji |
| `ReactionCount` | a reaction, its count, the user's chosen order or null |
| `Reactor` | a user, the reaction, when, whether the user has seen it |
| `MessageReactions` | counts in the server's order, a few recent reactors, whether the list of reactors may be read |
| `EffectiveReactions` | `of(server, pending)`: the picture the chips draw |
| `ReactionTap` | `(effective, trigger, limits, allowed) → the new set or a ReactionDenial` |
| `ReactionChipOrder` | `(effective, chatKind, lastDrawn) → order` |
| `ReactionStripOrder` | `(recents, set, chat mode, effective, limits) → reactions and whether the strip expands` |

### Behaviour (state × trigger × family)

Deviations are marked D1 to D11 and explained under the table.

| State | Trigger | Phone | Desktop |
| --- | --- | --- | --- |
| Chip not the user's, own count under the limit | press chip | add; effect in place | add; effect in place |
| Chip not the user's, own count at the limit | press chip | oldest own removed, new added | the same (D1) |
| Chip the user's | press chip | remove; nothing plays | remove; nothing plays |
| Chip, reactors readable | long press / secondary click | popup of that reaction's reactors | the same popup |
| Chip, reactors not readable | long press / secondary click | nothing | nothing |
| Chip, count abbreviated | hover | n/a | tooltip with the exact count |
| Reaction not the user's | choose in the strip or picker | add; flight from the slot; the menu closes | add; flight from the slot |
| Reaction the user's | choose in the strip or picker | remove; the menu closes | remove |
| Message at the distinct limit | open the menu | strip holds the message's reactions, no expand | the same |
| Message at the distinct limit, new reaction | double press | nothing (D2) | nothing |
| Custom reaction, no capability, not on the message | choose in the picker | denial on the menu's own surface | the same |
| Reactions off, or the user may not react | press a chip not theirs | denial | denial |
| Setting react, quick reaction allowed | double press | toggle the quick reaction; effect in place | the same |
| Setting react, quick reaction not allowed here | double press | nothing | nothing |
| Setting reply | double press | reply | reply (the default) |
| Pointer rests in a bubble | 300 ms | n/a | the quick reaction control shows |
| Quick reaction control | press | n/a | toggle; flight from the control |
| Quick reaction control | pointer stays 25 ms | n/a | grows into a vertical list |
| Pending choice shown | another picture arrives | overlay applied over it (D3) | the same (D3) |
| Pending choice shown | the server refuses | the overlay goes, chips show the server's picture (D3) | the same (D3) |
| Visible message | time passes | nothing asked (D4) | nothing asked (D4) |
| Unread reaction, chips row comes into view | visibility | read; one effect, of the newest unread reactor's reaction (D11) | read; one effect on each chip with an unread reactor |
| Unread reactions control | press | scroll to the oldest unread (D5) | the same |
| Unread reactions control | long press / secondary click | menu of one entry, read all | the same |
| Flight running | the chat scrolls | the landing place follows | the same |
| Flight or effect running | another reaction anywhere | the running one fades out in 150 ms | one per chip, several at once |
| Motion off | add a reaction | no flight, no effect | the same (D6) |
| Fast presses | strip | presses within 300 ms of the first are dropped | the same (D7) |
| Fast presses | chip | every press is applied; the log sends the last set once | the same |
| Chips change | any | appear, leave, move and count roll animate | instant (the reference has none) |
| Right-to-left | layout | the row mirrors, counts stay left-to-right (D8) | the same |
| Reactors of a message | menu row | a page inside the menu | the same page (D9) |

- **D1.** The desktop client removes the newest own reaction (`DMR:1958-1987`),
  the other three the oldest. The research could not confirm the desktop
  order on a real account, and one tap policy is worth more than that one
  cell.
- **D2.** The Android client removes the old reaction and then refuses the
  new one (`MO:12782`, `MO:12820`), which loses the user's reaction. That
  is a defect, not a rule.
- **D3.** The Android client lets another picture erase a pending choice
  and ignores a send error (`MO:4152-4177`, `SMH:4038-4043`). The desktop
  client drops pictures while it sends and never reverts
  (`DMR:2184-2187`, `DMR:1524-1526`). The overlay is the iOS client's
  model and is stricter than both; it is what a user expects.
- **D4.** Rule 10.
- **D5.** The Android client scrolls to any locally known unread
  (`MC:786-846`, no order). The iOS and desktop clients go to the earliest.
- **D6.** Only the Android client has the switch (`REO:757-760`). One rule
  for both families.
- **D7.** The desktop client's only strip guard is 300 ms after show for a
  secondary button release (`SEL:50`). The phone's guard is applied to both.
- **D8.** The Android client does not mirror the row (`CMC:13492-13497`).
  The repo's rule (ADR 031) is that rows mirror.
- **D9.** The desktop client opens a submenu of people and a separate
  section with tabs (`WRA:1371`, `history_view_reactions_list.cpp`). One
  page for both families keeps one component.
- **D10.** Not a deviation from the reference but from the spec, which says
  "second down within 220 ms of the first up". The Android client's detector
  posts its single tap with the first **down** (`GestureDetectorFixDoubleTap.java:273`)
  and takes a second press for a double tap only while that message still
  waits (`:260-264`); its other check, against the first up (`:419`), can then
  never fail. So a first press held 150 ms leaves 70 ms for the second, and
  one held past 220 ms is a single press as it lifts.
- **D11.** Also from the spec, which says "on each chip that had an unread
  reactor". The Android client plays one effect a message, of one recent
  reactor (`CA:16767-16773`, `MessageObject.java:722-727`),
  and has one overlay at a time, so a phone's chat runs one: of several
  messages read together the last one started is seen. The desktop client's
  runs belong to their chips.

### Motion and metrics

The spec holds every value with its citation. The load-bearing ones:

| What | Phone | Desktop |
| --- | --- | --- |
| Chip height, gap | 26, 4 (`RLB:351-425`) | 22, 4 (`HVR:356`, `HVR:408`) |
| Reactor pictures in place of a count | a direct chat always; a group when the message has at most 3 reactions (`RLB:257-284`) | the same rule (`HVR:945-976`) |
| Count abbreviated | from 1000 (`RLB:908`) | from 10 000 |
| Chip appear / leave | scale 0.5 ↔ 1 with alpha over the row's 250 ms change (`RLB:467-483`, `CLIA:47-48`) | none |
| Count roll | 430 ms, changed digits only (`CV:195-258`) | none |
| Flight | 350 ms, straight, to a 20 picture (`REO:388-391`) | 300 ms, parabola 50 above (`FLY:23`, `FLY:358-394`) |
| Around effect | 80 square, starts at 70 % of the flight (`REO:472`) | 64, starts on landing (`FLY:139`) |
| Chip picture hidden during the flight | only when the chip is new and the user's (`RLB:1267`) | a new chip; an existing one is not drawn as chosen until landing (`HVR:485-501`) |
| Double press window | 220 ms, from the first press's down (`GestureDetectorFixDoubleTap.java:28, 273`, D10) | the platform's double click |

### The strip and the full picker (amended 2026-12-25)

The picker is the phone client's window over the menu, not a panel of its
own look. `RCL` is `ReactionsContainerLayout.java`, `CEW`
`CustomEmojiReactionsWindow.java`, `SAE` `SelectAnimatedEmojiDialog.java`,
`ETS` `EmojiTabsStrip.java`.

| What | Phone |
| --- | --- |
| Strip | 304 x 48, 8 in at either end; slots 36, the painted picture 29 (its slot's box is 34: `RCL:1548-1565, 2011-2013, 2630-2631`) |
| Pull | over 42; each slot moves its share of 46, so the pitch shrinks evenly; the next picture grows from a dot; the surface and the control's disc grow 6 up and down; past 0.95 it opens (`RCL:293-341, 833-865, 1009-1083, 2526-2566`) |
| Picker | 300 square, 2 in from the strip's start, its first row on the strip's line, corners 24 to 8 (`CEW:383-425, 835-841`) |
| Opens, closes | 450 ms on an overshoot of 0.5, after 50, the page whole and its cells one row after another; 350 ms after 30, the page fading (`CEW:309-314, 382-528`) |
| Cells coming in | a row, and the tabs, start as the surface reaches their middle: 350 ms from nothing on an overshoot of 1; titles do not scale (`CEW:566-637`) |
| The menu under it | the card fades with the way, by its glass's own opacity; the scrim stays (`RCL:1567-1573`) |
| Pictures | from the slots, as the pull left them, to their cells; one with no cell fades, the control fades and shrinks with the end (`CEW:950-1096`) |
| Tabs | 36, pinned, a line under them at all times; tabs 30, 3 apart, 5 in, a pill with corners of 8 (`SAE:647-759`, `ETS:479`) |
| Search field | a row of 52, its pill 36 high, 8 in at the sides and 11 down (`SAE:1130, 5189`, the top as recorded) |
| Cells | (300 - 10) / 8 = 36.25 square, the painted picture 2.75 in; a chosen one 0.84 on a box with corners of 4 (`SAE:787, 2360, 3327-3469`) |
| Titles | 30 high, 14, in the middle (`SAE:2190, 2958-3000`) |
| A search | after 425 ms; the page stays until its results, then rises over the tabs in 160 ms and shows them over 320 ms, with no title; nothing found is said in the middle (`SAE:892-913, 1539-1598`) |
| Keyboard | moves the picker, 16 over it, and changes no size (`CEW:333-351`) |

- Every number is a default of `ReactionPickerLayout` or
  `ChatMessageMenuStripLayout`; a host's own are in its `ReactionStyle`, the
  strip's with its picker's.
- **One picture.** A cell of the set draws the set's `idle` content (else
  `appear`, else `still`), in every section and in a search, and so does the
  strip's picture on its way. At rest both read the `still` role.
- **The picture given back (amended 2026-12-25).** A closing picker says
  which pictures it gives back and how they are decoded
  (`ChatMessageMenuReturn`). The strip's picture attaches to that content,
  decoded alike, with a profile that does not loop, in the frame the picker
  goes: one playback, which ends its pass and rests on the first frame. The
  phone client keeps one view for both and stops its loop at the first frame
  (`RCL:2344`, `checkPlayLoopImage`).
- **What plays in the strip.** An emoji of the set: its appearance once, then
  it rests. A custom emoji: on and on. The phone client asks the whole list
  (`allReactionsIsDefault`, `RCL:604-609`): one custom reaction in it has the
  set's emoji play on too. Ours goes by each reaction.
- **Every cell in view plays.** There is no cap on how many. A custom emoji
  nothing describes (a recent one) is taken to play. The phone client plays
  all too, unless the user turned the animations off
  (`SAE:3530`, `FLAG_ANIMATED_EMOJI_KEYBOARD`).
- **The packs' tabs** are the panels' `EmojiCategoryStrip` with one tab of
  the host for the reactions. The first version had none.
- **D12.** The phone client moves the picker for the keyboard over 250 ms
  from its last height. Ours goes with the keyboard frame by frame where the
  host tells of it: `ReactionPicker.keyboard`, a plain listenable, so
  `chat_ui` needs neither a plugin nor `panel_presentation`. Without it the
  view's insets are used, with the 250 ms.
- **D13, reopened 2026-12-25.** A pack shows whole. The phone client folds
  only the packs it suggests, never the user's own (`SAE:4092-4156`), and our
  picker has only the user's own. The first version folded every pack to
  three rows. The fold stays for a host that wants it:
  `ReactionPickerLayout.packRows`, its last cell a pill with how many more
  there are, a press opens the rest (`SAE:3190-3215`).
- **D14, closed 2026-12-25.** The cells come in as the surface reaches them.
  A host turns that off for a weak device with `ReactionPickerLayout.cascade`
  null, which is the phone client's other form.
- **Frames.** The strip, the way in and out and the cells' coming in are pure
  functions of the progress and the time (`ChatMessageMenuStripFrame`,
  `ReactionPickerPath` with its `ReactionPickerFrame`,
  `ReactionPickerCascade`), in the reference's order of computation; the
  widgets draw what a frame says.
- **D15.** The search field's row of categories is not there: its groups,
  their icons and their emoji come from the phone client's server
  (`StickerCategoriesListView.java:917-1000`), and we have no such data.
- **D16.** The two small bubbles the phone client draws under the strip
  (`RCL:902-971`) are not there.

### Reactors and unread reactions

- The list of reactors is one paged seam: message, optional reaction,
  cursor. The menu row opens a page inside the same menu with a way back.
  Tabs (all, then one per reaction with its count) show only when the
  message has more than 10 reactions of more than one kind
  (`CA:32025, 32046-32058`). A long press on a chip opens a separate popup
  for that reaction with no tabs (`CA:46043`). A row reports "open this
  user" to the host.
- A reaction to the user's own message that they have not seen is unread:
  a mark on the recent reactor in the picture. The chat's count is the
  server's. A control above the scroll-to-end control shows the count. A
  message whose chips row comes into view is read, by an action in the
  log, and its chip plays the around effect once. The action names the
  messages seen, not a watermark (a newer message seen first must not read
  an older one's reactions), so the log joins two pending ones by union. A
  read named again while the last one is in its call goes behind it: a
  reaction may have come in between. Reading the chat's messages, by a read
  mark or from the chat list, reads no reaction.
- The count shown is the server's less the reads made here that it does not
  hold yet. A read is held until the update log told its message's reactions
  as seen and the next count, not until any fall of the count: another
  message may lose its reaction meanwhile. Only a read the log never tells
  (refused, or read on another device too) goes by time, 3 s after its
  answer. A reaction that comes while "read all" is on its way is read on
  its own, since the server may have taken that call before it. The
  controller, the sight and the control are in `chat_ui`; the host gives
  them its visible band, its scroll, its action log and the log's reactions.
- The way to a message taller than the chat goes on down to its chips: by
  its top it would stay unread, and the next press would go to it again.

### Backend contract (the example's server)

The host's `AccountReactions` (`backend/backend.dart`) names it, with the
senders of `AccountMessages`; both servers of the example implement it.
One function sets the user's set on a message and checks the chat's mode,
both limits and the custom capability, refusing with a typed reason. The
picture is built per receiver and written to the update log as its own
kind. A paged function lists reactors. A function reads reactions of given
messages, and one reads all of a chat. `unread_reactions` is counted from
the rows.

## Deferred

- Paid reactions; reactions as tags of the saved chat.
- The held, enlarged reaction and full-screen effects.
- The chat administrator's screen for the allowed reactions (the mode is
  set by seed or the debug sheet).
- Who has seen a message, in the reactors list.
- The unread mentions control (the unread reactions control leaves room).
- Notifications of reactions: the next spec. A sync commit with a new
  unread reactor is the point it will read; the reactor carries the user,
  the reaction and the time.
- The iOS client's own curves and chip metrics.
- Recents and the quick reaction synced across the account's devices.
- Chips on service rows; a strip over a selection of several messages.

## Alternatives rejected

- **Deltas** ("this user added this reaction"). Cheaper on the wire, wrong
  after one missed update, and no reference does it.
- **Rewriting the picture for a pending choice** (the Android client). A
  refusal then needs the old picture back, and another user's update in
  between loses the choice.
- **Any unicode emoji as a reaction.** Nothing technical forbids it here,
  but counts then spread over thousands of emoji and the picker has no
  shape to follow.
- **A server list of top reactions.** The recents store's frequency order
  gives the same strip on one device; the seam can be swapped later.
- **Polling visible messages.** Needed by clients whose update stream does
  not carry per-user pictures for every chat. Ours does.
- **Chips as host code.** The row's layout feeds the bubble's size, the
  flight needs the pictures' places and the transitions need the last
  drawn order. Three hosts would write that three times.
- **One motion preset for every platform.** The desktop client has no chip
  transitions and a different flight. A phone preset on desktop would look
  foreign there.

## Consequences

- `ChatMessageMenuConfig.reactions` changes type; every host passes
  **reactions**.
- The example's demo chips row is removed.
- The cache's schema takes one step; the group is disposable (ADR 051), so
  a failed step drops it.
- Each new surface (reactors page and popup, picker, the control's menu)
  goes through the chrome's own surfaces with a text root.

## Amendment 2026-12-25: the first device round

Rule 8 and the reactors popup change; the rest stands.

1. **A role `activate`.** The first version left out the content a chip's
   picture plays as its reaction is chosen. A phone and a desktop now play it
   once, enlarged, in the chip (`RLB:1240-1310`, `RLB:1590`): it starts as
   the flight lands, or with the effect in place, and fades into the still
   in 200 ms. The Android client plays an asset with its own margin in a box
   twice the picture; a set without such assets swells the picture instead
   (`ReactionActivationMotion.swell` 1.45, `.framed` for the other).
   Custom emoji do nothing more.
2. **One artwork for a reaction.** `still` is a frame of what `appear`,
   `idle` and `activate` play, as the Android client takes its still from
   the last frame of the centre animation. A surface asks the set for
   `still` and falls back to the reaction's own key; it never draws the
   unicode glyph past the set.
3. **The effect of a set emoji on a phone** without `around` content is a
   burst of twelve small copies out of the chip's picture, up in 230 ms and
   down past the chip by 1.2 s. The seven large copies of rule 8 are the
   Android client's for custom emoji only; the asset it plays for a set
   emoji is not ours to ship.
4. **The reactors popup** has no margin of its own around the list. On a
   phone the chat behind it is the scrim's blurred still, without a dim
   (`CA:18753-18765`), with the chip left sharp by a hole in it, and the
   reaction plays at 140 over the chip or the card (`RLB:552-590`). Where
   the room above is short the picture is made smaller; the Android client
   lets it leave the screen. A desktop has neither.
5. **Measures are a host's.** `ReactionStyle` by its scope holds the
   policies' measures and times; the reference's are the defaults. The
   phone's row starts 2 before the text and 5 under it.
6. **Colours.** On a dark palette a chosen chip in the user's own bubble is
   white with the text in the bubble's colour, on a desktop too: the desktop
   client's blue is for a dark blue bubble, not for one in the accent.

## Amendment 2026-12-25: chips and flight as the draw code

The phone's chips and flight are ports of the Android client's draw code: a
frame function gives every rect, scale and alpha, and the widget paints it
(`ReactionChipFrame` under `ReactionChipBody`, `ReactionFlightPolicy.frameAt`
under the overlay). This replaces points 1 (on a phone) and 3 of the first
device round.

- **Chips.** The pill, the picture, the count and the people's pictures fade
  each by its own alpha; people come from nothing, not from half, and cut a
  ring of 1.67 out of the ones under them.
- **Flight.** The picture's top left moves, not its middle, and lands on the
  chip's picture.
  It starts with the message's change; only a double press waits 50 ms, for
  its effect.
- **The played picture** on a phone is, as a preset, the content in a box
  twice the still, then a 200 ms fade. A desktop keeps its swell. Content without a margin is
  made up for by a style value (`ReactionActivationMotion.framed`'s
  `artwork`), not by a motion of its own.
- **The effect** without `around` content is, as a preset, the client's seven
  copies for every reaction. The burst of twelve imitates an asset that is
  not ours.
- **The bubble** cuts its row at the painted bottom alone.

Where this stays apart from the client, on purpose:

| Ours | The client | Why |
| --- | --- | --- |
| A change that interrupts another goes on from what is drawn | Starts again from the last targets | No jump |
| Times are in milliseconds | The flight, its fade and the played picture's fade advance 16 ms a drawn frame, so on a 120 Hz screen they run twice as fast | The same time on every screen; `ReactionStyle` shortens them |
| One picture all the way of the flight | Crossfades to the still over the last part | The slot, the flight and the chip draw the same content |
| Right to left the chip is mirrored | It is not | The app's direction |
| A press shows an ink besides the give | The give alone | Every control has press feedback |
| A flight lands as large as the chip's picture, 24 for a custom emoji, and the effect is around its middle | Lands 20 wide at the corner of the 24, the effect 2 off the middle | It jumped by a fifth as the chip took over |
| The user's own reaction keeps its disc as it fades in over a picker closed from a scrolled grid | The disc is there only once the strip is | The strip draws it at the hand-over |
| By default a phone's chip swells its picture (`ReactionActivationMotion.swell`) | Plays the content in a box twice the still | The maintainer's choice; the client's is `.framed()` |
| By default a set emoji throws a burst of twelve copies (`ReactionThrow.burst`) | Seven large copies for every reaction | The maintainer's choice; the client's is `ReactionThrow.spread` |

### The hand-over at the landing

A flight's picture and the chip's are one picture: the last rectangle of
`ReactionFlightPolicy.pictureAt` is the still rectangle of
`ReactionActivationMotion.frameAt`, for both motions and both sizes of
picture, and a table test holds them equal.

- **A custom emoji** plays on its way, as the client's does, and the chip goes
  on with the same decoded animation (`ReactionFlightTarget.flown`,
  `ReactionPicture.decoded`): one cache entry has one playback position. Until
  then the flight drew a still and the chip a decode of its own, at whatever
  frame that was left. A chip built again decodes for its own size.
- **A set emoji** is held still on its way, as the client's is, and plays from
  its first frame, which is the still's, once the chip has a frame of it.
  Each activation rewinds its content.
