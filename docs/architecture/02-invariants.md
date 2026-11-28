---
type: Architecture Reference
title: Invariants
description: Hard rules that must never be violated when extending the scroll system, including band-stable delete recovery and short-content no-scroll mode.
tags: [scroll, invariants]
timestamp: 2026-07-04T00:00:00Z
---

# Invariants (Do Not Violate)

These rules are enforced by control flow, asserts, or comments in the
implementation. Violating them is the usual root cause of “compensate / fix /
ultra fix” patches. Treat them as non-negotiable when adding features.

## 1. Single geometric origin

All child Y positions derive from `(anchorMessageId, anchorPixelOffset)` via
`_fanOutFromAnchor` or `_repositionFromAnchor`.

**Must not:** invent a second absolute coordinate system, a parallel “visual
offset,” or an animator-only endpoint that layout also writes (e.g. a rejected
`tailPinnedTop` on the animator).

## 2. Integer id adjacency = scroll adjacency

Per [ADR 002](../adr/002-position-model.md), message ids are per-conversation
sequential. Fan-out advances with `id++` / `id--` and skips confirmed-absent
slots. Scrollbar and content-height estimates treat the id span as the document.

**Must not:** assume global auto-increment or random ids work. Gaps are
**deletions within** a sequential sequence, not sparse namespaces.

## 3. Child inflation only inside `invokeLayoutCallback`

Every `ChatChildManager` method (`buildChild`, `removeChildren`,
`buildFloatingHeader`, `buildChunkError`, `buildOverlay`) asserts
`insideLayoutCallback`. The render object sets that flag only inside
`_invokeChildManagerLayout` → `invokeLayoutCallback`.

**Must not:** inflate or deactivate children from the ticker, gestures, or
async callbacks.

## 4. Tier-1 is paint-only unless coverage fails

On the tick path, after reposition/clamp/header tick:

- If the built range no longer covers the band (`_rangeNoLongerCovers()`) or
  the lead (`_leadNoLongerCovers()`), a prefetch stopped short, **or** the
  floating header’s day bucket changed → `markNeedsLayout`.
- Else → `markNeedsPaint` only.

Tier-1 **must not** call `buildChild`, `child.layout`, or mutate widget trees.
Parent-data writes (`offset`, and the row chrome inputs `paintTop`,
`headerZone`, `scrollActivity`) are allowed.

## 5. Clamp ownership

`_clampBoundaries` returns immediately (no pin) when:

- `_shouldFreezeStitchLayout()` — stitch owns the anchor

Fling **always** clamps each tick. Unconsumed dy at a reached edge feeds the
paint-only edge effect ([§21](#21-edge-effect-is-paint-only-and-owns-its-release-rules)),
not a skipped pin.

**Current code:** close-path `animateTo` does **not** suspend clamp; a pin can
cancel the animation. The intended design is to suspend clamp during close
animate only — see [11-animation-integration.md](11-animation-integration.md);
do not invent ad-hoc clamp skips elsewhere.

## 6. Dual-writer discipline

At most **one active writer** of `anchorPixelOffset` for a given phase:

| Phase | Offset writer | Suspended |
|-------|---------------|-----------|
| Close-path animate | `tickAnimate` → `applyScrollDelta` | Renormalize; `_applyNavigationPlacement` |
| Layout settle / jump | `_applyNavigationPlacement`, pins | — |
| Held placement re-applied (top inset moved) | `_applyNavigationPlacement` | Row chrome hold (step 6d) for that pass |
| Row chrome hold (boundary move or separator transition frame, including on a held placement's target) | `_holdRowChromeReference` | Stands down while an animation, stitch freeze, or delete recovery owns the origin |
| Drag / fling | Tick deltas + clamp (when not suspended); the edge effect never writes | — |
| Span auto-scroll | Tick auto-scroll delta | Follow-tail; close-path animate |

**Must not:** snap alignment in layout while close-path animate interpolates
(guarded by `_animator.isAnimating && !_animator.farAnimateActive`).

**Must not:** add a second pin writer in the animator for tall-tail geometry —
tail pin is layout’s `pinNewest` / pending-tail flags.

## 7. Reposition must span the built id range

`_repositionFromAnchor` / `_repositionMessagesOnly` place every built row from
`minBuiltId` to `maxBuiltId` and **skip** the ids between them. Never `break` on
the first missing id — absent gaps would leave messages beyond the gap with
stale offsets.

The walk steps through the built ids (and chunk-error tiles), never id by id
across the span: a far stitch keeps the outgoing strip built beside the
incoming band, so the span can be the whole history while the built rows are
a screenful. Per-frame cost stays bounded by the built rows.

## 8. Absent-skip termination

`_nextNonAbsentIdDown` returns `bound + 1` when the entire range is absent (or
`startId > bound`). `_nextNonAbsentIdUp` returns `bound - 1`.

**Must not** return `bound` itself when `bound` is absent — the caller would
re-enter the helper with the same arguments and loop forever.

## 9. Fan-out oldest bound

While `!reachedOldest`, upward fan-out’s lower bound is **`0`**, not
`oldestKnownId`. `oldestKnownId` is only the oldest *loaded* page; clamping
fan-out there prevents building placeholders for older chunks and **deadlocks
lazy pagination**.

When `reachedOldest`, the bound is `oldestKnownId`.

## 10. Slot namespaces are disjoint

Four separate identity spaces (see [08-chat-scroll-element.md](08-chat-scroll-element.md)):

| Slot | Key |
|------|-----|
| Messages | `int` message id |
| Chunk errors | `_ChunkErrorSlot(chunkIndex)` |
| Floating header | `_ChatSlot.floatingHeader` |
| Overlay | `_ChatSlot.overlay` |

`moveRenderObjectChild` always asserts — children never change slots.
Chunk-error tiles must not share the message-id map (avoids overwrite when a
chunk recovers from error).

## 11. Full-chunk fetch invariant

`fetchRange(fromId, toId)` must cover whole chunks only
(`ChatScrollChunk.isFullChunkRange`). Partial ranges corrupt absent-slot
marking (unfetched null slots marked permanently absent).

Fetch results are **sparse** — omit missing ids; never embed null placeholders.

## 12. Boundary deletes are atomic

When a delete removes the message at `oldestKnownId` or `newestKnownId`, update
via `seedBoundaries` in one call. Do not mutate boundary fields piecemeal.

## 13. Notification contract

`upsertMessage` / `upsertMessages` already call `notifyDataChanged`. Subclasses
must **not** call it again after `super`. `notifyDataChanged` is `@nonVirtual`.

## 14. Skip-rebuild uses message identity and layout context

`ChatScrollElement` caches `identical(message)`, status, `startsNewDay`, and
`MessageRunLayout` (value equality, including optional host `extras`). In-place
mutation of an `IChatMessage` instance without replacing it will not rebuild the
child. Neighbor-dependent chrome must use the supplied `runLayout`. Ad-hoc
neighbor walks in `messageBuilder` bypass the cache and go stale after
delete/insert. Host chrome that must invalidate rows without replacing the
message instance belongs in `MessageRunLayout.extras` (value-equal bag), not in
closed-over builder state alone.

## 15. `getMessage` is not “previous / next message”

`getMessage(id)` is exact slot lookup: null for absent **and** unloaded slots.
Directed neighbors that skip confirmed-absent ids use
`getPreviousPresentMessage(id)` / `getNextPresentMessage(id)` — not
`getMessage(id ± 1)`. `_startsDay` and demo sender-run grouping use the present
neighbor APIs (fixed 2026-07-05).

## 16. Bottom-pad compensation is universal; follow-tail pin is not

Keyboard / composer inset changes shift the anchor for **all** scroll
positions so content does not jump. Follow-tail `pinNewest(repinBottom:)` must
**not** be used to implement keyboard follow — that yanks users reading history
back to the newest message.

## 17. Neighbor layout context is render-resolved

Sender-run flags (`isFirstInSenderRun`, `isLastInSenderRun`) and optional host
`extras` MUST be resolved in the render layer (`ChatSenderRunLayout.resolve`)
and passed into `buildChild` as `MessageRunLayout`. The engine does not read
`extras`. It only compares it for skip-rebuild. `ChatScrollElement` includes
`runLayout` in the skip-rebuild cache. Integrators MUST consume `runLayout` in
`ChatMessageBuilder`, not walk `getPreviousPresentMessage` /
`getNextPresentMessage` ad hoc inside the builder. Run boundaries are owned by
the injected `ChatSenderRunLayout` (`ChatScrollView.senderRunLayout`; default
`DefaultChatSenderRunLayout`: same sender, optional `groupBy` bucket, optional
5-minute `|createdAt|` window, `extras: null`). Hosts change clustering with a
new policy instance. Hosts invalidate live `extras` either by swapping to an
unequal policy instance or by notifying a `Listenable` / `ChangeNotifier`
policy (the render object listens). Hosts MUST NOT use
`ChatDataSource.notifyDataChanged` for chrome-only extras updates. Typical host
pattern: wrap the default policy, close over host state, return
`MessageRunLayout(..., extras: …)`, cast in the builder.

## 18. Confirmed-absent ids are never built

When `statusOf(id).isAbsent`, the viewport MUST NOT call `buildChild` /
`messageBuilder` for that id. Absent slots contribute zero height in fan-out and
MUST NOT retain inflated elements or selection wrappers — integrators MUST NOT
rely on returning `SizedBox.shrink()` from `messageBuilder` as a substitute.
When `anchorMessageId` becomes absent (e.g. delete while scrolled to that
message), reassign anchor to a present neighbor before fan-out.

## 19. Band-stable delete recovery

When the layout anchor is confirmed-absent at layout start:

1. Record band geometry before reassignment (`_recordLayoutBeforeDelete`).
2. After neighbor reassignment and pass-1 fan-out, preserve viewport via
   `applyScrollDelta` when band bottom or gap would shift by more than tolerance
   (`_preserveViewportAfterDelete`).
3. Do **not** run `_renormalizeAnchor` in the same layout pass — it overwrites
   intentional post-delete geometry.
4. Do **not** run `pinNewest` during recovery when the user had preempted tail
   or was not at tail before delete.
5. When a visible band existed before delete, `|bandBottomAfter − bandBottomBefore|`
   MUST be ≤ 8 logical px after the recovery pass.

Top-of-tall delete (anchor top on screen, deleted height ≥ 2× viewport): scroll
delta MUST be zero — neighbor top stays at former deleted top.

## 20. Short content is not scrollable

When [_contentFitsInViewport](./06-boundaries.md#short-content--_contentfitsinviewport)
is true:

1. Tier-1 MUST NOT apply drag or fling deltas (unconsumed drag dy still
   feeds the edge effect).
2. Overscroll measurement MUST return zero on both sides.
3. `_clampBoundaries` MUST apply at most **one** boundary pin per pass — never
   dual pin with equal-and-opposite deltas.
4. Scrollbar MUST NOT paint or accept drag.
5. Short-content clamp MUST NOT run during delete recovery — delete-recovery
   guards own that layout pass.

Exception: `keepTopHandoff` (anchor at top band, no `repinBottom`) preserves
neighbor handoff after top-of-tall delete without tail/list re-stack.

## 21. Edge effect is paint-only and owns its release rules

The host's `ViewportScrollPhysics` selects one fling and one edge effect. The
render object holds their runtime (`ViewportScrollMotion`) and talks to the edge
effect only through `ViewportEdgeEffectState`:

1. The edge effect MUST NOT move the anchor or skip a pin. Layout stays
   clamped, and it only contributes a message-layer paint transform.
2. The **same** message-layer transform (`_messageLayerTransform`: the
   edge transform over the [row slide](#22-the-row-slide-is-paint-only-and-keeps-its-rows-built))
   MUST drive the message-layer
   paint, `hitTestChildren`, the viewport's own selection hit
   (`_selectionMessageIdAt`), `applyPaintTransform`, and the row chrome
   `paintTop`. The floating header, scrollbar, and overlay stay outside it.
3. On the drag path, the edge effect claims each non-zero delta **before**
   the edge-unconsumed split (`claim`). Release decisions (reverse flick,
   reverse travel into content) belong to the strategy. The render object
   only forwards `pull`, `onDragEnd`, `absorbImpact`, `tick`, and `reset`.
4. A content fling MAY start at drag end only when `onDragEnd` returns true.
5. Wheel, keyboard, scrollbar, jump, `scrollBy`, and animate MUST NOT feed
   the edge effect. Jumps, animate, overlay, and inset changes call `reset`.
6. A pointer down during an edge spring freezes the effect and suppresses
   that press's tap and long-press (`flingCancelSuppressesLongPress`). A
   press that ends without becoming a drag releases the effect.
7. Swapping physics to an unequal value cancels the fling (`ChatFlingEnd`)
   and drops the edge effect to rest. An equal value is a no-op.

## 22. The row slide is paint-only and keeps its rows built

A host may draw every message row a distance below its laid-out place
(`ChatScrollView.rowSlide`), for a motion of the whole list such as the rows
sliding up as a fresh own row lands at the tail (the tail pin moves the rows
up by the row's height in one layout; the host draws them that much lower
and eases back to 0).

1. The slide MUST NOT write the anchor origin. It is folded into the
   message-layer transform of [§21](#21-edge-effect-is-paint-only-and-owns-its-release-rules),
   so paint, hit-testing and row chrome paint tops follow it.
2. Paint and hit culls test the row where it is drawn (`_offMessageLayer`),
   not where it is laid out.
3. The build zone reaches the slide's distance further on the side the
   slide draws rows in from, and those rows are band rows (never prefetch).
4. A slide that moves during `performLayout` (a host starts it from the
   fresh row's first layout) re-fans that pass; outside layout a frame that
   stays within the zone built repaints only, and one that reaches past it
   asks for a layout.

## Quick checklist for new code

1. Does this write `anchorMessageId` or `anchorPixelOffset`? Name the phase.
2. Does another writer run in the same frames? If yes, suspend one explicitly.
3. Does this need widgets? Only inside `_invokeChildManagerLayout`.
4. Does this need only offsets? Tier-1 + `markNeedsPaint`.
5. Does this assume a global extent or absolute pixels? Redesign.
6. Does this look up “previous message” with `getMessage(id - 1)` only? Use
   `getPreviousPresentMessage(id)` (or walk past absent via `statusOf`).
7. Does this build or select an id with `statusOf(id).isAbsent`? Stop — reassign
   anchor or skip; never call `messageBuilder`.
