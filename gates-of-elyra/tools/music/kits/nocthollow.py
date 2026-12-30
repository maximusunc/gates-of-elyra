"""Nocthollow's own voices, and the whole piece: three cycles of 7.15, 11 and 13 seconds that only meet where the track loops.

Pitches are multiples of the root of the breath they fall in (4 is the root two octaves up, 5 its third, 6 its fifth, 7.5 its
seventh, 9 its ninth, 11 its raised fourth), so everything is tuned to the overtones of the thing that breathes.
"""

import numpy as np

import fx
from palette import SR, TAU, hiss, hz, secs

LOW_D = 73.416
ROOTS = {"D": 1.0, "C": 9 / 10, "Bb": 4 / 5, "E": 9 / 8, "F#": 5 / 4, "G": 4 / 3, "Eb": 16 / 15}   # just, against D
BREATH = 13.0
BLOOM, FIRST_BLOOM = 7.15, 1.2
CALL, FIRST_CALL = 11.0, 5.0
PATHS = {}                                  # each glide's shape, by its note number (every glide has one of its own)


def midi_of(f):
    return 69 + 12 * np.log2(f / 440.0)


def ease(x):
    return 0.5 - 0.5 * np.cos(np.pi * np.clip(x, 0, 1))


# ------------------------------------------------------------------------------------------- voices

def breath(midi, dur, vel, rng):
    """Something vast, asleep: in for five seconds, its overtones lighting one after another, and slowly out again."""
    t = secs(dur)
    f = hz(midi)
    full = ease(t / 4.8) * (1 - ease((t - 5.6) / (dur - 6.3)))
    centre = 110 + 560 * full ** 1.5        # how high up its overtones the light has got
    out = np.zeros_like(t)
    for k in (1, 2, 3, 4, 5, 6, 9, 10, 11, 15):
        glow = np.exp(-np.maximum(np.log2(f * k / centre), 0) ** 2 * 1.6) / k ** 0.62
        glimmer = 1 + 0.35 * np.sin(TAU * rng.uniform(0.13, 0.4) * t + rng.uniform(0, 6.28))
        out += (0.75 if k == 1 else 1) * glow * glimmer * np.sin(TAU * f * k * t + rng.uniform(0, 6.28))
    air = hiss(len(t), 180, 900, rng) * full ** 2
    return vel * 0.4 * full ** 1.3 * (out + 0.13 * air)


def bloom(midi, dur, vel, rng, gold=0.0):
    """A tone that opens: the stem first, then each overtone later than the last and a little further out than it should be."""
    t = secs(7.5 + 1.5 * gold)
    f = hz(midi)
    out = np.zeros_like(t)
    for i, k in enumerate((1, 2, 3, 4, 5, 7, 9, 11) if not gold else (1, 1.5, 2, 3, 4, 5, 6, 9)):
        fk = f * k ** (1.008 if not gold else 1.002)
        if fk > 5200:
            break
        late = 0.30 * i ** 1.25 * (1 if not gold else 0.7)
        up = ease((t - late) / (0.22 + 0.09 * i))
        fade = np.exp(-np.maximum(t - late, 0) / (2.3 / (1 + 0.22 * i) * (1 + 0.4 * gold)))
        rise = np.exp(-np.maximum(t - late, 0) / 0.35) * 0.006      # each petal comes up to its pitch from just under
        ph = TAU * np.cumsum(fk * (1 - rise)) / SR
        out += up * fade * (1 + 0.2 * np.sin(TAU * (0.6 + 0.37 * i) * t)) * np.sin(ph) / (1 + 0.85 * i)
    return vel * 0.6 * out * (1 - ease((t - t[-1] + 1.5) / 1.5))


def caller(midi, dur, vel, rng, throat=1.0, quick=0.0):
    """A creature calling: one unbroken glide. As its pitch goes up its mouth closes (no throat on Earth does that), and on its
    last note the voice parts in two."""
    points, split = PATHS[round(midi, 6)]   # [(seconds, midi it has reached)...]: it holds each, then slides to the next
    tail = 1.6
    t = secs(dur + tail)
    m = np.full_like(t, points[0][1])
    swell = np.ones_like(t)
    for (a, p), (b, q) in zip(points, points[1:]):
        slide = min(0.75, 0.62 * (b - a)) * (0.7 if quick else 1)
        m += (q - p) * ease((t - b + slide) / slide)
        swell -= 0.3 * np.exp(-((t - b + slide / 2) / (0.45 * slide)) ** 2)
    held = np.clip((t - points[-1][0] - 0.3) / 1.0, 0, 1)
    m += (0.05 + 0.13 * held) * np.sin(TAU * np.cumsum(3.4 - 1.1 * held) / SR + rng.uniform(0, 6.28))
    level = ease(t / (0.22 if quick else 0.5)) * swell * (1 - ease((t - dur + 0.7) / (tail + 0.6)))

    def sing(m, breathy=0.0):
        f = hz(m)
        ph = TAU * np.cumsum(f) / SR
        mouth = np.log2(900 * throat) - 0.7 * np.log2(f / 350)
        y = 0.55 * np.sin(ph)
        for k in range(2, 9):
            y += np.exp(-((np.log2(k * f) - mouth) / 0.5) ** 2) * k ** -0.5 * np.sin(k * ph + 0.4 * k)
        return y
    out = sing(m)
    if split:
        part = ease((t - points[-1][0] - 0.25) / 1.3)
        out = out * (1 - 0.2 * part) + 0.6 * part * sing(m + split * part)
    return vel * 0.4 * level * out


def glint(midi, dur, vel, rng):
    """One grain of a falling star."""
    t = secs(0.32)
    f = hz(midi)
    return vel * ease(t / 0.02) * np.exp(-t / 0.07) * (np.sin(TAU * f * t) + 0.25 * np.sin(TAU * f * 1.503 * t)) * (1 - ease((t - 0.2) / 0.12))


def trail(midi, dur, vel, rng):
    """The star itself: a thread of light coming down, slower as it nears the ground."""
    t = secs(dur + 0.4)
    x = np.clip(t / dur, 0, 1)
    f = hz(midi) * 2.0 ** (2.2 * (1 - ease(x ** 0.8)))
    ph = TAU * np.cumsum(f) / SR
    return vel * np.sin(np.pi * np.clip(t / (dur + 0.4), 0, 1)) ** 1.5 * (np.sin(ph) + 0.7 * np.sin(ph * 1.004 + 1))


VOICES = {"breath": breath, "bloom": bloom, "caller": caller, "glint": glint, "trail": trail}


# ------------------------------------------------------------------------------------------ the piece

# The calls, one every 11 seconds: what they reach (as parts of the root), how long each is held, how loud.
MOTIF = [(1, 0.8), (3 / 2, 1.5), (11 / 8, 0.7), (5 / 4, 1.9)]
REPLY = [(5 / 4, 0.8), (15 / 8, 1.5), (3 / 2, 1.9)]
CALLS = [
    # (who, seconds into the cycle, the breath it is tuned to, shape, what the end parts to, loudness); the list index is the cycle
    [],
    [("caller", 0, 1, [(1, 1.0), (3 / 2, 2.2)], 1, 0.45)],                                   # far off, half a call. Nobody answers
    [("caller", 0, 2, MOTIF, 5 / 6, 0.7), ("answer", 5.2, 2, REPLY, 1, 0.6)],
    [("caller", 0.8, 3, [(1, 0.7), (3 / 2, 1.2), (11 / 8, 0.5), (3 / 2, 0.8), (5 / 4, 1.9)], 5 / 6, 0.75),
     ("answer", 6.0, 3, [(5 / 4, 0.7), (15 / 8, 1.2), (3 / 2, 0.9), (9 / 4, 1.8)], 1, 0.7)],
    [("caller", 0, 4, [(9 / 10, 1.0), (27 / 20, 1.8), (3 / 2, 1.9)], 5 / 6, 0.8), ("answer", 5.0, 4, REPLY, 4 / 3, 0.75)],
    [("caller", 0, 4, MOTIF[:3] + [(5 / 4, 1.0), (2, 1.7)], 3 / 4, 0.9), ("answer", 5.2, 5, REPLY, 4 / 3, 0.85),
     ("little", 9.0, 5, [(2, 0.35), (3, 0.6), (5 / 2, 0.8)], 0, 1.0)],
    [("caller", 0, 5, MOTIF, 6 / 5, 0.95), ("answer", 3.0, 5, [(5 / 4, 0.7), (15 / 8, 1.3), (3 / 2, 0.7), (2, 1.6)], 5 / 4, 0.95)],
    # the gold sets them off: both at once, a third apart, until one goes home and the other goes on up. The top of the piece
    [("caller", 1.1, 6, MOTIF[:3] + [(5 / 4, 1.2), (1, 2.2)], 3 / 2, 1.0),
     ("answer", 1.25, 6, [(5 / 4, 0.8), (15 / 8, 1.5), (5 / 3, 0.7), (3 / 2, 1.2), (2, 2.2)], 5 / 4, 1.1),
     ("little", 7.9, 6, [(2, 0.35), (3, 0.7), (11 / 4, 0.3), (5 / 2, 0.9)], 0, 1.0)],
    [("caller", 2.5, 7, [(15 / 8, 1.6), (3 / 2, 1.0), (5 / 4, 2.4)], 6 / 5, 0.95)],               # the call upside down, watching the stars
    [("answer", 0.3, 8, REPLY, 1, 0.6), ("caller", 7.2, 8, MOTIF, 6 / 5, 0.65)],                # the other one starts, for once
    [("little", 3.0, 9, [(2, 0.4), (3, 0.9), (11 / 4, 0.4), (5 / 2, 1.3)], 0, 0.75)],
    [("caller", -1.4, 9, MOTIF[:3] + [(5 / 4, 1.2), (1, 1.8)], 1, 0.55), ("answer", 6.0, 10, [(5 / 4, 0.9), (3 / 2, 2.4)], 1, 0.4)],
    [],
]

# The blooms, one ring every 7.15 seconds: (seconds from the last one, multiple of the root, voice, loudness).
L, C, R, G = "left", "bloom", "right", "gold"
RINGS = [
    [(0, 6, C, 0.45)],
    [(0, 5, L, 0.5), (1.6, 9, R, 0.3)],
    [(0, 3, C, 0.6), (4.0, 7.5, R, 0.4)],
    [(0, 6, C, 0.6), (0.7, 5, L, 0.5), (0.9, 9, R, 0.5)],
    [(0, 3, C, 0.6), (0.8, 12, L, 0.35), (1.0, 15, R, 0.3), (1.3, 18, L, 0.25)],
    [(0, 7.5, R, 0.6), (0.6, 6, C, 0.6), (0.8, 5, L, 0.6), (1.1, 3, C, 0.6)],
    [(0, 5, L, 0.6), (0.6, 6, C, 0.6), (0.65, 7.5, R, 0.6), (0.75, 9, L, 0.55), (0.9, 12, R, 0.5)],
    [(0, 4, C, 0.6), (0.8, 6, R, 0.6), (0.6, 9, L, 0.6), (0.7, 11, R, 0.5), (0.9, 15, L, 0.4)],
    [(0, 6, C, 0.8), (0.5, 5, L, 0.65), (0.4, 7.5, R, 0.65), (0.5, 4, L, 0.6), (0.4, 9, R, 0.6), (0.6, 3, L, 0.6), (0.5, 12, R, 0.5)],
    [(0, 3, C, 0.7), (0.7, 12, R, 0.5), (0.5, 15, L, 0.4), (0.6, 18, R, 0.4)],
    [(0, 6, C, 0.8), (0.45, 5, L, 0.7), (0.3, 7.5, R, 0.7), (0.5, 4, L, 0.6), (0.3, 9, R, 0.6), (0.6, 3, L, 0.7), (0.3, 12, R, 0.5),
     (0.8, 18, L, 0.4)],
    # two rings run toward each other; where they meet, gold
    [(0, 3, L, 0.4), (0.1, 18, R, 0.3), (0.55, 4, L, 0.42), (0.05, 15, R, 0.35), (0.55, 5, L, 0.45), (0.05, 12, R, 0.4), (0.55, 6, L, 0.45),
     (0.05, 9, R, 0.45), (0.6, 4, G, 0.6), (0.12, 6, G, 0.5), (0.15, 10, G, 0.4)],
    [(0, 15, R, 0.5), (0.9, 12, L, 0.5), (1.4, 9, R, 0.5)],
    [(0, 2, G, 0.9), (0.04, 3, G, 0.7), (0.7, 5, L, 0.5), (0.5, 6, R, 0.5), (0.6, 9, L, 0.45), (0.8, 12, R, 0.4)],         # the stars land on these
    [(0, 3, G, 0.6), (0.8, 6, R, 0.45), (0.7, 10, L, 0.4)],
    [(0, 2, G, 0.8), (0.1, 3, G, 0.65), (0.15, 5, G, 0.45), (0.6, 7.5, L, 0.6), (0.4, 9, R, 0.6), (0.5, 12, L, 0.5), (0.6, 15, R, 0.4), (0.8, 18, C, 0.3)],
    [(0, 5, C, 0.5), (2.2, 6, L, 0.45)],
    [(0, 6, R, 0.5), (1.2, 5, C, 0.5), (1.7, 3, L, 0.5)],
    [(0.6, 5, C, 0.45), (2.0, 9, R, 0.3)],
    [(0, 4, C, 0.45), (2.6, 6, L, 0.3)],
]

# The stars: (which ring each lands on, how long it falls, loudness).
STARS = [(13, 3.8, 0.8), (14, 2.6, 0.5), (15, 4.6, 1.0), (16, 2.4, 0.35)]
BREATHS = [0.75, 0.75, 0.8, 0.85, 0.9, 1.0, 1.0, 0.95, 0.9, 0.8, 0.7]


def roots(sc):
    names = [bar[0].partition("maj")[0] for s in sc.order for bar in sc.sections[s]["chords"]]
    return [LOW_D * ROOTS[c] for c in names]


def events(sc, rng):
    root = roots(sc)
    total = BREATH * len(root)

    def at(t):
        return root[int((t % total) / BREATH)]

    out = [{"voice": "breath", "start": i * BREATH, "dur": BREATH, "midi": [midi_of(f)], "vel": BREATHS[i]} for i, f in enumerate(root)]
    PATHS.clear()
    for i, calls in enumerate(CALLS):
        for who, late, tuned, shape, split, vel in calls:
            points, t = [], 0.0
            for part, held in shape:
                points.append((t, float(midi_of(root[tuned] * 4 * part))))
                t += held
            m = round(points[-1][1] + 1e-5 * len(PATHS), 6)      # drawn at the note it comes to rest on
            PATHS[m] = (points, 12 * float(np.log2(split)) if split else 0.0)
            out.append({"voice": who, "start": FIRST_CALL + i * CALL + late, "dur": t, "midi": [m], "vel": vel})
    for i, ring in enumerate(RINGS):
        t = FIRST_BLOOM + i * BLOOM
        for wait, k, who, vel in ring:
            t += wait
            out.append({"voice": who, "start": t, "dur": 2.0, "midi": [midi_of(at(t) * k)], "vel": vel})
    for ring, falls, vel in STARS:
        lands = FIRST_BLOOM + ring * BLOOM
        r = at(lands)
        out.append({"voice": "trail", "start": lands - falls, "dur": falls, "midi": [midi_of(r * 12)], "vel": vel})
        steps = np.array([12, 15, 18, 20, 22.5, 27, 30, 36, 40, 45, 54])
        for x in np.sort(rng.uniform(0, 1, int(15 * falls))):
            want = 12 * 2 ** (2.1 * (1 - x) + rng.normal(0, 0.16))
            k = steps[np.argmin(np.abs(np.log(steps / want)))]
            out.append({"voice": "star", "start": lands - falls * (1 - x) ** 1.1, "dur": 0.1, "midi": [midi_of(r * k)],
                        "vel": vel * (0.35 + 0.65 * np.sin(np.pi * x) ** 0.7) * rng.uniform(0.5, 1)})
    return out


def bed(n, sc, rng):
    """The spores: a cloud of tiny grains, high and hardly there, that drifts across and up and down, thick when all is awake."""
    out = np.zeros((2, n))
    root = roots(sc)
    total = n / SR
    thick = np.array([3, 4, 7, 9, 12, 16, 20, 13, 10, 6, 4])
    steps = np.array([22.5, 24, 27, 30, 36, 40, 45, 48, 54])
    for i, f in enumerate(root):
        for t in (i + rng.uniform(0, 1, int(thick[i] * BREATH))) * BREATH:
            x = TAU * t / total
            want = 33 * 2 ** (0.4 * np.sin(3 * x + 1) + rng.normal(0, 0.22))
            k = steps[np.argmin(np.abs(np.log(steps / want)))]
            m = int(rng.uniform(0.05, 0.17) * SR)
            grain = np.hanning(m) ** 1.5 * np.sin(TAU * f * k * np.arange(m) / SR)
            fx.place(out, grain, t, rng.uniform(0.2, 1) ** 2, float(np.clip(0.75 * np.sin(5 * x) + rng.normal(0, 0.25), -1, 1)))
    return out


def listening(depth):
    """The blooms and the breath hush a little whenever a creature calls: everything here listens to everything else."""
    def fn(bus, sc):
        n = bus.shape[1]
        gain = np.zeros(n // 441)
        t = np.arange(len(gain)) / 100
        for i, calls in enumerate(CALLS):
            for _, late, _, shape, _, _ in calls:
                a = FIRST_CALL + i * CALL + late
                b = a + sum(held for _, held in shape)
                gain = np.maximum(gain, ease((t - a + 0.6) / 0.9) * (1 - ease((t - b + 0.4) / 1.8)))
        return bus * 10 ** (-depth * np.interp(np.arange(n), np.arange(len(gain)) * 441, gain, period=n) / 20)
    return fn


FX = {"breath": listening(3.0), "bloom": listening(6.5), "left": listening(6.5), "right": listening(6.5), "gold": listening(4.5)}
