"""Loftreach's own: a little capoed bouzouki, violins that swell and thin like cloud, a skin drum, a pennant,
and a wind that always blows the same way (left to right, like every weathervane there) and hums in the kite lines."""

import numpy as np

import fx
from palette import SR, TAU, env, hiss, hz, secs, section, string

# Where the gusts blow: (bar it starts, bars it takes to cross, how strong). They fill the tune's breaths.
GUSTS = [(4.8, 2.5, 0.6), (8.6, 2.5, 0.75), (16.6, 2.4, 0.7), (18.9, 2.8, 0.75), (22.1, 4.2, 1.0), (30.8, 2.2, 0.45), (35.4, 3.2, 1.0),
         (37.4, 4.4, 0.95), (40.0, 3.0, 0.7), (44.8, 2.0, 0.4), (48.5, 2.6, 0.6), (51.2, 3.4, 0.7), (53.4, 3.0, 0.8)]


def skystring(midi, dur, vel, rng, sweep=0.0, bright=0.7, ring=2.4):
    """A small bouzouki, capoed high: paired steel strings, the lower pairs an octave apart, so even its low notes shine.
    sweep: milliseconds the pick takes per semitone across a chord (+ a downstroke, - an upstroke)."""
    f = hz(midi)
    y = string(f, min(ring, 2.6), rng, bright, ring, 0.13)
    if midi < 66:
        y = y + 0.38 * string(2.001 * f, min(ring, 2.6), rng, bright * 0.9, ring * 0.7, 0.16)
    else:
        y = y + 0.55 * string(f * 1.0014, min(ring, 2.6), rng, bright, ring * 0.9, 0.15)
    y = fx.resonate(y, [(230, 3, 1.5), (520, 3, 1.6), (1500, 2, 1.2), (5200, -5, 0.8)])
    late = max(0.0, (midi - 60) * sweep if sweep >= 0 else (midi - 80) * sweep) / 1000.0
    return 0.6 * vel * np.concatenate([np.zeros(int(late * SR)), y])


def kitepipe(midi, dur, vel, rng, bend=0.0, air=0.04, chiff=0.42):
    """One tube of a pan flute, played light: a puff of air as it speaks, the pitch lifting into the note, then almost
    pure. Most of the breath is at the front, so a leap is heard as two people blowing in turn."""
    f = hz(midi)
    t = secs(dur + 0.22)
    lift = -0.22 * np.exp(-t / 0.028) + (bend * np.exp(-t / 0.05) if bend else 0.0)
    wave = 0.09 * np.clip((t - 0.45) / 0.6, 0, 1) * np.sin(TAU * 4.9 * t + rng.uniform(0, 6.28))
    ph = TAU * np.cumsum(hz(midi + lift + wave)) / SR
    y = np.sin(ph) + 0.05 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph) * (0.6 + 0.8 * np.exp(-t / 0.12)) + 0.03 * np.sin(5 * ph)
    wind = hiss(len(t), 0.9 * f, 2.6 * f, rng)
    y = y * env(t, dur, 0.028, 0.3, 0.84, 0.2) + wind * (air * env(t, dur, 0.02, 0.12, 0.35, 0.12) + chiff * np.exp(-t / 0.026) * np.clip(t / 0.004, 0, 1))
    return 0.6 * vel * y


def violins(midi, dur, vel, rng, arc=0.6, bright=0.3):
    """The palette's string section, violins only: every long note swells, then thins out to nothing."""
    y = section(midi, dur, vel, rng, attack=min(1.1, 0.12 + 0.28 * dur), bright=bright)
    t = np.arange(len(y)) / SR
    depth = arc * np.clip((dur - 0.6) / 2.0, 0, 1)
    return y * (1 - depth + depth * np.sin(np.pi * np.clip(t / (dur + 0.5), 0, 1)) ** 0.8)


def skin(midi, dur, vel, rng):
    """A frame drum under the fingers: note 57 is the middle of the skin, higher ones nearer the edge."""
    edge = float(np.clip((midi - 57) / 7.0, 0, 1))
    t = secs(0.7 - 0.4 * edge)
    f = (138 + 90 * edge) * (1 + 0.16 * np.exp(-t / 0.03))
    ph = TAU * np.cumsum(f) / SR
    y = np.sin(ph) * np.exp(-t / (0.10 - 0.05 * edge)) + (0.3 + 0.4 * edge) * np.sin(1.59 * ph) * np.exp(-t / 0.06)
    y += (0.12 + 0.3 * edge) * hiss(len(t), 350, 2600, rng) * np.exp(-t / 0.014)
    return vel * y * np.clip(t / 0.004, 0, 1)


def pennant(midi, dur, vel, rng):
    """A flag on a pole: two or three soft flaps of cloth."""
    t = secs(0.34)
    e = sum(a * np.exp(-((t - at) / w) ** 2) for at, a, w in ((0.035, 1.0, 0.016), (0.115, 0.55, 0.020), (0.205, 0.3, 0.026)))
    return 0.6 * vel * hiss(len(t), 260, 1700, rng) * e


VOICES = {"skystring": skystring, "kitepipe": kitepipe, "violins": violins, "skin": skin, "pennant": pennant}


def _gusts(n, sc):
    """For each gust: which samples it covers (wrapping round the loop), its strength there, and where it is (-1 left, 1 right)."""
    bar = n / sc.length_bars()
    for at, bars, much in GUSTS:
        m = int(bars * bar)
        u = np.arange(m) / m
        yield (int(at * bar) + np.arange(m)) % n, much * np.sin(np.pi * u ** 0.8) ** 1.6, 2 * u - 1


def _lean(amount, louder):
    """The gusts carry this voice a little to the right, and lift it."""
    def fn(bus, sc):
        n = bus.shape[1]
        push = np.zeros(n)
        for i, e, _ in _gusts(n, sc):
            push[i] = np.maximum(push[i], e)
        out = bus * 10 ** (louder * push / 20)
        moved = amount * push
        return np.stack([out[0] * (1 - moved), out[1] + moved * out[0]])
    return fn


FX = {"pick": _lean(0.55, 1.5), "down": _lean(0.35, 1.0), "up": _lean(0.35, 1.5), "high": _lean(0.4, 2.0), "flag": _lean(0.6, 5.0)}


def bed(n, sc, rng):
    """A light steady breeze, the gusts going over from left to right, and the kite lines singing in them: as the wind
    gets up, a line jumps from one overtone to the next (A, E, A, E: they sit in every chord of the tune)."""
    out = 0.13 * fx.noise_loop(n, 250, 1500, rng, slope=-3) * fx.swell(n, 9, rng, 0.5)
    low, mid, top = (fx.noise_loop(n, a, b, rng, False, -3) for a, b in ((160, 600), (450, 1500), (1100, 4200)))
    for i, e, x in _gusts(n, sc):
        air = low[i] * e * 0.7 + mid[i] * e ** 1.5 * 0.75 + top[i] * e ** 2.6 * 0.34
        t = np.arange(len(i)) / SR
        for ratio, at, a in ((2, 0.30, 0.10), (3, 0.52, 0.12), (4, 0.72, 0.10), (6, 0.92, 0.05)):
            f = 220 * ratio * (1 + 0.004 * e)
            on = np.exp(-((e - at) / 0.13) ** 2) * np.minimum(e * 6, 1)
            air += a * on * np.sin(TAU * np.cumsum(f) / SR) * (1 + 0.35 * np.sin(TAU * (2.1 + 0.3 * ratio) * t))
        th = (0.85 * x + 1) * np.pi / 4
        out[0, i] += air * np.cos(th)
        out[1, i] += air * np.sin(th)
    return out
