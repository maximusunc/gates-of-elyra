"""Glyphfall's own: a typewriter (every letter its own key, the space bar, the margin bell, the carriage going back), a
piano with felt and paper on its strings, a snare made of paper, somebody humming, and a desk lamp in a quiet room.

The rhythm is text. The rule: one character is one sixteenth (at 84 that is a good typist's real speed). A letter is its
own key, and always the same one, so "the" always sounds like "the"; a space is the space bar; a comma or a full stop is a
key and a breath. TYPED says what is typed where.
"""

import numpy as np

import fx
from palette import TAU, curve, damp, env, harmonics, hiss, hz, modes, secs

SR = 44100
ROWS = ("qwertyuiop", "asdfghjkl;", "zxcvbnm,.&")
LETTERS = "".join(ROWS)
FIRST_KEY = 88      # a key's "note" only says which letter it is
FINGERS = (0.72, 0.8, 1.0, 1.0, 0.95, 0.95, 1.0, 1.0, 0.8, 0.72)    # little fingers are weak ones

# The paths' own sentences (tools/gen_glyphfall_world.py), and the words typed at the end of each line.
WROTE = "i wrote it down so that it would keep."
KEPT = "if you are reading this then it kept."
VALLEY = "there is a valley and a path goes through it."
GOES_ON = "and the path goes on, and"
# (section, bar, step, how hard, text)
TYPED = [
    ("a1", 0, 0, 0.8, "there is a valley"),
    ("a1", 2, 1, 0.8, "and a path goes"),
    ("a1", 4, 4, 0.75, "the water is"),
    ("a1", 7, 8, 0.8, "and"),
    ("a2", 1, 0, 0.45, "through it."),
    ("a2", 5, 12, 0.6, "you "),
    ("a2", 6, 0, 0.65, "the trees were here first"),
    ("b1", 0, 0, 0.6, WROTE),
    ("b1", 2, 8, 0.6, KEPT),
    ("b1", 5, 0, 0.6, GOES_ON),
    ("b2", 0, 0, 0.6, "nothing here needs doing."),
    ("b2", 2, 0, 0.6, "you are welcome to stay."),
    ("b2", 4, 8, 0.6, VALLEY),
    ("c", 2, 15, 0.6, "it is"),
    ("c", 4, 0, 0.7, "i wrote it"),
    ("b3", 0, 0, 0.55, KEPT),
    ("b3", 2, 8, 0.55, "it kept."),
    ("d", 1, 0, 0.75, "the path goes on"),
    ("d", 3, 8, 1.0, "&"),                                # one key where "and" has three
]
# Crossed out: the carriage is backed up over the word, then x, x, x.
STRUCK = [("a2", 4, 2, 5)]
RINGS = [("a1", 7, 4), ("a2", 7, 4), ("b1", 6, 4), ("b2", 6, 12), ("c", 4, 4), ("b3", 3, 4), ("d", 4, 4)]
RETURNS = [("a1", 7, 12), ("a2", 7, 11), ("b1", 7, 11), ("c", 4, 11), ("d", 4, 11)]       # (runs to the next bar line)


def _put(y, sig, at):
    i = int(at * SR)
    m = min(len(sig), len(y) - i)
    if m > 0:
        y[i:i + m] += sig[:m]


def key(midi, dur, vel, rng):
    """A typewriter key: the lever goes down, the type hits the paper on its roller, the key comes back up."""
    i = min(max(int(round(midi)) - FIRST_KEY, 0), len(LETTERS) - 1)
    own = np.random.default_rng(700 + i)                  # what this one key is like, always
    r = (1.10, 1.0, 0.90)[i // 10] * own.uniform(0.92, 1.09)
    y = np.zeros(int(0.2 * SR))
    _put(y, 0.45 * modes(230 * r, [(1, 1, 0.014), (2.4, 0.4, 0.007)], 0.1, 0.0015), 0)
    hit = modes(560 * r, [(1, 0.8, 0.012), (1.83 * own.uniform(0.95, 1.06), 0.6, 0.008), (3.6, own.uniform(0.4, 0.8), 0.006)], 0.12, 0.0008)
    hit += 0.5 * modes(265, [(1, 1, 0.022)], 0.12, 0.002)
    k = int(0.03 * SR)
    hit[:k] += own.uniform(1.5, 2.1) * hiss(k, 1300, 5200, rng) * np.exp(-np.arange(k) / (0.0048 * SR))
    _put(y, hit * (0.6 + 0.4 * vel), 0.013 + rng.uniform(0, 0.003))
    _put(y, 0.10 * modes(900 * r, [(1, 1, 0.006), (2.2, 0.6, 0.004)], 0.05, 0.001), 0.082 + rng.uniform(0, 0.012))
    return 0.4 * vel * y


def spacebar(midi, dur, vel, rng):
    """The space bar: a long piece of wood on two springs, struck with a thumb."""
    y = np.zeros(int(0.3 * SR))
    for at, a in ((0, 1.0), (0.019, 0.7), (0.105, 0.14)):
        _put(y, a * modes(168, [(1, 1, 0.034), (1.62, 0.6, 0.022), (3.9, 0.35, 0.010), (6.8, 0.12, 0.005)], 0.2, 0.0018), at + rng.uniform(0, 0.002))
    k = int(0.05 * SR)
    y[:k] += 0.6 * hiss(k, 500, 2600, rng) * np.exp(-np.arange(k) / (0.007 * SR))
    return 0.7 * vel * y


def margin(midi, dur, vel, rng):
    """The bell near the end of the line: one small steel cup, one tap."""
    y = modes(hz(midi), [(1, 1, 0.55), (1.004, 0.45, 0.5), (2.32, 0.22, 0.16), (3.9, 0.07, 0.05)], 2.4, 0.0015)
    return 0.6 * vel * y


def carriage(midi, dur, vel, rng):
    """The carriage goes back: the lever takes up a line (three clicks), it runs home over its teeth, and stops. The stop
    lands where the note ends."""
    y = np.zeros(int((dur + 0.35) * SR))
    for j in range(3):
        _put(y, (0.35 + 0.1 * j) * modes(1050 + 90 * j, [(1, 1, 0.006), (2.3, 0.5, 0.004), (0.31, 0.7, 0.014)], 0.08, 0.001), 0.048 * j)
    a, b = 0.21, dur - 0.012
    n = int((b - a) * SR)
    x = np.arange(n) / n
    teeth = 0.5 + 0.5 * np.cos(TAU * np.cumsum(46 + 62 * np.sin(np.pi * x ** 0.8)) / SR)
    zip_ = hiss(n, 700, 3200, rng) * teeth ** 5 * (0.15 + 0.85 * x) * np.clip((1 - x) * 30, 0, 1) * np.clip(x * 12, 0, 1)
    _put(y, 1.5 * zip_ + 0.2 * hiss(n, 250, 1500, rng) * x, a)
    _put(y, 0.75 * modes(150, [(1, 1, 0.04), (1.7, 0.7, 0.03), (4.1, 0.5, 0.014), (7.3, 0.25, 0.008)], 0.3, 0.0015), dur - 0.004)
    return 0.6 * vel * y


def backspace(midi, dur, vel, rng):
    """One tooth back."""
    y = modes(720 + rng.uniform(-25, 25), [(1, 1, 0.008), (2.6, 0.4, 0.004), (0.3, 0.8, 0.02)], 0.12, 0.001)
    return 0.5 * vel * y


PAPERED = {54: 0.6, 57: 0.5, 62: 0.8, 66: 0.9, 73: 1.0, 76: 0.6}        # these strings have a slip of paper on them
RUBBERED = {52: 0.5, 59: 0.4, 64: 0.35, 69: 0.45, 78: 0.4}                # and these an eraser pushed in between


def inkpiano(midi, dur, vel, rng, mute=0.7, paper=1.0):
    """A piano late at night, a strip of felt laid along its strings (mute 0: that one string is bare and rings), and a few
    of them prepared: paper that buzzes as they start, an eraser that makes them knock like wood."""
    f = hz(midi)
    m = int(round(midi))
    life = (0.68 + 2.3 * (1 - mute) ** 1.5) * 2 ** (-(midi - 64) / 26.0)
    t = secs(min(max(dur, 0.15) + 1.2, life * 7))
    y = np.zeros_like(t)
    b = 0.00014 * 2 ** ((midi - 48) / 12.0)
    for k in range(1, 16):
        fk = f * k * np.sqrt(1 + b * k * k)
        if fk > 7000:
            break
        a = (0.12 + np.abs(np.sin(np.pi * k / 6.7))) / k ** (1.0 + 0.6 * mute) * np.exp(-fk / (1500 + 1600 * vel + 1200 * (1 - mute)))
        d = life / (1 + 0.55 * mute * (k - 1))
        for c in (-0.0003, 0.0003):
            y += 0.5 * a * np.sin(TAU * fk * (1 + c) * t + rng.uniform(0, 1.2)) * (0.55 * np.exp(-t / (d * 0.3)) + 0.45 * np.exp(-t / d))
    top = np.max(np.abs(y)) + 1e-9
    if m in PAPERED and paper:
        # it buzzes once a swing, for as long as the string swings wide enough to reach it
        reach = np.maximum(np.sin(TAU * f * t), 0) ** 5 * np.maximum(np.exp(-t / (life * 0.55)) - 0.12, 0)
        buzz = fx.bandpass(reach * rng.standard_normal(len(t)), 1100, 4200)
        y += 0.10 * paper * PAPERED[m] * top * buzz / (np.std(buzz[:int(0.15 * SR)]) + 1e-9)
    if m in RUBBERED and paper:
        y[:int(0.25 * SR)] += RUBBERED[m] * 0.6 * top * modes(f * 2.71, [(1, 1, 0.03), (1.9, 0.4, 0.012)], 0.25, 0.001)[:len(y)]
    a = int((0.002 + 0.004 * mute) * SR)
    y[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    k = int(0.06 * SR)                                      # the hammer, and the old wood round it
    y[:k] += (0.10 + 0.10 * mute) * top * hiss(k, 90, 700, rng) * np.exp(-np.arange(k) / (0.012 * SR))
    return 0.8 * vel * damp(y, max(dur, 0.1), 0.13)


def paper(midi, dur, vel, rng):
    """The backbeat: a knuckle on the desk with a sheet of paper under it."""
    t = secs(0.3)
    y = 0.8 * modes(205, [(1, 1, 0.032), (1.55, 0.5, 0.02), (3.2, 0.25, 0.01)], 0.3, 0.0015)
    crumple = np.interp(t, np.arange(0, 0.32, 0.0035), rng.uniform(0.1, 1, 92)[:len(np.arange(0, 0.32, 0.0035))])
    y[:len(t)] += 1.7 * hiss(len(t), 900, 4800, rng) * crumple * np.exp(-t / 0.045)
    return 0.7 * vel * y


def hum(midi, dur, vel, rng, bend=0.0):
    """The writer, humming along without noticing: one voice, mouth shut."""
    t = secs(dur + 0.35)
    ph = curve(midi, t, rng, bend, 0.07, 0.13, 4.7, 0.35, 0.07)
    y = harmonics(ph, [1, 0.5, 0.22, 0.10, 0.06, 0.03], 2500, hz(midi))
    y = fx.resonate(y, [(260, 5, 1.4), (900, -5, 1.0), (1900, -10, 0.9)]) + 0.02 * hiss(len(t), 300, 1600, rng)
    return 0.5 * vel * y * env(t, dur, 0.09, 0.3, 0.85, 0.3)


VOICES = {"key": key, "spacebar": spacebar, "margin": margin, "carriage": carriage, "backspace": backspace,
          "inkpiano": inkpiano, "paper": paper, "hum": hum}


def _bars(sc):
    at, out = 0, {}
    for name in sc.order:
        out[name] = at
        at += len(sc.sections[name]["chords"])
    return out


def events(sc, rng):
    first = _bars(sc)
    st = sc.step_seconds

    def when(section, bar, step):                           # the same swing as the score's own notes
        s = (first[section] + bar) * sc.steps_per_bar + step
        return ((s // 2) * 2 + (s % 2) * 2 * sc.swing) * st

    out = []

    def add(voice, start, vel, midi=60, dur=0.01):
        out.append({"voice": voice, "start": start, "dur": dur, "midi": [midi], "vel": vel})

    for section, bar, step, hard, text in TYPED:
        word = True
        for i, c in enumerate(text):
            at = when(section, bar, step + i)
            if c == " ":
                add("space", at + rng.normal(0, 0.005), hard * rng.uniform(0.85, 1.0))
                word = True
                continue
            k = LETTERS.index(c)
            late = 0.012 if i and text[i - 1] == c else 0.0  # the same finger twice takes a moment longer
            touch = FINGERS[k % 10] * (1.15 if word else 0.85) * rng.uniform(0.85, 1.0)
            add("keys", at + late + rng.normal(0, 0.008), hard * touch, FIRST_KEY + k)
            word = False
    for section, bar, step, count in STRUCK:
        for i in range(count):
            add("back", when(section, bar, step + i), 0.8 + 0.05 * i)
            add("keys", when(section, bar, step + count + 1 + i) + rng.normal(0, 0.006), 0.6 + 0.04 * i, FIRST_KEY + LETTERS.index("x"))
    for section, bar, step in RINGS:
        add("bell", when(section, bar, step), 1.0, 90, 1.0)
    for section, bar, step in RETURNS:
        a = when(section, bar, step)
        add("return", a, 1.0, 64, when(section, bar + 1, 0) - a)
    return out


def bed(n, sc, rng):
    """The room: a tape running, the lamp's transformer (tuned to B, so it's never in the way), and night air that you only
    notice when the typing stops."""
    t = np.arange(n) / SR
    out = 0.5 * fx.noise_loop(n, 300, 5000, rng, slope=-4)
    lamp = sum(a * np.sin(TAU * fx.cycles(hz(47) * k, n) * t) for k, a in ((1, 1.0), (2, 0.5), (3, 0.15), (4, 0.12)))
    out = out + 0.22 * lamp
    first, bar = _bars(sc), sc.steps_per_bar * sc.step_seconds
    air = np.zeros(n)
    for name in ("c", "d"):
        a, b = first[name] * bar, (first[name] + len(sc.sections[name]["chords"])) * bar
        air += np.clip((t - a) / 3.0, 0, 1) * np.clip((b - t) / 4.0, 0, 1)
    return out + 0.9 * air * fx.noise_loop(n, 180, 900, rng, slope=-3) * fx.swell(n, 23, rng, 0.35)
