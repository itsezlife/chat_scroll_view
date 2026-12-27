# ADR 012: Cross-platform selection policies

**Status**: Accepted  
**Date**: 2026-09-12  
**Updated**: 2026-09-12 (engine-owned mobile routing; membership/retarget as
this policy; inline hits; deferred desktop drag-out promotion); 2026-10-18
(desktop: every body stays live while text is active; the range suppresses
inline activation only in its own message); 2026-10-18 (every text body is
under the policy, the emoji-only text layout included); 2026-10-19 (status
chrome: the desktop click on an emoji-only message's time selects it, as the
reference does); 2026-11-12 (native-media-ffi ticket 215: in message
selection a hit on a body that is not text toggles the message on desktop
too)  
**Supersedes**: [ADR 010](010-message-then-text-selection.md)

Chat-list **message selection** and **text selection** are two modes under one
domain model. How they nest, enter, dismiss, and behave on Copy is a
**selection policy**, not a universal mobile rule. Long-press routing into
text vs **span gesture** is engine-owned under the active strategy — not a
host **span yield** predicate as the named entry mechanism.

Hosts supply the policy (sealed strategy variants, e.g. `$Mobile` / `$Desktop`);
default maps OS family (iOS/Android → mobile; desktop → desktop; a browser
by the device under it, see the 2026-11-12 amendment). Copy
success is observable via typed listeners and an optional callback; **copy
feedback UI** stays app-side. Conditional `_vm` / `_js` imports are only for
real native/web spirit forks — not for splitting these pure-Dart policies.

Character-range **text selection** stays one message. At most one **text
selection subject** at a time.

## Mobile (`$Mobile`)

Message-then-text: first long-press on a row enters **message selection** (and
may start a **span gesture**). A further long-press on body text of an
already-selected message enters **text selection** on that subject. Idle
long-press on body text still enters message selection first.

On text entry, this policy **preserves** the selected set of messages intact.
Text selection nests under message selection without destroying other selected
messages.

| Cause                                      | Text selection      | Message selection           |
| ------------------------------------------ | ------------------- | --------------------------- |
| Tap / Back dismiss text                    | clear               | keep existing set           |
| Copy success                               | clear               | clear mode                  |
| Clear / empty message selection            | clear               | clear                       |
| Reposition range within current subject    | move range          | keep existing set           |
| Long-press another selected message’s body | move to new subject | keep existing set           |
| Long-press an unselected message           | clear               | select message / start span |

Retargeting across selected messages while text-active moves text selection to
that subject without mutating message selection. Long-press on an unselected
message preserves message-then-text by clearing text selection and starting
message selection / span gesture.

## Touch text-only (`$TextOnly`)

Added 2026-10-29 for hosts that never want **message selection** (an AI chat:
copy a reply's text, nothing else). Mobile gesture timing (timer long-press),
desktop entry rule: `allowsTextEntryWithoutMessageSelection` is true and
`allowsMessageSelection` is false, so the viewport adds no long-press
recognizer and the per-body scope owns the press. A long press on body text
starts a word range with no prior membership. Enter membership clears (the set
stays empty); nothing nests; no gutter, shift or check; idle primary tap does
not open message chrome; a live range owns every tap (mobile suppression
scope); Copy clears the range. Links, pills and inline taps work while no
range is live; a long press on a link/inline-code span starts no range unless
that body is already the subject. The policy alone is enough: the host needs
neither `ChatSelectionAllowed.none` per message nor a custom controller beyond
`ChatSelectionController(policy: const ChatSelectionPolicy.textOnly())`.

## Desktop/web (`$Desktop`)

Direct character-range entry: press+drag (letter / word / paragraph by click
count) on bubble text, with no prior **message selection**. Text-active and
message membership are **mutually exclusive**.
Pressing a body arms it as the **text selection subject** on pointer-down, so
text is active almost permanently: every other body therefore keeps its
selection surface while text is active (text cursor, inline hits, the scope's
mouse recognizers). A surface only on the subject would leave every other
message dead until the subject was dismissed (a click elsewhere or Esc), which
is the stuck-pointer defect this clause closes. Settled **message selection**
does not allow starting character-range text selection;
inline link/code activation may still fire without clearing membership.

Desktop gestures are drag-distance driven (`startDragDistance`), without a
timer-based long-press. The message menu on desktop is triggered by
secondary click (right-click), not a primary left-click tap.

| Cause                         | Text selection  | Message selection |
| ----------------------------- | --------------- | ----------------- |
| Tap dismiss text              | clear           | already empty     |
| Copy success                  | keep range      | already empty     |
| Enter text                    | move to subject | clear set         |
| Esc                           | clear if active | else clear set    |
| Press text in another message | new subject     | clear             |

**Accepted, deferred past foundation:** while dragging a text range **outside**
the subject bubble during a continuous hold, the interaction temporarily
promotes to **message drag selection** (`updateDragSelection`), visually
overlaying text selection. Moving the cursor back into the origin bubble during
the same hold restores text selection (`clearDragSelection`). Releasing outside
commits message selection (`applyDragSelection`), locking out further text
selection until message mode is dismissed. Omission from the foundation cut is
not a policy rejection.

## Every text body is under the policy

The strategies above apply to every body that registers a text model, not to
the markdown body alone: the text layout of an emoji-only message
([ADR 036](036-emoji-only-message-presentation.md)) enters, nests, retargets and
dismisses by the same rules (mobile message-then-text with one emoji selected
by a long press, as Android's emoji span rule; desktop direct press and drag),
and the desktop stuck-pointer clause covers it: pressing it arms it and leaves
every other body live. A body that is not text (the single-emoji sticker) never
enters text selection under either strategy. Desktop and iOS Telegram do not
select their large emoji; the viewport does, as the product asks, and
`ChatEmojiBody(selectableText: false)` restores their rule.

## Status chrome (tap barrier)

A mouse click on a message's status chrome (the time and delivery state, which
desktop shows on hover for some bodies) is not a message tap. The host wraps
the chrome in `ChatMessageTapBarrier`; the selection pointer then treats a
primary press that starts on it as no press on the message: no toggle, no span
or drag-select, no text-selection arming, no idle tap, no inline hit under it (a
pill over a sticker's corner is not the sticker).

Left unchanged on purpose: a **secondary** click still reaches
`onSecondaryMessageTap` (the context menu is the message's wherever it opens),
a tap still dismisses live **text selection**, and **touch is never barred**
(Android routes a time tap in message selection to the row like any other tap).

**What the reference does, and what this repository does.** The barrier is the
mechanism; what a click on the status then does is the host's, and the two
hosts in this repository answer differently on purpose.

| Question | Reference | Here |
| -------- | --------- | ---- |
| Click on the date / time, nothing selected | Selects the message (`ListWidget::mouseActionFinish`: `simpleSelectionChange && _mouseCursorState == CursorState::Date && !hasSelectRestriction()` -> `SelectAction::Select`, after `clearTextSelection()`; `history_view_list_widget.cpp:4946-4961`) | Emoji-only message: selects it. Ordinary bubble: nothing |
| Click on the date in message selection | Toggles it like any click (`needItemSelectionToggle` -> `SelectAction::Invert`, `:4911-4944`) | Emoji-only message: toggles it. Ordinary bubble: nothing |
| Drag that starts on the date | A forward drag, not a text selection (`requiredToStartDragging`, `:1905`; `Date` -> `itemOrItsGroup`, `:5372`) | Nothing starts: no drag-select, no text arming (the barrier). The forward drag is not implemented |
| Right click | The message's context menu | The same: `onSecondaryMessageTap` |
| Where `Date` is hit | `BottomInfo::textState`, the time, ticks and views of the info block (`history_view_bottom_info.cpp:213`) | The whole pill |
| Touch (Android) | Time tap acts only for an imported forward (`ChatMessageCell.checkDateMotionEvent`, `delegate.didPressTime` -> `ChatActivity` undo hint); in action mode any tap on the row, time included, selects it | A touch is never barred: in message selection it toggles the row, otherwise it is the idle tap |

The select-on-click is a **desktop-policy** behaviour: the example's emoji-only
pill answers a mouse or trackpad click with `ChatSelectionController.toggle`
(it selects, unselects, clears a live text selection and respects the cap and
`isSelectable`) and only when the selection policy does not route a primary tap
to the idle message. The click handler is a detector **inside** the barrier,
limited to mouse and trackpad: the barrier keeps the press from the viewport's
tap, so without the handler a click on the pill does nothing, and a touch must
not reach it so that the viewport's own tap keeps the mobile behaviour. A
secondary click is not that detector's, so the menu still opens.

**Ordinary bubbles stay as they were**: their time is inside the barrier and a
click on it does nothing, although the reference selects there too. The
inconsistency is recorded, not resolved: a host that wants the reference's
behaviour for bubbles gives the bubble's time the same detector.

**Hover is the row's, not the box's.** The reference shows an emoji-only
message's time while the pointer is anywhere on the message's row:
`ListWidget::mouseActionUpdate` clamps `x` to the list and finds the element by
`y` alone (`:5020-5065`), and `UnwrappedMedia::needInfoDisplay` shows the info
while `_parent->isUnderCursor()` (`history_view_media_unwrapped.cpp:727-732`). The
host's hover region is therefore the viewport's cell of the row (the example's
`EmojiRowHover`, outside the row's padding and alignment), not the emoji box.

## Copy by keyboard (both strategies)

The platform copy shortcut (`CopySelectionTextIntent`) copies what is selected,
under either policy:

- A **text selection** is copied by the viewport through the same path as the
  selection's Copy (`copyTextSelection`: `copyWriter`, the policy's Copy
  effects, `ChatCopied`). The markdown scope answers the intent itself with a
  plain-text write, nearer to the focus than any facade action, so each body
  binds the copy key to an intent of the facade's own.
- A **message selection** is copied by the host (ADR 032), which binds the
  intent above the viewport and the composer. The viewport keeps the focus on
  a live message selection (`ChatKeyboardShortcuts`), re-asking after the
  frame because a host may release its composer's focus after the wrapper's
  listener ran.
- A focused composer with a selection answers first; with none, its copy is
  disabled and the intent goes on to the host.

The format of a copy of several messages is the host's, per policy: `$Desktop`
writes `[time] Name: text` lines a newline apart for several and the text alone
for one (Telegram Desktop, `HistorySelectedItemsText`); `$Mobile` writes
messages a blank line apart with a `Name:` line where the sender changes
(Telegram Android, `ChatActivity` copy and `getMessageContent`). Telegram iOS
has no Copy for a selection of several messages.

## Copy confirmation and what a copy leaves selected (both strategies)

Neither is the trigger's: the shortcut, the selection bar, the message menu and
the text selection's own Copy end the same way within a policy, as in the
reference clients. The viewport reports a copy (`ChatCopied`, whose `origin`
tells a text selection from code) and owns what its own copy leaves selected
(`applyCopySuccess`). A host that writes the clipboard itself (a message
selection, a menu row) ends the selection the same way by calling
`selectionPolicy.applyCopySuccess`, so the two never disagree. Whether the host
confirms with a toast is the host's: the example's `ChatCopyFeedback` is one
implementation.

| Copy of            | `$Mobile` toast / selection after          | `$Desktop` toast / selection after |
| ------------------ | ------------------------------------------ | ---------------------------------- |
| selected messages  | toast / message selection ends             | none / kept                        |
| selected text      | toast / text and message selection end     | none / range kept                  |
| a link             | toast / unchanged                          | none / unchanged                   |
| code (tap)         | toast / unchanged                          | toast / unchanged                  |

Android: `ChatActivity` action-mode Copy toasts and always ends the selection
(`:3722-3724`); selected text ends the text and the message selection and toasts
(`TextSelectionHelper.copyText`, `onTextCopied`); the menu's Copy, a link and
code toast. The Android system shows its own clipboard toast from API 32 on
(`AndroidUtilities.shouldShowClipboardToast`), and the app then adds none. iOS
copies selected text silently and cancels the selection
(`ChatController.swift:4318`, `TextSelectionNode.swift:773-774`), a divergence
from Android recorded here, not followed; its menu Copy toasts. Telegram
Desktop writes the clipboard and shows nothing for every text and message copy,
keeping the selection (`HistoryInner::copySelectedText`,
`ListWidget::copySelectedText`, `copyContextText`, `AddCopyLinkAction`); only a
click on code toasts (`MonospaceClickHandler::onClick`, `copyPreOnClick`).
The selection bar's Copy and the menu's Copy code have no desktop counterpart
(unverified): they follow the nearest row, "Copy selected items" and the click
on code.

## Inline hits (both strategies)

Link activation and code/pre click-to-copy (or host callbacks for those) are
first-class against idle-tap dismiss. Under mobile policy, **message
selection** or a live **character-range text selection** suppresses *all*
inline activations (links, inline code, fenced COPY chrome) so row toggles /
range ownership win. Under desktop/web policy, inline activation stays live
during **message selection** alone and during arm-for-entry; a live
character-range suppresses inline activation only inside its own message (the
**text selection subject**). A link or code chrome in another message
activates, and dismisses the range as any click away from it does. Idle link and code taps
still activate.

A body that is not text (a sticker, a GIF, an emoji-only body: a body
registered with `putNonTextBody`) is the message itself, so in **message
selection** its hits (`ChatInlineHit.sticker`, an emoji-only body's
`ChatInlineHit.embed`) do not activate under either policy: the click falls
through to the toggle, as on a text message. Telegram Desktop does the same:
its media answer `toggleSelectionByHandlerClick` with true, while a text link
does not.

## Considered options

- **Android-only forever (ADR 010 as universal law)** — rejected: Desktop/web
  entry and Copy/dismiss contradict message-then-text and Copy-clears-mode.
- **Two unrelated controllers / hosts** — rejected: duplicates lifecycle and
  drifts glossary.
- **Pointer-kind policy switching** — rejected as default (surprising on
  phone + mouse); hosts may still override.
- **Cross-platform modes + host-overridable policy strategies** — accepted.

## Amendment: a browser takes the policy of its device (2026-11-12)

Native-media ticket 208. `ChatSelectionPolicy.forPlatform` gave every browser
`$Desktop`, so a phone's browser was given the mouse's gestures (a drag
selects text, a secondary click opens the message menu, no timed long press)
on a touch screen. The web clients read the
device for gestures and the window only for layout ([ADR
028](028-panel-presentation.md), 2026-11-12 amendment): telegram-tt opens the
context menu on a tap and selects on Android's long press when the pointer is
coarse (`useOuterHandlers.ts`, `IS_TOUCH_ENV`), tweb opens it on a long press
when touch is supported (`contextMenu.ts`, `IS_TOUCH_SUPPORTED`).

| Area | Decision |
| ---- | -------- |
| Rule | The policy follows `TargetPlatform` alone: Android and iOS are `$Mobile`, everything else `$Desktop`, in an app and in a browser. A browser derives the platform from its user agent (an iPad that reports a Mac is detected by its touch points), which stands in for the references' coarse-pointer test. The `isWeb` parameter of `forPlatform` (and of `ChatMessageMenuPresentation.forPlatform`) is gone. |
| Window | Not read: a narrowed desktop browser is still driven by a mouse and keeps `$Desktop`, and the policy of a live facade never changes (see above), so a resize cannot swap it. |
| Menu | The presentation of the message menu stays the host's: the demo host draws a popup at the press in any browser, as both web clients do on a phone. |

## Amendment: desktop key routing (2026-11-12)

Native-media tickets 225, 226. On a desktop the scroll keys worked only
sometimes: after a chat opened nobody, or the composer's field, held the
focus, and the chat's keys (`ChatKeyboardShortcuts`) were reached only once a
click or a selection happened to focus them; the field took every arrow and
page key for itself; the host's copy action did not cover the panel.

The reference desktop client focuses its message field when it shows a chat
(`HistoryWidget::setInnerFocus`), and the history while messages or text are
selected. The field passes a key on when it cannot use it: Up / Down (and
Page Up / Page Down) go on to the history when the caret did not move
(`InputField::keyPressEventInner`: at the start for Up, at the end for
Down), and the history scrolls by them (`HistoryWidget::keyPressEvent`);
Home / End stay in the field. Its scroll area never takes the focus itself,
so its panel gets no keys; the maintainer asked for the panel under the
mouse to get them (ticket 224), and the field keeps those it edits with.

| Area | Decision |
| ---- | -------- |
| Router | The host mounts a `ViewportScrollRouter` (`viewport_scroll`) over the chat, the composer and the panel; the chat's keys register as its primary viewport, the catalogue's as its pointer viewport. The target of a scroll key is the catalogue under the mouse, else the chat. |
| Who holds the focus | On a desktop (`holdsFocus`): the composer's field when the chat shows; the router's node while messages or text are selected, and when the field is left with nothing else focused; the field again when the selection ends. A press on the catalogue gives it the focus unless a text field holds it. The chat's own node keeps the focus a message selection gives it. |
| Copy and Escape | The host's copy action covers the router, so Cmd / Ctrl+C copies a message or text selection from the chat, the composer (with no selection of its own), the router or the catalogue. Escape clears a selection from any focus (the viewport's key handler). |

| Focus | Up / Down | Page Up / Page Down | Home / End |
| ----- | --------- | ------------------- | ---------- |
| Composer field, empty | target | target | target |
| Composer field, collapsed caret at the start (Up) / at the end (Down) | target | target | field (macOS: target) |
| Composer field, caret elsewhere, or a selection in it | field | target | field (macOS: target) |
| Router's node (field left, a selection) | target | target | target |
| The chat's node | target | target | target (Home: newest, End: oldest) |
| The catalogue (pressed) | its roving focus when a cell has it, else the catalogue | the catalogue | as Up / Down |

Target: the catalogue under the mouse, else the chat. Left / Right and every
modified key stay the field's. Deviation from the reference: the page keys
always scroll (the reference moves the caret to the field's start or end
first), as the composer is a short field; Home / End scroll from an empty
field.

Amended 2026-11-12 (native-media ticket 227): on macOS Home and End
(Fn+Left / Fn+Right on a laptop keyboard) move no caret in a text field (the
platform scrolls a text view with them; the caret's line ends are
Cmd+Left / Cmd+Right), so a field with text hands them to the target too, as
an empty one does. With a draft in the composer they did nothing. Home still
goes to the newest message and End to the oldest, as before the router. No
Cmd+Up / Cmd+Down binding: the reference desktop client gives that key
(Ctrl+Up as Qt reports it on a Mac) to replying to the previous message, not
to scrolling.

Amended 2026-11-12 (native-media ticket 228): on a desktop a click in the
history (on a message or between messages) keeps the composer's field
focused, so typing goes on after it. The reference's history takes the
focus only when a text selection or a drag selection starts in it
(`HistoryInner`: `setFocus` at the first selected text and at a drag
selection's start). The host marks the history as inside the field's tap
region on a desktop; a selection the press starts moves the keys as the
router says (the router's node holds them while a selection is live). On
touch a tap on the history still lets the field go, with its keyboard.

Amended 2026-12-27: what a row does as message selection opens is one rule for
every kind of message (text, media, a round video, a sticker, large emoji):

| The message | Mobile | Desktop / web, text only |
|---|---|---|
| Another's, at the start of its line | moves by the check's slot | stays |
| The user's own, at the end (`ChatSelectionAllowed.stays`) | stays | stays |
| Any, where a wide view has one column for all | moves | stays |
| A row out of the selection (`ChatSelectionAllowed.none`: a service line, a spent view-once) | stays, no check | stays, no check |

The row is laid out once, for its whole width, and is the same element in the
mode and out of it; the motion only moves what is painted (and hit). Before, the
chrome was put around the row at the first frame and took the slot off its width
on each one, so every row in view was built anew twice and a wide one was
squeezed. Android moves the cell by 35 dp, another's only, with no measure
(`ChatMessageCell.java` 18252-18290, 23941-23950); iOS moves the item by 42,
another's only (a round also while it plays). Ours keeps 44 for all. A round of
the user's own that plays stays, as on Android.
