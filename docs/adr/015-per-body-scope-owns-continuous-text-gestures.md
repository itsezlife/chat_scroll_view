# ADR 015: Per-body scope owns continuous text gestures

**Status**: Accepted  
**Date**: 2026-09-13  
**Amended**: 2026-12-26 (audio, proposed) — a body part of a non-text body may claim a horizontal drag after the slop; the viewport's span gesture and the list's scroll yield to it; not offered while **message selection** is active ([ADR 063](063-audio-in-the-chat.md), [ADR 047](047-message-media.md) amendment); see the amendment at the end  
**Relates to**: [ADR 013](013-viewport-owns-markdown-text-selection.md), [ADR 003](003-viewport-owned-span-gesture.md), [ADR 012](012-cross-platform-selection-policies.md)  
**Amends**: ADR 003 — when long-press routes to **text selection**, the viewport does **not** keep that pointer; it yields so the per-body markdown selection scope can own the continuous press. A second case (2026-12-26, proposed): a body part's horizontal drag.

Engine ownership of **text selection** (ADR 013) means the public facade, **selection policy**, document registry, and **span vs text** routing — not that the viewport’s span long-press recognizer must drive character ranges. Continuous in-bubble text gestures (mobile long-press → word → drag-extend, handles, adaptive toolbar; desktop mouse drag / double-click / triple-click) are owned by the per-message markdown selection scope that mounts with each selectable body. The chat list is still not wrapped in a list-wide library scope as the chat authority.

Under mobile **selection policy**, the viewport **gates** message-then-text: on pointer-down, if the hit would route to text (already **message-selected** body text while text is inactive, the live **text selection subject**, or another selected body’s text for retarget while text is live), it does not register its long-press for that pointer. The scope’s content-gated touch long-press wins, stays live for drag-extend, and shows chrome. The facade **adopts** the **text selection subject** from the first non-collapsed markdown range. While several messages are message-selected, every selected mounted body may expose a surface (including while text is live) so retarget stays continuous; adopt / Select All prune the shared registry to the subject only. Handle / drag hits that briefly commit a cross-document range restore the last on-subject range (do not clear text and do not pin endpoints to document edges). Touch consecutive-tap word/block entry stays off; mouse multi-click remains desktop. Programmatic `enterTextSelection` stays for hosts/tests and is not the mobile gesture hot path. Single tap still dismisses text and keeps membership (viewport idle-tap path).

## Considered options

- **Viewport keeps the long-press and one-shots a word** — rejected: drops drag-extend, forces `enableTouchGestures: false` workarounds, dead chrome under multi-select.
- **Viewport reimplements the full text helper** — rejected: duplicates the markdown scope; high cost, weak parity.
- **Per-body scope owns continuous text gestures; viewport only gates and adopts** — accepted.

## Amendment (2026-12-26, audio, proposed): a body part's horizontal drag

A non-text body ([ADR 047](047-message-media.md)'s cell) may declare, for
one of its **body part hits**, that a horizontal drag starting on that part
is the body's. The first case is the waveform of a voice row, whose drag
seeks.

On pointer-down the viewport hit-tests the body part as it does for a tap.
If the part claims the drag, then once the pointer has moved past the usual
slop and the move is horizontal, that pointer is the body's: the viewport
does not keep it for a **span gesture**, and the list does not scroll with
it. The body receives the drag's start, its updates and its end or cancel,
and the viewport interprets none of them. A move that is vertical at the
slop is the list's scroll, as anywhere. A press that never moves is not
claimed: tap, long press and the message menu go the ways ADR 047 fixed.

The claim is **not offered while message selection is active**. There any
tap on media toggles the message and drag-select is list-level (ADR 047);
the part's claim is ignored and the drag is the list's.

Text bodies are not touched: continuous text gestures stay the per-body
scope's, and a text body cannot make this claim.

The viewport still owns no body's meaning. It learns only "this part takes
a horizontal drag"; what the drag does (begin scrub, fractions, end scrub,
live or on release) is the body's and its policy's.

This reverses nothing. In [ADR 003](003-viewport-owned-span-gesture.md) an
unclaimed long-press on a **selection-allowed** message still starts a span: a
press that does not become a horizontal drag is still unclaimed. In
[ADR 047](047-message-media.md) "nothing else in the viewport changes" gains
this claim as its exception.

### Options considered for the drag

- **A plain gesture detector on the waveform** — rejected: ADR 047 has no
  plain detector owning taps in a cell; a detector would race the
  viewport's long press and the list's scroll outside one arbitration, and
  could not be switched off by message selection in one place.
- **Seek by tap only** — rejected: the reference seeks by drag on every
  platform that seeks on the row (V-29).
- **The body part claims the drag; the viewport yields after the slop** —
  accepted.

### Settled while building

- **The claim is an object on the hit** (`ChatInlineHit$BodyPart.drag`, a
  `ChatBodyPartDrag`), not a third role and not a flag. The role is about the
  tap, and one place can both take a tap and a drag (Android's waveform: a tap
  plays, a drag seeks). A flag would leave the drag's events to a broadcast to
  every body; with the object the viewport calls the part it hit and nobody
  else. It has the slop, whether a mouse holds at its press, and `start` (the
  press and the present place), `update`, `end`.
- **A body whose taps mean the row's tap still claims.** The hit is named by
  its tap (`content` on Android's waveform); the claim comes with the place.
- **Other horizontal gestures.** The claim is offered before the viewport's own
  recognizers, so it goes first when several pass their slop in one move, and
  before everything round the list (a page swipe, the route's back swipe). A
  part whose own slop is longer than the device's still wins the pointer at the
  device's, where a page would take it; the part hears of the drag at its own,
  and a pointer lifted between the two is the tap. A
  detector a host puts inside a row would hear the pointer earlier; rows must
  not have one (the viewport's rule since ADR 003).
- **A mouse may hold at pointer-down**, as the claim says
  (`startsAtMousePress`; the row policy's `MediaRowSeek.holdsAtPress`: the
  desktop's voice row, the web's voice and audio rows). Its click is then the
  drag's start and end, never a tap: one path for both, as on the references. A
  secondary press stays the menu's and a finger always waits for the slop.
- **Not offered** besides message selection: on a press that caught a fling,
  and on one under a tap barrier. Message selection that begins under the press
  takes the offer back.
- **A drag that is won dismisses a text selection in another message**, as a
  tap on the part does.
- **It always ends**: a pointer taken away and a viewport that goes both come
  as `end(cancelled: true)`; the row then lets go of the player and moves
  nothing.
- **A drag may begin at any pointer's press and go in any direction**
  (`startsAtPress`): a drag round a paused round video's ring. The place is
  small (the ring's band) and the item is paused, so the list loses nothing it
  would be scrolled by, and waiting for a sideways slop would lose every drag
  that leaves the ring's side vertically. A tap on the ring is that drag with
  no move in it.
- **A press that stays has a claim of its own** (`ChatBodyPartHold`, on the
  same hit): hold to scan on a playing round. It is a second object, not a
  form of the drag: one place offers both, and what comes of the press is
  decided by the long-press timer, which stays the viewport's. The claim goes
  before the host's long press and the span, says itself whether it takes the
  press, and is not offered in message selection, so a round is selected by
  the middle of its picture and scanned at its sides.
