# Cue samples

**Placeholders.** Four plain sine tones, made so that the app has something to
play. The maintainer replaces them; nothing else has to change.

A file is named after the sound slot it is for (`ChromeSoundSlot`), and the app
reads `<slot>.wav` for each slot of `CueSamples`:

| File | Heard when | What it is |
| --- | --- | --- |
| `sent.wav` | the server confirmed a message of the user's | 880 Hz, 80 ms |
| `received.wav` | a message arrived in the open chat (Android) | 660 Hz, 120 ms |
| `recordStart.wav` | the phone was raised to record, before the microphone opens | 520 Hz, 200 ms |
| `notice.wav` | a notice is shown inside the app | 590 Hz for 180 ms, then 790 Hz for 260 ms from 160 ms on |

WAV, PCM 16 bit, mono, 44.1 kHz, which every platform reads. They were computed
with Python's standard library: a sine at a peak of 0.30 (the notice 0.35), a
4 ms linear attack, an exponential decay (`e^(-4 t / length)`) and a 10 ms fade
to silence. No recording and no file of others is in them.

Keep a replacement short, and under a megabyte decoded: Android's pool of short
samples takes no more.
