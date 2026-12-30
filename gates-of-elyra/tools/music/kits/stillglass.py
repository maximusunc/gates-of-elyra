"""Stillglass: a plucked pane of glass and its reflection, wet glasses rubbed round the rim, and a stone skipping over the lake."""

import numpy as np

import fx
from palette import TAU, curve, env, harmonics, hiss, hz, modes, secs, string

SR = 44100


def pane(midi, dur, vel, rng, under=0.0):
    """A harp strung with glass: a clear string and the ring of a thin pane. under=1 is the same one seen in the water:
    rounder, no fingernail, its pitch swaying a few cents."""
    f = hz(midi)
    length = min(max(dur, 0.5) + 2.4, 5.5)
    y = string(f, length, rng, 0.84 - 0.24 * under, 6.0, 0.21, 0.05 + 0.3 * under)
    t = np.arange(len(y)) / SR
    life = 1.9 * (494 / f) ** 0.35
    ring = np.sin(TAU * f * t) * np.exp(-t / life) + 0.30 * np.sin(TAU * f * 2.002 * t) * np.exp(-t / (life * 0.5))
    ring += (0.32 - 0.20 * under) * np.sin(TAU * f * 2.76 * t) * np.exp(-t / 0.30) + (0.10 - 0.09 * under) * np.sin(TAU * f * 5.1 * t) * np.exp(-t / 0.06)
    y = 0.62 * y + 0.5 * ring * np.sin(np.clip(t / (0.002 + 0.007 * under), 0, 1) * np.pi / 2) ** 2
    if under:
        y = np.interp(np.arange(len(y)) + under * 14 * np.sin(TAU * 0.62 * t + rng.uniform(0, 6.28)), np.arange(len(y)), y)
    y = y * np.exp(-np.maximum(t - dur, 0) / 0.42)      # a finger laid on it after its written length, so the lines stay clear
    tail = int(0.05 * SR)
    y[-tail:] *= np.linspace(1, 0, tail)
    return 0.8 * vel * y


def rim(midi, dur, vel, rng, beat=0.8, cents=0.0, squeak=0.5):
    """A wet finger going round the rim of a glass. It catches with a small squeak, a hair flat, then the glass sings:
    one strong tone, a little of the next two, and it swells and sinks slowly as the finger passes its stiff places."""
    f = hz(midi + cents / 100)
    t = secs(dur + 2.6)
    catch = 0.16 + 0.10 * rng.uniform()                 # when the finger takes hold
    m = midi + cents / 100
    ph = curve(m, t, rng, -0.22, 0.16, 0, drift=0.012)
    rub = 0.5 + 0.5 * np.sin(TAU * beat * t + rng.uniform(0, 6.28))
    swell = 1 / (1 + np.exp(-(t - catch - 0.55) / 0.17))
    hold = np.where(t < dur, 1.0, np.exp(-np.maximum(t - dur, 0) / 0.62))
    y = np.sin(ph) + (0.10 + 0.10 * rub) * np.sin(2 * ph + 0.7) + (0.035 + 0.05 * rub) * np.sin(3 * ph) + 0.018 * rub * np.sin(5 * ph)
    y += 0.16 * np.sin(ph * (1 + 0.45 / f) + 1.1)       # the glass isn't quite round: two notes a hair apart
    y *= swell * (0.68 + 0.32 * rub) * hold
    # the finger: stick and slip at the note's own pitch, heard as a thin wet rubbing, most of it before the note speaks
    skin = hiss(len(t), 1800, 5200, rng) * np.maximum(np.sin(ph), 0) ** 3
    y += squeak * skin * (0.10 * np.exp(-((t - catch) / 0.12) ** 2) + 0.012 * swell * rub * hold)
    chirp = TAU * np.cumsum(f * 3 * (1 + 0.10 * np.exp(-t / 0.07))) / SR
    y += squeak * 0.10 * np.sin(chirp) * np.exp(-((t - catch) / 0.07) ** 2)
    y[-2000:] *= np.linspace(1, 0, 2000)
    return 0.5 * vel * y


def ting(midi, dur, vel, rng):
    """A fingertip flicked against a thin glass."""
    f = hz(midi)
    y = modes(f, [(1, 1, 0.9 * (660 / f) ** 0.4), (1.004, 0.35, 0.8), (2.32, 0.20, 0.25), (4.25, 0.07, 0.06)], 3.6, 0.003)
    y[-2000:] *= np.linspace(1, 0, 2000)
    return 0.7 * vel * y


VOICES = {"pane": pane, "rim": rim, "ting": ting}


# ----------------------------------------------------------------------------------- skipping stones

def _throws(sc):
    """[(seconds, odd)]: when each stone is thrown. `skip` is after the tune; the odd one is the last thing in the piece."""
    bar, out, at = sc.steps_per_bar * sc.step_seconds, [], 0
    for name in sc.order:
        n = len(sc.sections[name]["chords"])
        if name == "mirror":
            out.append(((at + n - 1) * bar + 8 * sc.step_seconds, False))
        if name == "again":
            out.append(((at + n - 1) * bar + 5 * sc.step_seconds, True))
        at += n
    return out


def events(sc, rng):
    """A stone (B5) and its reflection (B3) touch the water together, quicker and fainter each time. The odd one sinks after
    three, and its reflection goes on alone, evenly."""
    out = []
    for start, odd in _throws(sc):
        at, gap = start, 0.60
        for k in range(3 if odd else 5):
            vel = 0.9 * 0.76 ** k
            out.append({"voice": "stone", "start": at, "dur": 0.3, "midi": [83], "vel": vel})
            out.append({"voice": "under", "start": at, "dur": 0.3, "midi": [59], "vel": vel})
            at += gap
            gap *= 0.80
        if odd:
            for k in range(5):
                out.append({"voice": "under", "start": at, "dur": 0.3, "midi": [59], "vel": 0.52 * 0.86 ** k})
                at += 0.52
    return out


def _cross(bus, sc):
    """The stone goes from one side of the lake to the other as it skips."""
    n = bus.shape[1]
    t = np.arange(n) / SR
    pos = np.full(n, -0.85)
    for start, odd in _throws(sc):
        since = (t - start) % (n / SR)
        near = since < 9
        pos[near] = (-0.85 + 1.7 * np.clip(since[near] / (4.0 if odd else 2.3), 0, 1))
    mono = (bus[0] + bus[1]) / np.sqrt(2)
    return np.stack([mono * np.cos((pos + 1) * np.pi / 4), mono * np.sin((pos + 1) * np.pi / 4)])


FX = {"land": lambda bus, sc: fx.resonate(bus, [(300, -3, 0.8), (3400, 8, 0.6)]),      # the pane's glitter
      "lake": lambda bus, sc: fx.resonate(bus, [(250, -3, 0.8), (2600, 5, 0.6)]),
      "stone": lambda bus, sc: _cross(bus, sc),
      "under": lambda bus, sc: _cross(bus, sc)}
