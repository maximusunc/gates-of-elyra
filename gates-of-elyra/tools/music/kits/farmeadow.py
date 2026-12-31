"""Farmeadow's own: a porch fiddle that knows a new bow from a slur, a clawhammer banjo, a strummed guitar, boots on porch boards, a
skylark a long way up, and the wind in the grass."""

import numpy as np

import fx
from palette import SR, TAU, damp, harmonics, hiss, hz, modes, secs, slide, string


def bow(midi, dur, vel, rng, bend=0.0, bite=1.0, open=0.0):
    """A fiddle played for dancing. A note at full weight is a new bow (it bites); a soft one (`?` in the score) is slurred on
    from the note before, so it only changes pitch. open=1 is an open string: no vibrato, plainer, rings on a little."""
    slur = vel < 0.66
    f = hz(midi)
    t = secs(dur + 0.16)
    m = midi + bend * np.exp(-(t / 0.085) ** 1.6)
    if not open:
        m = m + rng.normal(0, 0.035) + 0.03 * np.sin(TAU * 0.8 * t + rng.uniform(0, 6))
        if dur > 0.5:
            m = m + 0.11 * np.clip((t - 0.28) / 0.3, 0, 1) * np.sin(TAU * 5.3 * t + rng.uniform(0, 6))
    grip = fx.lowpass(rng.standard_normal(len(t)), 45)                  # the hair catching and letting go
    grip /= np.std(grip) + 1e-9
    m = m + 0.02 * grip * (1 if slur else 1 + 3 * np.exp(-t / 0.03))
    ph = TAU * np.cumsum(hz(m)) / SR
    amps = [abs(np.sin(np.pi * k * 0.127)) ** 0.5 / k ** 0.98 for k in range(1, 26)]
    y = harmonics(ph, amps, 7500, f)
    y += (0.03 if open else 0.05) * hiss(len(t), 1200, 4200, rng) * (1 + np.sin(ph))
    if not slur:
        y += 0.4 * bite * hiss(len(t), 600, 3600, rng) * np.exp(-t / 0.016)
    y = fx.resonate(y, [(285, 3, 2.4), (470, 3, 3), (640, 3, 3), (1100, 1, 1.4), (2300, 2, 1.2), (4800, -9, 0.9)])
    a = 0.028 if slur else 0.015
    e = np.sin(np.clip(t / a, 0, 1) * np.pi / 2) ** 2
    e *= 1 + (0.0 if slur else 0.3 * bite * np.exp(-t / 0.05)) + 0.14 * np.sin(np.pi * np.clip(t / max(dur, 0.1), 0, 1))
    e *= np.where(t < dur, 1.0, np.exp(-np.maximum(t - dur, 0) / (0.035 if open else 0.022)))
    return 0.4 * vel ** 0.6 * y * e * (1 + 0.05 * grip)


def claw(midi, dur, vel, rng, bend=0.0, bright=0.72):
    """A clawhammer banjo: the back of a nail coming down on the string, and the knock of the skin under it. Chords are brushed,
    low string first."""
    y = string(hz(midi), 1.4, rng, bright, 1.15, 0.2)
    y = fx.resonate(y, [(330, 5, 1.6), (820, 5, 1.5), (120, -8, 1), (3600, -5, 0.8)])
    y = slide(y, bend, 0.05)
    k = int(0.09 * SR)
    t = np.arange(k) / SR
    y[:k] += 0.22 * np.sin(TAU * 235 * t) * np.exp(-t / 0.016) + 0.11 * hiss(k, 900, 3400, rng) * np.exp(-t / 0.003)
    late = int(max(midi - 57, 0) * 0.0011 * SR) if dur < 0.2 else 0
    return vel * np.concatenate([np.zeros(late), y])


def strum(midi, dur, vel, rng, bright=0.62):
    """The chick of boom-chick: a pick drawn down the top strings, then the hand laid on them."""
    y = string(hz(midi), 1.2, rng, bright, 1.6, 0.17)
    y = damp(fx.resonate(y, [(130, -4, 1), (260, 3, 1.6), (2600, 2, 1), (5500, -4, 0.8)]), dur, 0.045)
    return vel * np.concatenate([np.zeros(int(max(midi - 55, 0) * 0.0013 * SR)), y])


def boards(midi, dur, vel, rng, tap=0.0):
    """A boot on a porch: the plank, the hollow under it, and a scuff. tap=1 is a shoe tip, all plank and no hollow."""
    s = 2 ** ((midi - 60) / 12) * (1 + rng.normal(0, 0.012))
    y = modes(1.0, [(88 * s, 1.0 - 0.8 * tap, 0.07), (141 * s, 0.8 - 0.3 * tap, 0.05), (247 * s, 0.5, 0.032), (415 * s, 0.35, 0.018),
                    (760 * s, 0.2 + 0.2 * tap, 0.009), (1310 * s, 0.10 + 0.12 * tap, 0.005)], 0.4, 0.0012)
    t = np.arange(len(y)) / SR
    return vel * (y + 0.07 * hiss(len(y), 700, 3200, rng) * np.exp(-t / 0.02))


def lark(midi, dur, vel, rng):
    """A skylark, high up: it never stops for breath. Little figures, each said a few times over, then the next."""
    out = np.zeros(int(dur * SR))
    at = 0.0
    while at < dur - 0.4:
        d = rng.uniform(0.045, 0.12)
        lo, hi = sorted(rng.uniform(2300, 4600, 2))
        kind = rng.integers(0, 4)
        for _ in range(int(rng.integers(2, 7))):
            t = secs(d)
            u = t / d
            fr = [lo + (hi - lo) * u, hi - (hi - lo) * u, lo + (hi - lo) * np.sin(np.pi * u), hi + 260 * np.sin(TAU * 38 * t)][kind]
            i = int(at * SR)
            y = np.sin(TAU * np.cumsum(fr) / SR) * np.sin(np.pi * u) ** 1.2 * rng.uniform(0.6, 1)
            y = y[:max(len(out) - i, 0)]
            out[i:i + len(y)] += y
            at += d + rng.uniform(0.012, 0.03)
        at += rng.choice([0.0, 0.02, 0.09])
    t = np.arange(len(out)) / SR
    air = 0.6 + 0.25 * np.sin(TAU * 0.31 * t) + 0.15 * np.sin(TAU * 0.83 * t + 1)      # the wind takes some of it
    return vel * out * air * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.8


VOICES = {"bow": bow, "claw": claw, "strum": strum, "boards": boards, "lark": lark}


def events(sc, rng):
    """The lark, once: over the fiddle on its own."""
    bar = sc.steps_per_bar * sc.step_seconds
    at = 0
    for name in sc.order:
        if name == "open1":
            return [{"voice": "lark", "start": (at + 3.5) * bar, "dur": 11.5 * bar, "midi": [98], "vel": 0.8}]
        at += len(sc.sections[name]["chords"])
    return []


def master(x, sc, rng):
    """An old band stood close together: the very top taken off, where there is mostly scratch, and the sparkle kept near the middle."""
    mid, side = (x[0] + x[1]) / 2, fx.lowpass((x[0] - x[1]) / 2, 4000, 2)
    return fx.lowpass(np.stack([mid + side, mid - side]), 8800, 4)


def bed(n, sc, rng):
    """Wind over long grass."""
    low = fx.noise_loop(n, 160, 700, rng, slope=-4) * fx.swell(n, 7, rng, 0.35)
    grass = fx.noise_loop(n, 1500, 4200, rng, slope=-3) * fx.swell(n, 11, rng, 0.1)
    return low + 0.35 * grass
