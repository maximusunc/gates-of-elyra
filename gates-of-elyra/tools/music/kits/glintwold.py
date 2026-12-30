"""Glintwold: a process you can hear turning.

Time is counted in eighths. Three cells of 3, 5 and 7 eighths go round at once, so they only all land together every 105:
one TURN, 7 bars of 15. The harmony changes exactly there, each time, like a face coming square to the sun. The tune, the
harmony and the order are in the score; the cells (too long to write out, and they slide off the grid) are made here.

  facet     a cut crystal bar: as it rings its overtones come and go one after another, as if a light went round behind it
  rosewood  a marimba with a real stick, wood and tube, softly played
"""
import numpy as np

import fx
from palette import env, hiss, hz, secs, SR, TAU

BAR, TURN = 15, 105
END = 5 * TURN + 6 * BAR      # the last turn is left a bar short: by then there's only the five and the three
_ = None


# ---------------------------------------------------------------------------------------------------- instruments

def facet(midi, dur, vel, rng, ring=1.6, turn=0.34, shine=1.0):
    """turn: seconds between one overtone's glint and the next. shine: how much of them there is."""
    f = hz(midi)
    d = ring * (660.0 / f) ** 0.4
    t = secs(d * 3.2)
    y = np.sin(TAU * f * t) + 0.45 * np.sin(TAU * f * 1.0022 * t + 1.0)
    y *= np.exp(-t / d)
    glint = turn * rng.uniform(0.9, 1.1)
    for k, (r, a) in enumerate([(2.0, 0.16), (3.0, 0.20), (4.02, 0.12)]):       # each has its moment, then the next
        if f * r < 7000:
            y += shine * a * np.sin(TAU * f * r * t) * np.exp(-((t - glint * (k + 0.5)) / (0.55 * glint)) ** 2) * np.exp(-t / d)
    y += 0.10 * shine * np.sin(TAU * f * 2.76 * t) * np.exp(-t / 0.05)            # the touch of the mallet
    a = int(0.004 * SR)
    y[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    y[-2000:] *= np.linspace(1, 0, 2000)
    return 0.6 * vel * y


def rosewood(midi, dur, vel, rng, stick=0.5, ring=1.0):
    f = hz(midi)
    d = ring * 0.42 * (330.0 / f) ** 0.4
    t = secs(d * 5 + 0.05)
    tube = 1 - 0.35 * np.exp(-t / 0.03)                                            # the tube answers just after the bar
    y = tube * np.sin(TAU * f * t) * np.exp(-t / d)
    y += 0.20 * (0.4 + 0.6 * vel) * np.sin(TAU * f * 3.95 * t) * np.exp(-t / (d * 0.22))
    if f * 9.4 < 9000:
        y += 0.07 * stick * np.sin(TAU * f * 9.4 * t) * np.exp(-t / 0.018)
    n = min(len(t), int(0.03 * SR))
    y[:n] += 0.16 * stick * vel * hiss(n, 300, 1800, rng) * np.exp(-t[:n] / 0.006)
    a = int(0.003 * SR)
    y[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    y[-400:] *= np.linspace(1, 0, 400)
    return 0.7 * vel * y


VOICES = {"facet": facet, "rosewood": rosewood}


# ------------------------------------------------------------------------------------------------------ the cells

A2, B2, Cs3, E2, Fs2, Gs2 = 45, 47, 49, 40, 42, 44
E4, Fs4, Gs4, A4, B4, Cs5, Ds5, E5, Fs5, Gs5, A5, B5, Cs6, Ds6, E6 = 64, 66, 68, 69, 71, 73, 75, 76, 78, 80, 81, 83, 85, 87, 88
Cs4 = 61

# The bass of every bar, turn by turn.
ROOTS = [[A2] * 7,
         [Fs2, Fs2, Fs2, Fs2, Cs3, Cs3, Cs3],
         [E2, E2, E2, E2, Cs3, Cs3, A2],
         [B2, B2, A2, A2, Gs2, A2, B2],
         [A2, A2, Fs2, Fs2, Cs3, B2, B2],
         [A2] * 7]

# Five: two hands. Its upper notes make a little line of their own (C# B D#, then B A C#, ...) over the lower ones.
FIVE = [[Cs5, E4, B4, Gs4, Ds5],
        [B4, Cs4, A4, Fs4, Cs5],
        [B4, E4, Gs4, Fs4, Cs5],
        [Cs5, Fs4, B4, E4, E5],
        [Cs5, E4, B4, Gs4, Ds5],
        [Cs5, E4, B4, Gs4, Ds5]]
# Seven, with two breaths in it.
SEVEN = [[E5, _, B4, Gs5, _, Cs5, _],
         [E5, _, Cs5, Gs5, _, A4, _],
         [Gs4, _, E5, B4, _, Cs5, _],
         [Fs5, _, Cs5, A5, _, B4, _],
         [E5, _, B4, Gs5, _, Cs5, _],
         [E5, _, B4, Gs5, _, Cs5, _]]

# Where the bass moves under a turn, a cell gives way to it: (turn, bar) -> the cell for that bar.
FIVE_AT = {(3, 6): [Cs5, Fs4, B4, A4, Ds5],
           (4, 2): [Cs5, E4, B4, Gs4, Fs5], (4, 3): [Cs5, E4, B4, Gs4, Fs5],
           (4, 5): [Cs5, Fs4, B4, A4, Ds5], (4, 6): [Cs5, Fs4, B4, A4, Ds5]}
SEVEN_AT = {(3, 4): [Fs5, _, Cs5, Gs5, _, B4, _],
            (4, 5): [Fs5, _, B4, A5, _, Cs5, _], (4, 6): [Fs5, _, B4, A5, _, Cs5, _]}

ALL5, ALL7 = (0, 1, 2, 3, 4), (0, 2, 3, 5)
# Which notes of a cell are being played in each bar: they're added one at a time, and at the very end taken away again.
ON3 = [[1] * 7, [1] * 7, [0, 0, 0, 1, 1, 1, 1], [0, 0, 1, 1, 1, 1, 1], [1, 1, 1, 1, 0, 0, 1], [0, 0, 0, 0, 1, 1, 1]]
ON5 = [[(0,), (0, 4), (0, 4, 2), (0, 4, 2, 3), ALL5, ALL5, ALL5],
       [ALL5] * 7,
       [(), (), (), (0, 2), (0, 2, 4), (0, 2, 3, 4), ALL5],
       [ALL5] * 7,
       [ALL5, ALL5, ALL5, ALL5, (0, 2, 4), (0, 2, 4), ALL5],
       [(), (), (), (), (0, 2, 3, 4), (0, 2, 4)]]
# The second player: the same cell, on its own...
ON5B = [[(), (), (), (), (), ALL5, ALL5],
        [ALL5] * 7,
        [(), (), (), (), (), (), (0, 2)],
        [(0, 2, 4), ALL5, ALL5, ALL5, ALL5, ALL5, ALL5],
        [ALL5] * 7,
        [()] * 7]
ON7 = [[(), (), (0,), (0, 3), (0, 3, 2), ALL7, ALL7],
       [(), (), (), (0,), (0, 3), ALL7, ALL7],
       [ALL7] * 7,
       [(0, 3), ALL7, ALL7, ALL7, ALL7, ALL7, ALL7],
       [ALL7] * 7,
       [(), (), (), (), (0, 3), (0,), ()]]
# ... and how many eighths ahead it is: (eighth, steps ahead), sliding between. Once round and it's home (5 is 0).
AHEAD = [(0, 0), (TURN + 30, 0), (TURN + 52, 1), (3 * TURN + 30, 1), (3 * TURN + 50, 2), (4 * TURN + 15, 2), (4 * TURN + 30, 3),
         (4 * TURN + 45, 3), (4 * TURN + 60, 4), (4 * TURN + 75, 4), (4 * TURN + 92, 5), (6 * TURN, 5)]


# The whole piece's long wave: rose is hushed, violet grows out of it into the gold.
SWELL = [(0, 0.95), (75, 1.0), (209, 1.0), (210, 0.78), (330, 0.75), (415, 1.1), (END, 1.05)]


def ahead(t):
    return float(np.interp(t, [a for a, b in AHEAD], [b for a, b in AHEAD]))


def wave(t, period, at=0.0, low=0.5):
    """A long swell, one for each player and each a different length."""
    return low + (1 - low) * (0.5 - 0.5 * np.cos(TAU * (t / period + at)))


def cell_note(cells, instead, on, t):
    """(note or None, place in the cell) at eighth t, counted afresh each turn."""
    turn, into = divmod(t, TURN)
    cell = instead.get((turn, into // BAR), cells[turn])
    k = into % len(cell)
    return (cell[k] if k in on[turn][into // BAR] else None), k


# --------------------------------------------------------------------------------------- what else the players do

# The low clarinets breathe: (turn, eighth, how many, where the breath is fullest 0..1, how full).
BREATHS = [(0, 33, 24, 0.55, 0.7), (0, 72, 33, 0.92, 1.0),
           (1, 21, 30, 0.5, 0.6), (1, 63, 42, 0.9, 0.9),
           (2, 0, 24, 0.35, 0.8), (2, 30, 26, 0.5, 0.75), (2, 60, 24, 0.5, 0.75), (2, 88, 17, 0.9, 0.8),
           (3, 0, 28, 0.3, 0.9), (3, 34, 24, 0.5, 0.6), (3, 60, 45, 0.93, 1.1),
           (4, 15, 28, 0.5, 0.6), (4, 66, 39, 0.95, 1.1),
           (5, 22, 8, 0.8, 0.7), (5, 51, 20, 0.15, 0.8)]

# The light landing on a new face: a quick spread chord of crystal.
FLASH = [[A4, E5, Gs5, B5, Ds6], [Fs4, Cs5, E5, A5, E6], [Gs4, B4, E5, Fs5, Cs6], [B4, Fs5, A5, Cs6, E6], [A4, E5, Gs5, B5, E6], []]

# The crystal picks tunes out of what the marimbas and vibraphone happen to make between them: it doubles whichever
# is highest at these eighths. (turn, bar, eighths)
PICKS = [(0, 3, (0, 2, 3, 5, 7, 8, 10, 12, 13)), (0, 5, (0, 2, 3, 5, 7, 8, 10, 12, 13)),
         (1, 0, (5, 7, 8, 10, 12, 13)), (1, 2, (8, 10, 12, 13)), (1, 5, (0, 2, 3, 5, 7, 8, 10, 12, 13)), (1, 6, (0, 2, 3, 5, 7)),
         (3, 0, (5, 7, 8, 10, 12, 13)), (3, 2, (8, 10, 12, 13)), (4, 1, (8, 10, 12, 13)), (4, 3, (8, 10, 12, 13))]

# The stone joins: everybody on the same notes at the same moment. 5, 7 and 3 eighths, end to end, make one bar.
# (eighth, low, first marimba, second marimba, vibraphone)
JOIN = [(0, (A2, 52), (Cs5,), (A4,), (B4,)), (3, (B2, 54), (B4,), (Fs4,), (A4,)),
        (5, (Gs2, 52), (Gs4,), (E4,), (Gs4,)), (12, (Fs2, Cs3), (A4,), (E4,), (Fs4,)),
        (15, (Cs3, 56), (Gs4,), (E4,), (B4,)), (18, (B2, 54), (B4,), (Fs4,), (B4,)), (20, (A2, 52), (Cs5,), (E4,), (B4,)),
        (30, (Fs2, 54), (Cs5,), (A4,), (E5,)), (33, (E2, B2), (B4,), (Gs4,), (E5,)),
        (35, (A2, 52), (Cs5,), (Gs4,), (B4,)), (42, (B2, 54), (A4,), (Fs4,), (B4,)),
        (45, (Fs2, 54), (A4,), (E4,), (Fs4,)), (48, (B2, 54), (B4,), (Fs4,), (A4,)), (50, (A2, 52), (Cs5,), (E4,), (Gs4, B4))]


def events(sc, rng):
    st = sc.step_seconds
    out = []

    def add(voice, t, steps, midi, vel):
        if voice not in ("glint", "flash"):
            vel = vel * np.interp(t, [a for a, b in SWELL], [b for a, b in SWELL])
        out.append({"voice": voice, "start": t * st, "dur": steps * st, "midi": list(midi), "vel": float(vel), "section": sc.order[int(t // TURN) % 6]})

    top = {}                                        # the highest thing sounding at each eighth
    tune = [(round(e["start"] / st), e["dur"] / st, e["midi"][0], e["vel"]) for e in sc.events() if e["voice"] == "tune"]
    sung = {t // BAR for t, *_rest in tune}         # the bars with a tune in them: the vibraphone makes room
    for t, long, m, vel in tune:                    # and the tune has a far, small glint of itself an octave up
        add("glint", t + 0.06, long, [m + 12], vel)

    def cell(voice, cells, instead, on, t, at, vel, long=1):
        m, k = cell_note(cells, instead, on, t)
        if m:
            add(voice, at, long, [m], vel * (1.0 if k == 0 else 0.8))
            e = int(round(at))
            top[e] = max(top.get(e, 0), m)

    for t in range(END):
        turn, into = divmod(t, TURN)
        bar = into // BAR
        root = ROOTS[turn][bar]
        if ON3[turn][bar] and into % 3 != 1:
            low = into % 3 == 0
            add("low", t, 1, [root if low else root + 7], (1.0 if low else 0.66) * wave(t, 70, 0.3))
        cell("one", FIVE, FIVE_AT, ON5, t, t, (wave(t, 52.5, 0.1) if turn < 5 else 0.85))
        cell("vib", SEVEN, SEVEN_AT, ON7, t, t, wave(t, 90, 0.0) * (0.7 if t // BAR in sung else 1.0), 2)

    # the second player: note i of its line falls where t + ahead(t) = i
    for i in range(END + 5):
        t = float(i)
        for _k in range(30):
            t = i - ahead(t)
        if not 0 <= t < END - 0.01:
            continue
        turn = int((t + 0.02) // TURN)
        k = i % 5                                   # (105 is 21 fives, so a turn starts the cell again by itself)
        bar = int((t + 0.02) % TURN) // BAR
        if k in ON5B[turn][bar]:
            come_in = min(1.0, 0.35 + (t - 75) / 30) if t < TURN else 1.0
            add("two", t, 1, [FIVE_AT.get((turn, bar), FIVE[turn])[k]], come_in * wave(t, 70, 0.55) * (1.0 if k == 0 else 0.8))

    for turn, bar, steps in PICKS:
        for s in steps:
            t = turn * TURN + bar * BAR + s
            if t in top:
                add("pick", t, 2, [top[t]], 0.7 + 0.3 * np.sin(np.pi * s / 15))

    for t in range(2 * TURN + BAR, 2 * TURN + 4 * BAR):      # rose has no marimba at first: two crystals hold the five's place
        if t % 5 in (1, 4):
            add("pick", t, 2, [B5 if t % 5 == 1 else Fs5], 0.9 * wave(t, 45, 0.8))

    for turn, at, many, crest, full in BREATHS:
        for j in range(many):
            x = (j + 0.5) / many
            v = np.sin(np.pi / 2 * (x / crest if x < crest else (1 - x) / (1 - crest))) ** 1.4
            root = ROOTS[turn][min(6, (at + j) // BAR)]
            add("reeds", turn * TURN + at + j, 0.8, [root, root + 7], full * (0.12 + 0.88 * v))

    for turn, chord in enumerate(FLASH):
        for j, m in enumerate(chord):
            add("flash", turn * TURN + j * 0.17, 4, [m], 1.0 - 0.1 * j)
        if turn < 5:                                # fives and sevens meet every 35: a small glint each time they do
            for at in (35, 70):
                add("flash", turn * TURN + at, 4, [chord[-2]], 0.5)
                add("flash", turn * TURN + at + 0.5, 4, [chord[-1]], 0.35)

    for at, low, one, two, vib in JOIN:
        t = 5 * TURN + at
        hold = 9 if at in (20, 50) else 3
        v = 1.0 if at % BAR in (0, 5) else 0.85
        add("low", t, 1, low, 1.15 * v)
        add("one", t, 1, one, 0.95 * v)
        add("two", t, 1, two, 0.95 * v)
        add("vib", t, hold, vib, 0.95 * v)
    return out


def master(x, sc, rng):
    return fx.peak(x, 2800, 3.0, 0.5) + 0.9 * fx.highpass(x, 2400, 1)      # clear air over the wood, and the glitter of cut faces
