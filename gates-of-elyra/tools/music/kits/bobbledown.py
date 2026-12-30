"""Bobbledown's own band: a bass with a bubble in its throat, a wet steel pan, jelly people who sing "boo" and "bah",
mouth pops for drums, and the Old Burbler, who now and then breathes out."""

import numpy as np

import fx
from palette import SR, TAU, curve, env, hiss, hz, secs


def _slow(t, fn):
    """A slow curve worked out every 64 samples and joined up (cheap)."""
    at = t[::64]
    return np.interp(t, at, fn(at))


def blub(midi, dur, vel, rng, bend=-5.0, wob=5.6, open=1150.0):
    """The wobble-bubble bass: it slides up into every note, and its mouth opens, shuts and opens as it's held (wob: times a
    second, so 5.6 is once for each small beat at this tempo)."""
    f = hz(midi)
    t = secs(dur + 0.16)
    ph = curve(midi, t, rng, bend, 0.034 if bend == -5.0 else 0.075)      # a slide that's written is a long rubbery one

    def cut(u):                                                    # how high the mouth lets through, in Hz
        first = (1 - np.exp(-(u / 0.03) ** 2)) * np.exp(-np.maximum(u - 0.05, 0) / 0.085)
        after = 0.6 * np.clip((u - 0.16) / 0.15, 0, 1) * (0.5 - 0.5 * np.cos(TAU * wob * u)) ** 1.5 * np.exp(-u / 1.6)
        return 120 + open * np.maximum(first, after)

    y = np.zeros_like(t)
    for k in range(1, 17):
        def gain(u, fk=f * k):
            c = cut(u)
            return 1 / (1 + (fk / c) ** 4) ** 0.5 + 0.9 * np.exp(-((np.log2(fk / c)) / 0.3) ** 2)     # it whistles a little at its edge
        y += np.sin(k * ph) / k ** (0.7 if k > 1 else 1) * _slow(t, gain)
    y = np.tanh(0.8 * y) + 0.35 * np.sin(ph)
    return 0.6 * vel * y * env(t, dur, 0.012, 0.3, 0.75, 0.12)


def wetpan(midi, dur, vel, rng, bend=0.0, roll=0.8):
    """A steel pan: the octave blooms just after the stick lands. A long note is rolled, as a pan player holds one."""
    f = hz(midi)
    t = secs(dur + 0.9)
    hits = [(0.0, 1.0)]
    if dur > roll:
        at = 0.17
        while at < dur - 0.05:
            hits.append((at + rng.normal(0, 0.004), 0.11 + 0.05 * np.sin(np.pi * at / dur)))
            at += 0.083
    e1, e2, e3 = np.zeros_like(t), np.zeros_like(t), np.zeros_like(t)
    for s, g in hits:
        u = np.maximum(t - s, 0)
        up = np.clip(u / 0.004, 0, 1)
        e1 += g * up * np.exp(-u / 0.34)
        e2 += g * (1 - np.exp(-u / 0.018)) * np.exp(-u / 0.26)
        e3 += (g if s == 0 else 3 * g) * up * np.exp(-u / 0.07)      # (each stroke of a roll is felt mostly in its edge)
    ph = curve(midi, t, rng, bend, 0.05) + 0.12 * np.sin(TAU * 5.6 * t) * np.exp(-t / 0.5)
    y = np.sin(ph) * e1 + 0.6 * np.sin(2.003 * ph) * e2 + 0.28 * np.sin(3.01 * ph) * e2 ** 1.3 + (0.22 * np.sin(4.04 * ph) + 0.08 * np.sin(5.4 * ph)) * e3
    y = y / (1 + 0.5 * np.maximum(e1 - 1, 0))
    k = int(0.02 * SR)
    y[:k] += 0.07 * hiss(k, 800, 3000, rng) * np.exp(-np.arange(k) / (0.004 * SR))
    return 0.6 * vel * y * np.exp(-np.maximum(t - max(dur, 0.18), 0) / 0.2)


def jelly(midi, dur, vel, rng, bend=-2.5, singers=3, size=1.12, shake=1.0, mouth=1.0):
    """Jelly people. A short note is a "boo", lips nearly shut; a longer one opens into a "bah", quivers and closes again.
    mouth: how wide at most (0.3 croons "oo" all the way). shake: how much jelly there is in it."""
    t = secs(dur + 0.14)
    say = float(np.clip((dur - 0.2) / 0.25, 0.16, 1.0)) * mouth    # how far the mouth opens
    quiver = lambda u: shake * np.exp(-u / 0.55) * np.sin(TAU * 6.2 * u)

    def lips(u):                                                   # shut for the b, open, then easing toward an "oh"
        o = (1 - np.exp(-(np.maximum(u - 0.018, 0) / 0.05) ** 1.6)) * (0.72 + 0.28 * np.exp(-u / 0.4))
        return np.clip(say * (o + 0.10 * quiver(u)) * np.exp(-np.maximum(u - dur + 0.05, 0) / 0.06), 0, 1.1)

    y = np.zeros_like(t)
    n = int(singers)
    for i in range(n):
        s = size * (1 + 0.06 * (i - (n - 1) / 2))                  # each a slightly different size of throat
        m = midi + (rng.normal(0, 0.06) if n > 1 else 0.0)
        f = hz(m)
        ph = curve(m, t, rng, bend, 0.035 if bend == -2.5 else 0.09, 0.18, 5.6, 0.35) + 0.25 * quiver(t) + rng.uniform(0, 6.28)
        for k in range(1, 24):
            fk = f * k
            if fk > 5200:
                break
            def gain(u, fk=fk, s=s):
                o = lips(u)
                a = 1.0 / (1 + ((fk - s * (300 + 470 * o)) / (110 + 50 * o)) ** 2)
                b = (0.22 + 0.5 * o) / (1 + ((fk - s * (720 + 480 * o)) / 150) ** 2)
                c = 0.26 * o / (1 + ((fk - s * 2500) / 260) ** 2)
                return (a + b + c + 0.03) * (0.35 + 0.65 * np.clip(o / say, 0, 1))
            y += np.sin(k * ph) / k ** 0.75 * _slow(t, gain)
    return 0.7 / np.sqrt(n) * vel * y * env(t, dur, 0.014, 0.4, 0.85, 0.1)


def drop(midi, dur, vel, rng, ring=0.13, up=7.0):
    """A bubble with a note in it: it blips up into tune from below, then rings. ring: seconds."""
    t = secs(ring * 6 + 0.03)
    ph = TAU * np.cumsum(hz(midi - up * np.exp(-t / 0.014))) / SR
    y = np.sin(ph) + 0.12 * np.sin(2 * ph) * np.exp(-t / (ring * 0.4))
    return 0.7 * vel * y * np.exp(-t / ring) * np.clip(t / 0.004, 0, 1)


def blup(midi, dur, vel, rng):
    """The kick: a big low bubble letting go of the bottom."""
    t = secs(0.4)
    f = 74 * 2 ** ((midi - 60) / 12) * (1 + 1.1 * (1 - np.exp(-t / 0.06)))
    ph = TAU * np.cumsum(f) / SR
    return vel * (np.sin(ph) + 0.3 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph)) * np.exp(-t / 0.075) * np.clip(t / 0.006, 0, 1)


def plop(midi, dur, vel, rng):
    """A finger popped out of a cheek."""
    t = secs(0.16)
    f = 430 * 2 ** ((midi - 60) / 12) * (1 + 1.7 * np.clip(t / 0.03, 0, 1) ** 1.5)
    y = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.022) * np.clip(t / 0.003, 0, 1)
    return 0.9 * vel * (y + 0.15 * hiss(len(t), 700, 2600, rng) * np.exp(-t / 0.009))


def smack(midi, dur, vel, rng):
    """Wet lips: two tiny ticks, close together."""
    t = secs(0.07)
    e = np.exp(-t / 0.005) + 0.8 * np.exp(-np.maximum(t - 0.016, 0) / 0.007) * (t > 0.016)
    return 0.6 * vel * hiss(len(t), 2200, 6500, rng) * e * np.clip(t / 0.001, 0, 1)


def burbler(midi, dur, vel, rng, rise=27.0):
    """The Old Burbler breathes out: one huge slow bubble comes up, wobbling quicker the higher it gets, and pops."""
    t = secs(dur + 0.5)
    u = np.clip(t / dur, 0, 1)
    m = midi + rise * (0.35 * u + 0.65 * u ** 2.2) + (0.9 - 0.5 * u) * np.sin(TAU * np.cumsum(2.2 + 6.5 * u ** 1.5) / SR)
    ph = TAU * np.cumsum(hz(m)) / SR
    swell = np.sin(np.pi / 2 * np.clip(u / 0.5, 0, 1)) ** 1.5 * (0.7 + 0.3 * u)
    y = np.sin(ph) + 0.5 * (1 - 0.6 * u) * np.sin(2 * ph) + 0.4 * (1 - u) * np.sin(3 * ph) + 0.25 * (1 - u) ** 2 * np.sin(4 * ph)
    y += 0.16 * hiss(len(t), 250, 1300, rng) * np.sin(np.pi * u) ** 1.2
    y *= swell * np.where(t < dur, 1, np.exp(-np.maximum(t - dur, 0) / 0.006))
    at = int((dur + 0.02) * SR)
    pop = plop(55, 0, 1.0, rng)
    y[at:at + len(pop)] += 0.9 * pop
    for d, g, p in ((0.07, 0.32, 84), (0.12, 0.26, 89), (0.19, 0.2, 86), (0.27, 0.13, 91)):   # the bits it breaks into
        b = drop(p, 0, g, rng, 0.05)
        i = int((dur + d) * SR)
        b = b[:len(y) - i]
        y[i:i + len(b)] += b
    return 0.6 * vel * y


VOICES = {"blub": blub, "wetpan": wetpan, "jelly": jelly, "drop": drop, "blup": blup, "plop": plop, "smack": smack, "burbler": burbler}


def _breaths(sc):
    """When the Burbler breathes: (start, pop) in seconds, for each section whose name begins with `breath`."""
    out, bar = [], 0
    for s in sc.order:
        if s.startswith("breath"):
            a = bar * sc.steps_per_bar * sc.step_seconds
            out.append((a, a + 21 * sc.step_seconds))
        bar += len(sc.sections[s]["chords"])
    return out


def _under(bus, sc):
    """While he breathes the band goes on, but under water: duller, and further off."""
    n = bus.shape[1]
    t = np.arange(n) / SR
    w = np.zeros(n)
    for a, b in _breaths(sc):
        w = np.maximum(w, np.clip((t - a) / 1.3, 0, 1) * (t < b) * np.clip((b - t) / 0.06, 0, 1))
    return bus * (1 - w) + 0.42 * w * fx.lowpass(bus, 330)


FX = {v: _under for v in ("bass", "pops", "blup", "plop", "smack")}


def bed(n, sc, rng):
    """The Fizzwell never stops fizzing: thousands of tiny bubbles, more of them round each breath."""
    out = np.zeros((2, n))
    secs_all = n / SR
    busy = fx.swell(n, 9, rng, 0.25)
    for a, b in _breaths(sc):
        t = np.arange(n) / SR
        busy = busy + 1.3 * np.exp(-((t - (b - 0.8)) / 1.3) ** 2)
    for _ in range(int(secs_all * 24)):
        at = rng.uniform(0, secs_all)
        if rng.uniform(0, 1.6) > busy[int(at * SR)]:
            continue
        f = 900 * 2 ** rng.uniform(0, 2.0)
        d = rng.uniform(0.006, 0.02)
        t = secs(d * 6)
        b = np.sin(TAU * np.cumsum(f * (1 + 0.5 * t / t[-1])) / SR) * np.exp(-t / d) * np.clip(t / 0.002, 0, 1)
        fx.place(out, b, at, rng.uniform(0.15, 1) ** 2, rng.uniform(-0.9, 0.9))
    return out


def master(x, sc, rng):
    """Pastel, not dim: a little gloss on every bubble."""
    return fx.peak(x, 3400, 3.5, 0.5)
