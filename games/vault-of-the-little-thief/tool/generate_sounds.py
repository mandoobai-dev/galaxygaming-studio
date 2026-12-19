#!/usr/bin/env python3
"""Procedurally generate all sound effects + music loop as WAV files.

No external samples: every sound is synthesized here (sine sweeps, noise,
plucked-note envelopes) and written to assets/audio/. Re-run any time:
    python3 tool/generate_sounds.py
"""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
random.seed(7)


def write_wav(name, samples):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    frames = b"".join(
        struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples
    )
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(frames)
    print(f"{name}: {len(samples) / SR:.2f}s, {os.path.getsize(path)} bytes")


def tone(freq, dur, vol=0.5, slide_to=None, shape="sine", attack=0.005):
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = freq if slide_to is None else freq + (slide_to - freq) * (i / n)
        phase += 2 * math.pi * f / SR
        if shape == "sine":
            v = math.sin(phase)
        elif shape == "triangle":
            v = 2 * abs(2 * (phase / (2 * math.pi) % 1) - 1) - 1
        elif shape == "square":
            v = 0.6 if math.sin(phase) >= 0 else -0.6
        else:
            v = math.sin(phase) + 0.3 * math.sin(2 * phase)
        env = min(1.0, t / attack) * (1 - i / n) ** 1.4
        out.append(v * vol * env)
    return out


def noise(dur, vol=0.5, lowpass=0.25):
    n = int(SR * dur)
    out, last = [], 0.0
    for i in range(n):
        white = random.uniform(-1, 1)
        last = last + lowpass * (white - last)
        env = (1 - i / n) ** 1.2
        out.append(last * vol * env * 2.2)
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for t in tracks:
        for i, s in enumerate(t):
            out[i] += s
    peak = max(0.001, max(abs(s) for s in out))
    if peak > 0.92:
        out = [s * 0.92 / peak for s in out]
    return out


def sequence(notes):
    """notes: list of (start_seconds, samples)"""
    n = int(SR * max(s + len(x) / SR for s, x in notes))
    out = [0.0] * n
    for start, samples in notes:
        off = int(start * SR)
        for i, s in enumerate(samples):
            out[off + i] += s
    peak = max(0.001, max(abs(s) for s in out))
    if peak > 0.92:
        out = [s * 0.92 / peak for s in out]
    return out


def pluck(freq, dur=0.32, vol=0.4):
    """Karplus-ish plucked string: decaying harmonics."""
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 9)
        v = (math.sin(2 * math.pi * freq * t)
             + 0.5 * math.sin(2 * math.pi * freq * 2 * t) * math.exp(-t * 14)
             + 0.22 * math.sin(2 * math.pi * freq * 3 * t) * math.exp(-t * 20))
        out.append(v * vol * env)
    return out


# --- effects ---------------------------------------------------------------
write_wav("jump.wav", tone(320, 0.16, 0.35, slide_to=720, shape="triangle"))
write_wav("wall_jump.wav", tone(420, 0.14, 0.32, slide_to=880, shape="triangle"))
write_wav("land.wav", mix(noise(0.09, 0.25, 0.12), tone(110, 0.09, 0.3, slide_to=60)))
write_wav("gold.wav", sequence([
    (0.0, tone(1318, 0.12, 0.32)),
    (0.06, tone(1760, 0.18, 0.32)),
]))
write_wav("treasure.wav", sequence([
    (i * 0.09, tone(f, 0.3, 0.34)) for i, f in enumerate([784, 988, 1175, 1568])
]))
write_wav("checkpoint.wav", sequence([
    (0.0, tone(659, 0.16, 0.32, shape="triangle")),
    (0.11, tone(988, 0.26, 0.32, shape="triangle")),
]))
write_wav("death.wav", mix(
    tone(520, 0.42, 0.4, slide_to=90, shape="square"),
    noise(0.3, 0.3, 0.35),
))
write_wav("trap.wav", mix(
    noise(0.22, 0.4, 0.6),
    tone(180, 0.25, 0.42, slide_to=55),
))
write_wav("door.wav", sequence([
    (0.0, noise(0.35, 0.22, 0.08)),
    (0.3, tone(392, 0.3, 0.3, shape="triangle")),
    (0.42, tone(587, 0.4, 0.3, shape="triangle")),
]))
write_wav("complete.wav", sequence([
    (i * 0.13, tone(f, 0.42, 0.36, shape="triangle"))
    for i, f in enumerate([523, 659, 784, 1047, 784, 1047])
]))
write_wav("click.wav", tone(880, 0.06, 0.25, shape="triangle"))
write_wav("locked.wav", tone(196, 0.16, 0.32, shape="square"))

# --- music: sneaky plucked loop in D minor, 8 seconds ---------------------
# Bass line + sparse plucked melody + soft shaker. Loops seamlessly
# because every note ends inside the bar.
beat = 0.5  # 120 bpm eighth = 0.25
bass_notes = [73.4, 73.4, 87.3, 73.4, 65.4, 65.4, 98.0, 110.0,
              73.4, 73.4, 87.3, 73.4, 130.8, 116.5, 110.0, 98.0]
melody = [(0.0, 587), (0.75, 698), (1.5, 880), (2.25, 698),
          (3.0, 587), (3.75, 523), (4.5, 587), (5.25, 466),
          (6.0, 440), (6.75, 523), (7.25, 587)]
notes = []
for i, f in enumerate(bass_notes):
    notes.append((i * beat, pluck(f, 0.46, 0.5)))
for start, f in melody:
    notes.append((start, pluck(f, 0.4, 0.26)))
for i in range(32):
    if i % 2 == 1:
        notes.append((i * 0.25, noise(0.05, 0.07, 0.8)))
music = sequence(notes)
# Trim/pad to exactly 8s for a clean loop.
target = SR * 8
music = (music + [0.0] * target)[:target]
# Tiny fade at the seam.
for i in range(400):
    music[-1 - i] *= i / 400
write_wav("music.wav", music)

# --- per-level music: same sneaky family, distinct mood per vault ------
def level_music(name, bass_notes, melody, beat, shaker_vol):
    notes = []
    for i, f in enumerate(bass_notes):
        notes.append((i * beat, pluck(f, beat * 0.92, 0.5)))
    for start, f in melody:
        notes.append((start, pluck(f, 0.4, 0.26)))
    steps = int(8 / (beat / 2))
    for i in range(steps):
        if i % 2 == 1:
            notes.append((i * beat / 2, noise(0.05, shaker_vol, 0.8)))
    track = sequence(notes)
    target = SR * 8
    track = (track + [0.0] * target)[:target]
    for i in range(400):
        track[-1 - i] *= i / 400
    write_wav(name, track)

# Level 1 Training Vault: bright C major bounce, relaxed.
level_music(
    "music_level1.wav",
    [65.4, 65.4, 98.0, 65.4, 87.3, 87.3, 98.0, 110.0,
     65.4, 65.4, 98.0, 65.4, 130.8, 110.0, 98.0, 87.3],
    [(0.0, 523), (0.75, 659), (1.5, 784), (2.25, 659),
     (3.0, 587), (3.75, 659), (4.5, 784), (5.25, 880),
     (6.0, 784), (6.75, 659), (7.25, 587)],
    0.5, 0.05)
# Level 2 Trap Room: tenser A minor, quicker pulse.
level_music(
    "music_level2.wav",
    [55.0, 55.0, 55.0, 65.4, 55.0, 55.0, 82.4, 73.4,
     55.0, 55.0, 55.0, 65.4, 98.0, 82.4, 73.4, 65.4],
    [(0.0, 440), (0.5, 523), (1.0, 659), (1.75, 523),
     (2.5, 440), (3.25, 392), (4.0, 440), (4.75, 587),
     (5.5, 659), (6.25, 587), (7.0, 523), (7.5, 440)],
    0.5, 0.09)
# Level 3 Master Vault: grand E minor, driving.
level_music(
    "music_level3.wav",
    [41.2, 41.2, 61.7, 41.2, 49.0, 49.0, 61.7, 73.4,
     41.2, 41.2, 61.7, 41.2, 82.4, 73.4, 61.7, 49.0],
    [(0.0, 659), (0.75, 784), (1.5, 988), (2.25, 784),
     (3.0, 880), (3.75, 784), (4.5, 659), (5.25, 587),
     (6.0, 659), (6.75, 880), (7.25, 988)],
    0.5, 0.11)
print("done")
