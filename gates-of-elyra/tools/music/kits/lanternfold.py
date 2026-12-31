"""Lanternfold's own: a cabaret band of paper and scrap (comb and paper, a leaky reed organ, a saw, a tuba, the comb's teeth), the
crank that drives them (and their tempo), stage noises, and the whirling runs, which are too quick for the score's grid."""

import functools

import numpy as np

import fx
import score
from palette import SR, TAU, curve, env, harmonics, hiss, hz, modes, secs

# ---------------------------------------------------------------------------------- the crank keeps time
# How fast each scene goes against the score's tempo, at its start and its end. The whole loop still lasts as long as the score
# says: what the villain takes, the flight gives back.
PACE = {"overture": (1.0, 1.0), "curtain": (0.98, 1.0), "hero": (1.0, 0.98), "bridge": (0.94, 0.95), "again": (1.0, 0.94), "villain": (0.90, 0.88),
        "closer": (0.88, 1.12), "freeze": (0.72, 0.80), "flight": (1.05, 1.09), "glide": (1.09, 1.09), "home": (1.09, 1.0),
        "bow": (0.94, 0.84), "lights": (0.80, 0.70), "wind": (0.70, 1.0)}
TURN = 2            # bars to one turn of the crank
LEAN = 0.018        # how far the tune runs ahead and falls behind within a turn, in seconds


@functools.lru_cache(maxsize=2)
def _map(order, bars, bar_s):
    pace = np.concatenate([np.linspace(*PACE[s], 24 * b, endpoint=False) for s, b in zip(order, bars)])
    slow = 1 / pace
    at = np.concatenate([[0], np.cumsum(slow)]) / slow.sum()
    total = sum(bars) * bar_s
    x = np.linspace(0, total, len(at))
    return x, at * total + LEAN * np.sin(TAU * x / (TURN * bar_s))


def when(sc, t):
    """Score time to the time it's really played."""
    order = tuple(sc.order)
    x, y = _map(order, tuple(len(sc.sections[s]["chords"]) for s in order), sc.steps_per_bar * sc.step_seconds)
    loops, t = divmod(t, x[-1])
    return float(np.interp(t, x, y) + loops * x[-1])


# ----------------------------------------------------------------------------------------- instruments

def arch(p):
    """Up and down again as p goes from 0 to 1."""
    return np.maximum(np.sin(np.pi * np.clip(p, 0, 1)), 0)


def wheezer(midi, dur, vel, rng, bend=0.0, deep=1.0):
    """A fairground organ that has been out in the rain: two reeds that don't agree, a third an octave down (deep), the pallet's
    thump and the wheeze of the bellows. A reed starts flat and pulls up to its note."""
    f = hz(midi)
    t = secs(dur + 0.2)
    e = env(t, max(dur - 0.02, 0.06), 0.045, 0.15, 0.88, 0.14)
    reed = [1, 0.8, 0.66, 0.52, 0.42, 0.3, 0.24, 0.16, 0.12, 0.08]
    y = np.zeros_like(t)
    for off, a in ((0.0, 0.8), (0.14, 0.62), (-11.97, 0.8 * deep)):
        late = bend - 0.3 if not bend else bend
        y += a * harmonics(curve(midi + off, t, rng, late, 0.03 if not bend else 0.12, drift=0.03) + rng.uniform(0, 6.28), reed, 5000, hz(midi + off))
    y = fx.resonate(y, [(380, 4, 1.3), (950, 4, 1.5), (1900, -3, 1.2), (3400, -9, 0.9)])
    y = 0.8 * y * e + 0.10 * hiss(len(t), 500, 2400, rng) * e
    return 0.3 * vel * (y + 0.9 * np.sin(TAU * 105 * t) * np.exp(-t / 0.025) * np.clip(t / 0.004, 0, 1))


def combpaper(midi, dur, vel, rng, bend=0.0, buzz=0.34):
    """Somebody humming through a comb and a sheet of paper: a warm voice, and the paper rattling on the loud half of each wave."""
    f = hz(midi)
    t = secs(dur + 0.22)
    ph = curve(midi, t, rng, bend or -0.5, 0.05, 0.16, 5.3, 0.25, 0.05)
    voice = harmonics(ph, [1 / k ** 1.5 for k in range(1, 14)], 4500, f)
    voice = fx.resonate(voice, [(330, 5, 1.6), (720, 4, 1.8), (2400, -8, 0.9)])
    voice /= np.max(np.abs(voice)) + 1e-9
    e = env(t, dur, 0.05, 0.25, 0.85, 0.2)
    rattle = harmonics(ph, [1] * 24, 4200, f) * (1 + 0.5 * hiss(len(t), 30, 900, rng)) * e ** 1.5    # paper only buzzes when it's blown at
    rattle = fx.bandpass(rattle, 1100, 2800)
    rattle *= np.sqrt(np.mean((voice * e) ** 2) / (np.mean(rattle ** 2) + 1e-12))
    return 0.7 * vel * (voice * e + buzz * rattle)


def handsaw(midi, dur, vel, rng, bend=0.0):
    """A carpenter's saw, bent over a knee and bowed: almost a pure tone, sliding up into its notes, with a wide slow shake, and it
    rings on when the bow leaves."""
    t = secs(dur + 0.7)
    ph = curve(midi, t, rng, bend or -0.7, 0.05, 0.32, 5.1, 0.12, 0.05)
    y = harmonics(ph, [1, 0.10, 0.05, 0.02], 7000, hz(midi)) + 0.035 * hiss(len(t), 1200, 4500, rng) * np.exp(-t / 0.25)
    return 0.6 * vel * y * env(t, dur, 0.11, 0.4, 0.88, 0.75)


def tuba(midi, dur, vel, rng, bend=0.0, growl=0.0):
    """A small, elderly tuba: a puff, then a round note that opens as it's blown. growl adds the edge he uses when he's the villain."""
    f = hz(midi)
    t = secs(dur + 0.16)
    e = env(t, dur, 0.035, 0.16, 0.74, 0.14)
    ph = curve(midi, t, rng, bend or -0.35, 0.035 if not bend else 0.09, 0.06, 4.8, 0.3, 0.03)
    tone = [0.75, 1, 0.8, 0.5 + 0.2 * growl, 0.28 + 0.25 * growl, 0.16 + 0.22 * growl, 0.08 + 0.18 * growl, 0.04 + 0.12 * growl]
    y = sum(a * np.sin(k * ph) * e ** (0.8 + 0.3 * k) for k, a in enumerate(tone, 1))
    return 0.4 * vel * (fx.resonate(y, [(210, 4, 1.3), (520, 3, 1.5), (2200, -10, 0.8)]) + 0.5 * hiss(len(t), 150, 900, rng) * np.exp(-t / 0.02) * np.clip(t / 0.005, 0, 1))


def teeth(midi, dur, vel, rng, ring=0.11):
    """The comb's teeth, flicked with a thumbnail: a small dry note."""
    f = hz(midi)
    d = ring * (880 / f) ** 0.3
    return 0.7 * vel * modes(f, [(1, 1, d), (2.02, 0.3, d * 0.6), (5.8, 0.16, 0.008)], 6 * d + 0.03, 0.0015)


def crank(midi, dur, vel, rng):
    """One turn of the handle: a wooden tock, a small creak, and a puff from the bellows."""
    t = secs(0.62)
    y = 0.5 * np.pad(modes(310 * rng.uniform(0.96, 1.04), [(1, 1, 0.03), (2.3, 0.5, 0.015)], 0.2), (0, len(t) - int(0.2 * SR)))
    f = 240 + 70 * np.sin(np.pi * t / 0.5)
    grain = np.clip(np.sin(TAU * np.cumsum(20 + 14 * t) / SR), 0, 1) ** 6
    y += 0.12 * np.sin(TAU * np.cumsum(f) / SR) * grain * arch(t / 0.4)
    return vel * (y + 0.3 * hiss(len(t), 350, 1700, rng) * arch((t - 0.1) / 0.5) ** 2)


def ratchet(midi, dur, vel, rng):
    """A tooth of the winding gear."""
    return 0.6 * vel * modes(820 * 2 ** ((midi - 60) / 12) * rng.uniform(0.97, 1.03), [(1, 1, 0.012), (1.9, 0.6, 0.008), (3.4, 0.25, 0.004)], 0.09, 0.0008)


def rustle(midi, dur, vel, rng):
    """Paper moving: a run of small dry crackles."""
    t = secs(max(dur, 0.15))
    grains = np.zeros(len(t))
    k = rng.integers(0, len(t), int(130 * len(t) / SR))
    grains[k] = rng.uniform(0.1, 1, len(k)) ** 3
    d = np.exp(-np.arange(int(0.012 * SR)) / (0.0028 * SR))
    m = 1 << int(np.ceil(np.log2(len(t) + len(d))))
    grains = np.fft.irfft(np.fft.rfft(grains, m) * np.fft.rfft(d, m), m)[:len(t)]
    y = hiss(len(t), 900, 4200, rng) * (grains + 0.05) * arch(t / t[-1]) ** 0.7
    return 0.8 * vel * y


def flap(midi, dur, vel, rng):
    """A paper bird's wings: a handful of soft beats, quick and then slower."""
    t = secs(0.75)
    y, at = np.zeros_like(t), 0.0
    for i in range(6):
        u = t - at
        y += (u >= 0) * np.exp(-np.maximum(u, 0) / 0.022) * np.clip(u / 0.006, 0, 1) * (1 - 0.13 * i)
        at += 0.07 + 0.012 * i
    return 0.6 * vel * y * hiss(len(t), 500, 2600, rng)


def drape(midi, dur, vel, rng):
    """The curtain drawn aside: one long soft swish, rings and all."""
    t = secs(dur)
    p = t / t[-1]
    y = hiss(len(t), 350, 1300, rng) * (1 - p) + hiss(len(t), 900, 3200, rng) * p
    return 0.7 * vel * y * arch(p ** 0.7) ** 1.5 * (0.75 + 0.25 * np.sin(TAU * 13 * t))


def birdcall(midi, dur, vel, rng):
    """The stagehand's bird whistle: two or three little upward chirps on one breath."""
    t = secs(0.5)
    y = np.zeros_like(t)
    for i in range(int(rng.integers(2, 4))):
        u = np.clip((t - 0.13 * i) / 0.085, 0, 1)
        y += np.sin(TAU * np.cumsum(hz(midi + 5 * u + i)) / SR) * arch(u) ** 1.5 * (1 - 0.2 * i)
    return 0.5 * vel * y


VOICES = {f.__name__: f for f in (wheezer, combpaper, handsaw, tuba, teeth, crank, ratchet, rustle, flap, drape, birdcall)}


# ------------------------------------------------------------------------------------ what the grid can't say

def events(sc, rng):
    beat = sc.steps * sc.step_seconds
    first, bar = {}, 0
    for s in sc.order:
        first.setdefault(s, bar)
        bar += len(sc.sections[s]["chords"])
    out = []

    def add(voice, sec, b, at, midi, beats=0.25, vel=1.0):
        """b: the section's bar, from 1; at: the beat in it, from 1."""
        t = ((first[sec] + b - 1) * sc.beats + at - 1) * beat
        a = when(sc, t)
        out.append({"voice": voice, "start": a, "dur": when(sc, t + beats * beat) - a, "midi": [midi], "vel": vel, "accent": True})

    def run(voice, sec, b, at, notes, each=0.25, vel=1.0, swell=0.0):
        notes = notes.split()
        for i, name in enumerate(notes):
            add(voice, sec, b, at + i * each, score.note_to_midi(name), each, vel * (1 + swell * i / len(notes)))

    # The overture's two rushes up to the top of the stage, and the organ picking up its skirts before the flight.
    run("organ", "overture", 1, 2, "A4 D5 E5 F5 G5 A5 Bb5 C#6", vel=0.7, swell=0.4)
    run("organ", "overture", 5, 2, "A4 D5 E5 F5 G5 A5 Bb5 C6", vel=0.7, swell=0.4)
    run("organ", "freeze", 4, 3, "A4 B4 C#5 E5", vel=0.6, swell=0.6)
    run("organ", "bow", 6, 3, "A4 B4 C#5 E5", vel=0.7, swell=0.3)

    # The flight's whirls: round and round in the gaps while the tune hangs in the air.
    for b, notes in ((1, "F#5 D5 A4 D5 F#5 D5 A4 D5 F#5 D5"), (3, "G5 E5 C#5 A4 C#5 E5 G5 E5 C#5 E5"), (5, "B5 F#5 D5 B4 D5 F#5 G5 D5 B4 D5")):
        run("whirl", "flight", b, 2.5, notes)
    for b, notes in ((1, "F#5 D5 A4 D5 F#5 D5 A4 C5 D5 C5"), (3, "B5 G5 D5 B4 D5 G5 Bb5 G5 D5 G5")):
        run("whirl", "home", b, 2.5, notes)
    # The glide: thumbs running along the comb's teeth over the slow tune, up one bar and down the next.
    up, down = "{0} {1} {2} {3} {2} {1} {2} {3} {4} {3} {2} {3}", "{4} {3} {2} {3} {2} {1} {2} {1} {0} {1} {2} {1}"
    glide = ("D5 G5 B5 D6 G6", "E5 A5 C#6 E6 A6", "C#5 F#5 A5 C#6 F#6", "D5 F#5 B5 D6 F#6",
             "D5 G5 B5 D6 G6", "D5 G5 Bb5 D6 E6", "D5 F#5 A5 D6 F#6", "E5 G5 A5 C#6 E6")
    for b, tones in enumerate(glide, 1):
        row = [score.note_to_midi(x) for x in tones.split()]
        names = (up if b % 2 else down).format(*range(5)).split()
        for i, k in enumerate(names):
            add("whirl", "glide", b, 1 + i * 0.25, row[int(k)], 0.25, 1.0 if i % 4 == 0 else 0.75)

    # The handle goes round once every two bars, but not while everyone holds still, nor while it's being wound.
    n = 0
    for s in sc.order:
        for b in range(1, len(sc.sections[s]["chords"]) + 1):
            if n % TURN == 0 and s not in ("freeze", "wind", "lights"):
                add("crank", s, b, 1.0, 60, 0.3, rng.uniform(0.7, 1.0))
            n += 1

    # Stage noises.
    add("drape", "overture", 8, 1.6, 60, 2.6)
    for s, b, at, v in (("curtain", 3, 3, 0.7), ("hero", 8, 2.5, 0.8), ("hero", 16, 2.6, 0.6), ("bridge", 4, 2.5, 0.6), ("closer", 2, 3, 0.8),
                        ("closer", 4, 3, 1.0), ("freeze", 3, 1, 0.45), ("flight", 8, 2.4, 0.8), ("home", 8, 2.2, 0.7)):
        add("rustle", s, b, at, 62, 0.8, v)
    for s, b, at in (("freeze", 4, 2), ("flight", 1, 2.5), ("glide", 1, 1), ("home", 3, 2.5), ("lights", 4, 2)):
        add("flap", s, b, at, 62, 0.4)
    for s, b, at, v in (("hero", 8, 3, 0.7), ("bridge", 8, 2.5, 0.5), ("flight", 8, 2.5, 1.0), ("home", 8, 2.5, 0.9), ("bow", 8, 2.5, 0.7)):
        add("bird", s, b, at, 90, 0.3, v)
    # The house claps, being paper.
    for i in range(16):
        add("rustle", "bow", 7, 2.0 + 0.3 * i + rng.uniform(0, 0.15), 62, 0.45, 0.9 * np.sin(np.pi * (i + 1) / 17) + 0.1)
    # The band's man winds it up again: slow teeth, then quicker.
    at, gap = 1.0, 0.62
    while at < 12.4:
        add("ratchet", "wind", 1, at, 60 + 3 * at / 12, 0.1, 0.55 + 0.45 * at / 12)
        at += gap
        gap = max(0.17, gap * 0.955)
    return out


def _shake(bus, sc):
    """The organ's tremulant: one flapping valve in the wind, so every note shakes together."""
    return fx.tremolo(bus, 5.6, 0.34)


FX = {"organ": _shake, "pah": _shake}


def bed(n, sc, rng):
    """The bellows' leak, breathing with the handle, and nothing at all while the stage holds still."""
    x = fx.noise_loop(n, 300, 1800, rng, slope=-3)
    t = np.arange(0, n, 441) / SR
    total = n / SR
    bars = sum(len(sc.sections[s]["chords"]) for s in sc.order)
    bar_s = sc.steps_per_bar * sc.step_seconds
    marks = np.array([when(sc, b * bar_s) for b in range(bars)] + [total])
    pos = np.interp(t, marks, np.arange(bars + 1))
    lvl = 0.55 + 0.45 * np.sin(TAU * pos / TURN - 1.2)
    b = 0
    for s in sc.order:
        k = len(sc.sections[s]["chords"])
        if s == "freeze":
            lvl *= 1 - np.clip((pos - b + 0.1) / 0.2, 0, 1) * np.clip((b + k - pos) / 0.6, 0, 1)
        b += k
    return x * np.interp(np.arange(n), np.arange(0, n, 441), lvl, period=n)
