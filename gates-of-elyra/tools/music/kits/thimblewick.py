"""Thimblewick's own players: a whistle cut from a grass straw, a bee that flies across, a great many small feet, and
the tread of somebody enormous."""

import numpy as np

import fx
from palette import TAU, curve, env, harmonics, hiss, hz, modes, secs

SR = 44100

# The bee's flights, in sixteenths (12 a bar): each bar is a loop in the air, (middle note, how wide, up first or down first).
# None is a note held, hovering. The two flights are told apart by the note they are written on.
OUT = [(67, 2, 1), (70, 3, 1), (69, 3, -1), (72, 4, 1), (70, 3, -1), (67, 3, 1), (72, 0, 1)]     # in from the left, round, down on a flower
AWAY = [(69, 4, 1), (74, 3, 1), (70, 4, -1), (72, 2, 1), (72, 1, 1)]                             # off again, and away to the right
FLIGHTS = {65: OUT, 69: AWAY}


def _path(loops):
    out = []
    for mid, wide, up in loops:
        out += [mid + round(up * wide * np.sin(TAU * i / 12)) for i in range(12)]
    return out


def bee(midi, dur, vel, rng):
    """One flight: a small reed buzzing without a breath, flicked from note to note, with wings in it."""
    path = _path(FLIGHTS.get(int(round(midi)), [(midi, 0, 1)] * 4))
    t = secs(dur + 0.1)
    step = dur / len(path)
    at = np.minimum((t / step).astype(int), len(path) - 1)
    k = int(0.022 * SR)
    m = np.convolve(np.pad(np.array(path, float)[at], (k, k), "edge"), np.hanning(k) / np.hanning(k).sum(), "same")[k:-k]
    m += 0.10 * np.sin(TAU * 7.3 * t) + 0.05 * np.sin(TAU * 12.1 * t + 1)
    ph = TAU * np.cumsum(hz(m)) / SR
    y = harmonics(ph, [0.8, 1, 0.75, 0.6, 0.42, 0.3, 0.2, 0.13, 0.08], 4200, 440)
    y = fx.resonate(y, [(950, 5, 1.6), (2700, -7, 0.9)])
    y *= 0.72 + 0.28 * np.sin(TAU * 27 * t) ** 2          # wings
    y += 0.05 * hiss(len(t), 700, 2600, rng)
    return 0.3 * vel * y * env(t, dur, 0.25, 0.2, 1.0, 0.09)


def straw(midi, dur, vel, rng, bend=0.0):
    """A whistle cut from a grass straw: small, quick to speak, a chirp of air, over the moment it's let go."""
    t = secs(dur + 0.09)
    ph = curve(midi, t, rng, bend or -0.35, 0.03 if bend else 0.012, 0.09, 6.2, 0.22, 0.02)
    y = harmonics(ph, [1, 0.16, 0.07, 0.02], 8000, hz(midi))
    y *= env(t, dur, 0.014, 0.12, 0.8, 0.07)
    y += hiss(len(t), 1200, 5200, rng) * (0.10 * np.exp(-t / 0.018) * np.clip(t / 0.003, 0, 1) + 0.012 * env(t, dur, 0.01, 0.1, 0.8, 0.07))
    return 0.55 * vel * y


def feet(midi, dur, vel, rng):
    """Six feet at a run: three and three, on a dry leaf."""
    out = np.zeros(int(0.42 * SR))
    for i, when in enumerate((0.0, 0.032, 0.064, 0.197, 0.229, 0.261)):
        y = modes(rng.uniform(1500, 2300), [(1, 1, 0.007), (1.7, 0.5, 0.004)], 0.05, 0.0006)
        k = int((when + rng.uniform(0, 0.006)) * SR)
        out[k:k + len(y)] += (1.0 if i % 3 == 0 else 0.6) * y
    return 0.6 * vel * out


def tread(midi, dur, vel, rng):
    """A boot coming down a long way off, felt through the ground, and the grass moving round it."""
    t = secs(1.0)
    f = 78 + 50 * np.exp(-t / 0.05)
    y = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.17) * np.clip(t / 0.012, 0, 1)
    y += 0.4 * np.sin(TAU * 1.7 * np.cumsum(f) / SR) * np.exp(-t / 0.09) * np.clip(t / 0.012, 0, 1)
    grass = hiss(len(t), 500, 2400, rng) * np.clip(t / 0.06, 0, 1) * np.exp(-t / 0.2)
    return 0.8 * vel * (y + 0.10 * grass)


VOICES = {"bee": bee, "straw": straw, "feet": feet, "tread": tread}


def _bee_at(sc):
    """The bar the bee's section starts on."""
    bar = 0
    for name in sc.order:
        if name == "bee":
            return bar
        bar += len(sc.sections[name]["chords"])
    return None


def events(sc, rng):
    bar = sc.steps_per_bar * sc.step_seconds
    a = _bee_at(sc)
    if a is None:
        return []
    return [{"voice": "bee", "start": a * bar, "dur": len(OUT) * bar - 0.25, "midi": [65]},
            {"voice": "bee", "start": (a + 8) * bar - 0.1, "dur": len(AWAY) * bar, "midi": [69]}]


def _fly(bus, sc):
    """Where the bee is: from the far left, round in circles, to rest a little right of the middle; then away to the right."""
    n = bus.shape[1]
    b = np.arange(n) / n * sc.length_bars() - _bee_at(sc)          # bars since it came
    pan = np.interp(b, [0, 2, 3.5, 5, 6.5, 8, 9, 10, 11, 13], [-1, -0.5, 0.55, -0.45, 0.25, 0.25, -0.35, 0.3, 0.7, 1])
    near = np.interp(b, [0, 2, 3.5, 5, 6.5, 7.2, 8, 9, 10, 11, 13], [0.12, 0.6, 1, 0.7, 0.8, 0.5, 0.7, 1, 0.75, 0.4, 0.0])
    pan = np.clip(pan + 0.12 * np.sin(TAU * b), -1, 1)
    ang = (pan + 1) * np.pi / 4
    return bus * np.sqrt(2) * near * np.stack([np.cos(ang), np.sin(ang)])


FX = {"bee": _fly}


def master(x, sc, rng):
    """There is nothing to hear up there, and it costs the file a tenth of its size."""
    return fx.lowpass(x, 9000, 6)
