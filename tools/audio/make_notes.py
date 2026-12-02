"""Synthesizes the instruments for musical roads: one note (C5) per instrument, which the
game pitches up and down to play melodies as you draw. No samples or API needed.

Run:  python tools/audio/make_notes.py      (writes assets/notes/<instrument>.wav)
"""
import os
import wave

import numpy as np

RATE = 32000
BASE = 523.25  # C5
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "notes")


def env(n, attack, decay):
    t = np.arange(n) / RATE
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-t / decay)


def partials(dur, parts, attack, decay, f=BASE):
    """parts: [(ratio, amp, decay_scale)]"""
    n = int(dur * RATE)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for ratio, amp, dscale in parts:
        out += amp * np.sin(2 * np.pi * f * ratio * t) * env(n, attack, decay * dscale)
    return out


def music_box():
    return partials(1.6, [(1, 1.0, 1), (2, 0.35, 0.5), (3, 0.15, 0.35), (4.2, 0.12, 0.2), (6.3, 0.05, 0.12)], 0.002, 0.55)


def celesta():
    return partials(1.8, [(1, 1.0, 1), (2.76, 0.4, 0.45), (5.4, 0.2, 0.25), (8.93, 0.08, 0.15)], 0.003, 0.7)


def marimba():
    return partials(1.0, [(1, 1.0, 1), (3.93, 0.35, 0.25), (9.2, 0.1, 0.1)], 0.002, 0.28)


def soft_piano():
    parts = [(k, 0.9 / k ** 1.3, 1.0 / (1 + 0.35 * k)) for k in range(1, 9)]
    s = partials(1.8, parts, 0.004, 0.75)
    return s * (1 + 0.15 * np.exp(-np.arange(len(s)) / RATE / 0.05))


def harp():
    # Karplus-Strong plucked string.
    n = int(1.6 * RATE)
    period = int(RATE / BASE)
    rng = np.random.default_rng(3)
    buf = rng.uniform(-1, 1, period)
    out = np.zeros(n)
    for i in range(n):
        v = buf[i % period]
        out[i] = v
        buf[i % period] = 0.498 * (v + buf[(i + 1) % period])
    lp = np.convolve(out, np.ones(4) / 4, mode="same")
    return lp * env(n, 0.002, 0.9)


def flute():
    n = int(0.9 * RATE)
    t = np.arange(n) / RATE
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t / 0.25, 0, 1)
    phase = 2 * np.pi * BASE * np.cumsum(vib) / RATE
    tone = np.sin(phase) + 0.18 * np.sin(2 * phase) + 0.06 * np.sin(3 * phase)
    rng = np.random.default_rng(5)
    breath = np.convolve(rng.normal(0, 1, n), np.ones(12) / 12, mode="same") * 0.08
    shape = np.clip(t / 0.04, 0, 1) * np.clip((0.9 - t) / 0.35, 0, 1)
    return (tone + breath) * shape


def chiptune():
    n = int(0.6 * RATE)
    t = np.arange(n) / RATE
    sq = np.sign(np.sin(2 * np.pi * BASE * t)) * 0.5 + np.sign(np.sin(2 * np.pi * BASE * 2 * t)) * 0.12
    return sq * env(n, 0.002, 0.22)


def glass():
    return partials(2.0, [(1, 1.0, 1), (2.0, 0.25, 0.7), (3.01, 0.18, 0.5), (4.95, 0.1, 0.3)], 0.01, 0.9)


INSTRUMENTS = {
    "music_box": music_box, "celesta": celesta, "marimba": marimba, "piano": soft_piano,
    "harp": harp, "flute": flute, "chiptune": chiptune, "glass": glass,
}


def write(name, s):
    s = s / (np.max(np.abs(s)) + 1e-9) * 0.85
    # Short fade at the very end so it never clicks.
    fade = int(0.03 * RATE)
    s[-fade:] *= np.linspace(1, 0, fade)
    data = (s * 32767).astype(np.int16)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    print("made", name, "%.0f KB" % (os.path.getsize(path) / 1024))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in INSTRUMENTS.items():
        write(name, fn())
