"""Hollowsong's own sounds. The main one isn't an instrument, it's the canyon: `walls` gives everything back one bar late from the
other side, darker, and again fainter a bar after that. The tune is written so what comes back harmonises with what's being played.
Then the guitar's tremolo (one slow beat an eighth, in time), somebody whistling, a harmonica far off, sand, a skin drum, the wind."""

import numpy as np

import fx
from palette import SR, TAU, curve, env, harmonics, hiss, hz, modes, secs


def whistler(midi, dur, vel, rng, bend=0.0):
    """Somebody whistling with time to spare: slow slides, long notes that swell and then waver, a little breath."""
    f = hz(midi)
    t = secs(dur + 0.16)
    y = harmonics(curve(midi, t, rng, bend, 0.085, 0.15, 5.1, 0.55, 0.035), [1, 0.03, 0.008], 6000, f)
    long = np.clip((dur - 0.5) / 1.2, 0, 1)
    swell = 1 - 0.28 * long * (1 - np.sin(np.pi * np.clip(t / max(dur, 0.1), 0, 1)) ** 0.8)
    air = hiss(len(t), f * 0.9, min(f * 3, 4500), rng)
    return 0.55 * vel * (y * swell + 0.035 * air) * env(t, dur, 0.06, 0.3, 0.92, 0.17)


def mouthharp(midi, dur, vel, rng, bend=-0.4):
    """A harmonica: one reed scooped up into, and two hands opening and closing round it."""
    f = hz(midi)
    t = secs(dur + 0.25)
    ph = curve(midi, t, rng, bend, 0.06, 0.05, 4.7, 0.5, 0.03)
    body = harmonics(ph, [0.9, 1, 0.55, 0.3], 5000, f)
    edge = harmonics(ph, [0, 0, 0.3, 0.5, 0.6, 0.45, 0.38, 0.25, 0.2, 0.12], 5000, f)
    hands = 0.5 + 0.5 * np.sin(TAU * 4.7 * t + 1.0) * np.clip((t - 0.35) / 0.6, 0, 1)
    y = body * (0.8 + 0.2 * hands) + edge * (0.35 + 0.65 * hands) + 0.03 * hiss(len(t), 600, 3000, rng)
    return 0.3 * vel * fx.resonate(y, [(750, 4, 1.4), (1700, 3, 1.4), (4000, -8, 1)]) * env(t, dur, 0.07, 0.3, 0.9, 0.24)


def sand(midi, dur, vel, rng):
    """A handful of sand drawn across a drum skin: grains, thickening toward the end of the stroke."""
    d = max(dur, 0.12)
    t = secs(d + 0.12)
    n = len(t)
    grain = np.zeros(n)
    at = rng.integers(0, n, int(900 * n / SR))
    grain[at] = rng.uniform(0.2, 1.0, len(at))
    grain = fx.lowpass(grain, 400, 1)
    grain /= grain.max() + 1e-9
    y = hiss(n, 700 * 2 ** ((midi - 60) / 12), 4200, rng) * (0.35 + 0.65 * grain)
    p = np.clip(t / d, 0, 1)
    return vel * y * p ** 0.8 * np.clip((1.12 - t / d) / 0.45, 0, 1) ** 1.3


def skin(midi, dur, vel, rng):
    """One wide hand drum, struck with the flat of the fingers. C4 is its middle (a low E), higher notes nearer the rim."""
    f = 82.4 * 2 ** ((midi - 60) / 12)
    y = modes(f, [(1, 1, 0.2), (1.59, 0.5, 0.11), (2.14, 0.35, 0.08), (2.65, 0.2, 0.05)], 1.0, 0.004)
    k = int(0.05 * SR)
    y[:k] += 0.16 * hiss(k, 250, 1800, rng) * np.exp(-np.arange(k) / (0.012 * SR))
    return 0.8 * vel * y


# "brush" and "drum" so the report knows they have no pitch.
VOICES = {"whistler": whistler, "mouthharp": mouthharp, "brush": sand, "drum": skin}


def walls(bus, sc, side, near=0.5, far=0.2, dark=1700, low=150):
    """The canyon answering. side: where the first answer comes from (-1..1); the second comes from between the two."""
    n = bus.shape[1]
    bar = n // sc.length_bars()
    mono = bus.mean(axis=0) * np.sqrt(2)
    rng = np.random.default_rng(29)
    out = bus.copy()
    for late, gain, pan, top in ((1, near, side, dark), (2, far, -0.45 * side, dark * 0.6)):
        y = fx.bandpass(mono, low, top, 1)
        # a cliff isn't flat: most of it comes back together, and a rough edge straggles in behind
        rough = sum(rng.uniform(0.25, 0.5) * np.roll(y, int(d * SR)) for d in (0.043 * late, 0.097 * late, 0.171 * late))
        y = np.roll(y + 0.4 * rough, late * bar)
        gl, gr = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        out += gain * np.stack([gl * y, gr * y])
    return out


def throb(bus, sc, depth):
    """The amp: a big round speaker, and its tremolo, one slow beat to each eighth, fullest just as a note is struck."""
    bus = fx.resonate(bus, [(105, 7, 1.0), (220, 4, 1.2), (1300, -3, 1.0)])
    n = bus.shape[1]
    steps = sc.length_bars() * sc.steps_per_bar
    ph = TAU * (steps * np.arange(n) / n - 0.08)
    return bus * (1 - depth * (0.5 - 0.5 * np.cos(ph)))


FX = {
    "gtr": lambda b, sc: walls(throb(b, sc, 0.55), sc, 0.75, 0.5, 0.2, 1500),
    "low": lambda b, sc: walls(throb(b, sc, 0.4), sc, 0.75, 0.25, 0.0, 1200),
    "wh": lambda b, sc: walls(b, sc, -0.75, 0.6, 0.2, 1500, 250),
    "reed": lambda b, sc: walls(b, sc, -0.6, 0.45, 0.15, 1000, 250),
    "skin": lambda b, sc: walls(b, sc, 0.6, 0.5, 0.0, 900, 60),
}


def bed(n, sc, rng):
    """Evening wind down the canyon, and now and then a wind-harp's strings just starting to sing in it (E, B, D)."""
    t = np.arange(n) / SR
    out = fx.noise_loop(n, 160, 900, rng, slope=-4) * fx.swell(n, 7, rng, 0.25)
    for m, k, pan in ((64, 3, -0.6), (71, 4, 0.5), (76, 5, -0.2), (74, 2, 0.7)):
        gust = fx.swell(n, k, rng, 0.0) ** 4
        y = np.sin(TAU * fx.cycles(hz(m), n) * t + rng.uniform(0, 6)) * gust * (1 + 0.3 * np.sin(TAU * fx.cycles(2.1, n) * t))
        out += 0.5 * np.stack([(1 - pan) * y, (1 + pan) * y])
    return out


def master(x, sc, rng):
    """Dusk: nothing here is brighter than the guitar's snap, and what comes from the sides is only the dark part of it."""
    mid, side = fx.lowpass((x[0] + x[1]) / 2, 7000, 3), 0.9 * fx.lowpass((x[0] - x[1]) / 2, 3000, 3)
    return np.stack([mid + side, mid - side])
