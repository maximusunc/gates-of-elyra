"""Clickton's own things: a drum kit made of plastic bricks, and a band whose instruments are plastic too."""

import numpy as np

import fx
from palette import SR, TAU, curve, damp, env, harmonics, hiss, hz, modes, secs, string


def _tune(midi):
    return 2.0 ** ((midi - 60) / 12.0)


def brick(midi, dur, vel, rng):
    """One small brick put down on another: hard, hollow, over at once. `note=` is its size (higher is smaller)."""
    f = 940 * _tune(midi) * rng.uniform(0.985, 1.015)
    y = modes(f, [(1, 1, 0.011), (1.58, 0.55, 0.008), (2.43, 0.3, 0.005), (0.52, 0.35, 0.014)], 0.12, 0.0007)
    k = int(0.004 * SR)
    y[:k] += 0.3 * hiss(k, 1800, 9000, rng) * np.exp(-np.arange(k) / (0.0009 * SR))
    return 0.8 * vel * y


def snap(midi, dur, vel, rng):
    """Two bricks pressed together: they touch, the studs grip, and they are home (a deeper tock)."""
    y = np.zeros(int(0.22 * SR))
    touch = 0.4 * brick(midi + 7, dur, 1.0, rng)
    y[:len(touch)] += touch
    a, b = int(0.016 * SR), int(0.050 * SR)                     # the squeak of the studs going in
    y[a:b] += 0.07 * hiss(b - a, 1200, 3200, rng) * np.linspace(0.2, 1, b - a)
    home = modes(455 * _tune(midi), [(1, 1, 0.026), (2.02, 0.7, 0.014), (3.4, 0.35, 0.007), (5.3, 0.15, 0.004)], 0.16, 0.0007)
    y[b:b + len(home)] += home
    return 0.8 * vel * y


def plate(midi, dur, vel, rng):
    """A thumb on the big flat baseplate: the kit's bass drum, but you'd hardly call it that."""
    t = secs(0.32)
    f = 104 * _tune(midi) * (1 + 0.5 * np.exp(-t / 0.018))
    y = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.055) + 0.4 * np.sin(TAU * 236 * _tune(midi) * t) * np.exp(-t / 0.022)
    return vel * y * np.clip(t / 0.003, 0, 1)


def tub(midi, dur, vel, rng, thick=60.0, pour=0.0):
    """A tub of bricks, shaken for as long as the note: a rattle of small clicks, no two alike.
    thick: bricks a second; pour=1 tips it out instead (a rush that thins to the last few)."""
    d = max(dur, 0.1)
    y = np.zeros(int((d + 0.15) * SR))
    for _ in range(int(thick * d) + 4):
        u = rng.uniform() ** 1.8 if pour else np.clip(rng.normal(0.42, 0.2), 0, 0.98)
        amp = rng.uniform(0.25, 1.0) * (0.35 + 0.65 * (1 - u) if pour else 1.0)
        f = 1150 * _tune(midi) * 2 ** rng.normal(0, 0.42)
        g = modes(f, [(1, 1, 0.006), (1.7, 0.4, 0.004)], 0.04, 0.0008)
        i = int(u * d * SR)
        y[i:i + len(g)] += amp * g
    return 0.4 * vel * y


def toyupright(midi, dur, vel, rng, ring=1.0):
    """A piano a brick person could play: short stiff strings (so its overtones run sharp), two to a note and not quite
    agreeing, hard little plastic hammers, and a case too small to hold much bottom."""
    f = hz(midi)
    b = 0.00055 * 2 ** ((midi - 60) / 14.0)
    life = ring * 1.5 * 2 ** (-(midi - 60) / 26.0)
    t = secs(min(max(dur, 0.12) + 0.6, 4.0))
    y = np.zeros_like(t)
    for k in range(1, 15):
        fk = f * k * np.sqrt((1 + b * k * k) / (1 + b))         # (the note itself stays in tune)
        if fk > 8000:
            break
        a = (0.25 + np.abs(np.sin(np.pi * k / 5.6))) / k ** 1.15 * np.exp(-fk / (3400 + 2600 * vel))
        d = life / (1 + 0.4 * (k - 1))
        for c in (-0.0007, 0.0008):
            y += 0.5 * a * np.sin(TAU * fk * (1 + c) * t + rng.uniform(0, 6.28)) * (0.7 * np.exp(-t / (d * 0.4)) + 0.3 * np.exp(-t / d))
    m = int(0.0018 * SR)
    y[:m] *= np.sin(np.linspace(0, np.pi / 2, m)) ** 2
    knock = modes(780, [(1, 1, 0.009), (1.7, 0.5, 0.006), (0.45, 0.6, 0.014)], 0.08, 0.0008)
    y[:len(knock)] += 0.10 * knock
    y = fx.resonate(y, [(330, 2.5, 1.2), (900, 2.5, 1.2), (85, -5, 1.0)])
    return 0.9 * vel * damp(y, max(dur, 0.1), 0.06)


def melodica(midi, dur, vel, rng, bend=-0.22, attack=0.022):
    """A melodica: one metal reed in a plastic box, blown down a tube. Nasal, cheerful, a hair flat until the air gets going."""
    f = hz(midi)
    t = secs(dur + 0.09)
    ph = curve(midi, t, rng, bend, 0.03, 0.05, 5.6, 0.22)
    y = harmonics(ph, [0.75, 1, 0.8, 0.72, 0.55, 0.5, 0.36, 0.3, 0.2, 0.17, 0.12, 0.1, 0.07, 0.05], 8000, f)
    y += 0.05 * hiss(len(t), 1500, 6000, rng) * (0.4 + np.exp(-t / 0.03))
    y = fx.resonate(y, [(1250, 5, 1.5), (2900, 4, 1.4), (500, -4, 1.2), (150, -8, 0.9)])
    key = 0.05 * brick(64, dur, 1.0, rng)             # the plastic key going down
    y = 0.26 * y * env(t, dur, attack, 0.12, 0.85, 0.08)
    k = min(len(key), len(y))
    y[:k] += key[:k]
    return vel * y


def rods(midi, dur, vel, rng):
    """A toy piano: plastic hammers on steel rods. Each rod's overtones are nowhere near a tune, so it clanks."""
    f = hz(midi)
    y = modes(f, [(1, 1, 0.42), (1.004, 0.4, 0.5), (2.71, 0.5, 0.16), (5.15, 0.42, 0.07), (8.43, 0.2, 0.03), (0.5, 0.12, 0.05)], 1.6, 0.0008)
    knock = brick(57, dur, 1.0, rng)
    y[:len(knock)] += 0.22 * knock
    return 0.55 * vel * damp(y, max(dur, 0.25), 0.16)


def band(midi, dur, vel, rng):
    """The bass: a thick rubber band stretched over a brick box. It's pulled sharp, sags to its note and slaps the box."""
    f = hz(midi)
    t = secs(0.75)
    fr = f * 2 ** (0.9 * np.exp(-t / 0.022) / 12)
    ph = TAU * np.cumsum(fr) / SR
    y = sum(a * np.sin(k * ph + k) * np.exp(-t / d) for k, a, d in
            ((1, 1, 0.30), (2, 0.75, 0.22), (3, 0.5, 0.13), (4, 0.4, 0.09), (5, 0.32, 0.06), (6, 0.25, 0.045), (8, 0.2, 0.03), (11, 0.12, 0.02)))
    y = np.tanh(1.5 * y) * np.clip(t / 0.002, 0, 1)
    slap = brick(50, dur, 1.0, rng)
    y[:len(slap)] += 0.35 * slap
    return 0.7 * vel * damp(y, max(dur, 0.16), 0.05)


def ukechop(midi, dur, vel, rng):
    """A plastic ukulele, chopped: the strings are stopped by the hand that struck them."""
    y = string(hz(midi) * 2 ** (rng.normal(0, 0.04) / 12), 0.4, rng, 0.8, 0.5, 0.12)
    y = fx.resonate(y, [(620, 5, 1.6), (1500, 4, 1.4), (3300, 3, 1.4), (180, -6, 1)])
    k = int(0.02 * SR)
    y[:k] += 0.35 * hiss(k, 1800, 6500, rng) * np.exp(-np.arange(k) / (0.004 * SR))
    return vel * damp(y, 0.06, 0.03)


def beeper(midi, dur, vel, rng):
    """A toy car's horn: a buzzer the size of a stud."""
    f = hz(midi)
    t = secs(min(dur, 0.16) + 0.03)
    y = harmonics(TAU * f * t, [1, 0.1, 0.6, 0.12, 0.42, 0.1, 0.3, 0.06, 0.2, 0.04, 0.12], 7000, f)
    return 0.3 * vel * fx.resonate(y, [(1700, 5, 1.6), (350, -4, 1)]) * env(t, min(dur, 0.16), 0.004, 0.05, 0.9, 0.025)


VOICES = {"brick": brick, "snap": snap, "plate": plate, "tub": tub, "toyupright": toyupright, "melodica": melodica, "rods": rods,
          "band": band, "ukechop": ukechop, "beeper": beeper}


def events(sc, rng):
    """What is too quick for the grid: the piano's crushed notes, and the tub tipped out in the middle of the street."""
    at, bar = {}, 0
    for s in sc.order:
        at.setdefault(s, bar)
        bar += len(sc.sections[s]["chords"])
    beat = 60.0 / sc.tempo

    def when(section, b, step):                                 # b: bar from 1; step: eighths from 0, swung as the grid is
        whole, off = divmod(step, 2)
        return ((at[section] + b - 1) * sc.beats + whole + off * sc.swing) * beat

    out = []
    # a black note crushed in just before the white one it leans on
    for section, b, step, midi in [("a", 1, 1, 75), ("a", 3, 1, 77), ("a", 6, 0, 83), ("last", 1, 1, 75), ("last", 3, 2, 77),
                                   ("last", 6, 0, 83)]:
        out.append({"voice": "rh", "start": when(section, b, step) - 0.062, "dur": 0.06, "midi": [midi], "vel": 0.5})
    out.append({"voice": "tip", "start": when("bricks", 1, 0), "dur": 1.7, "midi": [60.5], "vel": 1.0})
    # the last bricks of the spill, counted out as they settle: each a little later and smaller than the one before
    t, gap = when("bricks", 3, 6), 0.20
    for k in range(6):
        out.append({"voice": "small", "start": t, "dur": 0.1, "midi": [66 + 2 * k], "vel": 0.8 - 0.1 * k})
        t += gap
        gap *= 0.72
    # a riffle: small bricks run together at double time into the next bar
    for section, bars in (("three", (2,)), ("a", (2, 4, 6)), ("lane", (1, 3, 5, 7, 10)), ("t2", (4,)), ("bricks", (3,)), ("last", (1, 3, 5, 6))):
        for b in bars:
            for k, (sixteenths, size) in enumerate(((0, 67), (1, 71), (2, 64), (3, 74))):
                out.append({"voice": "small", "start": when(section, b, 6) + sixteenths * beat / 4, "dur": 0.1, "midi": [size + 0.5],
                            "vel": 0.45 + 0.12 * k})
    return out


def master(x, sc, rng):
    """Plastic shines a little, but not so much that it fizzes."""
    return fx.lowpass(fx.resonate(x, [(2900, 4.5, 0.7)]), 12000, 2)
