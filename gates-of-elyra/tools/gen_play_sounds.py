#!/usr/bin/env python3
"""The things to play with, heard (docs/shops-kit.md): the tin whistle, the hand drum and the small harp, a note to a file,
and the little sounds of the ball, the bubbles, the sparkler and the sky lantern. Short .ogg files in assets/audio/.

Every instrument note is from Ab major pentatonic (Ab Bb C Eb F), the key of Dozewood's chimes (gen_chimes.py), so
anything anybody plays together sounds right. The notes are the ones named in the items' `attrs` (server/priv/items/
play.json), read from there. numpy only; ffmpeg (libvorbis) makes the .ogg. The files are committed.

Run from anywhere:  python3 gates-of-elyra/tools/gen_play_sounds.py
"""
import json
import os

import numpy as np

from gen_chimes import SR, hz, write

HERE = os.path.dirname(os.path.abspath(__file__))
ITEMS = os.path.join(HERE, "..", "..", "server", "priv", "items", "play.json")
RNG = np.random.default_rng(7)


def t_of(seconds):
    return np.arange(int(SR * seconds)) / SR


def noise(t, lo, hi):
    """White noise kept between `lo` and `hi` Hz (cut in the frequency domain: short clips, no filter needed)."""
    spec = np.fft.rfft(RNG.standard_normal(len(t)))
    f = np.fft.rfftfreq(len(t), 1.0 / SR)
    spec *= np.clip((f - lo * 0.7) / (lo * 0.3 + 1e-6), 0, 1) * np.clip((hi * 1.3 - f) / (hi * 0.3), 0, 1)
    y = np.fft.irfft(spec, len(t))
    return y / (np.max(np.abs(y)) + 1e-9)


def whistle(midi, seconds=0.85):
    """A breathy tin whistle: a chiff of breath as it speaks, a clear tone with a little octave, breath riding on the
    note, and a vibrato that comes in once it has settled."""
    f = hz(midi)
    t = t_of(seconds)
    scoop = 1.0 - 0.018 * np.exp(-t / 0.035)
    vib = 1.0 + 0.006 * np.sin(2 * np.pi * 5.4 * t) * np.clip((t - 0.22) / 0.3, 0, 1)
    ph = 2 * np.pi * f * np.cumsum(scoop * vib) / SR
    tone = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.07 * np.sin(3 * ph)
    env = np.clip(t / 0.045, 0, 1) * np.clip((seconds - t) / 0.3, 0, 1) ** 1.4
    breath = noise(t, f * 0.9, f * 3.2) * 0.14 + noise(t, f * 3.0, 12000) * 0.035
    chiff = noise(t, 1800, 9000) * 0.32 * np.exp(-t / 0.028)
    return (tone + breath) * env + chiff * np.clip(t / 0.003, 0, 1)


def harp(midi, seconds=2.0):
    """A plucked gut string (Karplus-Strong): a burst of soft noise going round a delay as long as one swing of the
    string, losing its brightness a little each time, in a small wooden body."""
    f = hz(midi)
    n = int(SR * seconds)
    period = SR / f
    size = int(period)
    frac = period - size
    burst = RNG.uniform(-1, 1, size + 1)
    for _ in range(3):   # a finger, not a pick: take the edge off
        burst = (burst + np.roll(burst, 1)) * 0.5
    burst -= burst.mean()
    y = np.zeros(n)
    y[: size + 1] = burst
    keep = 0.996 ** (220.0 / f)
    for i in range(size + 1, n):
        a = y[i - size] * (1 - frac) + y[i - size - 1] * frac
        b = y[i - size - 1] * (1 - frac) + y[i - size - 2] * frac
        y[i] = keep * (0.6 * a + 0.4 * b)
    t = t_of(seconds)
    body = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.55) * 0.25
    return (y / np.max(np.abs(y)) + body) * np.clip(t / 0.002, 0, 1) * np.clip((seconds - t) / 0.4, 0, 1)


def drum(midi, seconds=0.75):
    """A hand drum's skin. Low notes are the soft middle (a round thump that sags in pitch), the top one is the sharp
    edge (a dry slap)."""
    f = hz(midi)
    edge = midi >= 60
    t = t_of(0.35 if edge else seconds)
    bend = 1.0 + (0.14 if edge else 0.32) * np.exp(-t / 0.022)
    ph = 2 * np.pi * f * np.cumsum(bend) / SR
    decay = 0.07 if edge else 0.24
    y = np.sin(ph) * np.exp(-t / decay)
    for ratio, amp, d in ((1.59, 0.42, 0.5), (2.14, 0.24, 0.35), (2.65, 0.14, 0.25)):
        y += amp * np.sin(ratio * ph) * np.exp(-t / (decay * d))
    y += noise(t, 1500 if edge else 200, 7000 if edge else 1600) * (0.9 if edge else 0.35) * np.exp(-t / (0.018 if edge else 0.012))
    return y * np.clip(t / 0.0015, 0, 1)


def thump():
    t = t_of(0.18)
    return (np.sin(2 * np.pi * 150 * t * (1 + 0.3 * np.exp(-t / 0.03))) + 0.5 * noise(t, 200, 1200)) * np.exp(-t / 0.035)


def pop():
    t = t_of(0.09)
    return (np.sin(2 * np.pi * np.cumsum(500 + 1400 * t / 0.09) / SR) + 0.2 * noise(t, 2000, 9000)) * np.exp(-t / 0.018)


def blow():
    t = t_of(0.7)
    y = noise(t, 300, 2400) * np.sin(np.pi * np.clip(t / 0.7, 0, 1)) ** 1.5 * 0.5
    for k in range(7):
        at = 0.08 + 0.075 * k
        u = t - at
        y += np.where((u > 0) & (u < 0.05), np.sin(2 * np.pi * (620 + 90 * k) * u * (1 + 4 * u)) * np.exp(-u / 0.012), 0) * 0.5
    return y


def fizz():
    t = t_of(1.2)
    y = noise(t, 3000, 12000) * 0.25
    for _ in range(90):
        i = RNG.integers(0, len(t) - 200)
        y[i:i + 120] += noise(t[:120], 2500, 11000) * RNG.uniform(0.3, 1.0) * np.exp(-np.arange(120) / 28.0)
    return y * np.clip(t / 0.05, 0, 1) * np.clip((1.2 - t) / 0.6, 0, 1)


def whoosh():
    """A sky lantern catching and lifting: a soft breath of flame and two quiet notes, Eb then Ab."""
    t = t_of(2.2)
    y = noise(t, 120, 900) * np.clip(t / 0.2, 0, 1) * np.exp(-t / 0.7) * 0.5
    for midi, at in ((75, 0.1), (80, 0.45)):
        u = np.clip(t - at, 0, None)
        y += np.sin(2 * np.pi * hz(midi) * u) * np.clip(u / 0.08, 0, 1) * np.exp(-u / 0.6) * 0.28
    return y * np.clip((2.2 - t) / 0.3, 0, 1)


def main():
    voices = {"whistle": whistle, "drum": drum, "harp": harp}
    for item in json.load(open(ITEMS))["items"]:
        attrs = item.get("attrs", {})
        make = voices.get(attrs.get("voice"))
        if make is None:
            continue
        for midi in attrs["notes"]:
            write("play_%s_%d" % (attrs["voice"], midi), make(midi), False)
    for name, make in (("play_thump", thump), ("play_pop", pop), ("play_blow", blow), ("play_fizz", fizz), ("play_lantern", whoosh)):
        write(name, make(), False)


if __name__ == "__main__":
    main()
