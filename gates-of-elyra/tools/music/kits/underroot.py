"""What only Underroot has: a gourd full of tines, a felt heart, drops falling at different depths, a nib on black card, and the
small folk, whose dance comes up the tunnel and stops one note short of home."""

import numpy as np

import fx
from palette import SR, TAU, hiss, hz, modes, secs


# ------------------------------------------------------------------------------------ instruments

def tines(midi, dur, vel, rng, buzz=0.4, gourd=1.0, nail=0.5):
    """A thumb piano held in a gourd, shells and all: a nail's tick, a round note, a rattle that stops before the note does."""
    f = hz(midi)
    life = 0.95 * (262.0 / f) ** 0.45
    y = modes(f, [(1, 1, life), (1.004, 0.25, life * 0.8), (2.0, 0.14, life * 0.5), (5.4, 0.13, 0.07), (6.3, 0.07, 0.04)], min(life * 5, 4.0), 0.003)
    t = np.arange(len(y)) / SR
    # the shells only rattle while the tine swings wide
    swing = np.maximum(np.sin(TAU * f * t) * np.exp(-t / (life * 0.4)) - 0.25, 0)
    rattle = fx.bandpass(swing * (1 + 0.5 * rng.standard_normal(len(t))), 1100, 5000)
    y = y + buzz * vel * 2.4 * rattle
    k = int(0.03 * SR)
    y[:k] += 0.16 * nail * hiss(k, 700, 4000, rng) * np.exp(-np.arange(k) / (0.004 * SR))
    y = fx.resonate(y, [(170, 4 * gourd, 1.5), (390, 4 * gourd, 1.6), (6500, -6, 0.8)])
    y[-400:] *= np.linspace(1, 0, 400)
    return 0.7 * vel * y


def heart(midi, dur, vel, rng):
    """A big drum under felt, touched rather than struck; the second hump is what a phone hears."""
    f = hz(midi)
    t = secs(0.9)
    y = np.sin(TAU * f * (t + 0.018 * (1 - np.exp(-t / 0.04)))) * np.exp(-t / 0.20)
    y += 0.5 * np.sin(TAU * f * 2.0 * t + 0.6) * np.exp(-t / 0.10) + 0.22 * np.sin(TAU * f * 3.1 * t) * np.exp(-t / 0.05)
    y += 0.10 * hiss(len(t), 120, 700, rng) * np.exp(-t / 0.02)
    return vel * y * np.sin(np.clip(t / 0.014, 0, 1) * np.pi / 2) ** 2 * np.clip((0.9 - t) / 0.1, 0, 1)


def drop(midi, dur, vel, rng, deep=0.0):
    """A drop into a pool: the note is the bubble closing, so it scoops up to pitch. deep: 0 a shallow dish, 1 a well."""
    f = hz(midi)
    t = secs(0.7)
    life = 0.05 + 0.09 * deep
    ph = TAU * np.cumsum(f * (1 - (0.28 + 0.1 * deep) * np.exp(-t / (0.012 + 0.012 * deep)))) / SR
    y = np.sin(ph) * np.exp(-t / life) * np.clip(t / 0.004, 0, 1)
    y += 0.10 * np.sin(2.01 * ph) * np.exp(-t / (life * 0.4))
    k = int((0.07 + 0.05 * rng.random()) * SR)          # a little one thrown up after it
    y[k:] += 0.22 * np.sin(1.5 * ph[:-k]) * np.exp(-t[:-k] / 0.025) * np.clip(t[:-k] / 0.004, 0, 1)
    return vel * y


def nib(midi, dur, vel, rng):
    """A pen scratching a line into black card: dry, grainy, gone. A soft one is a shorter stroke."""
    n = int((0.10 + 0.13 * vel) * SR)
    t = np.arange(n) / n
    grain = np.repeat(rng.random(n // 160 + 1), 160)[:n]         # the card's tooth
    grain = np.convolve(grain ** 2, np.ones(60) / 60, "same")
    y = hiss(n, 1300, 3800, rng) * grain * np.sin(np.pi * t ** 0.6) ** 1.5
    return vel * y


def cups(midi, dur, vel, rng):
    """Acorn cups set out in a row, tapped with a twig: a tiny hollow note and the tick that made it."""
    f = hz(midi)
    y = modes(f, [(1, 1, 0.085), (1.52, 0.18, 0.03), (2.74, 0.30, 0.022), (4.9, 0.10, 0.010)], 0.5, 0.0015)
    k = int(0.02 * SR)
    y[:k] += 0.22 * hiss(k, 1500, 5000, rng) * np.exp(-np.arange(k) / (0.003 * SR))
    return vel * y


def twig(midi, dur, vel, rng):
    """Two twigs knocked together, and now and then a nutshell for a drum (the low ones)."""
    f = hz(midi)
    y = modes(f, [(1, 1, 0.030), (1.83, 0.5, 0.014), (3.1, 0.25, 0.007)], 0.2, 0.001)
    k = int(0.015 * SR)
    y[:k] += 0.3 * hiss(k, 1200, 4500, rng) * np.exp(-np.arange(k) / (0.002 * SR))
    return vel * y


VOICES = {"tines": tines, "heart": heart, "drop": drop, "nib": nib, "cups": cups, "twig": twig}


# -------------------------------------------------------------------------------------- the small folk

# A jig, two of its beats to one of ours. Six tokens a bar, four bars a phrase; a phrase is one of our bars.
A = "G#5 . G#5 E5 . F#5 | G#5 . B5 C#6 . . | B5 . G#5 E5 . G#5 | F#5 . . F#5 . E5"
A2 = "G#5 . G#5 E5 . F#5 | G#5 . B5 C#6 . . | B5 . G#5 F#5 . G#5 | E5 . . E5 . ."
B = "C#6 . C#6 C#6 B5 A5 | B5 . G#5 E5 . . | A5 . A5 A5 G#5 F#5 | G#5 . E5 B5 . ."
B2 = "C#6 . C#6 C#6 D#6 E6 | B5 . G#5 E5 . G#5 | A5 . F#5 G#5 . E5 | F#5 . F#5 E5 . ."
CUT = "G#5 . G#5 E5 . F#5 | G#5 . B5 C#6 . . | B5 . G#5 F#5 . G#5 | . . . . . ."     # ...and it's gone, one note short
DANCE = [A, A2, B, B2, A, CUT]
SECOND = {"E5": "G#5", "F#5": "A5", "G#5": "B5", "B5": "E6", "C#6": "E6"}     # close enough now to hear there are two of them
KNOCK = "x . o . . o | x . o x . o"

# Drops: section, bar (from 0), pulse (from 0, twelve a bar), how far off, note.
DROPS = [
    ("in", 0, 3.4, "near", "C#6"), ("in", 1, 0.7, "far", "G#4"), ("in", 2, 7.3, "mid", "B5"), ("in", 3, 1.6, "well", "C#5"),
    ("a", 0, 10.5, "far", "A4"), ("a", 1, 10.4, "mid", "B5"), ("a", 3, 9.6, "near", "D#6"), ("a", 3, 10.7, "well", "G#4"),
    ("a2", 1, 11.4, "far", "E5"), ("a2", 3, 8.5, "mid", "C#6"), ("a2", 3, 10.2, "near", "G#5"),
    ("b", 1, 2.5, "well", "E5"), ("b", 3, 9.4, "far", "B4"),
    ("a3", 0, 10.6, "well", "A4"), ("a3", 1, 9.2, "mid", "B5"),
    ("dark", 0, 1.5, "far", "G#4"), ("dark", 0, 5.2, "near", "C#6"), ("dark", 0, 9.8, "well", "E5"), ("dark", 1, 3.1, "mid", "G#5"),
    ("dark", 1, 7.9, "far", "B4"),
    ("folk", 1, 7.0, "well", "B4"), ("folk", 3, 11.3, "far", "E5"),
    ("folk", 6, 1.7, "near", "B5"), ("folk", 6, 6.4, "far", "G#4"), ("folk", 7, 8.6, "mid", "E6"),
    ("c", 1, 10.6, "far", "C#5"), ("c", 3, 3.6, "well", "F#5"),
    ("a4", 1, 11.4, "well", "C#5"), ("a4", 3, 10.4, "far", "B4"),
    ("out", 0, 4.4, "near", "C#6"), ("out", 1, 4.6, "well", "G#4"), ("out", 1, 10.8, "mid", "B5"), ("out", 2, 4.9, "far", "C#5"),
    ("out", 2, 7.2, "near", "G#5"),
]


def _starts(sc):
    at, out = 0, {}
    for s in sc.order:
        out.setdefault(s, at)
        at += len(sc.sections[s]["chords"])
    return out


def events(sc, rng):
    from score import note_to_midi
    bar = sc.steps_per_bar * sc.step_seconds
    at = _starts(sc)
    out = [{"voice": where, "start": (at[s] + b) * bar + p * sc.step_seconds, "dur": 0.2, "midi": [note_to_midi(m)], "vel": rng.uniform(0.7, 1.0)}
           for s, b, p, where, m in DROPS]
    eighth = bar / 24
    for i, phrase in enumerate(DANCE):
        toks = phrase.replace("|", " ").split()
        end = 23 - toks[::-1].index(next(t for t in reversed(toks) if t != ".")) if phrase is CUT else 23
        for k, tok in enumerate(toks):
            lilt = 0.14 * eighth if k % 3 == 2 else 0.0             # the last of each three leans on the next
            t = (at["folk"] + i) * bar + k * eighth + lilt
            if tok != ".":
                vel = (1.0 if k % 6 == 0 else 0.85 if k % 3 == 0 else 0.62)
                out.append({"voice": "cups", "start": t, "dur": 0.1, "midi": [note_to_midi(tok)], "vel": vel})
                if i > 3 and k % 3 == 0:
                    out.append({"voice": "cups", "start": t + 0.012, "dur": 0.1, "midi": [note_to_midi(SECOND[tok])], "vel": 0.4 * vel})
            hit = KNOCK.replace("|", " ").split()[k % 12]
            if hit != "." and i > 0 and k <= end:
                out.append({"voice": "twig", "start": t, "dur": 0.05, "midi": [64 if hit == "x" else 85], "vel": 0.9 if hit == "x" else 0.4})
    # the little door, pulled to
    t = (at["folk"] + 6) * bar + 3.6 * sc.step_seconds
    out.append({"voice": "twig", "start": t, "dur": 0.05, "midi": [57], "vel": 0.5})
    out.append({"voice": "twig", "start": t + 0.09, "dur": 0.05, "midi": [64], "vel": 0.3})
    return out


def _nearing(bus, sc):
    """From far down a tunnel on the right to just round the corner: louder, clearer, drier, over the dance's six bars."""
    n = bus.shape[1]
    bar = n / sc.length_bars()
    here = np.clip((np.arange(n) / bar - _starts(sc)["folk"]) / 5.7, 0, 1)
    tunnel = fx.reverb(fx.lowpass(bus, 1300, 1), fx.room_ir(rt=1.8, pre=0.05, tone=1400, early=1.2, seed=8))
    y = bus * here ** 1.3 + 0.75 * tunnel * (1 - 0.75 * here)
    mono = y.sum(axis=0) * 0.7
    pan = (0.65 - 0.45 * here + 1) * np.pi / 4
    level = 10 ** ((-15 + 15 * here ** 0.8) / 20)
    return np.stack([mono * np.cos(pan), mono * np.sin(pan)]) * level


FX = {"cups": _nearing, "twig": _nearing}
