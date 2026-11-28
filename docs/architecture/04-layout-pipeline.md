---
type: Architecture Reference
title: Layout Pipeline
description: Ordered performLayout steps, fan-out, renormalize, clamp, and GC — including absent anchor reassignment and viewport preservation on delete.
tags: [scroll, layout, absent, anchor]
timestamp: 2026-07-05T00:00:00Z
resource: lib/src/chat_widgets/render_chat_scroll_view.dart
---

# Layout Pipeline

Source: `RenderChatScrollView.performLayout` in
`lib/src/chat_widgets/render_chat_scroll_view.dart` (approximately lines
1260–1533).

Preconditions: `childManager` wired by `ChatScrollElement.mount`; constraints
have bounded width and height (`sizedByParent` already applied size).

## Ordered steps

```mermaid
flowchart TB
  Mode[Mode selection]
  Comp[_compensateBottomPaddingChange]
  Overlay{Overlay?}
  OverlayPath[_layoutOverlayMode]
  DropOverlay[Drop prior overlay]
  JumpGC[Jump-fetch stale GC]
  NormTail[_normalizeAnchorToKnownTail]
  DelRec[Delete recovery 6b–6c]
  Fan1[Pass-1 fan-out]
  Preserve[_preserveViewportAfterDelete]
  Hold[_holdRowChromeReference 6d]
  Renorm[_renormalizeAnchor]
  TailFit[_resolveTailOrTarget]
  Align[_applyNavigationPlacement]
  Tail[Tail-pin flags]
  GapMatch[_matchExpectedBandGap]
  Clamp[_clampBoundaries]
  Fan2{Re-fan?}
  Fan2Yes[Pass-2 fan-out]
  GapMatch2[_matchExpectedBandGap post-clamp]
  GC[GC outside built]
  Fetch[Fetch scheduler]
  Pub[Semantics / publish / header / highlight / rebase]

  Mode --> Comp --> Overlay
  Overlay -->|yes| OverlayPath
  Overlay -->|no| DropOverlay --> JumpGC --> NormTail --> DelRec --> Fan1 --> Preserve --> Hold --> Renorm --> TailFit --> Align --> Tail --> GapMatch --> Clamp --> Fan2
  Fan2 -->|yes| Fan2Yes --> GapMatch2 --> GC
  Fan2 -->|no| GapMatch2 --> GC
  GC --> Fetch --> Pub
```

### 1. Mode selection

- If `dataSource.isEmpty` → empty overlay (or `none` if no `emptyBuilder`).
  Empty **always** skips message fan-out (no shimmer for phantom ids).
- Else if `hasLoadingBuilder && isInitialLoading` → loading overlay.
- Else → normal mode.

**Empty wins over loading** when both could be true (fetch resolves to `[]`
and seeds empty boundaries).

### 2. `_compensateBottomPaddingChange`

Always runs (including before overlay early exit). Shifts
`anchorPixelOffset` by `previousPad - currentPad` so on-screen content stays
fixed when the composer/keyboard inset changes. Seeds on first layout without
scrolling (initial inset must not jump). See [06-boundaries.md](06-boundaries.md).

### 3. Overlay early exit

If empty or overlay kind ≠ `none`, run `_layoutOverlayMode` and **return**.
That path GCs all messages, chunk-errors, and the floating header; builds the
overlay child; clears scroll velocity, pending delta, fling, animate,
bounceback, and drag.

### 4. Drop prior overlay

When returning to normal mode, `buildOverlay(ChatOverlayKind.none)` if an
overlay was active.

### 5. Jump-fetch stale GC

If `ChatChunkFetchScheduler.jumpFetchPending`, remove **all** message and
chunk-error children **before** the first fan-out. Otherwise renormalize/clamp
would walk stale maps from the previous anchor region.

### 6. `_normalizeAnchorToKnownTail`

Clamps a pre-mount `jumpTo` that landed past `newestKnownId` (listener gap
before attach). May `reassignAnchor` and mark tail pin.

### 6b. Absent anchor hygiene (before fan-out)

After step 6, before the first fan-out:

1. **`_recordLayoutBeforeDelete`** — when `statusOf(anchorId).isAbsent`, capture
   deleted height, anchor Y, visible band id/bottom/gap, tail flags into
   `_BeforeDeleteLayoutSnapshot`.
2. **`_reassignAnchorIfAbsent`** — move anchor to a present neighbor (tail:
   previous first, else next; non-tail: next first, else previous). Preserves
   `anchorPixelOffset` for the handoff.
3. **`_purgeAbsentBuiltChildren`** — `removeChildren` for any built id whose
   `statusOf` is absent (deactivates element + clears skip-cache).

Fan-out and `_buildMessage` also skip absent ids as defense in depth.

### 6c. Viewport preservation (after pass-1 fan-out)

When a before-delete snapshot was recorded:

1. **`_preserveViewportAfterDelete`** — computes `scrollDelta` via
   `_scrollDeltaForDelete`, applies `_shiftLayoutByScrollDelta` when needed,
   sets recovery flags, emits `layout.deleteCollapse`.
2. **Conditional refan** — when recovery is active but `_bottomBandMessage()`
   is null (mid-scroll off-screen), re-run pass-1 fan-out once.
3. **Skip renormalize** — `_skipRenormalizeDuringDeleteRecovery()` blocks
   `_renormalizeAnchor` for this pass (intentional off-screen anchor after
   delete is not scroll drift).
4. **`_matchExpectedBandGap`** — before and once after `_clampBoundaries`,
   nudge scroll so band gap matches pre-delete gap (≤ 8 logical px tolerance).
5. **Pin guards during recovery** — `pinNewest` blocked when user had
   preempted tail or was not at tail before delete; `pinOldest` skipped when a
   visible band exists. See [10-navigation-and-tail.md](10-navigation-and-tail.md)
   and [06-boundaries.md](06-boundaries.md).

Recovery flags clear at end of `performLayout`.

### 6d. Row chrome hold (after pass-1 fan-out and delete recovery)

Runs only on a pass flagged by `_rowChromeChanged`. Two inputs set it: an
`unreadBoundary` value change or listenable swap, and a moved frame of the
unread separator's transition clock (`ChatRowChromeTransitionClock`).

**Starting transitions.** On the pass that sees the boundary move from the
previous value (`_laidOutUnreadBoundary`) to the current one,
`_startUnreadSeparatorTransitions` runs before the fan-out. The old row
exits if it was laid out last frame with the separator. The new row enters
if it was laid out last frame as a loaded message. Any other row is
cancelled, so it changes without a transition. Timing and curves follow the
chat list item animator (TRACE in the unread-bar worked guide):

- The slot extent follows the 250 ms list-item move curve.
- The exit fades out over 120 ms.
- The enter fades in and scales up from 0.9 over 250 ms.

All tracks start together. A reversed leg restarts from the current frame.
`_buildMessage` hands each `RenderChatRowChrome` its frame before layout.
The legs of rows that are no longer built are dropped after GC. While
`TickerMode` is off the clock is muted: every leg ends at once, and later
changes land in one frame.

**Which rows changed.** On the boundary pass, the changed rows are the old
and the new boundary row. On later passes, they are the rows whose
transition frame moved since the previous pass. When a changed row is the
target of a still pending navigation placement that is the anchor
(`_isNavigationTargetChromeChange`), the hold is skipped: step 9 snaps the
target on every pass. The hold is also skipped when the top inset moved on
the same pass while a held placement's target is the anchor
(`_isNavigationTargetAnchored`). Step 9 re-places the target either way, so
the row chrome hold would only be a second origin writer. A held placement
is not re-placed for a row chrome change: the hold keeps its body still on
every frame, and the anchor row's top edge moves by the chrome height.

1. **`_recordRowChromeReference`** — right after step 6, before the fan-out
   re-lays out the changed rows: from the previous frame's offsets, pick the
   **reference row** (the highest built message id whose top is above
   `height - bottomPad`) and record its bottom edge relative to the anchor
   top. Skipped while an animation or a stitch freeze owns the anchor.
2. **`_holdRowChromeReference`** — after pass-1 fan-out (and after delete
   recovery's shift and refan): shift scroll so the reference row's bottom
   returns to its recorded position relative to the anchor, then re-fan
   pass 1 once when it shifted. The comparison is exact
   (`precisionErrorTolerance`), because a transition moves the chrome by a
   fraction of a pixel per frame. Silent while delete recovery is active or
   when the anchor id changed since the record.

Effect, on every frame of a transition: the bodies at and below a changed
row that is on screen or above it keep their screen Y, and the rows above
absorb the height change. A change below the band grows off screen. At the
tail the newest row stays at the band bottom. Renormalize, navigation
alignment and the clamp still run after the hold. A frame that runs while
an animation, a stitch freeze or delete recovery owns the origin records no
reference, so the owner keeps the origin.

### 7. Pass-1 fan-out — `_layoutFromAnchor` → `_fanOutFromAnchor`

Inside `_invokeChildManagerLayout`. Builds and lays out children around the
current anchor. Details below.

### 8. `_renormalizeAnchor` (unless close-path or delete-recovery skip)

If the anchor box is outside `[-cacheExtent, height + cacheExtent]`, rebase to
the topmost visible child. **Skipped** when
`_animator.isAnimating && !_animator.farAnimateActive` so close-path animate
keeps the target as anchor even when off-screen.

### 8b. `_resolveTailOrTarget`

Runs only while the armed placement is an alignment placement with a
`tailFitFraction` (a tail-or-target `jumpTo`), on the first pass whose
target is a loaded, laid-out row. Measures the span from the target's body
top (its row chrome excluded) to the newest message's bottom; a loaded
newest that fan-out left unbuilt is reached by re-fanning with the target's
body top on the viewport top. When the newest is reached and loaded and the
span is at most the fraction of the viewport height, the placement is
released and the anchor moves to the newest with the tail pin marked
(**tail**); otherwise the fraction is dropped and step 9 seats the target
(**target**). The outcome is dispatched to the controller's tail-or-target
listeners inside a layout callback. When a listener changed the
`unreadBoundary` value, this pass consumes `_rowChromeChanged`, records the
new laid-out boundary, cancels the transitions of the old and the new
boundary row, and re-fans. Steps 9–11 then lay out the new row chrome
settled, and no frame paints the old one.

### 9. `_applyNavigationPlacement`

If the armed `navigationPlacement` targets the anchor and the row is built,
snap `anchorPixelOffset` by kind: an alignment placement to
`_alignedTopForMessage`, a Center Band placement so the band ray hits its
offset. **Skipped** during close-path animate (dual-writer guard). An
alignment placement on the known newest is **released without snap** (tail
pin owns geometry), unless it is an undecided tail-or-target jump, which
stays armed until its row loads. May call `_repositionFromAnchor`.

A pending placement snaps every pass and becomes **held** once it lands on a
loaded row. A held placement snaps only when `reapplyHold` is set: the top pad
moved since the last normal-mode pass. A change of the target's row chrome
(6d) does not re-place a held target. It is released when the anchor is no
longer its target, and in step 10
when `repinBottom` hands the geometry to the tail pin. See
[alignment lifecycle](./10-navigation-and-tail.md#alignment-lifecycle).

### 10. Tail-pin flags → gap match → `_clampBoundaries`

```
tailAdvanced = _wasAtTailLastLayout && newest advanced since _lastSeenNewestId
_applyPendingTailPin()   // may set _pinTailOnJump again
repinBottom = _pinTailOnJump || (reachedNewest && wasAtTail && tailAdvanced)
_pinTailOnJump = false   // one-shot consumed
_clampBoundaries(repinBottom: repinBottom)
```

If clamp applied → `_cancelFling()`. When delete recovery is active,
`_matchExpectedBandGap(maxPasses: 1)` runs once more after refan.

### 11. Pass-2 re-fan

Re-run fan-out if `clamped || anchorId changed || navigationMoved`, or the
row slide moved during this pass. Pass-1 may
have built a long chain from an off-screen anchor; pass-2 from the corrected
anchor yields the tight set so extras fall outside `built` and are GC’d.

### 12. GC

Remove message ids not in `built` and chunk-error indices not in `builtChunks`,
except ids in `_gcPinnedDuringClosePath()` (`animateTargetId` and
the target of an armed alignment placement) so close-path targets survive
while off-screen.

### 13. Fetch scheduler

Compute `minChunk` / `maxChunk` from remaining children and chunk-errors;
`_chunkFetchScheduler.onLayoutComplete(minChunk, maxChunk)` (poll, eviction,
jump-fetch completion).

**Mid-scroll vs settle**

- While scroll is active, urgent missing/dirty chunks are requested **one
  chunk page** at a time in the scroll-velocity direction (`allowWiden:
  false`), optionally including one look-ahead chunk beyond the laid-out
  band. Growing the build zone must not cancel/restart an in-flight page.
- After scroll settles (≥ poll interval since last `markScrollActive`), the
  poll requests the **full** laid-out `minChunk..maxChunk` band (holes and
  any missed chunks).
- Hole-only refill on already-valid chunks stays interval-gated (no
  zero-delay busy-spin).
- A pinned navigation destination window stays dest-only (no contiguous
  fill from the origin layout band to the target).

Velocity for page direction comes from `markScrollActive(velocity:)` —
positive toward older (lower chunk indices), negative toward newer.

### 14. Publish and chrome

1. `_updateScrollSemantics`
2. `_publishControllerState` (boundaries, `visibleRange`, `centerBand`, `isAtTail` snapshot)
3. `_updateFloatingHeader` (may rebuild header widget)
4. `_animator.tryArmPendingHighlight` (arm when loaded+built; drop absent/error)
5. If close-path animating: `_animator.rebaseClosePathEnd` (live end offset
   after height/inset changes)

## `_fanOutFromAnchor` in detail

### Build zone

```
base = cacheExtent + extraBuildExtent
lead = (|scrollVelocity| * leadFrames).clamp(0, viewportHeight)
topExtent    = base + (velocity > 0 ? lead : 0)   // lead older direction
bottomExtent = base + (velocity < 0 ? lead : 0)   // lead newer direction
topBound = -topExtent
lowerBound = height + bottomExtent
```

Directional lead keeps a fast fling from outrunning the built range. A
host's row slide adds its distance to the extent (and the band) on the side
it draws rows in from, so the rows it shows stay built
([invariant 22](./02-invariants.md#22-the-row-slide-is-paint-only-and-keeps-its-rows-built)).

### Prefetch budget

Rows inside the `cacheExtent` band (`-cacheExtent .. height + cacheExtent`)
are always built. Past the band — the keep band and the lead — the zone is
**prefetch**: a row not yet built is built only while the layout pass is
inside its budget (30% of the frame interval, timed from the start of
`performLayout`). A row already built passes free. When the budget stops a
direction short, `_prefetchShort` is set and the next tick asks for a layout
(Tier-1 coverage, [05-tier1-scroll.md](05-tier1-scroll.md)), which builds on
from there. The tick also asks once the lead runs short while the band is
still covered (`_leadNoLongerCovers`), so the lead stays built and a band
crossing finds its rows ready.

Without the budget, the frame that finds the band uncovered builds the whole
lead at once — several frames of travel, four to seven short rows in one
frame of a fast fling. Under it that work spreads over the frames that
follow, each spending its slack, as a platform list prefetches between
frames. Tests meter it by rows instead of time
(`RenderChatScrollView.debugPrefetchRowsPerLayout`).

### Anchor resolution

1. If the anchor’s chunk is errored **and** an error builder is wired → build
   one chunk-error tile for that chunk.
2. Else `_buildMessage(anchorId)`.
3. Null build → **bail entire fan-out** (no per-message fallback on an error
   chunk — avoids a one-frame flash of per-id error UI).
4. Place at `anchorPixelOffset` via `_setOffset`.

**Absent ids:** step 2 runs only after step 6b reassignment; `_buildMessage`
returns null when `statusOf(id).isAbsent`. Downward/upward fan-out skips absent
ids via `_nextNonAbsentIdDown` / `_nextNonAbsentIdUp`.

### Downward (newer)

- Start `y = anchorTop + height`, `id = anchorId + 1` (or first id of next
  chunk if the anchor is an error tile).
- Stop when `y >= lowerBound` or `id > newestKnownId`.
- Errored chunk → one tile, advance to next chunk’s first id.
- Absent → `_nextNonAbsentIdDown` (O(chunk) skip of fully-absent chunks).
- `_buildMessage` null → **break** (host unmounted); do **not** `id++`.

### Upward (older)

Symmetric. Lower bound is `_fanOutOldestBound`:

- `reachedOldest` → `oldestKnownId`
- else → `0` (must not use loaded oldest — pagination deadlock)

### `_buildMessage`

1. `bucket = _bucketOf(id)` (`groupBy(message)` or null). The render object
   memoizes `groupBy` per message object: the bucket of a row and its
   neighbours is read on every layout and header walk, and a date bucket
   costs a time-zone lookup.
2. `startsDay = _startsDay(id, bucket)`.
3. `childManager.buildChild(id, startsNewDay:, groupBucket:)`.
4. `child.layout(fullWidthConstraints)`.
5. Write `startsDay` / `dayBucket` on parent data; **caller** sets `offset`.

### Chunk-error tiles

Stored in `_chunkErrors` keyed by chunk index. Parent data:
`startsDay = false`, `dayBucket = null`. Represent the whole chunk as one
widget when `chunk.status.isError` and an error builder is wired.

## What layout must not do

- Call `ChatChildManager` outside `_invokeChildManagerLayout`.
- Leave drag/bounce/fling/animate live when entering overlay (cleared in
  `_layoutOverlayMode`).
- Use follow-tail pin to implement keyboard follow (use bottom-pad
  compensation instead).

## Incomplete comment (not live behavior)

Around the absent-skip helpers a comment describes a blank-viewport snap after
absent-marking collapses shimmer rows. **No method body follows** — viewport
preservation (`_preserveViewportAfterDelete`) handles band stability instead.
Treat the comment as aspirational / removed. See
[13-known-limitations.md](13-known-limitations.md).
