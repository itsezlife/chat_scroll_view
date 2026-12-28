# ADR 013: Viewport owns markdown text selection

**Status**: Accepted  
**Date**: 2026-09-12  
**Amended**: 2026-12-26 (audio, proposed) — a message may hold a second text body, the transcript of a voice or round item; the subject is still the message ([ADR 063](063-audio-in-the-chat.md)); see the amendment at the end  
**Supersedes**: [ADR 011](011-markdown-selection-bridge.md)

In-bubble **text selection** is a first-class engine responsibility inside
`chat_scroll_view`, peer to **message selection**, governed by **selection
policy** ([ADR 012](012-cross-platform-selection-policies.md)). The viewport
depends on the markdown library and reuses that library’s selection _model_
(positions, document surfaces, hit-test, copy formatting). Gesture authority
stays with the engine: the chat list is not wrapped in the library’s selection
scope as the chat authority.

Hosts consume one public selection facade (membership + **text selection
subject** / range). Character-range text stays one message. Public **span
yield** is not the text-entry contract; long-press routing between **span
gesture** and text is engine-internal from live membership, subject, range, and
policy ([ADR 003](003-viewport-owned-span-gesture.md) still owns the span).
Continuous in-bubble text gestures after that gate are owned by the per-body
markdown selection scope ([ADR 015](015-per-body-scope-owns-continuous-text-gestures.md)).

Selectable markdown bodies are a supported engine path. An optional
markdown-agnostic core plus sibling bridge package is rejected for this
viewport. Absorb the former bridge into core; do not keep a long-lived omit-bridge
path for this surface.

## Considered options

- **Optional bridge + markdown-agnostic core (ADR 011)** — rejected: the engine
  stays blind to text state, so idle tap, retarget, span-vs-text, and inline
  hits cannot share one authority; custom selection paint stays unreachable.
- **Library selection scope wrapping the chat list** — rejected: fights chat
  **selection policy** and bubble-aware rendering.
- **Core owns markdown + text selection; reuse the library model, own
  authority** — accepted.

## Amendment: the surface contract has two implementers

The selection model is the markdown library's `MarkdownSelectionController`
over a registry of models, with mounted geometry bridged through
`MarkdownSelectionSurface`. That interface is the whole contract a body meets:
the library's `MarkdownRenderObject` is one implementer and the text layout of
`ChatEmojiBody` is the other ([ADR 036](036-emoji-only-message-presentation.md)).
A body that paints selectable text, whatever it paints, registers a model
(`putBody`), mounts a surface on `markdownSelection`, and sits under the one
per-body scope (`ChatBodySelectionScope`, ADR 015). It does not implement a
range, gestures, handles or copy. A body that paints no text stays a non-text
body, and may be both: the emoji layout is a text body and a non-text body (for
its taps).

## Amendment (2026-12-26, audio, proposed): the transcript is a second text body of the message

A voice or round message's transcript is laid out by the same text engine
as a caption (plain text, no entities, no detection) and registered with
the viewport as a second text body of the same message. A message may hold
two bodies. The **text selection subject** is still the message, and a range
never crosses from one body to the other. Selection and Copy follow the
platform's **selection policy**, as for any body.

- Where the transcript sits (the caption slot, under the waveform, after
  the row) is the row policy's ([ADR 047](047-message-media.md) amendment).
- Its text and state come from the transcription seam
  ([ADR 063](063-audio-in-the-chat.md)); whether it is open is per-chat media
  state.
- Word highlight while the item plays (one platform's reference, off by
  policy elsewhere) is a range tint on the same body, not a selection.
- A press on the transcript reaches the viewport as the `transcript text`
  body part of the row ([ADR 047](047-message-media.md) amendment).

ADR 013's line "character-range text stays one message" is unchanged, and the
contract of the amendment above (a model, a mounted surface, the one per-body
scope) holds for each text body.

### Settled while building

- **The registry has an entry per message and body.** A body is named by
  `ChatTextBody` (`message`, `transcript`), an optional argument of the
  facade's body members (`putBody`, `removeBody`, `bodyOf`, `surfaceFor`, …)
  that defaults to `message`, so a host with one text per message changes
  nothing. To the markdown library the message's own text is still the
  document of its message id (its spoilers are keyed by it); the transcript is
  a document of its own, which the library then treats as it does another
  message's.
- **The facade names the body a range is in**
  (`ChatSelectionController.textSelectionBody`, `ChatTextCopy.body`). The host
  needs it: Select All, a quote and a rich copy are of that body, and the
  message alone does not say which.
- **A drag stays in the body it began in to its end.** A range that crosses is
  put back to its last form in its own body, as between messages. A range that
  shrinks to nothing under a pointer still down is kept until the pointer
  leaves: cleared at once, the rest of the drag would begin a range in the
  other body, or in another message.
- **A press on a transcript is a press on text.** Its hit has the role
  `ChatBodyPartRole.text`: the part is named to the message menu, and tap, long
  press, double press and selection go as on any text of the message.
- **The word being said is an underlay, not a selection**
  (`ChatTextUnderlay`): it is told where the engine laid the text out, paints
  under it, and repaints without it.
- **Copy of the message copies both**, the caption, then the open transcript
  as a paragraph of its own, where V-53 has the transcript copied (Android,
  iOS, desktop); the web copies the caption alone. A closed transcript and a
  notice are never copied. The user copies what the bubble shows, and the
  message menu has one Copy; either body alone is still a range away. The
  helper is `MediaTranscriptLook.copyOf`: the host writes the clipboard.
- **Selection in the list follows the platform**: in place on the desktop and
  the web, in the message menu's preview on iOS
  (`MediaChromeContext.preview`), nowhere on Android. Where it cannot be
  selected the transcript is not registered, and the message has one body.
