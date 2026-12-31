"""The Riverbank's own sounds: a stream that really bubbles, a hammered dulcimer to ripple over it, a whistle with a
piper's fingers (cuts, slides and rolls), boots on the Brook Bridge and two sticks racing under it."""

import numpy as np

import fx
from palette import SR, TAU, curve, env, harmonics, hiss, hz, modes, secs, string


# ------------------------------------------------------------------------------------ instruments

def hammers(midi, dur, vel, rng, bright=0.52, ring=1.5, bend=0.0):
    """A hammered dulcimer with leather on its hammers: pairs of wire strings, a tick, a wooden box. Quick notes fade soon, so a
    run stays clear water; a long one is left to ring. `D4>G4` is a bounce: the hammer brushes D4 on its way to G4."""
    f = hz(midi)
    held = dur > 0.45
    life = (ring * 2.4 if held else ring) * (440 / f) ** 0.25
    glow = np.clip(bright + 0.22 * (vel - 0.8), 0.2, 0.95)
    y = sum(string(f * (1 + c), 3.4 if held else 1.9, rng, glow, life, 0.15) for c in (0.0008, -0.0007))
    k = int(0.02 * SR)
    y[:k] += 0.4 * hiss(k, 500, 2600, rng) * np.exp(-np.arange(k) / (0.003 * SR))
    y = 0.5 * vel * fx.resonate(y, [(215, 6, 1.1), (440, 3, 1.5), (1500, 2, 1.2), (5200, -5, 0.8)])
    if bend:
        gap = int(0.036 * SR)
        y = np.concatenate([np.zeros(gap), y])
        g = hammers(midi + bend, 0.1, vel * 0.55, rng, bright, 0.7)[:len(y)]
        y[:len(g)] += g
    return y


def fingers(midi, dur, vel, rng, bend=0.0, swell=0.0):
    """A tin whistle in G, mellow, played by somebody who knows jigs. How a note is begun says what the fingers do:
    from below (`G5>A5`) it slides up; from above (`B5>A5`) it's a cut, one flick of the upper note; from an octave below
    (`B4>B5`) it's a slow roll, the note parted once from above and once from below. swell=1 is one long breath."""
    r = 0.9 if swell else 0.05
    t = secs(dur + r)
    f = hz(midi)
    m = np.zeros_like(t)
    if bend == -12:
        for at, step in ((dur * 0.36, 2.0), (dur * 0.68, -2.0)):
            m[(t > at) & (t < at + 0.048)] = step
    elif bend > 0:
        m[t < 0.042] = min(bend, 4)
    elif bend < 0:
        m += bend * np.exp(-(t / 0.075) ** 1.6)
    b = int(0.006 * SR)                                     # fingers are quick, not instant
    m = np.convolve(np.pad(m, (b, b), mode="edge"), np.ones(b) / b, "same")[b:-b]
    wide = 0.13 * np.clip((t - 0.38) / 0.6, 0, 1) if not swell else 0.10 * np.clip((t - 2.2) / 2.0, 0, 1)
    m += wide * np.sin(TAU * 4.9 * t + rng.uniform(0, 6.28))
    ph = curve(0, t, rng) * 0 + TAU * np.cumsum(hz(midi + m)) / SR
    y = harmonics(ph, [1, 0.24, 0.085, 0.025, 0.01], 8000, f)
    air = hiss(len(t), f * 0.9, min(f * 3.5 + 800, 6000), rng)
    if swell:
        shape = np.sin(np.clip(t / (dur * 0.45), 0, 1) * np.pi / 2) ** 1.5 * np.cos(np.clip((t - dur * 0.5) / (dur * 0.5 + r), 0, 1) * np.pi / 2) ** 1.3
        return 0.6 * vel * shape * (y + 0.06 * air)
    e = env(t, dur, 0.02, 0.3, 0.84, r)
    e *= 1 + 0.10 * np.sin(np.pi * np.clip(t / max(dur, 0.1), 0, 1))
    return 0.6 * vel * (y * e + air * (0.035 * e + 0.10 * np.exp(-t / 0.022) * np.clip(t / 0.004, 0, 1)))


def plank(midi, dur, vel, rng):
    """A boot on the boards of a small bridge: a thud, the wood's own two notes, and the hollow under it."""
    t = secs(0.5)
    y = 0.9 * np.sin(TAU * np.cumsum(92 + 45 * np.exp(-t / 0.018)) / SR) * np.exp(-t / 0.075)
    y += modes(1.0, [(182, 0.5, 0.07), (311, 0.34, 0.045), (505, 0.16, 0.022)], 0.5, 0.002)
    return 0.8 * vel * (y + 0.12 * hiss(len(t), 250, 1800, rng) * np.exp(-t / 0.008))


def stick(midi, dur, vel, rng):
    """A stick knocking on a stone as it goes by: small, hollow, wet."""
    f = hz(midi) * rng.uniform(0.985, 1.015)
    return 0.6 * vel * modes(f, [(1, 1, 0.035), (2.7, 0.35, 0.014), (4.9, 0.12, 0.006)], 0.25, 0.0015)


VOICES = {"hammers": hammers, "fingers": fingers, "plank": plank, "stick": stick}


# ----------------------------------------------------------------------------------------- where we are

def spans(sc, name):
    """(from, to) in seconds, each time a section comes round."""
    bar = sc.steps_per_bar * sc.step_seconds
    at, out = 0, []
    for s in sc.order:
        k = len(sc.sections[s]["chords"])
        if s == name:
            out.append((at * bar, (at + k) * bar))
        at += k
    return out


def within(n, sc, name, ease=1.5):
    """0 outside a section, 1 inside it, easing over at its edges."""
    t = np.arange(n) / SR
    y = np.zeros(n)
    for a, b in spans(sc, name):
        y = np.maximum(y, np.clip((t - a) / ease, 0, 1) * np.clip((b - t) / ease, 0, 1))
    return y * y * (3 - 2 * y)


def _current(bus, sc):
    """The dulcimer comes and goes as water does, and wanders a little from bank to bank."""
    n = bus.shape[1]
    push = fx.swell(n, 9, np.random.default_rng(5), 0.72)
    side = 0.16 * np.sin(TAU * fx.cycles(0.06, n) * np.arange(n) / SR)
    return bus * push * np.stack([1 - side, 1 + side])


def _downstream(bus, sc):
    """The sticks go by, from one side to the other, over the length of the bridge's section."""
    n = bus.shape[1]
    t = np.arange(n) / SR
    a, b = spans(sc, "bridge")[0]
    p = np.clip((t - a) / (b - a), 0, 1) * 1.3 - 0.65
    mono = bus.sum(axis=0) / np.sqrt(2)
    return np.stack([mono * np.cos((p + 1) * np.pi / 4), mono * np.sin((p + 1) * np.pi / 4)])


FX = {"dulc": _current, "sticka": _downstream, "stickb": _downstream}


# ------------------------------------------------------------------------------------------ the stream

def bed(n, sc, rng):
    """A stream: a low rush that wavers, water breaking on stones, and thousands of small bubbles, each one a tiny note that
    rises as it goes. They come in clusters, at three places across the bank. In the still pool the rush dies away and
    what's left is slow, deep and separate."""
    pool = within(n, sc, "pool", 2.2)

    def waver(lo, hi, depth):
        w = fx.noise_loop(n, lo, hi, rng, stereo=False)
        return np.exp(depth * np.clip(w, -2.2, 2.2))

    out = 0.55 * fx.noise_loop(n, 170, 520, rng, slope=-3) * waver(0.4, 3, 0.25)
    out += 0.36 * fx.noise_loop(n, 520, 1500, rng, slope=-4) * np.stack([waver(1.5, 9, 0.5), waver(1.5, 9, 0.5)])
    out += 0.05 * fx.noise_loop(n, 1800, 4200, rng, slope=-4) * waver(2, 12, 0.7)
    out *= 1 - 0.66 * pool

    # each place: side, bubbles a second, their middle pitch, how far they stray (octaves), how loud, bubbles a second in the pool
    for pan, rate, mid, stray, loud, calm in ((-0.6, 13, 820, 0.5, 1.0, 3.2), (0.55, 16, 1250, 0.45, 0.7, 2.0), (0.05, 5, 390, 0.4, 1.7, 2.4)):
        flow = waver(0.3, 2.5, 0.9)
        want = rate * flow / flow.mean() * (1 - pool) + calm * pool
        at = np.nonzero(rng.random(n // 32) < want[:n // 32 * 32:32] * 32 / SR)[0] * 32
        for i in at:
            still = pool[i]
            f = mid * 2 ** rng.normal(-0.15 * still, stray)
            d = (0.016 + 9.0 / f) * rng.uniform(0.7, 1.5) * (1 + 0.8 * still)
            t = secs(d * 6)
            rise = rng.uniform(0.08, 0.5)
            fr = f * (1 + rise * (1 - np.exp(-t / d)))
            y = np.sin(TAU * np.cumsum(fr) / SR) * np.exp(-t / d) * np.clip(t / 0.002, 0, 1)
            a = loud * min(rng.lognormal(-0.3, 0.6), 2.6) * (820 / f) ** 0.4 * (1 + 0.6 * still)
            fx.place(out, y, i / SR, a, float(np.clip(pan + rng.normal(0, 0.2), -1, 1)))
    return fx.width(out, 0.45)


def master(x, sc, rng):
    """Out of doors and across some water, nothing sizzles: only a breath above 8.5 kHz."""
    return fx.lowpass(x, 8500, 6)
