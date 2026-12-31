"""Drifthallow's own: a flute that plays a whole breath at a time, a low zither whose strings are pressed after they're plucked,
two hardwood blocks answered by the far trees, ice settling, and gusts that only blow while the flute is silent."""

import numpy as np

import fx
from palette import SR, TAU, hiss, hz, modes, secs, string

ICE = (86, 88, 93, 95, 98, 91)          # D6 E6 A6 B6 D7 G6


def _ease(t, at, over):
    """0 before `at`, 1 after at + over, smooth between."""
    u = np.clip((t - at) / over, 0, 1)
    return u * u * (3 - 2 * u)


def _one_breath(notes, rng):
    """Notes slurred on one breath: [(seconds in, length, midi, how hard, bend), ...]. The pitch runs on from one to the next,
    the first leans up from below, and the last swells, begins to waver and thins out until only the air is left."""
    end = notes[-1][0] + notes[-1][1]
    t = secs(end + 0.35)
    pitch = np.full_like(t, notes[0][2])
    loud = np.zeros_like(t)
    waver = np.zeros_like(t)
    air = np.zeros_like(t)
    for i, (at, dur, midi, vel, bend) in enumerate(notes):
        first, last = i == 0, i == len(notes) - 1
        if first:
            lean = bend or -0.9
            pitch += lean * (1 - _ease(t, 0.05, 0.20 if dur > 0.45 else 0.09))
        else:
            slow = 0.42 if bend else 0.07                         # written G5>F#5: it melts from one into the other
            pitch += (midi - notes[i - 1][2]) * _ease(t, at - 0.03, slow)
            if not bend:
                pitch += -0.35 * np.exp(-np.maximum(t - at - 0.04, 0) / 0.07) * _ease(t, at - 0.03, 0.07)
        on = _ease(t, at, 0.09 if first else 0.05) * (1 - _ease(t, at + dur, 0.05))
        if last and dur > 1.0:
            u = np.clip((t - at) / dur, 0, 1)
            shape = 0.74 + 0.30 * _ease(u, 0.04, 0.26) - 0.98 * _ease(u, 0.36, 0.64)
            waver += _ease(t, at + 0.9, 0.8) * (t < at + dur + 0.3)
        else:
            u = np.clip((t - at) / dur, 0, 1)
            shape = 0.92 - (0.35 if last else 0.12) * u
        loud += vel * on * shape
        air += (0.9 if first else 0.18) * vel * np.exp(-np.maximum(t - at, 0) / 0.045) * _ease(t, at - 0.004, 0.012)
    rate = 4.7 - 0.9 * _ease(t, end - 2.0, 2.0)                  # the waver slows as it dies
    w = waver * np.sin(TAU * np.cumsum(rate) / SR)
    loud = np.clip(loud * (1 + 0.16 * w), 0, 1.4)
    f = hz(pitch + 0.17 * w + 0.03 * np.sin(TAU * 0.7 * t + rng.uniform(0, 6)))
    ph = TAU * np.cumsum(f) / SR
    y = np.zeros_like(t)
    for k, a in enumerate((1, 0.44, 0.20, 0.09, 0.05, 0.02), 1):   # blown harder it's brighter; dying, it's nearly pure
        y += a * np.sin(k * ph) * loud ** (0.75 + 0.35 * k)
    y *= 1 + 0.10 * fx.lowpass(rng.standard_normal(len(t)), 40) * 8
    centre = float(hz(np.mean([m[2] for m in notes])))
    breath = hiss(len(t), centre * 0.9, min(centre * 3 + 1000, 4500), rng)
    y += breath * (0.11 * loud ** 0.6 * (loud > 0.002) + 0.20 * air)
    y += 0.25 * hiss(len(t), 150, 700, rng) * air                 # the puff at the mouth of the pipe
    return 0.6 * y * (1 - _ease(t, end + 0.1, 0.25))


def snowflute(midi, dur, vel, rng, bend=0.0):
    """An end-blown bamboo flute, one note to a breath."""
    return _one_breath([(0.0, dur, midi, vel, bend)], rng)


def joined(bus, sc):
    """The flute again, with the notes that touch played on one breath (the grid's own version is thrown away)."""
    rng = np.random.default_rng(sc.seed + 1)
    n = bus.shape[1]
    fit = n / SR / (sc.length_bars() * sc.steps_per_bar * sc.step_seconds)
    breaths = []
    for e in sc.events():
        if e["voice"] != "flute":
            continue
        note = [e["start"] * fit, e["dur"] * fit, e["midi"][0], e["vel"], e["bend"]]
        if breaths and abs(breaths[-1][-1][0] + breaths[-1][-1][1] - note[0]) < 0.02:
            push = float(rng.uniform(-0.05, 0.05))                # nobody counts out here
            note[0] += push
            note[1] -= push
            breaths[-1][-1][1] += push
            breaths[-1].append(note)
        else:
            breaths.append([note])
    out = np.zeros_like(bus)
    pan = sc.voices["flute"].get("pan", 0.0)
    for b in breaths:
        at = b[0][0]
        fx.place(out, _one_breath([(s - at, d, m, v, bd) for s, d, m, v, bd in b], rng), at + rng.uniform(-0.03, 0.03), 1.0, pan)
    return out


def longzither(midi, dur, vel, rng, bend=0.0, bright=0.5, ring=6.0):
    """A long zither, low strings. Written A2>B2, it's plucked on A, and then the string is pressed up to B while it rings."""
    y = string(hz(midi), 6.0, rng, bright, ring, 0.11, 0.12)
    y = fx.resonate(y, [(170, 3, 1.4), (420, 3, 1.6), (1100, 2, 1.4), (3500, -5, 0.8)])
    t = np.arange(len(y)) / SR
    off = np.zeros_like(t)
    if bend:
        off = bend * (1 - _ease(t, 0.34, 0.24)) + 0.13 * _ease(t, 0.75, 0.4) * np.exp(-t / 1.6) * np.sin(TAU * 4.6 * t)
    else:
        off = 0.25 * np.exp(-t / 0.05)                            # plucked hard enough to start a hair sharp
    pos = np.cumsum(2.0 ** (off / 12))
    y = np.interp(pos - pos[0], np.arange(len(y)), y, right=0.0)
    return vel * y * (1 - _ease(t, 4.6, 1.3))


def fleck(midi, dur, vel, rng):
    """The same strings touched halfway along and plucked: small clear harmonics."""
    y = modes(hz(midi), [(1, 1, 0.75), (2.0, 0.22, 0.4), (3.01, 0.10, 0.18), (0.5, 0.10, 0.5)], 3.0, 0.004)
    k = int(0.02 * SR)
    y[:k] += 0.12 * hiss(k, 1200, 4500, rng) * np.exp(-np.arange(k) / (0.003 * SR))
    return vel * y


def clappers(midi, dur, vel, rng):
    """Two bars of hard wood brought together once."""
    f = 1060 * 2 ** ((midi - 60) / 12)
    y = modes(f, [(1, 1, 0.034), (1.49, 0.6, 0.026), (2.63, 0.35, 0.012), (0.52, 0.5, 0.02)], 0.35, 0.0012)
    z = np.zeros_like(y)
    d = int(0.006 * SR)
    z[d:] = 0.5 * y[:-d]
    return vel * (y + z)


def ice(midi, dur, vel, rng):
    """Ice settling: a small knock, a falling chirp through the sheet, then a scatter of glassy grains."""
    t = secs(5.0)
    f = 260 + 2300 * np.exp(-t / 0.10)
    y = 0.16 * np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.16) * _ease(t, 0, 0.012)
    y += 0.35 * np.sin(TAU * 196 * t) * np.exp(-t / 0.09) * _ease(t, 0, 0.004)
    at = 0.10
    for i in range(11):
        m = ICE[int(rng.integers(len(ICE)))] + midi - 86
        g = modes(hz(m), [(1, 1, 0.9), (1.004, 0.5, 0.8), (2.76, 0.10, 0.25)], 3.0, 0.004)
        a = int(at * SR)
        g = g[:len(y) - a]
        y[a:a + len(g)] += 0.34 * rng.uniform(0.4, 1) * 0.92 ** i * g
        at += rng.exponential(0.07 + 0.022 * i)
        if at > 3.0:
            break
    return vel * y * (1 - _ease(t, 4.2, 0.8))


VOICES = {"snowflute": snowflute, "longzither": longzither, "fleck": fleck, "clappers": clappers, "ice": ice}

FX = {"flute": joined,
      "wood": lambda bus, sc: fx.echo(bus, 0.47, 0.0, 0.16, True, 1500)}      # one answer, off the far pines


def bed(n, sc, rng):
    """Wind over snow: each gust is timed to a silence (bar, how long in seconds, how strong), and between them there's nothing."""
    t = np.arange(n) / SR
    bar = n / SR / sc.length_bars()
    low = np.zeros(n)
    high = np.zeros(n)
    for at, long, strong in ((1.75, 3, 0.5), (7.7, 5, 1.0), (13.7, 4, 0.5), (18.6, 5, 0.8), (23.6, 6, 0.7), (27.0, 8, 1.0)):
        d = (t - at * bar + n / SR / 2) % (n / SR) - n / SR / 2    # wraps round the end
        low += strong * np.exp(-(d / (long / 2.4)) ** 2)
        high += strong ** 1.5 * np.exp(-((d - 0.4) / (long / 4)) ** 2)
    return fx.width(low * fx.noise_loop(n, 200, 650, rng, slope=-3) + 0.5 * high * fx.noise_loop(n, 700, 2000, rng, slope=-5), 0.6)
