# ADR 065: Speech in the chat

Speech is written down on the device first. The **transcription** seam of
ADR 063 grows the states a model on the device needs, and `chat_ui` has one
ready implementation of it over the media set's recogniser of finished
recordings. Where a recording is heard is a **route**: a policy with one rule,
which a host swaps for another.

**Status**: Proposed (2027-01-01, decided with the maintainer in the speech
map). Built: the seam, its row, the ready implementation and its route; the
field of live text. Not built: the settings rows and the privacy sheet, the
example on the new seams. No part was checked on a device or with a real
model.  
**Date**: 2027-01-01  
**Amends**: [ADR 063](063-audio-in-the-chat.md) (its transcription rows)  
**Relates to**: [ADR 020](020-package-topology.md) (no new edge between
packages), [ADR 051](051-local-message-cache.md) (unchanged)

Notes: the reference survey and the decision tickets are in
`.scratch/speech/` (gitignored).

## Decided

| Concern | Decision |
| --- | --- |
| Transcription seam | A model that downloads is a state; four failures are about a model or a language, and name it. Partial text may carry words, a word may have an end, a text that is done has its language and is heard again in a named one. |
| Ready implementation | `ClipTranscription` in `chat_ui`, without widgets, over `ClipRecogniser` of `mpx_core`: routes, access, kept texts. The host gives the recognisers, a store and the recording of an item. |
| Route | `TranscriptionRoutePolicy`, an ordered list of places. The device alone by default; a server only where the host puts it in the list. A secret chat never leaves the device. Nothing moves after a failure. |
| Kept text | By content key, with its language, where it was written and by what. It is used whoever wrote it, also after the policy changed. |
| Live text | On in every platform's preset. Behaviour per platform, one look for now, styled by the host. |
| Settings | Rows and the privacy sheet are parts of `chat_ui` over an interface of `mpx_core`. (Not built here.) |
| Dependency | `chat_ui` never depends on the recogniser's package: a host without speech bundles no native library. |
| Cache and sync | Unchanged: a transcript is the host's, outside the message. |

## The transcription as built

The words of the two seams are kept apart: `content_model` is pure Dart and
knows nothing of the media set, and the translation stands in `chat_ui` beside
the implementation that needs it.

### The route

| The recording | `device` | `deviceThenServer` | `serverThenDevice` |
| --- | --- | --- | --- |
| The device takes it | device | device | server; device where the server refuses |
| The device refuses it | nowhere | server | server |
| Only a server is wired | nowhere | server | server |
| Of a secret chat | device, or nowhere | device, or nowhere | device, or nowhere |

- "Refuses" is `ClipRecogniser.refusalOf`, known without trying. A model that
  can still be fetched is no refusal. A language for which there turns out to be
  no model is known only once the recording is heard, so that is a failure, and
  does not go to a server.
- A server that may not have a recording is not asked about it either.
- The route is read when the recording is heard, after the store was. A server
  that loses its leave while it hears is stopped, and the recording is routed
  anew.
- Wiring a server is not yet the host's word that recordings go there: a host
  that forgets its recogniser on the device, or has none on one platform, must
  not send them away unasked. One with a server alone says so by its policy.

### Access

What no recogniser takes has no button, but for what the user can change or is
owed a reason for: a model that is missing, a language, a recording too long.
Then the host's own rule is asked, for the item and the place.

### One hearing

Requests for the same recording in the same language are one hearing, which
goes on until the last of them is cancelled; one of a secret chat is never
joined with one that is not. It outlives the chat that asked: no preset drops a
request as its text or its chat closes, and a tap on a running one does nothing.
`TranscriptionPolicy.closeCancels` is there for a host that wants otherwise.

### Heard again in a language

The text from before is not lost until the new one is there: it is back after a
cancel, and after a failure with the next ask that names no language. Nothing
said in a language that was asked for does not replace what is kept.

### What the row says

The place of the text says that a model downloads, and why there is no text, on
every platform. The Android reference shows no failure; that silence is a
look's flag (`MediaTranscriptLook.showsFailure`). A transcript that needs a
model the user has to fetch calls `MediaTranscripts.onModelMissing`, for the
host to open its settings there.

## Live text as built

`RecordTranscript.of` turns the phase of a recording or a dictation into what
its field shows: words or a note in their place, and the actions over it.
`RecordLiveTextPolicy` has what differs by platform, and is a part of
`ChatRecordPolicy`.

| | Android | iOS | Desktop | Web |
| --- | --- | --- | --- | --- |
| A model that downloads | megabytes | percent | no field until a word | megabytes |
| The language | a chip, with the choice of none | a hold on the field | a chip | a chip |
| Settings of speech | yes | no | yes | yes |
| The words sent before the pause | yes | yes | yes | yes |
| Nothing was said | says so | no field | says so | says so |
| It could not be written down | says why | no field | no field | no field |

- A recogniser that fails is the field's matter alone: no state of it reaches
  the recording, which goes on, waits and is sent. Words that came stay.
- The language is ticked by what the user did: with a chip the choice of none
  until one is picked, in a menu without that choice the one in use.
- A model the user has to ask for has one button, which picks its language.
  That is ours: the references fetch it or show nothing.
- The wait for the last words can be skipped or taken back; a take stays in its
  preview meanwhile.
- The words are laid out once per text and drawn from that layout. Words on
  their way in are drawn apart, by clipping, so no colour or fade moves a
  letter. The motion is `RecordFieldMotion`, without widgets.
- The desktop's dictation is sent or thrown away and never goes into the field
  (`RecordSpeechPolicy.keepsText`).
- A screen reader finds the whole text and is not told of each new word; it is
  told of a missing model and of a failure.

## Rejected

- **A fallback to a server after a failure.** The user would not know that the
  recording left the device.
- **The route inside each host.** The rule about secret chats would be written
  once per host.
- **A reading of the language before the route**, to send a language without a
  model to a server at once: it costs a decode and a first pass for every
  recording.

## Consequences

- A host's own `Transcription` takes a language and has more states to show;
  the board keeps the rules for it. The steps are in the changelog of
  `content_model`.
- A store that keeps only text stays readable: `KeptTranscript` needs no more.
- A transcript of a recording that may not outlive its message is not kept
  (`TranscribedRecording.mayBeKept`), which the host has to say.
