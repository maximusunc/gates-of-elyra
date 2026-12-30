"""The Maze's own band: recorders in three sizes, a viol, a lute's bass courses, a tabor with a gut snare, a little bell."""
import numpy as np

import fx
from palette import SR, TAU, bow_body, curve, env, harmonics, hiss, hz, modes, secs, string

# size: 1 soprano, 2 alto, 3 tenor. Each is one maker's pearwood, but the bigger ones are hollower and slower to speak.
SIZES = {1: ([1, 0.10, 0.15, 0.03, 0.03], 0.018, 0.10, 0.02),
         2: ([1, 0.07, 0.24, 0.03, 0.06, 0.01], 0.024, 0.09, -0.025),
         3: ([1, 0.05, 0.33, 0.04, 0.11, 0.02, 0.03], 0.032, 0.08, 0.03)}


def pearwood(midi, dur, vel, rng, size=1):
    """A recorder in a consort: each note tongued and let go a little early, the pitch blown up to from just under,
    and on a long note a finger waving over a hole."""
    amps, a, chiff, tune = SIZES[int(size)]
    f = hz(midi)
    sound = max(0.08, dur - min(0.045, 0.16 * dur))
    t = secs(sound + 0.10)
    ph = curve(midi + tune, t, rng, -0.35, 0.018, 0.07 if dur > 0.95 else 0.0, 4.4, 0.45, 0.012)
    y = harmonics(ph, amps, 7000, f)
    swell = 0.86 + 0.14 * np.sin(np.pi * np.clip(t / max(sound, 0.4), 0, 1))
    y *= swell * env(t, sound, a, 0.2, 0.92, 0.08)
    air = hiss(len(t), f * 0.9, min(f * 3.2, 6000), rng)
    y += air * (0.010 * env(t, sound, a, 0.2, 0.9, 0.08) + 0.9 * chiff * np.exp(-t / 0.016) * np.clip(t / 0.004, 0, 1))
    return 0.6 * vel * y


def viol(midi, dur, vel, rng):
    """A viol: gut strings under a light bow held from below, so notes bloom instead of biting, and hardly any vibrato."""
    f = hz(midi)
    t = secs(dur + 0.4)
    ph = curve(midi, t, rng, 0, 0.08, 0.05, 4.8, 0.5, 0.02)
    y = harmonics(ph, [1, 0.62, 0.5, 0.36, 0.3, 0.2, 0.17, 0.12, 0.1, 0.08, 0.06, 0.05, 0.04, 0.03], 5200, f)
    y += 0.04 * hiss(len(t), 900, 4500, rng) * (0.5 + np.exp(-t / 0.06))
    bloom = 0.72 + 0.28 * np.sin(np.pi * np.clip(t / max(dur, 0.5), 0, 1)) ** 0.8
    return 0.42 * vel * bow_body(y, 185) * bloom * env(t, dur, 0.075, 0.3, 0.92, 0.26)


def courses(midi, dur, vel, rng):
    """A lute's bass courses: each low string has a thin one beside it an octave up, which is what a phone will hear."""
    f = hz(midi)
    y = string(f, 2.6, rng, 0.42, 2.6, 0.2, 0.05) + 0.55 * string(2 * f * 1.001, 2.6, rng, 0.5, 1.9, 0.16, 0.03)
    y = fx.resonate(y, [(120, 3, 1.5), (240, 4, 1.7), (520, 2, 1.6), (3600, -5, 0.8)])
    t = np.arange(len(y)) / SR
    return 0.7 * vel * y * np.exp(-np.maximum(t - dur - 0.1, 0) / 0.22)


def tabor(midi, dur, vel, rng):
    """A tabor hung from the wrist: a small soft skin and one gut snare lying on it, buzzing."""
    t = secs(0.4)
    f = 128 * (1 + 0.16 * np.exp(-t / 0.02))
    ph = TAU * np.cumsum(f) / SR
    y = np.sin(ph) * np.exp(-t / 0.075) + 0.4 * np.sin(1.59 * ph) * np.exp(-t / 0.04) + 0.2 * np.sin(2.3 * ph) * np.exp(-t / 0.025)
    buzz = hiss(len(t), 700, 3200, rng) * np.abs(np.sin(ph)) * np.exp(-t / 0.055)
    tip = hiss(len(t), 500, 2500, rng) * np.exp(-t / 0.004)
    return 0.8 * vel * (y + (0.12 + 0.12 * vel) * buzz + 0.12 * tip) * np.clip(t / 0.0025, 0, 1)


def littlebell(midi, dur, vel, rng):
    """A bell no bigger than a thimble, sewn on somebody's sleeve."""
    return 0.5 * vel * modes(hz(midi), [(0.5, 0.12, 0.9), (1, 1, 0.8), (1.19, 0.25, 0.5), (2.0, 0.3, 0.35), (2.74, 0.12, 0.15)], 2.6, 0.002)


VOICES = {"pearwood": pearwood, "viol": viol, "courses": courses, "tabor": tabor, "littlebell": littlebell}


def events(sc, rng):
    """At the heart the lutenist sweeps the strings instead of picking them: low to high on the beat, lightly back on some
    others. A grid can only strike a chord flat."""
    out, bar = [], 0
    step, width = sc.step_seconds, sc.steps_per_bar
    for name in sc.order:
        chords = sc.sections[name]["chords"]
        if name.startswith("heart"):
            for b, names in enumerate(chords):
                for beat in range(3):
                    if (b % 8 in (6, 7) and beat) or (b % 2 and beat == 1):
                        continue
                    chord = CHORDS[names[min(beat * len(names) // 3, len(names) - 1)]]
                    up = beat == 2
                    notes = chord[::-1][:3] if up else chord
                    at = ((bar + b) * width + beat * sc.steps) * step
                    for i, m in enumerate(notes):
                        out.append({"voice": "strum", "start": at + i * (0.012 if up else 0.019), "dur": 0.5, "midi": [m],
                                    "vel": (0.6 if up else 1.0) * (0.85 + 0.05 * i), "accent": True})
        bar += len(chords)
    return out


def master(x, sc, rng):
    """A small room with wool on its walls: the very top is soft, and close to the middle."""
    mid, side = (x[0] + x[1]) / 2, (x[0] - x[1]) / 2
    mid, side = fx.lowpass(mid, 8500), 0.9 * fx.lowpass(side, 3500)
    return np.stack([mid + side, mid - side])


# Shapes that lie under the hand (MIDI notes, low to high).
CHORDS = {"G": [50, 55, 59, 62, 67], "C": [48, 55, 60, 64, 67], "F": [53, 57, 60, 65], "Dm": [50, 57, 62, 65], "D": [50, 57, 62, 66],
          "Em": [52, 59, 64, 67], "Am": [52, 57, 60, 64]}
