# ADR 065: Speech in the chat

Speech is written down on the device first. The **transcription** seam of
ADR 063 grows the states a model on the device needs, and `chat_ui` has one
ready implementation of it over the media set's recogniser of finished
recordings. Where a recording is heard is a **route**: a policy with one rule,
which a host swaps for another.

**Status**: Proposed (2027-01-01, decided with the maintainer in the speech
map). Built: the seam, its row, the ready implementation and its route, the
settings rows and the privacy text, the field of live text, and the example over
them, run on macOS with the real models. No part was checked on a phone.  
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
| Settings | Rows and the privacy sheet are parts of `chat_ui` over an interface of `mpx_core`. The sheet informs; it is no consent. |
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
  (`RecordSpeechPolicy.keepsText`). The example turns that on: words that vanish
  when the button is let go help nobody.
- A screen reader finds the whole text and is not told of each new word; it is
  told of a missing model and of a failure.

### The words of a chat that is opened or was left

- Words that come before the chat's draft is read wait for it and go behind it:
  a draft goes only into an empty field. A draft whose first reading failed
  comes with the chat's messages, so they wait for that. A chat closed meanwhile
  has them in its draft.
- A dictation that was to be sent is weighed by what the user may do in the
  closed chat then: the right to write there, the right to send text, slow mode,
  the length. Refused, the words go into the draft.

### When a model comes by itself

By the platform's `SpeechFetchPolicy` of the media set, and only on the networks
where the app's own media policy lets files come by themselves. A tap by the user
is a request where the platform treats it as one (iOS and the web); elsewhere,
where nothing may come unasked, the tap opens the settings at the language.

## The settings as built

`SpeechSettingsController` decides, `SpeechSettingsSections` draws. Both know
`SpeechModels` only.

| The model of a language | The row says | Its control | A tap on the row |
| --- | --- | --- | --- |
| not here | the size | download | chooses and fetches it |
| did not arrive | so, and the size | again | chooses and fetches it |
| asked for, nothing yet | waiting | pause | chooses, or no longer |
| on its way | how much of how much | pause, in a ring | the same |
| paused | the same, paused | go on, in a ring | chooses and goes on |
| arrived | getting ready | none | chooses, or no longer |
| here | so | none | chooses, or no longer |
| here, a newer one is there | the newer one's size | update | chooses, or no longer |

- A file serves several languages: each of its rows shows the same progress, and
  the question before a deletion names the others, at most six and then a count.
- Detecting the language is the first row of the list, marked while no language
  is chosen, so that there is one answer to "which language is used".
- "Delete all" is there as soon as a part of a file is.
- The ways to write a language and its deletion are in a menu, from a button
  and from a held press.
- Live text is not offered where speech cannot be written down at all.
- The device or a server shows only where the host gives that choice. Then the
  row on top and the privacy text change their words: they never say that speech
  stays here while the route may take it away.
- The privacy text says that the public repository sees the address, or that the
  host's server does, or has the host's own points.
- Its picture is a frame function of time: a sound in the outline of a device
  that lies down into lines of text, with nothing crossing the outline. It
  stops when it is not seen and stands at the text under reduced motion.
- A burst of taps on a row is one (300 ms per language), and one surface is open
  at a time.

## Rejected

- **Detection as a switch** over the list: with a language chosen it would be off
  by itself, and turning it off alone would mean nothing.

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
