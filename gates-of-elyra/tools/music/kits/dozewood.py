"""Dozewood's own: a music box with tired teeth, people humming, a string wound with yarn, the box's key, breath and a purr.

Nothing here has a hard edge: every onset is padded. The sleepy timing is here too. The score's verses aren't in its `play`
line; events() below plays them, slowing at the end of every phrase and more and more as the box runs down.
"""

import numpy as np

import fx
from palette import TAU, hiss, hz, modes, piano, secs, string

SR = 44100
VERSES = ["turn", "one", "two", "dream", "nod"]


# ------------------------------------------------------------------------------------- the clock

def clock(sc):
    """(grid times, real times, where each verse starts), in seconds. The real ones fill the loop exactly."""
    spb = sc.steps_per_bar
    slow, at = [], {}
    for name in VERSES:
        at[name] = len(slow)
        bars = len(sc.sections[name]["chords"])
        steps = bars * spb
        for i in range(steps):
            through = i / steps
            # just wound it goes along; by the end the spring is nearly spent
            s = {"turn": 1.0, "one": 0.93 + 0.05 * through, "two": 1.0, "dream": 1.02}.get(name, 1.08 + 0.34 * through)
            if name != "turn":
                into = (i % (4 * spb)) / spb             # bars into this phrase of four
                s *= 1 + 0.05 * np.clip(1 - into * 2, 0, 1) + 0.42 * np.clip((into - 2.5) / 1.5, 0, 1) ** 1.6
            slow.append(s)
    grid = np.arange(len(slow) + 1) * sc.step_seconds
    real = np.concatenate([[0], np.cumsum(slow)]) * sc.step_seconds
    whole = sc.length_bars() * spb * sc.step_seconds
    if abs(real[-1] / whole - 1) > 0.03:
        print(f"  dozewood: the verses want {real[-1] / whole * sc.length_bars():.1f} bars, the clock has {sc.length_bars()}")
    real *= whole / real[-1]
    return grid, real, {k: real[i] for k, i in at.items()}


def events(sc, rng):
    grid, real, _ = clock(sc)
    kept, sc.order = sc.order, VERSES
    out = sc.events()
    sc.order = kept
    for e in out:
        end = e["start"] + e["dur"]
        e["start"], end = np.interp([e["start"], end], grid, real)
        e["dur"] = float(end - e["start"])
        e["start"] = float(e["start"])
    return out


# ------------------------------------------------------------------------------------ instruments

def tiredbox(midi, dur, vel, rng):
    """A music box under a pillow. Each tooth is a little flat, always by its own amount; they come in pairs that beat slowly."""
    flat = 5 + 8 * ((int(midi) * 5) % 7) / 6            # cents
    f = hz(midi - flat / 100)
    d = 1.1 * (523 / f) ** 0.4
    y = modes(f, [(1, 1, d), (1.0021, 0.3, d * 0.9), (2.002, 0.2, d * 0.4), (3.01, 0.07, d * 0.2), (6.27, 0.05, 0.06)], d * 4, 0.03)
    k = int(0.09 * SR)
    y[:k] += 0.05 * hiss(k, 120, 600, rng) * np.sin(np.pi * np.arange(k) / k) ** 2      # the wood under it
    return vel * y


def hums(midi, dur, vel, rng, bend=0.0, singers=3, sleepy=0.5):
    """People humming with their mouths shut, close by, not quite together. A slide is a slow one, and as a note is let go
    it sinks (`sleepy`, in semitones)."""
    t = secs(dur + 0.75)
    out = np.zeros_like(t)
    f = hz(midi)
    for _ in range(int(singers)):
        late = rng.uniform(0, 0.05) if singers > 1 else 0.0
        s = np.maximum(t - late, 0)
        m = midi + (rng.normal(0, 0.05) if singers > 1 else 0.0) - 0.12 * np.exp(-s / 0.09)
        m = m + bend * np.exp(-s / 0.13) * (1 + s / 0.13) + 0.045 * np.sin(TAU * rng.uniform(0.3, 0.7) * t + rng.uniform(0, 6.28))
        m = m + 0.07 * np.clip((s - 0.6) / 0.8, 0, 1) * np.sin(TAU * rng.uniform(4.2, 5.0) * t)
        m = m - sleepy * np.clip((t - dur) / 0.6, 0, 1)
        ph = TAU * np.cumsum(hz(m)) / SR + rng.uniform(0, 6.28)
        e = np.sin(np.clip(s / 0.17, 0, 1) * np.pi / 2) ** 2 * (0.86 + 0.14 * np.exp(-s / 0.5))
        e = e * np.where(t < dur, 1.0, np.exp(-(t - dur) / 0.12)) * np.clip((t[-1] - t) / 0.1, 0, 1)
        y = sum(np.sin(k * ph) / k ** 1.25 for k in range(1, 13) if f * k < 3500)
        out += y * e
    out = fx.resonate(out / np.sqrt(singers), [(270, 7, 1.6), (620, 2, 1.8), (1050, -7, 1.4), (2600, -11, 0.9)])
    k = int(0.3 * SR)
    out[:k] += 0.03 * hiss(k, 400, 1500, rng) * np.sin(np.pi * np.arange(k) / k) ** 2   # a little breath first
    return 0.25 * vel * out


def quilted(midi, dur, vel, rng):
    """An old felt piano with a quilt over it: no hammers, each note leans in."""
    y = piano(midi, dur, vel, rng, 1.0)
    k = int(0.05 * SR)
    y[:k] *= np.sin(np.linspace(0, np.pi / 2, k)) ** 2
    return y


def yarn(midi, dur, vel, rng):
    """A plucked string wound with yarn: round, short, no nail."""
    y = string(hz(midi), 2.2, rng, 0.14, 1.9, 0.34, 0.9)
    y = fx.resonate(fx.lowpass(y, 1500), [(180, 3, 1.4), (420, 3, 1.6)])
    return vel * y * np.clip((2.2 - np.arange(len(y)) / SR) / 0.3, 0, 1)


def _pat(f, level, rng):
    """One felted tick of wood."""
    t = secs(0.12)
    return level * (np.sin(TAU * f * t) * np.exp(-t / 0.02) + 0.6 * hiss(len(t), 200, 1100, rng) * np.exp(-t / 0.014)) * np.sin(np.clip(t / 0.008, 0, 1) * np.pi / 2) ** 2


def turnkey(midi, dur, vel, rng):
    """One turn of the box's key, heard through a cushion: seven soft clicks, slowing as the spring pushes back."""
    y = np.zeros(int(1.3 * SR))
    at = 0.0
    for i in range(7):
        p = _pat(190 * 1.035 ** i * (1 + rng.uniform(-0.02, 0.02)), 0.5 + 0.5 * np.sin(np.pi * (i + 1) / 8), rng)
        j = int(at * SR)
        y[j:j + len(p)] += p
        at += 0.085 + 0.011 * i
    return vel * y


def gap(midi, dur, vel, rng):
    """The pin going by where a tooth has broken off: a small soft tup, no note."""
    return vel * _pat(260, 1.0, rng)


def sigh(midi, dur, vel, rng):
    """A sleeper turning over: a long breath let out."""
    t = secs(2.4)
    u = t / t[-1]
    e = np.sin(np.pi * np.clip(u, 0, 1) ** 0.55) ** 1.6
    hi, lo = hiss(len(t), 500, 1500, rng), hiss(len(t), 180, 600, rng)
    return vel * e * (hi * (1 - u) ** 1.5 + lo * u ** 0.7)


VOICES = {"tiredbox": tiredbox, "hums": hums, "quilted": quilted, "yarn": yarn, "turnkey": turnkey, "gap": gap, "sigh": sigh}


# ------------------------------------------------------------------------------------------- bed

def bed(n, sc, rng):
    """Somebody asleep, breathing slowly, and a cat purring on them. Both are nearer when the music has gone quiet."""
    t = np.arange(n) / SR
    whole = n / SR
    _, _, at = clock(sc)
    ends = [0, at["one"] + 3, at["two"], at["dream"], at["nod"], at["nod"] + 14, whole]
    near = np.interp(t, ends, [1.0, 0.6, 0.45, 0.5, 0.6, 1.0, 1.0])
    # one breath about every 5.4 s, never quite even
    breaths = round(whole / 5.4)
    p = breaths * t / whole + 0.10 * np.sin(TAU * 3 * t / whole + 1) + 0.07 * np.sin(TAU * 7 * t / whole)
    p = p % 1.0
    into = np.where(p < 0.38, np.sin(np.pi * p / 0.38) ** 2, 0)
    outof = np.where((p > 0.42) & (p < 0.92), np.sin(np.pi * np.clip((p - 0.42) / 0.5, 0, 1) ** 0.7) ** 2, 0)
    y = 0.55 * into * fx.noise_loop(n, 500, 1300, rng, slope=-3) + outof * fx.noise_loop(n, 260, 800, rng, slope=-3)
    # the purr: soft low noise in 24 pulses a second, stronger on its own breath out
    c = round(whole / 3.1)
    q = (c * t / whole + 0.08 * np.sin(TAU * 5 * t / whole)) % 1.0
    swell = 0.25 + 0.75 * np.sin(np.pi * q) ** 2
    beat = (0.5 + 0.5 * np.cos(TAU * fx.cycles(24, n) * t + 2.5 * np.sin(TAU * 2 * c * t / whole))) ** 2.5
    purr = fx.noise_loop(n, 90, 420, rng, slope=-3) * swell * beat
    purr = np.stack([purr[0] * 0.6, purr[1]])
    return near * (y + 0.55 * purr)
