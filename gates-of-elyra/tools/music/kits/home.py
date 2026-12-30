"""Home: somebody alone at an old felted upright in the next room, and a fire that has burned low.

The notes are here rather than in the score because of how they're played: the time leans and gives back (LEAN), the left hand
comes a hair before the right, a tenth is too wide for the hand so it's rolled, and the pedal holds each bar's chord."""

import numpy as np

import fx
from palette import SR, TAU, hiss, hz, modes, secs
from score import _bars, parse_chord

# Six eighths a bar. `tune` is what you follow (in [low] it's down in the left hand), `bass` the bottom of the hand and its
# tenths, `inner` the thumbs' own line, and in [low] the answers from above.
PAGE = {
    "find": """
tune  | . . . . G4? - | C5 - - - . . | . . . . G4? - | C5 - D5 - - C5? | A4 - F4 D4? - G4 |
inner | . . . . D4 - | . . A3 - - - | . . . . . . | . . . . . . | . . . C4 - B3 |
bass  | C3+E4 - - - - - | C3 - F3 - - - | C3 - G3 - E4 - | A2 - G3 - C4 - | G2 - F3 - - - |""",
    "theme": """
tune  | C5 - D5 E5! - - | C5 - A4 - - C5? | G4 - - - - - | . . E4? - F4 G4 | C5 - D5 E5 - - | G5 - - - E5 D5 | E5 - C5 - A4 - | D5 - - - . G4 |
inner | . . . G3 A3 B3 | . . . . G3 - | . . D4 - E4 - | . . C4 - - - | . . . . G3 Bb3? | . . C4 - E4 - | . . . . C4 - | . . C4 - B3 - |
bass  | C3+E4 - - - - - | A2+C4 - - - - - | G2+B3 - - - - - | F2+A3 - - - - - | E3+C4 - - - - - | F2+A3 - - - - - | D3+F4 - - - - - | G2 - F3 - - - |""",
    "again": """
tune  | C5 - D5 E5! - - | C5 - A4 - - C5? | G4 - - - - - | . . B4 - A4 G#4 | C5 - D5 E5! - F5? | G5! - - F5 E5 D5 | E5 - C5 - A4 - | . . E5 - D5 B4? | C5 - - - - E5? |
inner | . . . A3 - C4 | . . . . C4 D4 | . . C4 D4 E4 - | . . . D4 - - | . . . G3 - - | . . D4 - G4 - | . . C4 - D4 - | . . B3 - - - | . . . . D4 E4 |
bass  | F2 - C3 - - - | F#2+A3 - - - - - | G2 - E3 - - - | G#2 - E3 - - - | A2+C4 - - - - - | G2+B3 - - - - - | F2+A3 - - - - - | G2 - F3 - - - | C3 - G3 - - - |""",
    "middle": """
tune  | F5 - - E5 D5 - | A4 - B4 D5 - - | E5 - - D5 C5 - | D5 - - E5 F5 - | A5! - - - G5 F#5 | G5 - - E5 C5 - | D5 - - - C5? - | G4? - - - - - |
inner | A4 - - G4 F4 - | . . . . F4 - | G4 - - F4 E4 - | F4 - - G4 A4 - | C5 - - - B4 C5 | . . . . G4 - | . . C4 - Ab4 - | . . . . . . |
bass  | D3 - A3 - - - | B2 - G3 - D4 - | C3 - G3 - - - | F2 - C3 - A3 - | F#2 - D3 - A3 - | G2 - E3 - C4 - | Ab2 - F3 - - - | G2? - E3? - - - |""",
    "alone": """
tune  | C5 - - - D5 - | E5! - - - - - | C5 - A4 - - C5? | G4 - - - - . |""",
    "low": """
tune  | C4 - D4 E4! - - | C4 - A3 - - C4? | G3 - - - - - | . . C4? - - G3 | C4 - D4 E4 - - | G4! - - - E4 D4 | C4? - - B4 C5 D5 |
inner | . . . . G5 E5 | . . . . . . | . . B4 D5 G5 - | A5? - - G5 E5 - | . . . . G5 - | . . . A4 C5 - | . . . . . . |
bass  | C2+G2? - - - - - | A2 - - - E3 - | E2+B2 - - - - - | F2 - - A3 - - | E3 - - G3 - - | F2 - C3 - A3 - | G2 - F3 - - - |""",
    "rest": """
tune  | E5 - - - C5 - | A4 - - C5 - - | D5 - - C5? Ab4 - | G4 - - - - - | . . . . . . |
inner | . . E4 - G4 - | . . . . E4 - | . . . . . . | . . . G4? E5? C6? | . . . D4? C4? - |
bass  | A2+C4 - - - - - | F2+A3 - - - - - | F2 - C3 - - - | C3 - G3 - - - | G2? - F3? - - - |""",
}

# How long each bar takes against a strict one (they're scaled afterwards so the whole still lasts what it should), and how
# much louder or softer it is than its section, in dB.
LEAN = {
    "find":   ([1.10, 1.14, 1.08, 1.05, 1.24], [0, 0, 0, 1, 0]),
    "theme":  ([1.00, 0.97, 1.02, 1.04, 0.95, 0.96, 1.00, 1.14], [0, 0, -1, -1, 1, 2, 0, -2]),
    "again":  ([0.95, 0.95, 0.99, 1.04, 0.93, 0.93, 0.98, 1.08, 1.12], [0, 0, -1, 0, 1, 2, 1, 0, -2]),
    "middle": ([0.92, 0.91, 0.90, 0.90, 0.99, 0.98, 1.10, 1.26], [0, 0, 0, 1, 2, 1, -1, -2]),
    "alone":  ([1.12, 1.10, 1.06, 1.32], [0, 1, 0, -1]),
    "low":    ([1.02, 0.97, 1.00, 1.03, 0.95, 0.97, 1.08], [-1, 0, 0, 0, 1, 2, 0]),
    "rest":   ([1.00, 1.03, 1.12, 1.16, 1.34], [1, 0, 0, 0, 0]),
}


def clock(sc):
    """The time in seconds of any step (it may be a fraction), with the leaning in it."""
    slow = np.repeat(np.concatenate([LEAN[s][0] for s in sc.order]), sc.steps_per_bar)
    slow = np.mean([np.roll(slow, k) for k in range(-3, 4)], axis=0)        # no sudden gears
    slow *= np.tile([1.03, 1.0, 0.98, 0.98, 1.0, 1.01], len(slow) // 6)     # each bar settles on its first beat
    at = np.concatenate([[0], np.cumsum(slow)])
    at *= len(slow) * sc.step_seconds / at[-1]
    return lambda step: np.interp(step, np.arange(len(at)), at)


def events(sc, rng):
    for name, text in PAGE.items():
        for line in text.strip().splitlines():
            part, _, rest = line.strip().partition(" ")
            sc.sections[name][part] = _bars(rest)
    when = clock(sc)
    chords = [parse_chord(b[0]) for s in sc.order for b in sc.sections[s]["chords"]]
    names = [s for s in sc.order for _ in sc.sections[s]["chords"]]
    loud = np.concatenate([LEAN[s][1] for s in sc.order])
    out = []
    for part in ("tune", "inner", "bass"):
        mine = [e for e in sc.events() if e["voice"] == part]
        for e, after in zip(mine, mine[1:] + [None]):
            a = round(e["start"] / sc.step_seconds)
            b = round((e["start"] + e["dur"]) / sc.step_seconds)
            bar = a // 6
            nxt = round(after["start"] / sc.step_seconds) if after else 10 ** 6
            vel = 0.68 * e["vel"] * 10 ** (loud[bar] / 20) * (1.0 if a % 6 == 0 else 0.93 if a % 2 == 0 else 0.86)
            roll = 0.0
            for m in e["midi"]:
                # The pedal: a note of the chord rings on to the end of the bar, unless the line steps on from it.
                root, tones, low = chords[bar]
                close = after and nxt < (bar + 1) * 6 and any(0 < abs(m - x) < 3 for x in after["midi"])
                end = max(b, nxt) if close and nxt - b < 2 else b
                if names[bar] != "alone" and not close and (m % 12 == low or (m - root) % 12 in [i % 12 for i in tones]):
                    end = max(b, (bar + 1) * 6)
                start = float(when(a)) + roll
                if part != "bass":                       # the right hand a little after the left, more so when it means it
                    start += 0.014 + (0.022 if e["vel"] > 1.1 else 0.0) + (0.012 if part == "inner" else 0.0)
                touch = vel * (1 + 0.008 * (m - 69)) if part == "tune" else vel
                out.append({"voice": part, "start": start, "dur": float(when(end)) - start + 0.05, "midi": [m], "vel": touch ** 0.85, "section": e["section"]})
                roll += rng.uniform(0.055, 0.085) + 0.03 * (e["section"] == "find")
    return out


# ------------------------------------------------------------------------------------------- the piano

KEYS = np.random.default_rng(1911)
SOUR = KEYS.uniform(-3.0, 3.0, 128)                # cents: how far each key has drifted since the tuner last came
WORN = KEYS.uniform(0.9, 1.08, 128)                # and how its felt has worn
_bumps = [(KEYS.uniform(np.log2(90), np.log2(3000)), KEYS.uniform(-4, 4), KEYS.uniform(0.12, 0.3)) for _ in range(22)]


def board(f):
    """The soundboard: a small old one. Little under 70 Hz, and a lumpy answer above."""
    lf = np.log2(f)
    db = sum(g * np.exp(-((lf - c) / w) ** 2) for c, g, w in _bumps) + 2.5 * np.exp(-((lf - np.log2(230)) / 0.8) ** 2)
    return 10 ** (db / 20) * f ** 2 / (f ** 2 + 75 ** 2)


def felt(midi, dur, vel, rng):
    """An old upright with felt over its hammers, heard close: the key's knock, a round note that's darker the softer it's
    played, two strings a hair apart, and the damper coming down."""
    k0 = int(round(midi))
    f = hz(midi + (SOUR[k0] + 0.06 * (midi - 60)) / 100)
    stiff = 0.00028 * 2 ** ((midi - 60) / 11.0)
    life = 1.3 * 2 ** (-(midi - 60) / 27.0)
    top = (620 + 1500 * min(vel, 1.2)) * WORN[k0]
    ring = min(dur + 0.9, life * 16, 9.0)
    t = secs(ring)
    y = np.zeros_like(t)
    power = 0.0
    for k in range(1, 26):
        fk = f * k * np.sqrt(1 + stiff * k * k)
        a = abs(np.sin(np.pi * k / 7.7)) / k ** 0.75 * np.exp(-(fk - f) / top) * board(fk)
        if fk > 6500 or (k > 4 and a < 0.002):
            break
        d = life / (1 + fk / 2200.0)
        m = min(len(t), int(d * 30 * SR))
        u = t[:m]
        fall = 0.76 * np.exp(-u / d) + 0.24 * np.exp(-u / (4.2 * d))
        for c, g in ((-0.00022, 0.55), (0.00026, 0.45)):
            y[:m] += a * g * np.sin(TAU * fk * (1 + c) * u + rng.uniform(-0.6, 0.6)) * fall
        power += a * a
    y /= np.sqrt(power) + 1e-9
    n = int((0.010 - 0.005 * min(vel, 1.0)) * SR)          # felt gives: a softer touch takes longer to speak
    y[:n] *= np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    low = 0.11 + 0.10 * max(0.0, (60 - midi) / 24)
    y *= np.exp(-np.maximum(t - dur, 0) / low)
    late = int(0.007 * SR)                                 # the key gets to the bottom just before you hear the string
    out = np.zeros(len(y) + late)
    out[late:] = y
    knock = modes(1.0, [(88, 0.5, 0.035), (143, 0.6, 0.03), (236, 0.45, 0.02), (405, 0.25, 0.012)], 0.2, 0.002) * rng.uniform(0.7, 1.2)
    out[:len(knock)] += 0.16 * knock[:len(out)]
    k = int(0.05 * SR)
    out[:k] += 0.075 * hiss(k, 250, 1900, rng) * np.exp(-np.arange(k) / (0.010 * SR))
    j, k = int(dur * SR) + late, int(0.09 * SR)            # the damper: a breath of felt on wire
    if j + k < len(out):
        out[j:j + k] += 0.012 * hiss(k, 200, 1500, rng) * np.hanning(k)
    return (vel * out).astype(np.float32)


VOICES = {"felt": felt}


def pedal(bus, sc):
    """The foot: a soft wooden bump as the pedal changes, and every string in the case humming very faintly with the ones played."""
    rng = np.random.default_rng(8)
    when = clock(sc)
    bump = modes(1.0, [(62, 0.6, 0.05), (97, 1.0, 0.04), (171, 0.4, 0.025)], 0.3, 0.012)
    names = [s for s in sc.order for _ in sc.sections[s]["chords"]]
    loud = 0.035 * np.max(np.abs(bus))
    bus = bus + 0.10 * fx.reverb(bus, fx.room_ir(rt=2.6, pre=0.0, tone=1700, early=0.0, seed=4))
    for i, s in enumerate(names):
        if s != "alone":
            fx.place(bus, bump, float(when(i * 6)) + 0.07, loud * rng.uniform(0.4, 1.0), -0.05)
    return bus


FX = {"bass": pedal}


def bed(n, sc, rng):
    """The fire, burned low: a soft draw of air, and now and then a tick or a small pop."""
    out = 0.25 * fx.noise_loop(n, 90, 420, rng, slope=-4) * fx.swell(n, 9, rng, low=0.5)
    secs_long = n / SR
    for _ in range(int(secs_long * 2.2)):
        size = min(rng.pareto(1.7) * 0.5, 3.2)
        f = rng.uniform(900, 3200)
        k = int(0.03 * SR)
        pop = hiss(k, f * 0.6, f * 1.5, rng) * np.exp(-np.arange(k) / (rng.uniform(0.0015, 0.006) * SR))
        fx.place(out, pop, rng.uniform(0, secs_long), 1.3 * size, rng.uniform(-0.1, 0.5))
    return out
