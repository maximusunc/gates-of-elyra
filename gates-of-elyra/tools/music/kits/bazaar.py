"""The Bazaar's own: an oud and a clarinet that ornament the way market players do, a goblet drum played by hand (its
strokes are written below, one letter a sixteenth), a skin-faced bass lute, people clapping, a seller calling round the
corner, the taqsim (free, so no grid can hold it) and the murmur of the market.

In a score, on the oud and the clarinet: `F#4>G4` slides up into G4, and `A4>G4` (from above) is a flick: G4, A4, G4 quickly.
"""

import numpy as np

import fx
from palette import SR, TAU, env, harmonics, hiss, hz, modes, secs, string


def sweet(midi):
    """In hijaz the second is a little high and the third a little low: the wide step between them isn't as wide as a piano's."""
    return midi + {3: 0.10, 6: -0.10}.get(int(round(midi)) % 12, 0.0) * (abs(midi - round(midi)) < 0.01)


def finger(t, dur, bend, glide, vib, rate, after, rng):
    """The left hand: semitones away from the note, over time."""
    m = np.zeros_like(t)
    if bend < 0:
        m += bend * np.exp(-(t / glide) ** 1.6)
    elif bend > 0:                                   # a flick to the note above
        a, b = 0.045, 0.095
        m += bend / ((1 + np.exp(-(t - a) / 0.003)) * (1 + np.exp((t - b) / 0.003)))
    if dur > after + 0.1:
        m += vib * np.clip((t - after) / 0.3, 0, 1) * np.sin(TAU * rng.uniform(0.94, 1.06) * rate * t)
    return m


# ------------------------------------------------------------------------------------------ the band

def oud(midi, dur, vel, rng, bright=0.52, ring=2.1, bend=0.0):
    """An oud: paired strings, a long plectrum, no frets, and a hand that stops each note when the next one comes."""
    f = hz(sweet(midi))
    long = min(2.4, dur + 0.7)
    y = string(f, long + 0.2, rng, bright * (0.8 + 0.25 * vel), ring, 0.13) + 0.6 * string(f * 0.9982, long + 0.2, rng, bright, ring * 0.9, 0.17)
    t = np.arange(len(y)) / SR
    pos = np.cumsum(2.0 ** (finger(t, dur, bend, 0.075, 0.16, 5.6, 0.22, rng) / 12.0))
    y = np.interp(pos - pos[0], np.arange(len(y)), y, right=0.0)
    y = fx.resonate(y, [(115, 4, 1.5), (240, 5, 1.5), (520, 4, 1.6), (1500, 2, 1.4), (4200, -6, 0.8)])
    k = int(0.02 * SR)
    y[:k] += 0.30 * hiss(k, 500, 2600, rng) * np.exp(-np.arange(k) / (0.0035 * SR))
    y *= np.exp(-np.maximum(t - dur, 0) / (0.05 if dur < 0.4 else 0.16))
    y[-400:] *= np.linspace(1, 0, 400)
    return 0.7 * vel * y


def clarinet(midi, dur, vel, rng, bend=0.0, attack=0.028):
    """A street clarinet: hollow low down, sweeter up high, a waver on the long notes, falling away at the ends."""
    f = hz(sweet(midi))
    t = secs(dur + 0.12)
    m = finger(t, dur, bend, 0.085, 0.17, 5.3, 0.30, rng)
    if dur > 0.5:
        m -= 0.35 * np.clip((t - dur + 0.05) / 0.12, 0, 1) ** 1.5
    ph = TAU * np.cumsum(f * 2.0 ** (m / 12)) / SR
    up = np.clip((midi - 64) / 14, 0, 1)             # over the break the even harmonics come in and the edge goes
    low = np.array([1, 0.05, 0.62, 0.08, 0.36, 0.07, 0.20, 0.05, 0.10, 0.03, 0.05])
    high = np.array([1, 0.30, 0.22, 0.10, 0.06, 0.03, 0.01, 0, 0, 0, 0])
    y = harmonics(ph, (1 - up) * low + up * high, 6500, f)
    e = env(t, dur, attack, 0.22, 0.82, 0.10)
    y = y * e + hiss(len(t), 700, 4500, rng) * (0.012 * e + 0.05 * np.exp(-t / 0.018) * np.clip(t / 0.003, 0, 1))
    return 0.6 * vel * y


def gut(midi, dur, vel, rng, bend=0.0):
    """A long-necked bass lute with a goatskin face: a thump of the skin, then a short round note."""
    f = hz(midi)
    y = string(f, 1.3, rng, 0.24, 1.0, 0.24, 0.08)
    t = np.arange(len(y)) / SR
    y += 0.55 * np.sin(TAU * f * t) * np.exp(-t / 0.26) * np.clip(t / 0.006, 0, 1)
    y += 0.35 * np.sin(TAU * 2 * f * t) * np.exp(-t / 0.20) * np.clip(t / 0.006, 0, 1)
    k = int(0.09 * SR)
    y[:k] += 0.35 * hiss(k, 160, 900, rng) * np.exp(-np.arange(k) / (0.012 * SR))
    y = fx.resonate(y, [(170, 4, 1.4), (420, 4, 1.4), (2200, -8, 0.7)])
    return 0.8 * vel * y * np.exp(-np.maximum(t - max(dur, 0.12), 0) / 0.05)


def seller(midi, dur, vel, rng, bend=0.0):
    """Somebody calling their wares, a street away."""
    f = hz(midi)
    t = secs(dur + 0.25)
    m = bend * np.exp(-(t / 0.09) ** 1.5) + 0.22 * np.clip((t - 0.25) / 0.3, 0, 1) * np.sin(TAU * 5.4 * t)
    m -= 1.6 * np.clip((t - dur) / 0.25, 0, 1) + 0.5 * np.exp(-t / 0.03)
    y = harmonics(TAU * np.cumsum(f * 2 ** (m / 12)) / SR, [1 / k ** 0.9 for k in range(1, 20)], 4000, f)
    ah, ee = fx.resonate(y, [(720, 11, 2.0), (1250, 8, 2.2), (2600, 2, 1.8)]), fx.resonate(y, [(420, 10, 2.0), (1700, 6, 2.2), (2500, 3, 1.8)])
    mix = 0.5 + 0.5 * np.sin(TAU * t / (2 * max(dur, 0.3)) + rng.uniform(-0.6, 0.6))
    return 0.2 * vel * (ah * mix + ee * (1 - mix)) * env(t, dur, 0.035, 0.2, 0.85, 0.2)


# ------------------------------------------------------------------------------------------ the drum

def doum(midi, dur, vel, rng):
    """The low stroke: the middle of the skin and the air in the clay."""
    t = secs(0.7)
    f = 101 * (1 + 0.20 * np.exp(-t / 0.028)) * rng.uniform(0.99, 1.01)
    p = TAU * np.cumsum(f) / SR
    y = np.sin(p) * np.exp(-t / 0.17) + 0.34 * np.sin(1.59 * p) * np.exp(-t / 0.07) + 0.18 * np.sin(2.3 * p) * np.exp(-t / 0.04)
    return vel * (y + 0.22 * hiss(len(t), 250, 1800, rng) * np.exp(-t / 0.007)) * np.clip(t / 0.0016, 0, 1)


def tek(midi, dur, vel, rng):
    """The high strokes: 60 the right hand on the rim, 57 the left (softer, duller), 48 a slap that stays on the skin."""
    if midi < 50:
        t = secs(0.16)
        return 0.9 * vel * (hiss(len(t), 450, 3000, rng) * np.exp(-t / 0.013) + 0.6 * np.sin(TAU * 330 * t) * np.exp(-t / 0.018))
    left = midi < 59
    f = (690 if left else 760) * rng.uniform(0.985, 1.015)
    long = 0.55 if left else 1.0
    y = modes(f, [(1, 0.55, 0.035 * long), (1.53, 0.9, 0.055 * long), (2.28, 0.6 * long, 0.035 * long), (3.5, 0.25 * long, 0.014)], 0.3, 0.0006)
    t = np.arange(len(y)) / SR
    return 0.7 * vel * (y + 0.25 * hiss(len(y), 1500, 5500, rng) * np.exp(-t / 0.005))


def clap(midi, dur, vel, rng):
    """Four or five people clapping, not quite together."""
    t = secs(0.32)
    y = np.zeros_like(t)
    for _ in range(5):
        at, tone = abs(rng.normal(0.008, 0.009)), rng.uniform(700, 1500)
        on = (t >= at) * np.exp(-np.maximum(t - at, 0) / rng.uniform(0.012, 0.022))
        y += rng.uniform(0.6, 1) * hiss(len(t), tone * 0.75, tone * 2.0, rng) * on
    return 0.4 * vel * y


# One letter a sixteenth: D doum, d a soft one; T tek, t soft; k the left hand's ghost notes; S slap; r two quick strokes; R louder.
BEATS = {
    "m1": "D.Tk.kT.D.k.T.k.",     # maqsum, with what the fingers do between
    "m2": "D.Tk.kTkD.kkT.kk",
    "m3": "D.T.kkT.d.D.S.k.",
    "m4": "D.Tk.kTkdkD.T.tk",
    "f1": "D.Tk.kT.D.rkT.D.",     # small turns at a phrase's end
    "f2": "D.TkTkTkDkrkTkrr",
    "f3": "D.TkrrTkS.TkRrRr",     # the big one
    "w1": "d...k.t...k.t.k.",     # leaning back
    "w2": "d...k.t.k.d.t.k.",
    "w4": "d...k.t.kkd.TkTk",
    "s1": "D.Tk.kD.D.kkT.k.",     # saidi, for the clapping
    "s2": "D.TkkkD.DkkkT.rk",
    "s4": "D..T..T.S.......",     # everybody stops
    "q1": "D.t..kt.D...t.k.",     # soft, on its own
    "q2": "D.tk.kt.D.k.t.kk",
    "in": "........k.tkrrRR",
    "..": "................",
}
PLAN = {
    "intro": "q1 q2 m1 f1",
    "a1": "m1 m2 m1 f1 m1 m2 m4 f2",
    "a2": "m2 m1 m4 f3",
    "b": "w1 w2 w1 w4 w1 w2 w1 f2",
    "c": "s1 s2 s1 s2 s1 s2 s2 s4",
    "taqsim": ".. .. .. .. .. .. .. in",
    "a3": "m1 m2 m3 f1 m2 m4 m4 f2",
    "tag": "m1 m2 q2 q1",
}
STROKE = {"D": ("doum", 60, 1.0), "d": ("doum", 60, 0.6), "T": ("tek", 60, 1.0), "t": ("tek", 60, 0.6), "k": ("tek", 57, 0.34), "S": ("tek", 48, 0.95)}

# The taqsim: seconds in, note, how long, how hard, where it slides from. It opens in rast (a third between major and minor), climbs,
# darkens at the top and comes down in hijaz, back to the band. `~` is a tremolo.
TAQSIM = [
    (0.45, "D3", 0.55, .8), (0.98, "E3", .15, .6), (1.14, "F^3", .16, .65), (1.32, "G3", .52, .85, -1.5), (1.86, "F^3", .13, .6), (2.00, "E3", .13, .55),
    (2.14, "F^3", .95, .8, 1.5), (3.12, "E3", .17, .55), (3.31, "D3", 1.05, .75),
    (4.50, "A3", .40, .85, -2), (4.94, "A3", .11, .55), (5.06, "B3", .11, .65), (5.18, "A3", .11, .55), (5.30, "G3", .12, .6), (5.44, "~A3", 1.05, .75),
    (6.55, "G3", .13, .6), (6.70, "F^3", .14, .6), (6.86, "E3", .15, .55), (7.03, "F^3", .36, .7), (7.43, "D3", 1.3, .75),
    (9.40, "A3", .13, .6), (9.53, "Bb3", .13, .65), (9.66, "C4", .13, .7), (9.80, "D4", .72, .95, -2), (10.56, "D4", .10, .55), (10.67, "Eb4", .10, .65),
    (10.78, "D4", .10, .55), (10.89, "C4", .11, .6), (11.02, "D4", .24, .75), (11.30, "Eb4", .11, .65), (11.41, "F#4", .11, .75), (11.53, "G4", .12, .8), (11.66, "~A4", 1.2, .9),
    (12.92, "Bb4", .11, .9), (13.03, "A4", .11, .7), (13.14, "G4", .12, .7), (13.26, "A4", .11, .8), (13.37, "G4", .11, .65), (13.48, "F#4", .12, .7),
    (13.60, "G4", .11, .78), (13.71, "F#4", .11, .62), (13.83, "Eb4", .12, .68), (13.96, "F#4", .12, .75), (14.09, "Eb4", .13, .62), (14.24, "D4", .56, .85),
    (14.86, "C4", .13, .6), (15.00, "Bb3", .14, .6), (15.15, "A3", .42, .75, 1), (15.62, "Bb3", .12, .6), (15.75, "A3", .12, .55), (15.88, "G3", .13, .58),
    (16.02, "F#3", .40, .75, 1), (16.46, "G3", .13, .55), (16.60, "F#3", .14, .55), (16.76, "Eb3", .17, .6), (16.95, "D3", 1.3, .85),
]
ECHO = [(7.95, "A4", .34, .6, -1), (8.31, "G4", .16, .5), (8.48, "F^4", .46, .6), (8.96, "E4", .18, .5), (9.15, "D4", 1.15, .55)]   # the clarinet agrees


def events(sc, rng):
    from score import note_to_midi

    def pitch(n):
        return note_to_midi(n.replace("^", "") + ("^" if "^" in n else ""))

    out = []
    step, bar = sc.step_seconds, 0
    slow = step / (15 / 104)                         # the taqsim was written down at 104
    for name in sc.order:
        t0 = bar * sc.steps_per_bar * step
        plan = PLAN[name].split()
        for b, key in enumerate(plan):
            for s, c in enumerate(BEATS[key]):
                at = t0 + (b * 16 + s) * step + (0.007 if s % 2 else 0.0)       # the odd sixteenths lie back a little
                swell = 0.55 + 0.45 * (s - 8) / 8 if key == "in" else 1.0
                if c in "rR":
                    for k in range(2):
                        out.append({"voice": "tek", "start": at + k * step / 2, "dur": 0.05, "midi": [(60, 57)[k]], "vel": (0.5 if c == "R" else 0.36) * swell})
                elif c != ".":
                    v, m, vel = STROKE[c]
                    out.append({"voice": v, "start": at, "dur": 0.1, "midi": [m], "vel": vel * swell})
        if name == "taqsim":
            for voice, line in (("oud", TAQSIM), ("clar", ECHO)):
                for t, n, dur, vel, *slide in line:
                    if n[0] != "~":
                        out.append({"voice": voice, "start": t0 + t * slow, "dur": dur, "midi": [pitch(n)], "vel": vel, "bend": slide[0] if slide else 0.0})
                        continue
                    k, at = 0, 0.0
                    while at < dur:                                             # it starts slowly, hurries, and eases off
                        x = at / dur
                        gap = 0.098 - 0.034 * np.sin(np.pi * min(x * 1.3, 1) / 2) + 0.02 * max(0, x - 0.8) * 5
                        out.append({"voice": voice, "start": t0 + (t + at) * slow, "dur": gap + 0.02, "midi": [pitch(n[1:])],
                                    "vel": vel * (0.55 + 0.4 * np.sin(np.pi * x)) * (1 if k % 2 == 0 else 0.8)})
                        at, k = at + gap, k + 1
        assert len(plan) == len(sc.sections[name]["chords"]), name
        bar += len(plan)
    return out


# ------------------------------------------------------------------------------------------ round it all

def bed(n, sc, rng):
    """The market round the corner: a couple of dozen people talking, none of it words."""
    said = []
    for _ in range(140):
        t = secs(rng.uniform(0.11, 0.26))
        f = rng.choice([rng.uniform(95, 150), rng.uniform(170, 260)])
        ph = TAU * np.cumsum(f * (1 + rng.uniform(-0.25, 0.2) * t / t[-1])) / SR
        y = harmonics(ph, [1 / k for k in range(1, 18)], 2500, f)
        y = fx.resonate(y, [(rng.uniform(320, 750), 10, 2), (rng.uniform(900, 1900), 7, 2)])
        said.append(y * np.clip(np.sin(np.pi * t / t[-1]), 0, 1) ** 0.8)
    out = np.zeros((2, n))
    for _ in range(18):
        at, pan, near = rng.uniform(0, 4), rng.uniform(-0.8, 0.8), rng.uniform(0.35, 1)
        mine = rng.choice(len(said), 14)
        while at < n / SR - 1:
            for _ in range(rng.integers(4, 13)):                                # a few words, then listening
                y = said[mine[rng.integers(14)]]
                fx.place(out, y, at, near * rng.uniform(0.4, 1), pan)
                at += len(y) / SR + rng.uniform(0.0, 0.07)
            at += rng.uniform(0.4, 3.5)
    return fx.lowpass(fx.highpass(out, 180), 1300)


VOICES = {"oud": oud, "clarinet": clarinet, "gut": gut, "seller": seller, "doum": doum, "tek": tek, "clap": clap}
FX = {"cry": lambda bus, sc: fx.lowpass(fx.highpass(bus, 350), 1500)}
