# Sounds

Three voices, two pieces of music and two round videos for the demo's messages
(`BundledSounds`). All of it is computed: the voices are a hum that swells and
stops as syllables do, the music is sine notes, the pictures are moving
gradients. Nobody's voice, music or face is in them.

| File | What it is |
| --- | --- |
| `hello.ogg`, `answer.ogg`, `plan.ogg` | voices of 4, 9 and 21 s: Ogg/Opus, 48 kHz, one channel |
| `morning.mp3`, `evening.mp3` | music of 48 and 40 s, with a title and a performer |
| `sunrise.mp4`, `tide.mp4` | round videos of 8 and 14 s: H.264 Main, 400 x 400, 30 fps, AAC |

## Regenerating

Needs Python and the FFmpeg at `/opt/homebrew/bin/ffmpeg`. Save the script below
as `make_sounds.py` and run `python3 make_sounds.py <this directory> <a folder
for its raw files>`. It prints the waveforms; put them, and the files' sizes,
in `BundledSounds`.

```python
import math, random, struct, subprocess, sys
OUT, WORK = sys.argv[1], sys.argv[2]
FFMPEG = '/opt/homebrew/bin/ffmpeg'
RATE = 48000

def write(name, samples):
    path = f'{WORK}/{name}.s16'
    with open(path, 'wb') as f:
        f.write(b''.join(struct.pack('<h', int(max(-1, min(1, s)) * 32767)) for s in samples))
    return path

def hum(seconds, seed, low):
    """A tone that starts, swells and stops like syllables do. No speech."""
    rng = random.Random(seed)
    out, phase = [], 0.0
    while len(out) < seconds * RATE:
        length = int(rng.uniform(0.09, 0.34) * RATE)
        pitch = low * 2 ** rng.uniform(0, 0.6)
        peak = rng.uniform(0.12, 0.5)
        for i in range(length):
            phase += 2 * math.pi * pitch * (1 + 0.04 * math.sin(i / 900)) / RATE
            shape = math.sin(math.pi * i / length) ** 0.7
            out.append(peak * shape * (0.7 * math.sin(phase) + 0.3 * math.sin(2 * phase)))
        gap = rng.uniform(0.02, 0.08) if rng.random() < 0.8 else rng.uniform(0.25, 0.6)
        out.extend([0.0] * int(gap * RATE))
    return out[:int(seconds * RATE)]

def tune(seconds, notes, beat):
    out = [0.0] * int(seconds * RATE)
    step = int(beat * RATE)
    for n, start in enumerate(range(0, len(out), step)):
        note = 220 * 2 ** (notes[n % len(notes)] / 12)
        for i in range(min(step * 2, len(out) - start)):
            t = i / RATE
            env = min(1, t / 0.01) * math.exp(-3 * t / beat)
            out[start + i] += 0.22 * env * (math.sin(2 * math.pi * note * t) + 0.4 * math.sin(4 * math.pi * note * t))
    fade = RATE // 2
    for i in range(fade):
        out[-1 - i] *= i / fade
    return out

def waveform(samples):
    size = len(samples) // 100
    peaks = [max(abs(s) for s in samples[i * size:(i + 1) * size]) for i in range(100)]
    top = max(peaks)
    return [round(31 * p / top) for p in peaks]

def ffmpeg(*args):
    subprocess.run([FFMPEG, '-hide_banner', '-loglevel', 'error', '-y', *args], check=True)

RAW = ['-f', 's16le', '-ar', str(RATE), '-ac', '1', '-i']
for name, seconds, seed, low in [('hello', 4, 1, 160), ('plan', 21, 2, 120), ('answer', 9, 3, 190)]:
    samples = hum(seconds, seed, low)
    ffmpeg(*RAW, write(name, samples), '-c:a', 'libopus', '-b:a', '24k', '-application', 'voip', '-map_metadata', '-1', f'{OUT}/{name}.ogg')
    print(name, waveform(samples))
for name, seconds, notes, beat, title in [
    ('morning', 48, [0, 4, 7, 12, 11, 7, 4, 2], 0.42, 'Morning Steps'),
    ('evening', 40, [0, 3, 7, 10, 12, 10, 7, 3], 0.55, 'Evening Steps'),
]:
    ffmpeg(*RAW, write(name, tune(seconds, notes, beat)), '-c:a', 'libmp3lame', '-b:a', '64k', '-metadata', f'title={title}', '-metadata', 'artist=The Sine Waves', f'{OUT}/{name}.mp3')
for name, seconds, seed, colours in [
    ('sunrise', 8, 4, 'c0=0xffb347:c1=0xff5e62:c2=0x7b4397'),
    ('tide', 14, 5, 'c0=0x43cea2:c1=0x185a9d:c2=0x0b3d5c'),
]:
    ffmpeg('-f', 'lavfi', '-i', f'gradients=s=400x400:r=30:d={seconds}:n=3:speed=0.02:type=spiral:seed={seed}:{colours}',
           *RAW, write(name, hum(seconds, seed, 150)), '-map', '0:v', '-map', '1:a',
           '-c:v', 'libx264', '-profile:v', 'main', '-pix_fmt', 'yuv420p', '-crf', '30', '-g', '30',
           '-c:a', 'aac', '-b:a', '48k', '-movflags', '+faststart', '-map_metadata', '-1', f'{OUT}/{name}.mp4')
```
