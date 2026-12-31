"""Ohmstead's own things: the voices of the machine, and the filter that lights it up and puts it out.

`neon` is you (the magenta outline), `amber` is your companion, `wire` is the grid's sequencer, `mint` a runner going by in
threes while everything else counts in fours, `mains` the hum that's left when the power goes, `dying` and `waking` the power
going and coming back. LIGHT is the whole track's filter, bar by bar."""

import numpy as np

import fx
from palette import SR, TAU, curve, env, harmonics, hiss, hz, secs
from score import chord_tone, parse_chord


# ------------------------------------------------------------------------------------- instruments

def neon(midi, dur, vel, rng, bend=0.0, open=3000.0):
    """The lead: two pulse waves whose width drifts, behind a filter that opens a little as each note is held."""
    f = hz(midi)
    t = secs(dur + 0.22)
    e = env(t, dur, 0.012, 0.35, 0.78, 0.2)
    cut = open * (0.75 + 0.35 * np.clip(t / 0.35, 0, 1))
    y = np.zeros_like(t)
    for cents, at in ((-0.045, 0.0), (0.045, 1.9)):
        ph = curve(midi + cents, t, rng, bend, 0.045, 0.13, 5.3, 0.28)
        wide = TAU * (0.36 + 0.10 * np.sin(TAU * 0.55 * t + at))
        for k in range(1, 16):
            if f * k > 8000:
                break
            y += (np.sin(k * ph) - np.sin(k * (ph + wide))) / k / (1 + (f * k / cut) ** 2.6)
    return 0.3 * vel * y * e


def amber(midi, dur, vel, rng, bend=0.0):
    """The other lead: rounder and warmer, a soft triangle with a hollow fifth in it, leaning up into its notes."""
    t = secs(dur + 0.4)
    ph = curve(midi, t, rng, bend or -0.35, 0.05, 0.16, 4.8, 0.35, 0.02)
    glow = np.exp(-t / 0.5)
    y = np.sin(ph + (0.35 + 0.8 * glow) * np.sin(ph)) + 0.22 * np.sin(3 * ph) * (0.4 + 0.6 * glow) + 0.18 * np.sin(0.5 * ph)
    return 0.45 * vel * y * env(t, dur, 0.035, 0.4, 0.82, 0.34)


def wire(midi, dur, vel, rng, life=0.17):
    """The sequencer: a saw and a square, plucked, left bright (LIGHT decides how much of it you hear)."""
    f = hz(midi)
    t = secs(0.62)
    y = np.zeros_like(t)
    for c in (-0.05, 0.05):
        y += harmonics(TAU * f * 2 ** (c / 12) * t, [(1.25 if k % 2 else 0.75) / k ** 1.05 for k in range(1, 30)], 7500, f)
    return 0.35 * vel * y * np.exp(-t / life) * np.clip(t / 0.003, 0, 1) * np.clip((0.62 - t) / 0.1, 0, 1)


def rubber(midi, dur, vel, rng):
    """The bass: a round tone with a quick closing filter over it, so a phone still hears each note begin."""
    f = hz(midi)
    t = secs(dur + 0.12)
    y = np.zeros_like(t)
    cut = 170 + 1000 * np.exp(-t / 0.07)
    for k in range(1, 16):
        y += np.sin(TAU * f * k * t) / k ** 0.9 / (1 + (f * k / cut) ** 3)
    return 0.6 * vel * np.tanh(1.3 * y) * env(t, dur, 0.006, 0.18, 0.62, 0.1)


def blink(midi, dur, vel, rng):
    """One lamp on a panel: a small hollow tone, on, then off."""
    t = secs(0.3)
    y = harmonics(TAU * hz(midi) * t, [1, 0, 0.22, 0, 0.07], 6000, hz(midi))
    return 0.5 * vel * y * np.clip(t / 0.004, 0, 1) * np.where(t < 0.085, 1, np.exp(-(t - 0.085) / 0.035))


def mint(midi, dur, vel, rng):
    """A runner: a glassy ping that's gone at once."""
    f = hz(midi)
    t = secs(0.5)
    y = np.sin(TAU * f * t + 0.9 * np.exp(-t / 0.03) * np.sin(TAU * 2 * f * t))
    return 0.5 * vel * y * np.exp(-t / 0.1) * np.clip(t / 0.003, 0, 1)


def zip2(midi, dur, vel, rng, up=5.0):
    """An arcade cabinet across the room: two quick square notes, the second higher."""
    t = secs(0.26)
    m = np.where(t < 0.055, midi, midi + up)
    ph = TAU * np.cumsum(hz(m)) / SR
    y = np.sin(ph) + np.sin(3 * ph) / 3.6 + np.sin(5 * ph) / 9
    return 0.4 * vel * y * np.clip(t / 0.003, 0, 1) * np.where(t < 0.055, 0.7, np.exp(-(t - 0.055) / 0.06))


def mains(midi, dur, vel, rng):
    """The hum of something still plugged in: mostly its octave and twelfth, beating slowly."""
    t = secs(dur + 1.5)
    f = hz(midi)
    y = sum(a * (np.sin(TAU * f * k * t) + 0.5 * np.sin(TAU * (f * k + 0.23 * k) * t)) for k, a in ((1, 0.55), (2, 1.0), (3, 0.42), (4, 0.3), (6, 0.12), (8, 0.05)))
    return 0.35 * vel * y * env(t, dur, 1.2, 1.0, 0.9, 2.0)


def _slope(midi, dur, vel, way):
    t = secs(dur + 0.12)
    u = np.clip(t / dur, 0, 1)
    fall = u ** 1.7 if way < 0 else (1 - u) ** 1.7
    cut = 150 + 1900 * (1 - fall) ** 2
    f = hz(midi - 15 * fall)
    y = np.zeros_like(t)
    for c in (-0.07, 0.07):
        ph = TAU * np.cumsum(f * 2 ** (c / 12)) / SR
        for k in range(1, 14):
            y += np.sin(k * ph) / k / (1 + (f * k / cut) ** 3)
    loud = (1 - u) ** 0.8 if way < 0 else u ** 1.6
    return 0.3 * vel * y * loud * np.clip(t / 0.06, 0, 1) * np.clip((dur + 0.12 - t) / 0.12, 0, 1)


def dying(midi, dur, vel, rng):
    """The power going: a chord runs down like a stopped motor."""
    return _slope(midi, dur, vel, -1)


def waking(midi, dur, vel, rng):
    """... and coming back."""
    return _slope(midi, dur, vel, 1)


def gclap(midi, dur, vel, rng):
    """A clap in a big room with the room cut off short."""
    t = secs(0.2)
    y = fx.lowpass(hiss(len(t), 700, 3000, rng), 3200)
    e = 0.8 * np.exp(-t / 0.012) + 0.42 * np.exp(-t / 0.22)
    return 0.5 * vel * y * e * np.clip(t / 0.002, 0, 1) * np.clip((0.155 - t) / 0.02, 0, 1)


VOICES = {f.__name__: f for f in (neon, amber, wire, rubber, blink, mint, zip2, mains, dying, waking, gclap)}


# ------------------------------------------------------------------------------------------ light

# (bar, Hz): how far open the machine's filter is. It opens over whole sections, shuts when the power fails, and sweeps back.
LIGHT = [(0, 380), (3, 520), (6, 1000), (8, 1500), (12, 2900), (16, 1600), (21, 4200), (24, 1500), (28, 2200), (31, 5000), (32, 3800), (33.2, 280),
         (40, 260), (43.6, 5500), (45, 4000), (49, 1900), (52, 3600), (57, 5500), (60, 2600), (62, 900), (64, 380)]


def light(bus, sc, scale=1.0, ring=5.0):
    """A synth's filter over a finished loop: the loop is filtered at fixed steps and read across them as LIGHT moves."""
    n = bus.shape[1]
    at = np.arange(n) * sc.length_bars() / n
    want = np.interp(at, [b for b, _ in LIGHT], np.log2([h * scale for _, h in LIGHT]))
    steps = np.arange(np.log2(180.0), np.log2(9000.0) + 0.5, 0.5)
    where = np.clip((want - steps[0]) / 0.5, 0, len(steps) - 1.001)
    out = np.zeros_like(bus)
    fr = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1.0)
    spec = np.fft.rfft(bus)
    for i, s in enumerate(steps):
        w = np.clip(1 - np.abs(where - i), 0, 1)
        if w.max() > 0:
            f = 2 ** s
            shape = 10 ** (ring / 20 * np.exp(-(np.log2(fr / f) * 2.2) ** 2)) / np.sqrt(1 + (fr / f) ** 4)
            out += w * np.fft.irfft(spec * shape, n)
    return out


FX = {"seq": lambda bus, sc: light(bus, sc), "glow": lambda bus, sc: light(bus, sc, 0.8, 2.0), "mint": lambda bus, sc: light(bus, sc, 2.2, 0.0)}


# ------------------------------------------------------------------------------------- the runners

RUNS = {"lines": 2, "a2": 0, "a3": 0, "b2": 0}          # section: the bar of it they set off in
LAP = (1, 3, 5, 2, 4, 6, 3, 5)


def events(sc, rng):
    """A runner: a chord tone every three sixteenths, so it crosses the beat and comes back to it every three beats."""
    spb, out, bar0 = sc.steps_per_bar, [], 0
    for name in sc.order:
        chords = sc.sections[name]["chords"]
        if name in RUNS:
            for k, step in enumerate(range(RUNS[name] * spb, len(chords) * spb, 3)):
                b, s = divmod(step, spb)
                chord = parse_chord(chords[b][min(s * len(chords[b]) // spb, len(chords[b]) - 1)])
                out.append({"voice": "mint", "start": (bar0 * spb + step) * sc.step_seconds, "dur": 0.1, "midi": [chord_tone(chord, LAP[k % 8], 4)],
                            "vel": 0.75 + 0.25 * (k % 3 == 0), "section": name})
        bar0 += len(chords)
    return out


def master(x, sc, rng):
    """A little more light on the edges of everything, none of it up where it would tire."""
    return fx.lowpass(fx.peak(x, 2800, 3.5, 0.55), 11000)
