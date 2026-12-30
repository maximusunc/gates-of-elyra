"""Steamhollow's own things: water and wood, a low two-stringed fiddle that slurs, a zither with wet bends, and the mist.

The mist: every phrase of the fiddle and the zither is let go into a second, much longer and darker room just as it ends, so
a line starts clear and finishes as a blur, as the drawing there does. (So the piece's own room is kept low: a held low note
fills it far more than a short one.)
The deer-scarer: a bamboo tube fills with water, slowly rising in pitch, tips, pours, and falls back on its stone. Tok.
"""

import numpy as np

import fx
from palette import SR, TAU, env, harmonics, hiss, hz, modes, secs, string

SKIN = [(240, 3, 1.3), (480, 5, 1.7), (960, 3, 1.6), (2300, -3, 1.0), (4500, -9, 1.0)]     # a small box with a snakeless skin


# ------------------------------------------------------------------------------------ water and wood

def drip(midi, dur, vel, rng):
    """A drop falling into a pool in a tiled room: it swoops up to its note and rings there a moment."""
    t = secs(0.75)
    f = hz(midi) * (1 - 0.3 * np.exp(-t / 0.014))
    y = np.sin(TAU * np.cumsum(f) / SR) * (0.75 * np.exp(-t / 0.05) + 0.25 * np.exp(-t / 0.16))
    y += 0.18 * np.sin(2 * TAU * np.cumsum(f) / SR) * np.exp(-t / 0.025)
    return vel * y * np.clip(t / 0.004, 0, 1)


def knock(midi, dur, vel, rng):
    """A length of bamboo tapped with a finger's worth of wood: hollow, dry, in tune."""
    f = hz(midi)
    y = modes(f, [(1, 1, 0.075), (2.83, 0.28, 0.026), (5.3, 0.10, 0.01)], 0.5, 0.002)
    k = int(0.012 * SR)
    y[:k] += 0.12 * hiss(k, 700, 3000, rng) * np.exp(-np.arange(k) / (0.003 * SR))
    return vel * y


def scarer(midi, dur, vel, rng):
    """The deer-scarer falling back on its stone: a big hollow tok, and the small bounce after it."""
    a = knock(midi, dur, 1.0, rng)
    b = knock(midi + 0.4, dur, 0.28, rng)
    y = np.zeros(int(0.9 * SR))
    y[:len(a)] += a
    at = int(0.17 * SR)
    y[at:at + len(b)] += b
    return vel * y


def _grains(n, count, lo, hi, rng, when=None):
    """A lot of tiny bubbles over n samples; `lo`..`hi` Hz may rise as it goes (pairs)."""
    y = np.zeros(n + SR)
    for _ in range(count):
        x = rng.uniform() if when is None else when(rng.uniform())
        a = lo[0] + (lo[1] - lo[0]) * x
        b = hi[0] + (hi[1] - hi[0]) * x
        t = secs(rng.uniform(0.03, 0.09))
        f = rng.uniform(a, b) * (1 + 0.35 * t / t[-1])
        i = int(x * n)
        y[i:i + len(t)] += rng.uniform(0.2, 1.0) ** 2 * np.sin(TAU * np.cumsum(f) / SR) * np.sin(np.pi * t / t[-1]) ** 2 * np.exp(-t / 0.03)
    return y[:n]


def filling(midi, dur, vel, rng):
    """A thread of water running into the bamboo: the note of the tube climbs as it fills."""
    n = int(dur * SR)
    x = np.arange(n) / n
    y = _grains(n, int(26 * dur), (260, 620), (420, 1050), rng)
    return vel * y * np.clip(x / 0.25, 0, 1) * np.clip((1 - x) / 0.03, 0, 1) * (0.5 + 0.5 * x)


def slosh(midi, dur, vel, rng):
    """Warm water pushed by a slow hand: the sway under the groove."""
    n = int((dur + 0.2) * SR)
    x = np.arange(n) / n
    lo, hi = hiss(n, 160, 480, rng), hiss(n, 420, 1500, rng)
    lift = np.sin(np.pi * x) ** 2
    y = lo * lift + 0.45 * hi * np.sin(np.pi * x ** 1.5) ** 4
    return vel * (y + 0.5 * _grains(n, 9, (300, 500), (600, 1000), rng) * lift)


# -------------------------------------------------------------------------------------- the strings

def wetsilk(midi, dur, vel, rng, bright=0.5, ring=2.8, bend=0.0, body=0.0):
    """A long zither. Written `G4>A4`, it's plucked on G and the string is then pressed, wide and slow, up to A, and it wavers
    there. body adds a round low tone, for its longest strings."""
    f = hz(midi)
    y = string(f, min(ring, 3.2), rng, bright, ring, 0.11, 0.1)
    y = fx.resonate(y, [(190, 3, 1.4), (420, 4, 1.7), (900, 2, 1.6), (3600, -6, 0.9)])
    t = np.arange(len(y)) / SR
    if body:
        y += body * np.sin(TAU * f * t) * np.exp(-t / (ring * 0.28)) * np.clip(t / 0.015, 0, 1)
        y += 0.4 * body * np.sin(2 * TAU * f * t) * np.exp(-t / (ring * 0.2)) * np.clip(t / 0.012, 0, 1)
    if bend:
        x = np.clip((t - 0.10) / 0.24, 0, 1)
        m = bend * (1 - x * x * (3 - 2 * x)) + 0.22 * np.clip((t - 0.45) / 0.3, 0, 1) * np.exp(-t / 1.6) * np.sin(TAU * 4.4 * t)
        y = np.interp(np.cumsum(2.0 ** (m / 12)) - 1, np.arange(len(y)), y, right=0.0)
    if dur < 1.0 and body:                      # the low strings are stopped with the palm
        y = y * np.exp(-np.maximum(t - dur, 0) / 0.09)
    return vel * y


def _even(m):
    """How much to ease a note the box would boom on (its A3 most of all)."""
    def boom(f):
        return sum(g * np.exp(-(np.log2(f / c) * q * 1.4) ** 2) for c, g, q in SKIN)
    return 10 ** (-(boom(hz(m)) - boom(330.0)) / 20)


def _phrase(notes, rng, tail=0.6):
    """One bow stroke after another without lifting: notes = [(start, dur, midi, vel, slid from), ...], start from 0."""
    total = notes[-1][0] + notes[-1][1]
    t = secs(total + tail)
    m = np.full_like(t, notes[0][2])
    amp = np.ones_like(t)
    vib = np.zeros_like(t)
    m -= 0.7 * np.exp(-t / 0.07)                               # it leans up into the first note
    for i, (s, d, p, v, slid) in enumerate(notes):
        on = t >= s
        x = np.clip((t - s) / max(d, 0.1), 0, 1)
        if i or slid:
            before = p + slid if slid else notes[i - 1][2]
            wide = 0.30 if slid else 0.10
            g = np.clip((t - s + (0.0 if slid else 0.03)) / wide, 0, 1)
            here = t >= s - (0.0 if slid else 0.03)
            m = np.where(here, before + (p - before) * g * g * (3 - 2 * g), m)
        amp = np.where(on, v * _even(p) * (0.80 + 0.20 * np.sin(np.pi * x ** 0.8)), amp)
        if i and not slid:
            amp = amp * (1 - 0.22 * np.exp(-((t - s) / 0.05) ** 2))
        vib = np.where(on, np.clip((t - s - 0.40) / 0.7, 0, 1), vib)
    k = int(0.05 * SR)
    amp = np.convolve(np.pad(amp, k, mode="edge"), np.ones(k) / k, "same")[k:-k]
    e = env(t, total, 0.20, 0.5, 0.94, tail)
    amp = amp * e
    vib = np.convolve(np.pad(vib, k, mode="edge"), np.ones(k) / k, "same")[k:-k]
    m += 0.17 * vib * np.sin(TAU * (4.5 * t + 0.12 * np.sin(TAU * 0.21 * t)) + rng.uniform(0, 6.28)) + 0.025 * np.sin(TAU * 0.5 * t + rng.uniform(0, 6))
    ph = TAU * np.cumsum(hz(m)) / SR
    f = hz(max(n[2] for n in notes))
    dark = harmonics(ph, [1 / k ** 1.75 for k in range(1, 9)], 5000, f)
    edge = harmonics(ph, [0, 0.35, 0.42, 0.3, 0.26, 0.17, 0.12, 0.09, 0.06, 0.04], 5000, f)
    y = dark * amp + 0.7 * edge * amp ** 2.2
    return y + 0.022 * hiss(len(t), 700, 3000, rng) * amp


def twostring(midi, dur, vel, rng, bend=0.0):
    """A low two-stringed fiddle with a skin over its box: nasal and warm at once. (In the piece FX plays its phrases whole.)"""
    return 0.5 * vel * fx.resonate(_phrase([(0.0, dur, midi, 1.0, bend)], rng), SKIN)


# ------------------------------------------------------------------------------------------ the mist

def _notes(sc, voice, n):
    fit = n / SR / (sc.length_bars() * sc.steps_per_bar * sc.step_seconds)
    return [(e["start"] * fit, e["dur"] * fit, e["midi"][0], e["vel"], e["bend"]) for e in sc.events() if e["voice"] == voice]


def mist(bus, notes, amount, rt=5.5, gap=0.45, lead=1.1):
    """Let the end of every phrase go into a long dark room."""
    n = bus.shape[1]
    w = np.zeros(n)
    for i, (s, d, *_) in enumerate(notes):
        end = s + d
        after = notes[i + 1][0] if i + 1 < len(notes) else notes[0][0] + n / SR
        if after - end > gap:
            t = np.arange(int((lead + 0.9) * SR)) / SR
            shape = np.clip(t / lead, 0, 1) ** 1.5 * np.clip((lead + 0.9 - t) / 0.4, 0, 1)
            i = (int((end - lead) * SR) + np.arange(len(t))) % n
            w[i] = np.maximum(w[i], shape)
    wet = fx.reverb(bus * w, fx.room_ir(rt=rt, pre=0.05, tone=1700, early=0.0, seed=9))
    return bus * (1 - 0.25 * w) + amount * fx.highpass(wet, 190)


def bowed(voice, pan, amount):
    def play(bus, sc):
        """The grid's notes again, but as phrases: one bow, slurred from note to note, until there's a rest."""
        n = bus.shape[1]
        rng = np.random.default_rng(int(sc.seed) + len(voice))
        out = np.zeros_like(bus)
        notes = _notes(sc, voice, n)
        run = []
        for i, a in enumerate(notes):
            run.append(a)
            if i + 1 == len(notes) or notes[i + 1][0] - (a[0] + a[1]) > 0.02:
                s0 = run[0][0]
                y = _phrase([(s - s0, d, m, v, b) for s, d, m, v, b in run], rng)
                fx.place(out, y, s0 + 0.02 + rng.normal(0, 0.012), 0.5, pan)      # a little behind the beat
                run = []
        return mist(fx.lowpass(fx.resonate(out, SKIN), 3600), notes, amount)
    return play


FX = {
    "bow": bowed("bow", 0.12, 0.75),
    "low": bowed("low", -0.22, 0.5),
    "zith": lambda bus, sc: mist(bus, _notes(sc, "zith", bus.shape[1]), 0.7),
    "rip": lambda bus, sc: mist(bus, _notes(sc, "rip", bus.shape[1]), 0.6, lead=0.7),
}

VOICES = {"drip": drip, "knock": knock, "scarer": scarer, "filling": filling, "slosh": slosh, "wetsilk": wetsilk, "twostring": twostring}


# --------------------------------------------------------------------------------- what a grid can't say

# Two leaks in the roof, each on its own clock (beats between drops) and going round its own few notes (0: it misses one).
LEAKS = [(0.75, [81, 0, 74, 0, 79, 0, 0]), (1.25, [72, 0, 77, 0])]
# How much of each is heard in each section.
WET = {"mist": (0.9, 0.5), "soak": (0.6, 0.0), "steep": (0.0, 0.7), "lamps": (0.0, 0.0), "steam": (1.0, 0.9), "again": (0.45, 0.0), "drift": (0.8, 0.0)}
# Where the deer-scarer falls: (bar, beat), and how many beats it was heard filling first.
TIPS = [(1, 3.0, 5), (11, 3.0, 5), (21, 2.0, 6), (29, 2.0, 9), (37, 3.0, 5)]


def events(sc, rng):
    beat = 60.0 / sc.tempo
    out = []
    bar = 0
    for name in sc.order:
        bars = len(sc.sections[name]["chords"])
        a, b = bar * sc.beats, (bar + bars) * sc.beats
        for (every, notes), wet in zip(LEAKS, WET[name]):
            k = int(np.ceil(a / every))
            while wet and k * every < b:
                m = notes[k % len(notes)]
                if m:
                    out.append({"voice": "drip", "start": k * every * beat, "dur": 0.3, "midi": [m], "vel": wet * rng.uniform(0.6, 1.0)})
                k += 1
        bar += bars
    for at, on, fill in TIPS:
        t = (at * sc.beats + on) * beat
        out.append({"voice": "fill", "start": max(0.0, t - fill * beat), "dur": fill * beat - 0.45, "midi": [60], "vel": 1.0})
        out.append({"voice": "pour", "start": t - 0.55, "dur": 0.55, "midi": [60], "vel": 1.0})
        out.append({"voice": "tok", "start": t, "dur": 0.3, "midi": [62], "vel": 1.0})
    return out


def bed(n, sc, rng):
    """The springs: a low simmer that comes and goes, and small bubbles breaking in it."""
    y = fx.noise_loop(n, 140, 700, rng, slope=-5) * fx.swell(n, 9, rng, 0.35)
    for pan in (-0.6, 0.0, 0.6):
        for _ in range(110):
            g = _grains(int(0.2 * SR), 2, (240, 240), (620, 620), rng)
            fx.place(y, g, rng.uniform(0, n / SR), rng.uniform(0.5, 1.6), pan + rng.uniform(-0.3, 0.3))
    return y
