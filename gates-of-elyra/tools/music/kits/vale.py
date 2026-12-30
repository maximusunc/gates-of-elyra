"""The Vale's own: a guitar's singing treble string, a clarinet that breathes, a hand patting the guitar's wood, touched
harmonics, and a small bird that is learning the tune."""

import numpy as np

import fx
from palette import SR, TAU, curve, damp, env, harmonics, hiss, hz, modes, secs, string


def treble(midi, dur, vel, rng, bright=0.46):
    """The tune on a nylon string: a rest stroke, rounder than the picking, with a little vibrato once it has rung a moment."""
    f = hz(midi)
    y = string(f, 3.2, rng, bright, 3.4, 0.3, 0.12)
    t = np.arange(len(y)) / SR
    y += 0.45 * np.sin(TAU * f * t) * np.exp(-t / 0.8) * np.clip(t / 0.01, 0, 1)
    y = fx.resonate(y, [(110, 3, 1.6), (220, 3, 1.8), (430, 2, 2), (3600, -6, 0.8)])
    deep = 0.0009 * f / 440 * np.clip((t - 0.25) / 0.4, 0, 1)
    y = np.interp(t + deep * np.sin(TAU * 5.0 * t) / 5.0, t, y)
    return vel * damp(y, max(dur, 0.2), 0.16)


def clar(midi, dur, vel, rng, bend=0.0, attack=0.045):
    """A clarinet close by: hollow down low, rounder up high, and a long note swells and brightens a little as it's blown."""
    f = hz(midi)
    t = secs(dur + 0.16)
    up = float(np.clip((midi - 64) / 14.0, 0, 1))              # how far it is out of its low, hollow register
    ph = curve(midi, t, rng, bend, 0.05, 0.05, 4.8, 0.45, 0.015)
    low = harmonics(ph, [1, 0.03 + 0.10 * up, 0.42 - 0.22 * up, 0.03 + 0.03 * up], 6000, f)
    high = harmonics(ph, [0, 0, 0.12, 0.04, 0.22 - 0.10 * up, 0.04, 0.12 - 0.06 * up, 0.02, 0.05], 5200, f)
    e = env(t, dur, attack, 0.3, 0.84, 0.13)
    if dur > 0.6:
        e = e * (1 + 0.22 * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.5)
    air = hiss(len(t), max(400, f), 4500, rng)
    return 0.6 * vel * (low * e + high * e ** 2 + air * e * 0.009)


def pat(midi, dur, vel, rng):
    """The flat of a hand on the guitar's body: a soft thump with wood in it."""
    y = modes(98 * 2 ** ((midi - 60) / 12), [(1, 1, 0.09), (2.1, 0.5, 0.05), (3.7, 0.22, 0.025)], 0.6, 0.005)
    y[:1500] += 0.12 * hiss(1500, 200, 1600, rng) * np.exp(-np.arange(1500) / 350)
    return vel * y


def tap(midi, dur, vel, rng):
    """Two fingertips on the same wood, higher up."""
    y = modes(290 * 2 ** ((midi - 60) / 12), [(1, 1, 0.035), (1.7, 0.5, 0.022), (3.3, 0.25, 0.01)], 0.25, 0.002)
    y[:700] += 0.12 * hiss(700, 700, 3000, rng) * np.exp(-np.arange(700) / 160)
    return vel * y


def touched(midi, dur, vel, rng):
    """A guitar harmonic: the string only touched, so it rings like a small bell."""
    return 0.8 * vel * modes(hz(midi), [(1, 1, 1.0), (2, 0.16, 0.5), (3, 0.05, 0.2)], 3.6, 0.006)


def bird(midi, dur, vel, rng, bend=0.0):
    """A small bird across the brook: a round whistle that scoops into each note and flicks off the end of it."""
    n = max(dur, 0.1)
    t = secs(n + 0.05)
    m = midi - 1.6 * np.exp(-t / 0.018) + 0.10 * np.sin(TAU * 17 * t) * np.clip((t - 0.12) / 0.1, 0, 1)
    m = m + 1.2 * np.clip((t - n + 0.03) / 0.06, 0, 1)
    y = np.sin(TAU * np.cumsum(hz(m)) / SR)
    return 0.6 * vel * y * env(t, n * 0.8, 0.02, 0.15, 0.55, 0.09)


VOICES = {"treble": treble, "clar": clar, "pat": pat, "tap": tap, "touched": touched, "bird": bird}

# Where the clarinet flicks a finger on its way into a long note: (section, which time round, bar, step, the flicked note)
GRACES = [("a2", 0, 5, 3, 82), ("a3", 0, 1, 3, 82), ("a3", 0, 5, 3, 82)]


def events(sc, rng):
    at, bars = {}, 0
    for s in sc.order:
        at.setdefault(s, []).append(bars)
        bars += len(sc.sections[s]["chords"])
    out = []
    for name, k, bar, step, note in GRACES:
        beat = (at[name][k] + bar - 1) * sc.beats + step // 2 + (sc.swing if step % 2 else 0)
        out.append({"voice": "clar", "start": beat * 60 / sc.tempo - 0.055, "dur": 0.05, "midi": [note], "vel": 0.55})
    return out


def master(x, sc, rng):
    """Close and warm: the low notes in the middle, the room to the sides, and nothing at the very top."""
    x = fx.lowpass(x, 8000, 10)
    mid, side = (x[0] + x[1]) / 2, (x[0] - x[1]) / 2
    side = fx.lowpass(fx.highpass(side, 300), 3000, 6)
    return np.stack([mid + side, mid - side])
