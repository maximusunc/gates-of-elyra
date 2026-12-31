"""Ebbmere's own things: the sea (each wave made separately, breaking where the tune takes a breath), a small old concertina with
air in it, a crew of rough voices, a ukulele strummed across its real chord shapes, a boot on the slipway's planks, a far gull."""

import numpy as np

import fx
from palette import concertina, curve, env, harmonics, hiss, hz, modes, secs, slide, string

SR = fx.SR


# ------------------------------------------------------------------------------------- instruments

def box(midi, dur, vel, rng, bellows=0.3):
    """The concertina: two reeds, the bellows leaning on the note, a breath of air and the button's small knock."""
    y = concertina(midi, dur, vel, rng, bellows, min(0.035, dur * 0.3))
    y = fx.lowpass(y, 3000, 1)
    t = np.arange(len(y)) / SR
    y += 0.010 * vel * hiss(len(y), 500, 2600, rng) * env(t, dur, 0.05, 0.3, 0.7, 0.1)
    k = min(len(y), int(0.03 * SR))
    y[:k] += 0.035 * vel * hiss(k, 250, 1400, rng) * np.exp(-t[:k] / 0.006)
    return y


def crew(midi, dur, vel, rng, bend=0.0, singers=3, open=0.0):
    """Two or three people humming who don't do this for a living: each a little late, a little off, scooping up to the note.
    open 0 is lips shut, 1 is an `oh`."""
    t = secs(dur + 0.5)
    y = np.zeros_like(t)
    for s in range(int(singers)):
        late = rng.uniform(0.0, 0.07)
        ph = curve(midi + rng.normal(0, 0.09), t, rng, bend - rng.uniform(0.3, 1.0), 0.07, 0.13, rng.uniform(4.4, 5.6), 0.45, 0.07)
        one = harmonics(ph + rng.uniform(0, 6.28), [1 / k ** (1.1 + 0.15 * s) for k in range(1, 20)], 4500, hz(midi))
        throat = 1 + 0.10 * fx.lowpass(rng.standard_normal(len(t)), 28) / 0.036
        size = 1 + 0.07 * (s - 1)
        shut = [(270 * size, 8, 1.6), (1050 * size, -5, 1.0), (2300, -13, 0.8)]
        oh = [(470 * size, 9, 1.8), (840 * size, 6, 2.0), (2500, -5, 1.2)]
        one = (1 - open) * fx.resonate(one, shut) + open * fx.resonate(one, oh)
        y += one * throat * env(np.maximum(t - late, 0), max(dur - late, 0.1), 0.11, 0.4, 0.88, 0.32)
    return 0.2 * vel * y / np.sqrt(singers)


def uke(midi, dur, vel, rng, bright=0.42, ring=1.5):
    """One string of the ukulele, brushed with a thumb."""
    y = string(hz(midi), 1.5, rng, bright, ring, 0.28, 0.10)
    return vel * fx.lowpass(fx.resonate(y, [(330, 5, 1.6), (720, 3, 1.6)]), 4200, 1)


def boot(midi, dur, vel, rng):
    """A heel on old planks: a low knock with some hollow under it."""
    y = modes(hz(midi), [(1, 1, 0.07), (1.9, 0.6, 0.045), (3.4, 0.35, 0.02), (5.6, 0.15, 0.01)], 0.4, 0.003)
    k = int(0.03 * SR)
    y[:k] += 0.25 * hiss(k, 200, 1500, rng) * np.exp(-np.arange(k) / (0.005 * SR))
    return vel * y


def gull(midi, dur, vel, rng):
    """A gull a long way out: a few falling cries, each lower and shorter than the last."""
    out = np.zeros(int(3.6 * SR))
    at = 0.0
    for i, (d, up) in enumerate(((0.62, 0.0), (0.40, -0.6), (0.36, -1.2), (0.30, -2.0))):
        t = secs(d)
        u = t / d
        m = midi + up + 5.0 * np.sin(np.pi * np.clip(u * 1.25, 0, 1)) ** 0.8 - 3.5 * u ** 2
        y = harmonics(2 * np.pi * np.cumsum(hz(m)) / SR, [1, 0.5, 0.35, 0.12], 6000, hz(midi))
        y *= np.sin(np.pi * u) ** 0.7 * (0.9 - 0.15 * i)
        k = int(at * SR)
        out[k:k + len(y)] += y
        at += d + 0.14 + 0.05 * i
    return vel * fx.lowpass(out, 1900, 1)


FX = {"gtr": lambda bus, sc: fx.peak(bus, 130, 5.0, 0.8)}      # its bass strings, over the water
VOICES = {"box": box, "crew": crew, "uke": uke, "boot": boot, "gull": gull}


# --------------------------------------------------------------------------- notes the grid can't say

# where the fingers go on a ukulele (G4 C4 E4 A4), for the chords in this song
SHAPES = {"A": (69, 61, 64, 69), "D": (69, 62, 66, 69), "G": (67, 62, 67, 71), "E": (71, 64, 68, 71), "Esus4": (71, 64, 69, 71),
          "F#m": (69, 61, 66, 69), "Bm": (71, 62, 66, 71)}
# strums: (step in the half bar, how hard, down 1 or up -1). A bar is two of these.
STRUM = {"full": ((0, 0.85, 1), (4, 0.5, -1)), "back": ((4, 0.7, 1),), "one": ((0, 0.8, 1),)}
SECTION_STRUM = {"r1": "full", "v2": "back", "r2": "full", "r3": "full", "out": "one"}
REST = {"v2": 4}                     # bars it sits out at the start of a section
SCALE = [9, 11, 1, 2, 4, 6, 7]       # A mixolydian, for the flicks


def above(m):
    for up in (1, 2, 3):
        if (m + up) % 12 in SCALE:
            return m + up
    return m + 2


def events(sc, rng):
    out = []
    st, spb = sc.step_seconds, sc.steps_per_bar
    bar = 0
    for name in sc.order:
        chords = sc.sections[name]["chords"]
        kind = SECTION_STRUM.get(name)
        for b, names in enumerate(chords):
            for half in range(2):
                if not kind or b < REST.get(name, 0) or (kind == "one" and half and len(names) == 1):
                    continue
                strings = SHAPES[names[min(half * len(names) // 2, len(names) - 1)]]
                hits = list(STRUM[kind])
                if kind == "full" and half and rng.random() < 0.4:
                    hits.insert(1, (3, 0.28, 1))            # a lazy extra brush, some of the time
                for step, hard, way in hits:
                    at = ((bar + b) * spb + half * 6 + step) * st + rng.normal(0, 0.012)
                    hard *= rng.uniform(0.85, 1.0) * (0.85 if half else 1.0)
                    roll = 0.016 if way > 0 else 0.011
                    if kind == "one":
                        roll = 0.045
                    for i, m in enumerate(strings if way > 0 else strings[:0:-1]):
                        out.append({"voice": "uke", "start": at + i * roll, "dur": 0.35, "midi": [m], "vel": hard, "section": name})
        bar += len(chords)
    # a note written with `!` on the concertina or the fiddle is flicked from the note above
    for e in sc.events():
        if e["voice"] in ("con", "fid"):
            lift = 10 ** (sc.sections[e["section"]].get("level", {}).get(e["voice"], 0.0) / 20)
            if e["vel"] / lift > 1.1:
                out.append({"voice": e["voice"], "start": e["start"] - 0.065, "dur": 0.06, "midi": [above(max(e["midi"]))], "vel": 0.7 * lift,
                            "section": e["section"]})
    return out


# ------------------------------------------------------------------------------------------- the sea

# when each wave breaks (s), how big it is, and where it runs from and to (-1 left, 1 right). 7 to 11 s apart, most of
# them where the tune is holding or resting; the big ones have the waits to themselves.
WAVES = [(3.8, 0.75, -0.7, 0.2), (12.4, 0.55, 0.5, -0.3), (19.6, 0.65, -0.2, 0.7), (28.0, 0.6, 0.7, 0.0), (37.2, 0.95, -0.8, 0.4),
         (46.9, 0.55, 0.3, 0.8), (56.2, 0.75, -0.5, 0.3), (65.9, 0.8, 0.6, -0.4), (74.2, 0.75, -0.7, 0.3), (82.9, 1.0, 0.8, -0.4),
         (90.4, 0.6, -0.6, 0.0), (97.6, 0.65, 0.2, 0.7), (106.5, 0.7, 0.7, -0.2), (115.8, 0.9, -0.7, 0.5)]


def grain(n, rate, depth, rng):
    """A rough, quick flicker: water that is thousands of small drops and not one hiss."""
    k = max(4, int(n / SR * rate))
    pts = rng.uniform(1 - depth, 1, k) ** 2
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)


def wave(size, rng):
    """One wave, 14 s, breaking 3.5 s in: it gathers, topples (sometimes twice), runs up the sand hissing, and drains back
    through the shells."""
    n = int(14 * SR)
    t = np.arange(n) / SR - 3.5
    slow = rng.uniform(0.8, 1.25)

    def band(lo, hi, rise, peak, fall):
        x = np.where(t < peak, np.exp(np.minimum(t - peak, 0) / rise), np.exp(-np.maximum(t - peak, 0) / (fall * slow)))
        y = fx.bandpass(rng.standard_normal(n), lo, hi, 1)
        return x * y / np.sqrt(np.mean(y ** 2))

    body = 0.55 * band(80, 280, 1.4, 0.0, 1.6)                                      # the weight of it, gathering
    fall = 0.62 * band(220, 1100, 0.75, 0.2, 1.6) * (0.6 + 0.4 * grain(n, 18, 0.7, rng))  # toppling over
    crash = 0.28 * band(800, 3000, 0.3, 0.35, 1.3) * grain(n, 40, 0.6, rng)
    if rng.random() < 0.45:                                                         # the far end of it goes a moment later
        crash += 0.22 * band(700, 2600, 0.25, rng.uniform(1.2, 1.8), 1.1) * grain(n, 40, 0.6, rng)
    foam = 0.17 * band(1900, 5500, 0.7, 1.4, 2.4) * grain(n, 90, 0.8, rng)          # the hiss up the sand
    drain = 0.27 * band(420, 1600, 1.4, 4.0 * slow, 1.7) * grain(n, 26, 0.9, rng)   # and back down through the shells
    y = size * (body * size ** 0.5 + fall + crash + foam + drain)
    return y * np.clip((t + 3.5) / 1.5, 0, 1) * np.clip((10.5 - t) / 2.5, 0, 1), t


def bed(n, sc, rng):
    far = fx.noise_loop(n, 90, 900, rng, slope=-5)
    out = 0.10 * far * fx.swell(n, 9, rng, 0.6)                # the line of surf a mile off, always there
    for at, size, a, b in WAVES:
        y, t = wave(size, rng)
        pan = a + (b - a) / (1 + np.exp(-(t - 1.0) / 1.1))     # it runs along the beach as it breaks
        i = (int((at - 3.5) * SR) + np.arange(len(y))) % n
        wide = 0.25 * fx.lowpass(rng.standard_normal(len(y)), 1200, 1) * np.abs(y)
        out[0, i] += np.cos((pan + 1) * np.pi / 4) * y + wide
        out[1, i] += np.sin((pan + 1) * np.pi / 4) * y - wide
    return out


def master(x, sc, rng):
    return fx.lowpass(x, 8500, 4)               # nothing up there but hiss
