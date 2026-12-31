"""The Ruin's own voices: people singing plainchant in a stone hall, a great soft bell, and the lamps.

Chant is one breath to a phrase, not a row of separate notes: the pitch glides from note to note, the mouth closes for an instant between
syllables, the vowel changes as it opens again. An instrument here only ever hears one note, so `chant` is silent, and each singing voice is
sung afterwards, whole phrases at a time, from its notes in the score (FX, below). In those voices a rest is a breath, and a note marked `?`
is slurred on from the one before, on the same syllable.
"""

import numpy as np

import fx
from palette import SR, TAU, hiss, hz, modes, secs

RATE = 300          # the singers' controls (pitch, vowel, loudness) are worked out this many times a second

# Each vowel: (Hz, level, width) of its formants. `m` is the mouth closed.
LOW = {"a": [(640, 1.0, 150), (1060, 0.5, 150), (2500, 0.16, 260)], "o": [(430, 1.0, 130), (800, 0.36, 140), (2500, 0.09, 260)],
       "e": [(430, 1.0, 130), (1550, 0.26, 190), (2400, 0.15, 260)], "u": [(330, 1.0, 120), (640, 0.22, 140), (2400, 0.04, 260)],
       "m": [(240, 0.6, 130), (950, 0.05, 260), (2200, 0.012, 300)]}
HIGH = {v: [(f * s, a, w * 1.5) for (f, a, w), s in zip(LOW[v], (1.2, 1.12, 1.14))] for v in LOW}


def chant(midi, dur, vel, rng, singers=4, text="aoeu", high=0, spread=0.4, bend=0.0):
    """Singers, sung phrase by phrase by FX (see the top)."""
    return np.zeros(8)


def _smooth(x, seconds):
    k = max(3, int(seconds * RATE) | 1)
    w = np.hanning(k + 2)[1:-1]
    return np.convolve(np.pad(x, k // 2, mode="edge"), w / w.sum(), "valid")


def _wander(n, speed, rng):
    """Slow aimless drift, about -1 to 1."""
    k = max(4, int(n / RATE * speed) + 4)
    return _smooth(np.interp(np.linspace(0, k - 1, n), np.arange(k), rng.uniform(-1, 1, k)), 0.2)


def sing(notes, rng, singers=4, text="aoeu", high=False, spread=0.4, first=0):
    """One breath, as (2, n). notes: [(start, dur, midi, slurred, loudness)], in seconds from the breath's start."""
    end = notes[-1][0] + notes[-1][1]
    t = secs(end + 1.0)
    c = np.arange(0, end + 1.0 + 1 / RATE, 1 / RATE)
    table = HIGH if high else LOW
    out = np.zeros((2, len(t)))
    for s in range(int(singers)):
        late = rng.normal(0.0, 0.022, len(notes)) if singers > 1 else np.zeros(len(notes))
        late[0] = abs(late[0])
        pitch, loud, open_ = np.full(len(c), float(notes[0][2])), np.full(len(c), notes[0][4]), np.ones(len(c))
        since = c.copy()
        mouth = {v: np.zeros(len(c)) for v in table}
        syllable = first - 1
        for i, (a, d, m, slur, vel) in enumerate(notes):
            here = c >= a + late[i]
            pitch[here], since[here] = m, c[here] - a - late[i]
            loud[here] = vel * (0.86 if slur else 1.0) * (0.9 if d < 0.5 else 1.0)
            if not slur:
                syllable += 1
                for v in mouth:
                    mouth[v][here] = float(v == text[syllable % len(text)])
                if i:                                       # the mouth closes just before the new syllable
                    open_ *= 1 - 0.72 * np.exp(-((c - a - late[i] + 0.035) / 0.05) ** 2)
        long_ = np.clip((since - 0.7) / 0.9, 0, 1)
        pitch = _smooth(pitch, 0.13)
        pitch -= 0.5 * np.exp(-c / 0.09)                    # a phrase is reached for from just under
        pitch += rng.normal(0, 0.05) * (singers > 1) + 0.055 * _wander(len(c), 1.3, rng)
        pitch += (0.03 + 0.1 * long_) * np.sin(TAU * rng.uniform(4.6, 5.5) * c + rng.uniform(0, 6.28))
        arch = 0.72 + 0.28 * np.sin(np.pi * np.clip(c / end, 0, 1) ** 0.85)
        fall = np.where(c < end, 1.0, np.exp(-np.maximum(c - end, 0) / 0.16))
        last = notes[-1][1]
        fall *= 1 - 0.45 * np.clip((c - end + last * 0.6) / (last * 0.6), 0, 1)          # and let go of gently
        amp = _smooth(loud, 0.12) * arch * fall * np.sin(np.clip(c / 0.3, 0, 1) * np.pi / 2) ** 2 * (1 + 0.16 * _wander(len(c), 0.8, rng))
        # The last note closes to a hum; between syllables the mouth passes through one.
        hum = np.maximum(1 - open_, 0.85 * np.clip((c - end + 0.9) / 0.8, 0, 1) * (last > 1.5))
        shape = {v: _smooth(w, 0.13) * (1 - hum) for v, w in mouth.items()}
        shape["m"] = shape["m"] + hum
        amp = amp * (0.35 + 0.65 * open_)
        f0 = hz(pitch)
        ph = TAU * np.cumsum(np.interp(t, c, f0)) / SR + rng.uniform(0, 6.28)
        size = 1 + rng.normal(0, 0.035)                     # nobody's head is quite the same shape
        y = np.zeros(len(t))
        twice, before, now = 2 * np.cos(ph), np.zeros_like(ph), np.sin(ph)
        for k in range(1, 60):
            if f0.min() * k > 4600:
                break
            f = f0 * k
            g = np.zeros(len(c))
            for v, w in shape.items():
                if w.max() > 0.001:
                    for j, (at, level, wide) in enumerate(table[v]):
                        at = np.maximum(at * size, f0) if j == 0 else at * size
                        g += w * level / (1 + ((f - at) / wide) ** 2)
            g = (g + 0.05 * np.exp(-f / 900)) * k ** -0.75 / (1 + (f / 4300) ** 8)
            y += np.interp(t, c, g * amp) * now
            before, now = now, twice * now - before
        y += 0.012 * hiss(len(t), 900, 3800, rng) * np.interp(t, c, amp)
        p = (spread * (2 * (s + 0.5) / singers - 1) + 1) * np.pi / 4
        out += np.stack([np.cos(p) * y, np.sin(p) * y])
    return out / np.sqrt(singers)


def rubato(t, total):
    """Chant isn't counted: everyone leans forward and back together (a whole number of waves round the loop)."""
    x = TAU * t / total
    return t + 0.10 * np.sin(19 * x + 1.0) + 0.06 * np.sin(43 * x)


def choir_of(name):
    def fn(bus, sc):
        v = sc.voices[name]
        n = bus.shape[1]
        total = n / SR
        fit = total / (sc.length_bars() * sc.steps_per_bar * sc.step_seconds)
        rng = np.random.default_rng(sc.seed + sum(map(ord, name)))
        phrases = []
        for e in sorted((e for e in sc.events() if e["voice"] == name), key=lambda e: e["start"]):
            lift = 10 ** (sc.sections[e["section"]].get("level", {}).get(name, 0.0) / 20)
            push = e["vel"] / lift
            a, b = rubato(e["start"] * fit, total), rubato((e["start"] + e["dur"]) * fit, total)
            note = (a, b, e["midi"][0], push < 0.8, lift * (1.15 if push > 1.1 else 1.0), e["start"])
            if phrases and a - phrases[-1][-1][1] < 0.05:
                phrases[-1].append(note)
            else:
                phrases.append([note])
        out = np.zeros_like(bus)
        for p in phrases:
            at = p[0][0]
            y = sing([(a - at, b - a, m, slur, loud) for a, b, m, slur, loud, _ in p], rng, v.get("singers", 4), v.get("text", "aoeu"), bool(v.get("high", 0)),
                     v.get("spread", 0.4), int(round(p[0][5] / sc.step_seconds)))
            i = (int(at * SR) + np.arange(y.shape[1])) % n
            out[:, i] += y
        if "lp" in v:
            out = fx.lowpass(out, v["lp"])
        return fx.width(out, v["width"]) if "width" in v else out
    return fn


def greatbell(midi, dur, vel, rng, tierce=3):
    """A great bell touched with a wool beater: the hum an octave under, then the prime, its third (minor, or major for the light), fifth, octave."""
    third = 2 ** (tierce / 12)
    y = modes(hz(midi), [(0.5, 0.75, 5.5), (0.5015, 0.4, 5.0), (1, 0.8, 4.2), (1.0025, 0.4, 4.0), (third, 0.42, 3.2), (1.5, 0.16, 2.2),
                         (2.0, 0.42, 2.4), (2.005, 0.2, 2.2), (2.52, 0.07, 1.2), (3.01, 0.07, 1.0), (4.02, 0.03, 0.7)], 15.0, 0.07)
    return 0.4 * vel * y


def lamp(midi, dur, vel, rng):
    """A lamp catching: a small clear tone that swells, wavers and goes."""
    y = modes(hz(midi), [(1, 1, 1.7), (1.0022, 0.7, 1.9), (2.0, 0.1, 0.8), (2.98, 0.03, 0.4)], 8.0, 0.16)
    return 0.3 * vel * y


def master(x, sc, rng):
    """The low notes stay in the middle, not wandering between the walls, and the stone swallows the top."""
    side = fx.highpass((x[0] - x[1]) / 2, 300, 2)
    mid = (x[0] + x[1]) / 2
    return fx.lowpass(np.stack([mid + side, mid - side]), 3200, 3)


VOICES = {"chant": chant, "greatbell": greatbell, "lamp": lamp}
FX = {name: choir_of(name) for name in ("cantor", "low", "fifth", "ison", "far", "high")}
