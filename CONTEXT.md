# Chat Scroll Viewport

Anchor-based bidirectional chat viewport. All geometry comes from a message-id
origin; there is no global content height and no absolute scroll offset.

Runtime rules live in [`docs/architecture/`](docs/architecture/index.md).
ID and position policy live in [`docs/adr/`](docs/adr/001-message-id-scheme.md).

## Language

### Identity

**Message ID**:
A signed integer that uniquely identifies one message in a conversation and never changes after assignment.
_Avoid_: Index, cursor, list key, document offset

**Chunk**:
A fixed 64-id page of the conversation used for fetch and storage.
_Avoid_: Page, window, range (when meaning this paging unit)

**Absent**:
A message ID confirmed missing in the sequential sequence. It occupies no height and must not be built.
_Avoid_: Deleted row, null message, tombstone widget, missing child

**Present neighbor**:
The next or previous message ID that is actually present, skipping absent IDs.
_Avoid_: id ± 1, previous slot, adjacent index

### Origin and geometry

**Anchor origin**:
The only scroll state: which message’s top edge is the layout origin, and that edge’s viewport Y.
_Avoid_: Scroll offset, pixels, content offset, ScrollPosition, Center Band, ChatCenterBand

**Center-band ray**:
Fixed infinitesimal horizontal ray at 50% of the paint band (top inset → bottom inset). Used to identify the Message under visual center.
_Avoid_: Gaze ray, id-midpoint heuristic, thick center slab, host-configurable fraction (v1)

**Center Band**:
Leave/reopen reading position: the Message whose rect intersects the center-band ray, plus pixels from that message’s top to the ray. Not the Anchor origin, and not a Message highlight.
_Avoid_: Open Anchor, layout anchor pair, gaze, ChatCenterBandRestore, Message highlight

**ChatCenterBand**:
Public snapshot of a Center Band: `messageId` + `offsetFromMessageTop`. Live via deferred listenable on the scroll controller. Apply with `jumpToCenterBand` (ADR 009).
_Avoid_: Anchor origin fields, visibleRange first/last midpoint

**Fan-out**:
Placing rows by walking present IDs up and down from the anchor origin.
_Avoid_: List layout, layout from zero, sliver geometry

**Reposition**:
Moving already-built rows from the same origin without measuring or inflating.
_Avoid_: Relayout, rebuild, correctBy

**Scroll band**:
The usable vertical range between top and bottom padding, used for alignment and tail pinning.
_Avoid_: Viewport, SafeArea, full height

**Reserved inset**:
Space the scroll band yields so messages are not drawn under occluding host chrome. The viewport consumes it as `topPadding` / `bottomPadding`.
_Avoid_: SafeArea, MediaQuery padding (as the name for this reservation)

**Overlay chrome**:
Host widgets stacked over the viewport that position against the reserved edge and must not increase `topPadding` / `bottomPadding`.
_Avoid_: Bottom sheet, FAB inset (when they are not reserving the band), message menu

**Visible band**:
The on-screen slice of content used as the reading-position reference after a delete.
_Avoid_: Cache extent, build zone

**Row slide**:
A host's paint-only displacement of every message row (`ChatScrollView.rowSlide`): the rows are drawn that far below their laid-out place, as when they slide up from below while a fresh own row lands at the tail. The viewport draws, hit-tests and keeps built the rows the slide shows; it never moves the **Anchor origin**.
_Avoid_: List shift, scroll offset, animated offset, row translation per widget

**Band gap match**:
The layout step that, while a delete is being recovered, nudges the scroll so the gap under the **visible band** matches its pre-delete gap (within 8 logical px), before and once after the boundary clamp.
_Avoid_: Gap fix, delete nudge

### Layers of work

**Tier-1**:
The ticker path that mutates the origin offset and repositions built rows, painting unless coverage fails.
_Avoid_: Scroll path, pointer route (as the name for this path)

**Tier-2**:
The layout path that inflates, measures, and fans out children from the origin.
_Avoid_: Build, performLayout (as the domain name)

**Writer**:
The single phase allowed to mutate the origin during a given stretch of frames.
_Avoid_: Compensate, extra offset, visual offset

**Renormalize**:
Silently picking a visible row as the new origin without moving pixels.
_Avoid_: Recenter, jump, re-anchor (when nothing should visually move)

**Jump-fetch GC**:
The layout step that, while a jump's fetch is pending, drops the children built around the previous anchor (except the rows a stitch pins), so the later steps never fan across the old id span.
_Avoid_: Jump cleanup, stale purge

### Data extent

**Reached oldest** / **Reached newest**:
Flags that the conversation edge is known, so a boundary pin may run.
_Avoid_: minScrollExtent, maxScrollExtent, end of list

**Oldest known ID** / **Newest known ID**:
The ends of the currently known ID span, not necessarily the conversation edge.

**Full-chunk fetch**:
A fetch that covers whole chunks only. Partial ranges corrupt absent marking.
_Avoid_: Cursor fetch, partial range, page query

### Edges and tail

**Boundary pin**:
A local geometric constraint on the oldest or newest built row when that conversation edge is known.
_Avoid_: Clamp to extents, correctBy, min/max pixels

**Scroll physics**:
The host-chosen pairing of a **fling** and an **edge effect** that governs user-driven motion. Presets are named after their edge effect, and the platform default picks one per OS family; a custom pairing is just a different pair. The value and its runtime are the `viewport_scroll` package's (`ViewportScrollPhysics`), shared with the panel catalogue viewport.
_Avoid_: ScrollBehavior, overscroll mode, parent physics chain

**Fling**:
Inertial travel after a release with velocity, following one deceleration curve. Stops at a boundary pin; leftover velocity goes to the edge effect.
_Avoid_: Ballistic, momentum scroll

**Edge effect**:
The paint-only response of the message layer when user motion presses past a reached conversation edge. Layout stays pinned; the origin never passes a boundary pin.
_Avoid_: Overscroll, bounceback, overscroll indicator, glow

**Stretch**:
An edge effect that scales the message layer from the pressed edge.
_Avoid_: Android overscroll (as the name)

**Rubber-band**:
An edge effect that translates the message layer past the pressed edge with growing resistance, then springs back.
_Avoid_: Bounce, iOS overscroll (as the name), layout rubber-banding

**Follow tail**:
Keeping the newest message pinned to the band bottom as new content arrives, only while the user is at the tail. New content is a new newest message, the last row growing in place (a streaming reply), or the band shrinking or growing under the tail (keyboard, composer, viewport resize). Scrolling away stops following: history then moves 0 px while the last row keeps growing. See [ADR 039](docs/adr/039-streaming-message-body.md).
_Avoid_: Stick to bottom, jump to end, keyboard follow

**Short content**:
When the full known conversation fits in the scroll band, the viewport is not scrollable.
_Avoid_: Underscroll, empty list, disabled physics

**Tail-or-target open**:
A jump that decides once, in the first layout that lays out its target as a loaded row, between the target and the tail: when the newest message is known and loaded and the span from the target's body top (its **row chrome** excluded) to the newest message's bottom fits within a host-given fraction of the viewport height, the chat opens pinned at the tail; otherwise the target is placed as a plain jump. The host hears the outcome inside that layout.
_Avoid_: Smart jump, auto-scroll to bottom, half-screen check (as the engine name)

**Band-stable delete recovery**:
After the origin ID becomes absent, keep the visible band’s bottom (the reading position) still, not the raw origin Y.
_Avoid_: Compensate, keep anchor Y, correctBy

### Scrollbar

**Scrollbar**:
Viewport chrome on the trailing edge that shows where the visible band sits within the known conversation span. It paints outside the edge transform.
_Avoid_: Scroll indicator (as the umbrella term), fast scroller, overlay scrollbar widget

**Track**:
The scrollbar's full travel, standing for the span from the oldest to the newest known message.
_Avoid_: Rail, gutter, background bar

**Thumb**:
The part of the scrollbar standing for the visible band: its position is the band's place in the known span, its length the band's share of it. During a grab it follows the pointer, keeping the grab point, and the band follows the thumb; on release it eases back to the band's position. Edge effects leave it untouched.
_Avoid_: Handle, knob, bar (alone)

**Scrollbar painter**:
The host-replaceable look of the scrollbar: it draws from track and thumb rects the viewport has already resolved, plus shown, hover, and drag factors. Where presses land never depends on what it draws.
_Avoid_: Scrollbar builder, scrollbar widget, custom scrollbar (as the extension point)

**Scrollbar grab**:
How the scrollbar takes pointers away from message scrolling: which presses and hovers it claims, and what a drag or track press does. A grab starts only on a fresh press nothing else in the viewport owns, then owns that pointer until release. Touch grabs only an enlarged target around a visible thumb; a hovering pointer may claim the whole strip even while it is hidden, since hover reveals it first. Chosen from a closed set — grab targets by pointer kind, or none (the scrollbar only shows position); hosts tune it, never replace it.
_Avoid_: Scrollbar interaction (collides with **selection interaction**), scrollbar gesture, fast scroll

**Scroll progress**:
The band's place in the known span as a fraction (0 with the oldest known message at its top, 1 with the newest at its bottom) and its share of the span, both estimated as the thumb's are. What a host's own scrollbar reads, and moves by its inverse.
_Avoid_: Scroll offset, scroll percentage, pixels (the span has no exact pixel length)

**Fast scroll target**:
Scrolled content as a fast scrollbar drives it, whatever engine scrolls it: its progress, the share in view, a jump to a progress, a stop, a drag's start and end, and a change signal. The chat's is its **scroll progress**; a plain scrollable's and the panel catalogue's are their offsets over their ranges.
_Avoid_: Scroll controller (one engine's), scroll position

**Scrollbar preset**:
A host-chosen combination of scrollbar visibility, **scrollbar grab**, and **scrollbar painter**. The platform default picks the mobile or desktop preset per OS family; a preset with no scrollbar turns it off. The input device in use adjusts behavior inside a preset, never switches presets.
_Avoid_: Scrollbar mode, adaptive scrollbar (as a live switch), ScrollBehavior

**Scrollbar visibility**:
The scrollbar's own shown factor in `[0, 1]`, separate from **scroll activity**. List motion feeds it the same way it feeds scroll activity; a grab, hovering the scrollbar, a moving edge effect, and the pointer entering or leaving the viewport also move it. It rises when the reader's position in the conversation changes, never when only the thumb's geometry changes (history loads, follow tail on arrival, pixel-preserving writers). Either always shown or auto-hiding after an idle delay (longer after navigation).
_Avoid_: Scroll activity (as the scrollbar's driver), scrollbar opacity, fade mode

**Scrollbar hold** / **Scrollbar suppression**:
Host-owned handles on scrollbar visibility for conditions the viewport cannot see. While any hold is alive the scrollbar stays shown; while any suppression is alive it hides, ignores show triggers, and claims no presses. Suppression beats hold; handles release independently. A **scrollbar flash** is the handle-less one-shot: show, then hide after the idle delay.
_Avoid_: Scrollbar enabled flag, force-show bool, disableScroll

### Grouping and slots

**Day bucket**:
The grouping key (usually a calendar day) that owns a header.
_Avoid_: Date, section, sticky header (as the key)

**Starts day**:
A row that opens a new day bucket and may show an inline date separator.

**Row chrome**:
Viewport-owned decoration stacked above the message body inside one message slot, such as the inline date separator of a row that starts a day. Each item has a **row chrome delegate** that resolves its opacity and input every frame from its paint position, the floating header zone, and **scroll activity**; the summed chrome height is the line above which presses are chrome, not message. Outside selection chrome; never message surface.
_Avoid_: Header row, fake message, list item, part of the message builder, chrome role enum

**Unread boundary**:
The host-chosen message id where unread content begins — typically the first unread message from someone else, fixed when the chat opens and kept while the reader catches up. The host decides what counts as unread and when the boundary appears, moves, or goes away; the viewport only compares ids. Distinct from a read baseline that advances as the reader scrolls, and from **Starts day**.
_Avoid_: Read baseline, last-read, unread row, first-unread index

**Unread separator**:
Host-built **row chrome** stacked inside the **unread boundary** row: below the inline date separator when that row **starts a day**, above the message body. Painted only on a loaded message row, always opaque (the day header policy never fades it), outside selection chrome, never message surface.
_Avoid_: Unread row, fake message, divider item, part of the message builder

**Day header policy**:
The delegate that decides how the floating header and the inline date separators share the top of the viewport: the header's push offset and opacity, and the row chrome delegate every inline separator uses. Built-ins fade separators under a resting header, or push the header up with the next day's separator. The header is *held* while it stands in for a separator hidden or faded under it: it stays shown and pins scroll activity at `1`, so leaving that position never finds it hidden.
_Avoid_: Sticky header mode, header style enum

**Scroll activity**:
A viewport-owned factor in `[0, 1]`: rises when the list moves, holds while it moves, falls after an idle delay (longer after navigation). Delegates read it to hide chrome while the list rests; without a clock it stays `1`.
_Avoid_: AFK timer per widget, scroll idle flag, is-scrolling bool

**Slot**:
One of four disjoint identity spaces: messages, chunk errors, floating header, overlay.
_Avoid_: Child index, GlobalKey, element slot (Flutter’s)

**Message body layout**:
Host helper that packs an optional in-bubble header band, content, and trailing meta (time / status) with last-line fit and shrink-wrap. Header width can trail meta when it exceeds the text cluster; reply and media stay outside it.
_Avoid_: Stack+Positioned meta, type-marker child discovery, internal TextPainter for body text, Column sender above a separate body that ignores name width

**Message change transition**:
Edit morph: layout size is already final; painted bubble bounds move via edge deltas; old/new text crossfade inside a clip of that painted background; “edited” meta enters on the same progress factor (`ChatMessageChangeTransition`).
_Avoid_: OverflowBox/ClipRect host-size lerp, SubstringLayoutAnimator, per-glyph morph

**Bubble radius**:
Tunable large corner radius for message chrome (`ChatMessageThemeData.bubbleRadius`). Clustered outer corners use the near radius instead.
_Avoid_: Hardcoded BorderRadius in the message builder, neighbor walks for corners

**Near radius**:
`min(cornerNearCap, bubbleRadius)` applied to the outer corners when the message is pinned to a same-sender run neighbor (`!isFirstInSenderRun` / `!isLastInSenderRun`). Incoming: top-left / bottom-left; outgoing: top-right / bottom-right.
_Avoid_: Small radius, tail radius (when meaning clustered round corners)

**Bubble metrics**:
Pure resolvers (`ChatBubbleMetrics`) that map theme tokens + `MessageRunLayout` to Directionality-aware `BorderRadiusDirectional` / `EdgeInsetsDirectional` / media radii. Horizontal asymmetry is **outer (tail) vs inner (toward center)** — not raw left/right. Hosts read these; they do not re-derive pins from neighbors in `messageBuilder`.
_Avoid_: Inline corner switch in the list item, AttachmentsBordersType algebra, absolute EdgeInsets.left for bubble chrome

**Cluster gap**:
Max `|createdAt|` between present same-sender neighbors that may share a sender run under `DefaultChatSenderRunLayout` (`maxClusterGap`, default 5 minutes). Exceeding it ends the run — large corners and unclustered top inset — without a separate spacing enum. `null` disables the window. Hosts replace the whole policy via `ChatScrollView.senderRunLayout`.
_Avoid_: SpacingType.timeDiff, per-row time checks in messageBuilder, forking package statics

**Sender run layout**:
Host-injected policy (`ChatSenderRunLayout`) that resolves `MessageRunLayout` for each built id. Package default is `DefaultChatSenderRunLayout`. Optional `MessageRunLayout.extras` is host chrome in the skip-rebuild cache (value equality), not clustering. Cast it in `messageBuilder`. Hosts wrap the default or a custom policy, close over host state, and return a snapshot with `extras` set. Invalidate extras via a new unequal policy instance, or keep one `Listenable` / `ChangeNotifier` policy and notify — never via `ChatDataSource.notifyDataChanged` (that channel is message inventory, not chrome).
_Avoid_: Static package-only clustering, neighbor walks inside messageBuilder, domain receipts / typed chrome bags in the package, mutable or identity-only `extras`, chrome ticks on the data source
### Selection

**Message selection**:
Membership of whole messages in the selected set (multiselect chrome). Independent of character ranges; relationship to text selection is governed by **selection policy**.
_Avoid_: Text selection (when meaning membership), character range, highlight

**Text selection**:
A character-range selection inside the body text of one message. Owned by the chat viewport as a peer to **message selection**. Not membership in the selected set, and not a Message highlight. How it is entered and whether it nests with message selection is **selection policy**.
_Avoid_: Message selection, SelectableRegion, cross-message character range (chat list), already-selected-only (as a universal rule), bridge package (as the owner)

**Text selection subject**:
The single message that owns the active character-range text selection. Under mobile policy it is one of the message-selected members (message selection is preserved intact); under desktop/web policy it owns the range while the selected set is empty.
_Avoid_: Gesture origin, document id, anchor, “the selected message” (as the only meaning)

**Transcript body**:
The transcript of a voice or round item laid out as a second text body of the same message: plain text, no entities, no **entity detection**. A message may hold two text bodies; the **text selection subject** is still the message, and a range never crosses from one body to the other. Selection and Copy follow the **selection policy**. A word range may be tinted while the item plays.
_Avoid_: Transcript bubble, caption (a caption is the message's own text)

**Text selection chrome**:
The mobile handles and adaptive toolbar that present and act on the live **text selection** for the **text selection subject**. Owned with that selection (per-body scope + facade sync); not **message selection** chrome, not the **message menu**, and not overlay chrome. On desktop/web, Flutter’s built-in text context menu remains the default when the host does not handle **secondary message tap**; when the host does under `$Desktop`, text-range actions belong in the **message menu** instead of a second popup. Under `$Mobile`, the adaptive toolbar stays even when secondary is also wired (message menu entry is idle primary).
_Avoid_: Context menu (alone), selection overlay (Flutter), floating toolbar (host), magnifier

**Selection policy**:
The product rules for how message selection and text selection enter, nest or exclude each other, dismiss, behave on Copy, and how **inline hits** relate to idle dismiss (mobile vs desktop/web strategies). Not a pointer kind and not a platform import fork by itself.
_Avoid_: TargetPlatform (as the domain name), theme, “Android order” (as the policy name)

**Selection interaction**:
A host-observable outcome from the selection facade — successful clipboard **Copy**, hyperlink activation (tap or long-press), or code activation when auto-copy is off — delivered as one sealed `ChatSelectionInteraction` channel (`onInteraction` / `addInteractionListener`). Feedback UI stays app-side; handle `ChatCopied` for “Copied” chrome. Distinct from a **message menu request** (viewport slot geometry / menu entry).
_Avoid_: onCopySuccess (as the public surface), parallel link/code callbacks, toast inside the package, message-menu request

**Span chain**:
The present-neighbor walk from the gesture origin to the current span hit. Absent, shimmer, and chunk-error slots are not on it.
_Avoid_: Id interval, reserved range, adapter slice

**Selection span**:
The span-eligible messages on the span chain. Membership is not reserved for ids that later become present.
_Avoid_: Paint-toggle, id range, adapter range

**Span polarity**:
Whether a selection span forces membership on or off. Locked at gesture start.
_Avoid_: Invert flag, drag mode

**Select span**:
A selection span whose membership is forced on.
_Avoid_: Additive drag, paint-select

**Unselect span**:
A selection span whose membership is forced off.
_Avoid_: Subtractive drag, paint-deselect

**Span gesture**:
A viewport-owned pointer sequence that holds a selection span: long-press on a present message, travel past slop, then move. Lift ends it. Message rows do not own this pointer. Does not start when engine-owned long-press routing claims the press for **text selection**.
_Avoid_: Selection drag, paint gesture, range drag, per-row detector

**Span yield**:
Former transitional host claim on a long-press at a global point that prevented a span gesture from starting. Superseded and removed: routing between span and text is fully engine-internal from live membership, **text selection subject**, range, and **selection policy** ([ADR 003](docs/adr/003-viewport-owned-span-gesture.md), [ADR 013](docs/adr/013-viewport-owns-markdown-text-selection.md)).
_Avoid_: Arena win, text selection (as the name of this seam), current host API

**Inline hit**:
A pointer on a markdown body that is not idle selection-dismiss: link activation, **mention** or **hashtag** activation, **inline embed** activation, a sticker body tap, or code/pre click-to-copy (or a host callback for those). Each is its own `ChatInlineHit` variant with the same press chrome and policy gates as a link. First-class against idle-tap dismiss. Under mobile **selection policy**, **message selection** or a live **character-range text selection** suppresses *all* inline activations (links, mentions, embeds, inline code, fenced COPY chrome). Under desktop/web, message membership alone does not suppress; a live character-range suppresses only inside its own message (other messages' hits activate and dismiss the range). Mere arm-for-entry does not suppress. A tap on a link or embed inside a hidden spoiler reveals it instead of activating.
_Avoid_: Idle message tap (as the name of this path), toolbar dismiss, text selection (as the name of this path), mention hit as a link activation

**Body linkify** / **Linkify policy** (retired terms):
Replaced by **entity detection** and **detection policy** ([Content and Assets](docs/content/CONTEXT.md)). The viewport still only paints and activates entities a body already carries, and never detects on paint ([ADR 017](docs/adr/017-body-linkify-host-invoked.md)).

**Link preview**:
The page a URL in a message points to (site name, title, description, an optional photo or video, GIF or file, each a **media item**) and the card that shows it: a block of the **media layout** in the bubble, and a compact strip in the composer. Its data comes from the host or a backend through the link preview resolver ([Content and Assets](docs/content/CONTEXT.md)); the viewport never fetches it. The card body is a **body part hit**; links in its description are ordinary **inline hits**. Not **entity detection**.
_Avoid_: OG fetch in the viewport, preview slot as markdown, webpage card, conflating styled links with link previews

**Tap highlight** (press highlight):
A transient visual plate under a pressable surface — markdown inline hits (links, mentions, hashtags, inline code, fenced copy chrome) or host chrome such as a sender name via `ChatTapHighlight`. **Press-lifecycle:** expand on pointer down, hold while pressed, fade on up; abort / cancel clears immediately. Body ink aborts if the pointer is claimed by a **span gesture** or **text selection**, and under mobile **selection policy** does not arm while **message selection** or **text selection** is already active (desktop keeps press ink). `ChatTapHighlight` is selection-facade-free: under `ChatSelectionStateScope` it follows `canPerformActions`; padding expands paint/hit only (no layout shift). Null `onLongPress` on touch lets viewport **message selection** claim the press (sender-name chrome); mouse presses exclude viewport message pan. Same paint for short tap and long-press (host action is separate). Composed of a vector-smoothed contour path with an expanding touch-origin ripple. Not persistent **text selection**, and not a whole-row **Message highlight**.
_Avoid_: RippleDrawable, InkWell, selection highlight, active selection, one-shot long-press flash

**Tap barrier**:
A region of a message row, status chrome such as a time pill or delivery ticks, that a mouse or trackpad primary press does not treat as part of the message. Marked by the host with `ChatMessageTapBarrier`, because the viewport's selection pointer listens above the gesture arena and a detector inside the row cannot stop it. A barred press does not toggle or start **message selection**, start a drag-select span, arm **text selection**, fire `onIdleMessageTap` or activate an **Inline hit** under it; a **secondary** click still reaches `onSecondaryMessageTap` and a tap still dismisses live **text selection**. Touch is never barred. Unlike the exclusion that **Tap highlight** chrome applies (which drops the whole press), it keeps the press for the secondary tap and the text-selection dismiss.
_Avoid_: Hit-test blocker, absorb pointer, gesture shield

**Smooth text contour**:
A continuous rounded polygon path generated from a list of text bounding boxes (single or multi-line) with vector-arc rounded corners, collinear vertex elimination, and cross-product turn direction. Used for **tap highlights** and custom **text selection** plates.
_Avoid_: Rounded rect union, stair-stepped selection, CornerPathEffect (as the Dart concept)

**Fenced code block header**:
The top banner of a fenced markdown code block displaying language information and desktop click-to-copy action with hover cursor feedback, visually and hit-test distinct from the selectable code body text beneath it.
_Avoid_: Code fence title, code card button, toolbar

**Span abort**:
Forced end of a span gesture that leaves the selected set as-is. Happens when the gesture origin becomes absent.
_Avoid_: Cancel selection, clear, retarget origin

**Gesture origin**:
The present message that received the long-press that started the span gesture.
_Avoid_: Anchor, start id, first selected

**Span hit**:
The laid-out message row whose rectangle contains the pointer after clamping into the scroll band. Non-message slots are not hits; over a gap or non-message slot the span stays put.
_Avoid_: Nearest neighbor, id under Y, adapter child

**Span auto-scroll**:
Viewport motion toward the pointer’s edge band during a span gesture. It is the sole origin writer while that band is occupied. Delta may be zero: short content and boundary pins still win.
_Avoid_: Fling, follow tail, user drag (as the name for this motion)

**Selection snapshot**:
The set of selected message IDs at span-gesture start, after the origin’s own toggle.
_Avoid_: Live selection, current set

**Span-eligible**:
A present message the current span polarity may change, judged only against the selection snapshot.
_Avoid_: canSelect, selectable

**Selection-allowed**:
A present message the host permits in the selected set at all. Independent of span polarity.
_Avoid_: canSelect, selectable, span-eligible

**Selection cap**:
An optional host-set maximum size of the selected set. Null means no maximum.
_Avoid_: Hardcoded 100, forward limit

**Cap hit**:
A refused add because the selected set is already at the selection cap.
Membership does not change; a dedicated listenable still fires so chrome
can shake or play an error haptic.
_Avoid_: overflow, limit error

### Message bodies

**Spoiler state**:
Per message, whether its spoilers are revealed, held by a controller owned by the markdown engine and keyed by message id. Reveal is for the whole message at once, in memory only, and survives remounts. The tap that reveals is absorbed: it is not a message tap, an **inline hit** or a link activation, and the next tap on the revealed text is an ordinary one. A long press, a drag and a secondary click on a hidden spoiler are not taps and keep their own meaning. While **message selection** is live (committed, or a drag-selection preview) a tap toggles the row as everywhere else and the spoiler stays hidden; leaving the mode restores reveal on tap. A press held past the hold limit (500 ms, the long-press threshold) is a long press and reveals nothing; a desktop host with a mouse lifts the limit, as a click has none. A text selection over a hidden spoiler leaves it hidden (the tint is drawn under the particles) and copies the spoiler as a style over the characters, so a paste into the composer is a spoiler again; only a tap, a click or the host's own `reveal` unhides it. Nothing re-hides on its own. While hidden, the glyphs are not drawn and a particle fill is, static when motion is off ([ADR 037](docs/adr/037-spoiler-and-mention-inline-styles.md)).
_Avoid_: Per-spoiler reveal, persisted reveal, widget-local reveal flag, re-hide on selection dismiss, reveal on selection

**Trace section**:
A named span the engine can emit on the timeline, compiled in only with `--dart-define=chat_scroll_view.trace=phase` (or `fine`) and absent from the default build; internal, with no public API ([ADR 041](docs/adr/041-engine-trace-seam.md)). Names, all under `chat_scroll_view.`: `layout.mode`, `layout.compensate`, `layout.overlay`, `layout.jumpFetchGc` (**jump-fetch GC**), `layout.normalizeTail`, `layout.deleteRecovery`, `layout.fanOut`, `layout.preserve`, `layout.hold`, `layout.renormalize`, `layout.tailFit`, `layout.align`, `layout.tailPin`, `layout.bandGapMatch` (**band gap match**), `layout.clamp`, `layout.gc`, `layout.fetch`, `layout.publish` (one per layout pipeline step); `tier1.tick` (the **Tier-1** ticker callback), `fling.tick`, `animator.tick` (its fling and animator steps); `fetch.poll`; `paint.messages`, `paint.scrollbar`, `paint.highlight`, `paint.selection`; `child.build`; and, at `fine` only, `child.layout`, `child.paint`.
_Avoid_: Stats API, in-process counters

**Emoji-only body**:
The body kind the host passes for a message whose text is only emoji: no bubble, enlarged from per-count size tables, or sticker-sized when it is a single item with an animation. Classified by the host (it alone knows the message has no media and whether the setting is on); the viewport never re-detects. Its text layout is a **text selection subject** like any body (one emoji is a word); the single-emoji sticker layout is not ([ADR 036](docs/adr/036-emoji-only-message-presentation.md)).
_Avoid_: Big emoji bubble, emoji message type, sticker message (a single-item emoji body only borrows the sticker layout)

**Emoji-only policy**:
The pure-Dart strategy of a platform family (Android, iOS, desktop; web follows desktop) holding what an **emoji-only body** lays out with and what the host's chrome reads: font tables, the sticker's extent and inset, the count cap, the wrap under a header, where a header goes, and whether a right-to-left chat mirrors. The host picks it once from the platform ([ADR 036](docs/adr/036-emoji-only-message-presentation.md)).
_Avoid_: Emoji theme, emoji mode, mobile/desktop flag

**Media size policy**:
The host's strategy, one per platform family, for how large a message that is one sticker or one GIF of its own is drawn (`ChatMediaSizePolicy`): a size from the media's kind and source size, the screen and the chat's width, and a cap on the decode. The viewport holds no rule; the **emoji-only body**'s sticker layout lays out at the answer, scaled down to a narrower row. A lone emoji (unicode or custom) is the **emoji-only policy**'s ([ADR 036](docs/adr/036-emoji-only-message-presentation.md)).
_Avoid_: Sticker size setting, GIF size, media extent

**Sticker playback**:
The host's policy for how the sticker of an **emoji-only body** plays: loop, play once then rest on the first or the last frame, or stay still. The body reads no animation setting; the host maps its settings and power policy to a mode. A sticker that plays once does so the first time the open chat shows it, which the **play ledger** remembers ([ADR 036](docs/adr/036-emoji-only-message-presentation.md)).
_Avoid_: Autoplay flag, GIF mode, loop setting (in the body)

**Play ledger**:
The host-owned memory of which stickers already played in the open chat, by message id: not persisted, not in the body or the asset cache, so a recycled row mounts again and rests. A play is recorded when the animation is playing, not when it ends.
_Avoid_: Played flag on the message, played-once cache

**Sticker tap policy**:
The pure `$Mobile` / `$Desktop` strategy of where a tap on a sticker counts (the drawn sticker, outset by an explicit replay tap slop that is zero by default) and which gestures replay it. A replay never rewinds a pass that is running. Distinct from the **sticker interaction** a tap also is.
_Avoid_: Near-sticker tap, sticker hitbox

**Sticker interaction**:
The event a tap on a sticker is for the host (`ChatStickerActivated`): the emoji, the message, the drawn rectangle in global coordinates and a monotonic time, emitted for every tap whether or not the sticker replayed. The viewport draws no effect and sends nothing; the host builds the larger effect, the peer broadcast and their acknowledgement on it, and applies a peer's interaction through the facade's incoming-side entry point.
_Avoid_: Sticker effect (the effect is the host's drawing), tap animation

### Message media

A **media item** is a Content and Assets term ([docs/content/CONTEXT.md](docs/content/CONTEXT.md)). Rows that play: [ADR 063](docs/adr/063-audio-in-the-chat.md) (proposed).

**Message media policy**:
The per-platform strategy that turns a list of **media items** into a **media layout** and paints it: box sizes, fit, corners by neighbour, cell builders per kind and chrome slots (time pill rect, badge, status control, spoiler, options affordance). A host overrides one step or one builder.
_Avoid_: Media theme, media style, gallery config

**Media layout**:
The value a **message media policy** lays out: ordered blocks (mosaic of boxes, file stack, link preview card), and per **media item** a rect, a fit mode, a neighbour per side and per-corner radii. Two media layouts of one message interpolate item by item; an item in only one of them enters or leaves.
_Avoid_: Mosaic (for the whole result), grouped layout, album layout

**Body part hit**:
An **inline hit** on a non-text part of a message body (for media: which item, and whether its picture, status control, spoiler or options; for a link preview card: its body or its action button), named by a payload only the body understands, with a role the viewport does understand: activate (the body and host decide) or menu (opens the **message menu**, toggles in **message selection**). Media items and the link preview card answer with it; in message selection every tap on them toggles. Rows that play answer with parts of their own: the control, the seek (a waveform, a seek line, a ring), the speed button, the transcript button and the transcript text.
_Avoid_: Media hit, media tap, attachment gesture

**Draft options overlay**:
The composer's overlay for one part of the draft (the link preview now; reply and forward later), a page per part, with a live preview drawn as the real message bubble. Mobile applies changes at once; desktop applies them on save.
_Avoid_: Link preview menu, preview settings sheet, link options popup

**Item playback**:
The seam in the media scope through which a row reads the playback state of one **media item** by its id (idle, queued, loading, playing, paused, with position, buffered range, speed, "in the other slot", or refused with a reason) and sends its intents (toggle, seek to a fraction, begin and end a scrub, set speed, open the transcript). A row is a view of playback and never owns it; the host binds the seam to its player. Position ticks reach only the row that plays.
_Avoid_: Row player, audio controller, playback delegate

**Voice row**:
The row of a `voice` **media item**: a play control, a waveform, a time line, a listened dot, and by the **row policy** a speed button, a transcript button and a view-once mark. Its geometry is a pure layout value that hits, semantics and tests read.
_Avoid_: Voice bubble, audio message cell

**Audio row**:
The audio form of the file row for an `audio` **media item**: the control as a cover or a disc, title and performer in the name and info lines, a seek line where the **row policy** has one. It groups with other audio as files do.
_Avoid_: Music cell, track row (as a separate row type)

**Round playing state**:
The state of a round box while its item is the playing one: the silent loop stops and the box shows the player's **picture surface** with a progress ring, the time, a mute mark and, by policy, a larger size. When the item stops the box returns to the loop.
_Avoid_: Round player, video note player

**Picture surface**:
The player's picture of a playing round item, handed over by **item playback**. One surface is drawn in one place at a time: in the row while the row can show it, otherwise in the **floating media host**. The receiving place holds the last frame until the picture arrives.
_Avoid_: Texture (that is the engine's), video widget

**Row policy**:
The per-platform strategy for the variable parts of the voice, audio and round rows: the clock's form, the waveform's bar and gap, which buttons exist, where the transcript sits, when an idle row may seek, whether a seek is live or on release.
_Avoid_: Row theme, row style

**Waveform seek**:
A horizontal drag on a voice row's waveform or an audio row's seek line that belongs to the row after the slop (for a mouse, where the policy says so, from the press); the viewport's span gesture and scroll yield to it, by the claim the **body part hit** carries (`ChatBodyPartDrag`). It is not offered while **message selection** is active. The row sends begin scrub, fractions and end scrub through **item playback**.
_Avoid_: Scrub gesture (unqualified), slider drag

### Outgoing messages

**Outgoing message**:
A message the user sent from this device that the server has not confirmed yet, or that failed to send. Its identity is the host's client message id, not its row's **Message ID**; it is shown at once in the **provisional tail** and reports a status (preparing, uploading, publishing, sent, failed, cancelled; cancelled is the **outbox**'s own). A failed one says why, from a closed set of reasons, and offers Retry and Delete. A cancelled or deleted one becomes **Absent**; its client message id is never reused, while its provisional position may be taken by the next message.
_Avoid_: Pending message, optimistic row, draft (a draft is unsent text in the composer), temp message

**Outbox**:
The owner of **outgoing messages**, one facade with state per chat: it checks slow mode and limits, turns a send into one publish job, places the row, moves it on a **tail rebase**, reports its status, and offers cancel, retry, delete and the pending messages after a restart. It keeps no store of its own; the publish job's journal is the truth.
_Avoid_: Send queue, pending store, message sender (the sender is the host's transport behind it)

**Provisional tail**:
The run of **outgoing message** rows after the newest server message, at the next ids. Their ids are positions, not identity: when an incoming message takes the first of them, they all move up by one. The rows keep the order they were sent in: a failed message stays where it is and a new send goes below it; a retried message moves to the end. Under host-local ids a failed row is a **held row** and stays for good, and a message the server accepts is confirmed where it sits; under sequential server ids an accepted message takes the first position, the failed rows above it passing below it.

**Held row**:
A provisional row that keeps its position for good, between confirmed rows: under host-local ids, an outgoing message that failed and every outgoing row above it. The provisional tail ends above it, no range fetch writes its slot and its chunk is never evicted; it leaves only by removal (its id stays a hole) or when confirmed in place.
_Avoid_: Pinned row, stuck row
_Avoid_: Temp ids, reserved range, optimistic ids, local id block

**Tail rebase**:
The one sanctioned move of the **provisional tail**: in a single atomic write the outgoing rows take a new order (a reorder, not only a shift) and any incoming messages take the positions before them. A row left out of the new order leaves the tail in the same write. Message selection, highlight and a running change transition move with each row; a text selection on a moved row is cleared and an open menu on it closes (for a menu the host watches through the data source's row presence). A reader who scrolled up is not pulled to the tail. Server rows a fetch returns inside the tail are placed through the same move, never written over a provisional row.
_Avoid_: Renumber, rename, re-insert, remove and insert

**Delivery mark**:
The mark by the time of the user's own message: a clock while it is on its way, one check once sent, two once read, the failed mark when it was not sent, or none. One rule for every kind of message (text, media, sticker, GIF, emoji-only), weighed by the kind of chat: read means the chat's read point for the user's messages reached it (in a group, any member read up to it); the chat with oneself and a bot show two checks at once; a sent channel post shows none. Only where and how it is drawn differs by kind.
_Avoid_: Ticks (in prose), read receipt, seen status (a per-member list is a different thing)

**Send origin**:
Where each sent media item was on screen when the user sent it (its thumbnail's rectangle in the picker), handed with the send, by the item's order in it, so the item can fly from there into its cell once on first paint. The **outbox** re-keys the rectangles by the items' ids and hands each out once. Without one, the platform's default appearance applies.
_Avoid_: Hero tag, source frame, transition anchor (the viewer origin frame of a media hit is a different thing)

**Growing file**:
A file an outgoing job may be given while a recorder still writes it, with "written up to byte N" and "finished" reports. The job's input knows the shape; no recorder produces one yet, so every job today has a finished file.
_Avoid_: Streaming upload, partial file

### Message menu

**Message menu**:
A host-presented exclusive surface of actions (and optional reactions) for one present message, opened from a press or tap on that message. One concept across platforms; how it looks (scrim with the message left undimmed vs a light popup at the pointer) is presentation, not a second term. Cannot run concurrently with an active **span gesture** or other selection-entry gesture; may open while the selected set is already non-empty (**over-selection**). Not overlay chrome and not **text selection chrome**.
_Avoid_: Context menu, overlay chrome, popup, action sheet, **text selection chrome**

**Message menu request**:
The structured packet the viewport emits when a message-menu entry gesture wins on a present message **slot** (full row — not bubble-only, not list background or day headers): message id, slot rect, tap position, the reported **message surface** rect and outline when the host registered one, the **scroll band** rect, and viewport-known **hit context** the host needs to choose rows — **message menu point state** (message-surface Inside vs slot Outside), **message menu membership** (idle / upon-selected / elsewhere), whether this message is the live **text selection** subject (`hasTextSelection`), whether the tap is upon that highlight (`overlapsTextSelection`, with a snapshot for Copy-selected), optional **select-up-to** chain ids when membership is elsewhere and the span fits under the selection cap, and an optional **inline hit** (link / code) when the tap is Inside. Not a catalog of actions — that stays host data. Opening the menu does not by itself clear text selection. Not a **selection interaction** (Copy / link / code on the selection facade).
_Avoid_: ContextMenuRequest (as our type name), MenuEvent, TapDetails alone, host-rebuilt hit guess, nearest-neighbor gap hit, ChatSelectionInteraction

**Message menu point state**:
Whether the menu gesture landed on the painted **message surface** / bubble (Inside — including sender header and meta) or only on surrounding **slot** padding / row chrome (Outside). The menu may still open for Outside on a present slot; hosts typically reduce rows (desktop Select-only). Empty list / day headers never emit a request — that is not Outside. Hosts report the surface via `ChatMessageSurfaceBounds` (or equivalent); hit-testing resolves the mounted box’s live global geometry so scroll without rebuild does not leave a stale Outside.
_Avoid_: Text-body-only as Inside, Bubble ink only, slot-as-Inside, nearest-neighbor Outside, cached global Rect across scroll

**Message menu membership**:
How the gesture relates to **message selection**: idle (selection inactive), upon-selected (tap id is in the set — **over-selection**), or elsewhere (selection active but tap id is not in the set). Bulk actions belong on upon-selected only. Elsewhere may offer **Select up to this message** when the request carries a non-empty `selectUpToIds` chain that fits under the selection cap.
_Avoid_: Selection mode flag alone, overSelection as the only axis

**Over-selection**:
A **message menu request** whose **membership** is upon-selected — the tap lands on a message already in the selected set while message selection is active. The host typically offers bulk actions (copy/forward/delete/clear) instead of single-message rows. Opening the menu does not clear membership by itself.
_Avoid_: Selection mode menu, multi-select sheet, bulk-only menu product

**Idle message tap**:
A primary tap on a present message slot while message selection is inactive. The hit is the full laid-out row, not bubble ink and not the list background. Under mobile **selection policy** it produces a **message menu request**; under desktop/web it does not open the message menu (primary stays text, links, and dismiss). Independent of selection-allowed.
_Avoid_: Opaque tap, bubble tap, onTap, row click, menu-allowed

**Secondary message tap**:
A secondary (right-click) tap on a present message slot. Under desktop/web **selection policy** it is the message-menu entry gesture and produces a **message menu request** (including while message selection is active, so the host can offer over-selection actions). When the host wires the secondary callback, the viewport owns secondary on the **full slot** (including text glyphs) and per-body Flutter text context menus yield; when the callback is null, Flutter’s text menu stays available on selectable text. Not the mobile idle-tap path.
_Avoid_: Context menu event (as our term), right-click handler, onSecondaryTap alone

**Message menu session**:
The exclusive lifetime of a **message menu** for one **message menu request** (id and slot rect captured at entry). IME visibility is frozen for that lifetime when an IME is in play. Ends without an action on dismiss, or when a host-provided presence signal says that id is absent. Does not retarget.
_Avoid_: Overlay entry, popup lifetime, live tracking, context-menu route

**Message menu policy**:
The one table of what a **message menu** offers: which gesture opens it at a point, and for a message in a given state, a press, the live selections and the chat's rights, the ordered entries and whether the reaction row shows, per platform. It names entries, never labels, icons or commands, which are the host's.
_Avoid_: Menu builder, action catalog, row list

**Message menu presentation**:
How a **message menu session** is drawn: mobile uses a dimmed scrim that leaves only the target's **message surface** undimmed, in the outline the host reported (one outline for a bubble; for a message without a bubble, the union of its painted parts, `ChatMessageSurfaceParts`, so the gaps between them stay dimmed) and clipped to the **scroll band** (the whole slot when no surface is reported), with the action column anchored to that slot; desktop/web uses a light popup at the pointer with no viewport dim and no message outline lift. Defaults from **selection policy** (`$Mobile` → scrim sheet, `$Desktop` → pointer popup); the host may override for a given present. Same session contract; not a second product concept.
_Avoid_: Two menu products, ContextMenu vs ActionSheet split, host-only desktop shell

**Message menu dismiss**:
Ending the session without an action: system back, Escape, scrim tap (mobile presentation), or outside/dismiss on the desktop popup. IME and the route stay when an IME was frozen. Next back may hide the IME; only then may the route pop.
_Avoid_: Navigator.pop, hide keyboard, PopScope

**Pre-IME back claim**:
A stacked claim on Android back before the IME. The top claim is the live overlay’s dismiss (message menu session today). An empty stack leaves back to the IME.
_Avoid_: PopScope, BackButtonDispatcher, singleton back handler, WillPopScope

**Message menu action**:
A host-defined row in the message menu. The viewport has no catalog of actions.
_Avoid_: MessageAction enum, PopupMenuItem, context-menu item

**Message menu reaction**:
One **reaction** (see the Content glossary) in the message menu reaction strip (optional on any **message menu presentation**); which ones and in what order is the host's list. Choosing one ends the session the same way an action does, and reports where on the screen its slot was. Host may omit the strip on a given presentation without making reactions a separate product.
_Avoid_: Emoji picker, reaction sheet, desktop-only reaction product

**Reaction chip**:
One **reaction** drawn on a message with its count or its few reactors' pictures, marked when it is the user's own. A message's chips are its **effective reactions**, in an order the client works out (the server's order is not the drawn one).
_Avoid_: Reaction button, reaction bubble, reaction badge (that is the chat list's heart)

**Double press**:
Two presses on a message so close that they are one gesture. The viewport says when it is one, by the platform; the host says whether it does anything and what (a **quick reaction**, a reply). Where it does something, a phone's single press waits for the second. Over text a desktop's double click selects a word and is not one.
_Avoid_: Double tap (a pointer clicks), double click reaction

**Quick reaction control**:
The button at a message's corner under a pointer that sets the **quick reaction**, and grows into a list of others while the pointer is on it. None on a phone.
_Avoid_: Corner button, hover menu, reaction bar

**Reactors list**:
Who chose a message's **reactions**, the newest first, read in pages. Shown as a page inside the **message menu** (everyone, with tabs by reaction when there are many) or in a popup from one **reaction chip** (that reaction alone). Offered only where the user may read it.
_Avoid_: Likers, reaction viewers, seen by

**Reaction flight**:
One run of a chosen **reaction** from where it was picked to its **reaction chip**: the picture goes there in one move (straight on a phone, an arc on a desktop) and lands as the chip's own, with an effect around it. The chip is there from the start with its picture hidden until the landing. A flight with no origin plays in place on the chip. Its landing place follows the chip while the chat scrolls; it ends at once when its chip is gone. See [ADR 061](docs/adr/061-message-reactions.md).
_Avoid_: Reaction animation (too wide), send animation, fly-in

**Asset cache**:
The host-created, app-wide cache of paintable assets for document-backed emoji, stickers, and GIFs, provided through a scope and shared with the Panel Catalog Viewport so chat leaves and panel leaves bind the same assets. Defined in the [Content and Assets glossary](docs/content/CONTEXT.md).
_Avoid_: Global catalog asset cache, per-message private decode stores, panel-only drawable maps, static singleton

### Navigation

**Navigation alignment**:
Where a jump or animate should land the target inside the scroll band (band top … band bottom).
_Avoid_: Scroll offset, alignment in pixels

**Alignment hold**:
After a navigation's **navigation alignment** (or Center Band placement) lands on a loaded target row, the viewport keeps it on that row until the first user scroll, a programmatic scroll-by, or the next navigation. While held, a change of the top **reserved inset** re-applies it; a change of the target row's **row chrome** (the **unread separator** appearing, moving or going away) does not, and the **row chrome** hold keeps the target's body still while the chrome grows or shrinks above it. Other geometry keeps its usual owner: bottom-inset compensation, the boundary clamp, the **row chrome** hold on other rows, and the tail pin. The hold ends without moving anything when the target stops being the **anchor origin**. The engine calls the armed alignment or Center Band placement the *navigation placement*; an **alignment hold** is that placement in its *held* phase (after *pending*, before *released*).
_Avoid_: Sticky jump, re-jump on inset change, pinning the target

**Close-path animation**:
Continuous origin-offset interpolation when the target is already built (found among built rows → smooth scroll).
_Avoid_: Animate pixels, lerp ScrollPosition

**Far-path animation**:
Navigation when the target is not among current built children. Implemented as a stitch, not as scrolling through the gap and not as a viewport crossfade.
_Avoid_: Continuous scroll through unloaded ids, far fade, inventing pixel distance across gaps, distance gate forcing stitch for a built row

**Stitch**:
A continuity illusion for far-path navigation: capture visible outgoing rows, teleport the origin to the target, then dual-translate outgoing and incoming paint so the jump reads as one scroll. Intermediate history need not exist as real rows during the flight.
_Avoid_: Crossfade, opacity fade of the whole viewport, walking every id between endpoints

**Outgoing strip**:
The message rows visible at stitch capture, pinned and painted sliding out for the duration of the stitch.
_Avoid_: Old viewport snapshot bitmap, ghost list

**Incoming band**:
The destination rows built after the stitch teleport, painted sliding in under the same animation factor as the outgoing strip.
_Avoid_: New list, post-jump content (when meaning the paint set during flight)

**Full-strip travel**:
Stitch scroll length derived from the full outgoing strip and incoming extents, including off-screen parts of tall rows — not clamped to the scroll band for product reasons.
_Avoid_: Viewport-capped stitch, cropped tall-message scroll

**Navigation load-gate**:
Far-path stitch runs only after the target is loaded enough to be a real destination row (not an unresolved shimmer stand-in). Until then the host may show loading; the viewport must not dual-translate a placeholder band across an unloaded gap.
_Avoid_: preferBuilt timeout → force stitch on shimmers, inventing travel across unloaded chunks

**Destination window fetch**:
Loading for navigation readiness is an around-target window owned by the host/data-source. The engine must not expand readiness into a contiguous fill of every chunk between the current origin and the target.
_Avoid_: Gap fill for stitch, minChunk…maxChunk storm as a load-gate requirement

**Stitch presence pin**:
For the load-gate wait and the stitch flight, the animate target and the outgoing strip stay protected from GC and from being treated as Absent. Explicit host deletion of those ids cancels the animation; silent retarget or delete-collapse of the target is forbidden.
_Avoid_: Soft retarget mid-stitch, LRU eviction of outgoing/target during flight

**Immediate navigation**:
Start path selection as soon as possible: if the target is not ready, enter the navigation load-gate (destination window fetch), then close-path or stitch. Never stitch over unresolved shimmers.
_Avoid_: Force stitch after timeout, shimmer dual-translate

**Prefer-built navigation**:
Same readiness rule as immediate navigation, plus a short chance for a row that is already entering the build range (self-insert / follow-tail) so close-path can win when near. Still never falls back to shimmer-stitch.
_Avoid_: preferBuilt timeout → force stitch

**Message highlight**:
A transient attention wash on one present message row. Not membership in the selected set, and not a leave/reopen reading position.
_Avoid_: Message selection, selected-fill, Center Band

**Deferred highlight**:
A Message highlight whose target row is not yet a loaded Message with a built child. Held until that row exists, or dropped when superseded, the id is absent/error, a host jump does not request highlight, or the user drags. No wall-clock TTL; arm is from layout/data, not a pending ticker.
_Avoid_: Navigation load-gate, pending jump, pending Center Band, timeout TTL

### Chat list

Decisions: [ADR 055](docs/adr/055-chat-list-engine.md) (the engine),
[ADR 059](docs/adr/059-chat-list-next.md) (swipe actions, archive, folders,
counters, badges).

**Chat list scope**:
What one chat list shows: a **chat folder** (the main list or the archive) or a **chat filter**. One controller shows one scope at a time; each scope keeps its own order and offset.
_Avoid_: View (that is the widget), folder for both

**Chat folder**:
Where a chat lives in the account: the main list or the archive, exactly one per chat (`ChatFolder`).
_Avoid_: Folder for a user's saved filter, tab

**Chat filter**:
A user's saved rule over the chat list: included kinds (contacts, non-contacts, groups, channels, bots), excluded states (muted, read, archived), chats always or never shown, and its own pinned order. A chat is in as many as match it. Called a *folder* in the UI.
_Avoid_: Folder in code, dialog filter, label

**Filter tabs**:
The strip of "All chats" and the user's **chat filters** over the list, each with its unread chats counter, and an indicator that follows the pager.
_Avoid_: Folder bar, tab bar

**Swipe action**:
The one command a chat list row offers to a horizontal swipe from its end edge (archive, pin, read, mute, delete, change folder), chosen by the user for every list. It never competes with the folder pager for one drag.
_Avoid_: Swipe to delete, dismiss

**Spring-back commit**:
A **swipe action** that runs on release and returns the row to rest (pin, read, mute, delete).
_Avoid_: Snap back

**Fly-out commit**:
A **swipe action** that takes the row out of the list, the rows below rising into its place (archive, unarchive).
_Avoid_: Dismiss, remove animation

**Archive row**:
The main list's row standing for the archive: the archived chats' titles, the count of unread archived chats in grey, no date.
_Avoid_: Archive cell, folder row

**Hidden archive**:
The **archive row** kept above the list's top, shown by an **archive pull** (on touch platforms) or reached from the header's menu (desktop and web).
_Avoid_: Collapsed archive, archive off

**Archive pull**:
A pull down past the list's top that, armed past most of the row's height and held, shows the **hidden archive**.
_Avoid_: Pull to refresh, overscroll reveal

**Reaction badge**:
The heart at a row's end while someone reacted to the user's messages since the chat was last read: red, grey when muted, never on the saved chat, the archive row or a failed row.
_Avoid_: Reaction count, like badge
