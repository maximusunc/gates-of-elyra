"""The wider palette of instruments (numpy only), beside the soft ones in synth.py.

synth.py's instruments are all rounded, decaying sines, which is a good part of why the first two dozen tracks sounded
alike. These are built other ways, so they really are different things: plucked strings that are simulated (a loop of noise
going round, losing its brightness), bowed and blown notes with a body and a player's breath, voices with vowels, struck
metal and wood, electronic voices, and a drum kit.

Every function is `name(midi, dur, vel, rng, **options)` and returns one mono note. An option on a score's `voice` line
with the same name is passed in (`voice gtr kind=nylon bright=0.7`). `bend` (semitones) is where the pitch starts before it
slides to the note; a score writes it `G4>A4`. midi may be fractional.

To give a world an instrument of its own, write it in kits/<world>.py with these same building blocks: string, bow_body,
harmonics, modes, curve, env, hiss.
"""

import numpy as np

import fx

SR = 44100
TAU = 2 * np.pi


def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def secs(s):
    return np.arange(max(int(s * SR), 8)) / SR


# -------------------------------------------------------------------------------- building blocks

def curve(midi, t, rng, bend=0.0, glide=0.09, vib=0.0, rate=5.0, after=0.3, drift=0.0):
    """The phase of a note as it is played: it slides in from `bend` semitones away, then a vibrato (`vib` semitones deep)
    eases in `after` seconds, and it never holds perfectly still (`drift`)."""
    m = np.full_like(t, float(midi))
    if bend:
        m += bend * np.exp(-t / max(glide, 1e-3)) * (1 + t / max(glide, 1e-3))
    if vib:
        m += vib * np.clip((t - after) / 0.5, 0, 1) * np.sin(TAU * rate * t + rng.uniform(0, 6.28))
    if drift:
        m += drift * np.sin(TAU * 0.6 * t + rng.uniform(0, 6.28))
    return TAU * np.cumsum(hz(m)) / SR


def harmonics(ph, amps, top=9000.0, f=440.0):
    """Sum of whole-number harmonics: amps[0] is the fundamental. Anything over `top` Hz is left out."""
    out = np.zeros_like(ph)
    twice, last, now = 2 * np.cos(ph), np.zeros_like(ph), np.sin(ph)
    for k, a in enumerate(amps, 1):
        if f * k > top:
            break
        if a:
            out += a * now
        last, now = now, twice * now - last      # sin((k+1)x) from the two before it: much quicker than another sine
    return out


def modes(f, partials, seconds, attack=0.003):
    """A struck thing: partials = [(ratio, level, seconds to fade to 1/e), ...]."""
    t = secs(seconds)
    out = np.zeros_like(t)
    for r, a, d in partials:
        if f * r < 17000:
            out += a * np.exp(-t / d) * np.sin(TAU * f * r * t)
    n = max(2, min(len(t), int(attack * SR)))
    out[:n] *= np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    return out


def env(t, dur, a=0.05, d=0.2, s=0.8, r=0.3):
    """Attack, decay, sustain while held, release."""
    y = np.where(t < a, np.sin(np.clip(t / max(a, 1e-4), 0, 1) * np.pi / 2) ** 2, s + (1 - s) * np.exp(-np.maximum(t - a, 0) / max(d, 1e-3)))
    hold = max(dur, a)
    return y * np.where(t < hold, 1.0, np.exp(-np.maximum(t - hold, 0) / max(r / 4.5, 1e-3)))


def hiss(n, lo, hi, rng):
    """Band-limited noise, peak about 1 (breath, bow, brush)."""
    y = fx.bandpass(rng.standard_normal(n), lo, hi)
    return y / (np.max(np.abs(y)) + 1e-9)


def string(f, seconds, rng, bright=0.5, ring=2.0, pick=0.18, soft=0.0):
    """A plucked string, simulated: a burst of noise goes round a loop one period long, a little duller every time.
    bright 0..1 (finger to plectrum), ring: seconds until it has died away (60 dB), pick: where it's plucked along the
    string (0.05 by the bridge, thin and nasal; 0.5 the middle, hollow), soft: 0..1 rounds the onset off."""
    n = int(seconds * SR)
    s = 0.5 - 0.32 * bright                      # how much of the next sample is mixed in: the loop's damping
    p = max(4, int(round(SR / f - s)))
    burst = rng.uniform(-1, 1, p)
    fr = np.fft.rfftfreq(p, 1 / SR)
    burst = np.fft.irfft(np.fft.rfft(burst) / (1 + (fr / (900 + 7000 * bright ** 1.5)) ** 2), p)
    burst -= np.roll(burst, max(1, int(pick * p)))
    burst -= burst.mean()
    g = 10 ** (-3.0 * p / (SR * ring))
    ratio = f * (p + s) / SR                     # the loop's own pitch is a hair off: read it out at this rate
    m = int(n * ratio) + p + 4
    y = np.zeros(m + p)
    y[:p] = burst
    last = 0.0
    for i in range(p, m, p):
        prev = y[i - p:i]
        shifted = np.empty(p)
        shifted[0] = last
        shifted[1:] = prev[:-1]
        y[i:i + p] = g * ((1 - s) * prev + s * shifted)
        last = prev[-1]
    pos = np.arange(n) * ratio
    i = pos.astype(np.int64)
    out = y[i] * (1 - (pos - i)) + y[i + 1] * (pos - i)
    out /= np.max(np.abs(out)) + 1e-9
    a = int((0.0012 + 0.02 * soft) * SR)
    out[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    return out


def slide(y, bend, glide=0.07):
    """Bend a finished pluck in from `bend` semitones away, by reading it faster or slower at first."""
    if not bend:
        return y
    t = np.arange(len(y)) / SR
    pos = np.cumsum(2.0 ** (bend * np.exp(-(t / glide) ** 1.5) / 12.0))
    return np.interp(pos - pos[0], np.arange(len(y)), y, right=0.0)


def damp(y, dur, release=0.08):
    """Stop a ringing note a little after its written length (a hand laid on the string)."""
    t = np.arange(len(y)) / SR
    y = y * np.exp(-np.maximum(t - dur, 0) / release)
    return y[:int((dur + release * 7) * SR)]


# --------------------------------------------------------------------------------- plucked strings

def nylon(midi, dur, vel, rng, bright=0.42, ring=3.2, bend=0.0, damped=0.0):
    """A classical guitar, fingers on nylon, close up, with a wooden body."""
    y = string(hz(midi), min(ring, 3.5), rng, bright, ring, 0.22, 0.12)
    y = fx.resonate(y, [(105, 5, 1.6), (210, 4, 1.8), (420, 2, 2), (3800, -7, 0.7)])
    y = slide(y, bend)
    return vel * (damp(y, dur) if damped else y)


def steel(midi, dur, vel, rng, bright=0.75, ring=4.0, bend=0.0, damped=0.0):
    """A steel-strung acoustic guitar: brighter, with a pick."""
    y = string(hz(midi), min(ring, 4), rng, bright, ring, 0.14)
    y = fx.resonate(y, [(120, 4, 1.6), (240, 3, 1.8), (2600, 2, 1)])
    y = slide(y, bend)
    return vel * (damp(y, dur) if damped else y)


def twang(midi, dur, vel, rng, bright=0.62, ring=4.5, bend=0.0):
    """A low electric guitar on a clean amp: round, dark, a little snap (add `trem=` on its voice line)."""
    y = string(hz(midi), min(ring, 4.5), rng, bright, ring, 0.09)
    y = fx.resonate(fx.lowpass(y, 3600), [(180, 3, 1), (900, 2, 1), (2200, 4, 1.4)])
    return vel * slide(y, bend, 0.1)


def lute(midi, dur, vel, rng, bright=0.55, ring=2.0, bend=0.0):
    """A lute: paired gut strings, light and quick to fade."""
    f = hz(midi)
    y = string(f, 2.2, rng, bright, ring, 0.16) + 0.6 * string(f * 1.0018, 2.2, rng, bright, ring * 0.9, 0.16)
    return 0.7 * vel * slide(fx.resonate(y, [(190, 3, 1.6), (380, 4, 1.8), (900, 2, 1.4)]), bend)


def oud(midi, dur, vel, rng, bright=0.5, ring=1.7, bend=0.0):
    """An oud: deep-bodied, struck with a long plectrum, no frets (so it can bend)."""
    f = hz(midi)
    y = string(f, 2.0, rng, bright, ring, 0.12) + 0.55 * string(f * 0.9985, 2.0, rng, bright, ring, 0.12)
    y = fx.resonate(y, [(98, 5, 1.6), (260, 5, 1.6), (560, 3, 1.6), (4000, -5, 0.8)])
    k = int(0.02 * SR)
    y[:k] += 0.35 * hiss(k, 300, 2500, rng) * np.exp(-np.arange(k) / (0.004 * SR))
    return 0.7 * vel * slide(y, bend, 0.08)


def silk(midi, dur, vel, rng, bright=0.66, ring=2.8, bend=0.0):
    """A long zither of silk or steel strings on a wooden box, plucked with a nail; it bends well."""
    y = string(hz(midi), min(ring, 3.2), rng, bright, ring, 0.07)
    return vel * slide(fx.resonate(y, [(300, 3, 1.5), (750, 4, 1.8), (2400, 3, 1.2)]), bend, 0.1)


def banjo(midi, dur, vel, rng, bright=0.9, ring=0.9, bend=0.0):
    """A banjo: a skin for a body, so it's loud and gone."""
    y = string(hz(midi), 1.3, rng, bright, ring, 0.1)
    return vel * slide(fx.resonate(y, [(420, 5, 1.5), (1100, 5, 1.4), (120, -8, 1)]), bend, 0.05)


def ukulele(midi, dur, vel, rng, bright=0.5, ring=1.3, bend=0.0):
    y = string(hz(midi), 1.6, rng, bright, ring, 0.25, 0.08)
    return vel * slide(fx.resonate(y, [(350, 5, 1.6), (760, 3, 1.6)]), bend)


def dulcimer(midi, dur, vel, rng, bright=0.8, ring=3.2):
    """A hammered dulcimer: paired steel strings struck with small wooden hammers, shimmering."""
    f = hz(midi)
    y = sum(string(f * (1 + c), 3.2, rng, bright, ring, 0.13) for c in (0.0, 0.0011, -0.0009))
    k = int(0.012 * SR)
    y[:k] += 0.8 * hiss(k, 900, 5000, rng) * np.exp(-np.arange(k) / (0.002 * SR))
    return 0.45 * vel * fx.resonate(y, [(260, 3, 1.4), (1900, 2, 1.2)])


def pizz(midi, dur, vel, rng, bright=0.34, ring=0.75):
    """Orchestral strings, plucked: round, short, woody."""
    y = string(hz(midi), 1.0, rng, bright, ring, 0.3, 0.1)
    return vel * fx.resonate(y, [(280, 5, 1.4), (520, 3, 1.6), (3000, -6, 0.8)])


def upright(midi, dur, vel, rng, bright=0.2, ring=1.8, bend=0.0):
    """A double bass, plucked: a thump, then a long low woody note."""
    f = hz(midi)
    y = string(f, 2.2, rng, bright, ring, 0.32, 0.25)
    t = np.arange(len(y)) / SR
    y += 0.7 * np.sin(TAU * f * t) * np.exp(-t / (ring * 0.35)) * np.clip(t / 0.012, 0, 1)
    y = fx.resonate(y, [(100, 4, 1.3), (700, 4, 1.4), (2600, -8, 0.8)])
    return 0.8 * vel * damp(slide(y, bend, 0.06), max(dur, 0.12), 0.09)


def harpsichord(midi, dur, vel, rng, bright=0.95, ring=2.4):
    y = string(hz(midi), 2.4, rng, bright, ring, 0.06) + 0.4 * string(2 * hz(midi), 2.4, rng, bright, ring * 0.7, 0.08)
    return 0.7 * vel * damp(fx.highpass(y, 180), max(dur, 0.1), 0.05)


# ------------------------------------------------------------------------------------------ keys

def piano(midi, dur, vel, rng, felt=0.6, ring=1.0):
    """A piano. felt 0 is a bright one with the lid up, 1 is an old upright with felt over its hammers, played quietly
    at night (you hear the hammers land)."""
    f = hz(midi)
    b = 0.00012 * 2 ** ((midi - 48) / 12.0)              # stiff strings: the overtones run sharp
    life = ring * 5.5 * 2 ** (-(midi - 48) / 22.0)
    t = secs(min(life * 2.2, max(dur, 0.2) + 2.2, 9.0))
    out = np.zeros_like(t)
    for k in range(1, 22):
        fk = f * k * np.sqrt(1 + b * k * k)
        if fk > 9000:
            break
        a = np.abs(np.sin(np.pi * k / 7.3)) / k ** (0.9 + 1.1 * felt) * np.exp(-fk / (2600 + 7000 * (1 - felt)))
        d = life / (1 + 0.35 * k)
        for c in (-0.00035, 0.0004):                     # two strings a hair apart: the slow beating as it rings
            out += 0.5 * a * np.sin(TAU * fk * (1 + c) * t + rng.uniform(0, 6.28)) * (0.75 * np.exp(-t / (d * 0.35)) + 0.25 * np.exp(-t / d))
    a = int((0.002 + 0.009 * felt) * SR)
    out[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    k = int(0.05 * SR)
    out[:k] += (0.05 + 0.10 * felt) * hiss(k, 90, 900, rng) * np.exp(-np.arange(k) / (0.011 * SR))
    return 1.1 * vel * damp(out, max(dur, 0.1), 0.14)


def rhodes(midi, dur, vel, rng, bark=0.5):
    """An electric piano up close: a round tine that barks a little when it's played harder."""
    f = hz(midi)
    t = secs(min(max(dur, 0.2) + 0.9, 7.0))
    d = 2.6 * 2 ** (-(midi - 60) / 26.0)
    mod = (0.35 + 1.5 * bark * vel) * np.exp(-t / (d * 0.35))
    y = np.sin(TAU * f * t + mod * np.sin(TAU * f * t)) * np.exp(-t / d)
    y += 0.16 * np.sin(TAU * f * 7.02 * t) * np.exp(-t / 0.05) * (f * 7 < 12000)
    return vel * damp(y * np.clip(t / 0.003, 0, 1), max(dur, 0.1), 0.1)


def vibes(midi, dur, vel, rng, motor=4.6):
    """A vibraphone: soft mallets, long metal, the motor turning."""
    y = modes(hz(midi), [(1, 1, 2.4), (4.0, 0.16, 0.5), (10.2, 0.05, 0.06)], min(max(dur, 0.3) + 2.0, 6.0), 0.005)
    t = np.arange(len(y)) / SR
    return vel * damp(y * (1 - 0.28 * (0.5 + 0.5 * np.sin(TAU * motor * t + rng.uniform(0, 6.28)))), max(dur, 0.2), 0.5)


def glock(midi, dur, vel, rng):
    """A glockenspiel: small, bright, clean."""
    return 0.7 * vel * modes(hz(midi), [(1, 1, 1.0), (2.76, 0.35, 0.4), (5.4, 0.2, 0.15), (8.9, 0.1, 0.05)], 3.0, 0.001)


def xylo(midi, dur, vel, rng, hard=0.6):
    """A wooden bar and a hard stick: dry, and over at once."""
    f = hz(midi)
    d = 0.22 * (440 / f) ** 0.4
    return vel * modes(f, [(1, 1, d), (3.0, 0.45 * hard, d * 0.4), (6.2, 0.3 * hard, 0.02), (11.0, 0.2 * hard, 0.006)], d * 6 + 0.05, 0.001)


def mbira(midi, dur, vel, rng, buzz=0.35):
    """A thumb piano with its shells left on, so every note has a small buzz round it."""
    f = hz(midi)
    y = modes(f, [(1, 1, 1.1), (2.0, 0.12, 0.5), (5.42, 0.3, 0.14), (8.1, 0.15, 0.05)], 2.6, 0.002)
    return 0.8 * vel * (y + buzz * fx.bandpass(np.abs(y) - np.mean(np.abs(y)), 1200, 6000) * 1.6)


def handpan(midi, dur, vel, rng):
    """A steel tongue drum or hang: a warm note with its octave and twelfth tuned in."""
    return 0.8 * vel * modes(hz(midi), [(1, 1, 1.7), (1.003, 0.3, 1.5), (2.0, 0.55, 1.0), (3.0, 0.3, 0.6), (5.1, 0.06, 0.08)], 4.5, 0.004)


def steelpan(midi, dur, vel, rng):
    f = hz(midi)
    t = secs(1.8)
    swell2 = np.exp(-t / 0.35) * (1 - np.exp(-t / 0.02))
    y = np.sin(TAU * f * t) * np.exp(-t / 0.5) + 0.7 * np.sin(TAU * 2.003 * f * t) * swell2 + 0.3 * np.sin(TAU * 3.01 * f * t) * swell2 ** 2
    return 0.8 * vel * y * np.clip(t / 0.002, 0, 1)


def gong(midi, dur, vel, rng, life=5.0):
    """A bronze gong: it opens after it's struck, and a slow beat runs through it."""
    f = hz(midi)
    y = modes(f, [(1, 1, life), (1.006, 0.6, life), (1.51, 0.4, life * 0.6), (2.02, 0.5, life * 0.55), (2.7, 0.35, life * 0.3), (4.2, 0.2, life * 0.15)], life * 2.2, 0.012)
    return 0.6 * vel * y


# ------------------------------------------------------------------------------------ bowed, blown

def bow_body(y, low):
    """The box a bowed string is on: low is its lowest resonance (cello 100, viola 220, fiddle 280)."""
    return fx.resonate(y, [(low, 5, 1.6), (low * 1.65, 4, 1.8), (low * 4.2, 3, 1.2), (2500, 3, 1.1), (5000, -6, 1.0)])


def _bowed(midi, dur, vel, rng, low, bend, attack, vib, bright):
    f = hz(midi)
    t = secs(dur + 0.45)
    ph = curve(midi, t, rng, bend, 0.08, vib, 5.4, 0.25, 0.03)
    y = harmonics(ph, [1 / k ** (1.35 - 0.45 * bright) for k in range(1, 26)], 7500, f)
    y += 0.10 * hiss(len(t), 1200, 6000, rng) * (0.4 + np.exp(-t / 0.05))
    return 0.5 * vel * bow_body(y, low) * env(t, dur, attack, 0.3, 0.86, 0.32)


def cello(midi, dur, vel, rng, bend=0.0, attack=0.12, vib=0.14, bright=0.4):
    return _bowed(midi, dur, vel, rng, 105, bend, attack, vib, bright)


def viola(midi, dur, vel, rng, bend=0.0, attack=0.10, vib=0.13, bright=0.45):
    return _bowed(midi, dur, vel, rng, 220, bend, attack, vib, bright)


def fiddle(midi, dur, vel, rng, bend=0.0, attack=0.045, vib=0.10, bright=0.7):
    """A violin played as a fiddle: quick bows, a little rough (attack=0.15 vib=0.18 makes it a violin)."""
    return _bowed(midi, dur, vel, rng, 285, bend, attack, vib, bright)


def section(midi, dur, vel, rng, attack=0.5, bright=0.35):
    """A whole string section: seven players who never quite agree."""
    f = hz(midi)
    t = secs(dur + 1.0)
    y = np.zeros_like(t)
    for _ in range(7):
        ph = curve(midi + rng.normal(0, 0.05), t, rng, 0, 0.1, 0.09, rng.uniform(4.6, 5.8), 0.1, 0.03) + rng.uniform(0, 6.28)
        y += harmonics(ph, [1 / k ** (1.5 - 0.4 * bright) for k in range(1, 15)], 6000, f)
    return 0.2 * vel * bow_body(y, 200) * env(t, dur, attack, 0.4, 0.9, 1.0)


def _blown(midi, dur, vel, rng, amps, bend, a, r, vib, rate, breath, chiff, after=0.35, drift=0.03):
    """A pipe: harmonics, breath running through the note, and a chiff of air as it starts."""
    f = hz(midi)
    t = secs(dur + r)
    ph = curve(midi, t, rng, bend, 0.07, vib, rate, after, drift)
    y = harmonics(ph, amps, 9000, f)
    air = hiss(len(t), max(f * 0.8, 300), min(f * 5 + 1500, 9000), rng)
    y = y * env(t, dur, a, 0.25, 0.86, r) + air * (breath * env(t, dur, a * 0.6, 0.2, 0.8, r) + chiff * np.exp(-t / 0.03) * np.clip(t / 0.004, 0, 1))
    return 0.6 * vel * y


def whistle(midi, dur, vel, rng, bend=0.0):
    """A tin whistle: bright, quick, a flick of air at the front."""
    return _blown(midi, dur, vel, rng, [1, 0.32, 0.12, 0.05], bend, 0.018, 0.12, 0.10, 5.6, 0.035, 0.16)


def recorder(midi, dur, vel, rng, bend=0.0):
    """A wooden recorder: plain and even, hardly any vibrato."""
    return _blown(midi, dur, vel, rng, [1, 0.07, 0.24, 0.03, 0.07], bend, 0.025, 0.12, 0.03, 4.6, 0.025, 0.14)


def panpipe(midi, dur, vel, rng, bend=0.0):
    """Panpipes: as much air as note."""
    return _blown(midi, dur, vel, rng, [1, 0.05, 0.16], bend, 0.03, 0.2, 0.07, 5.0, 0.16, 0.5)


def ocarina(midi, dur, vel, rng, bend=0.0):
    return _blown(midi, dur, vel, rng, [1, 0.05, 0.02], bend, 0.04, 0.16, 0.08, 5.0, 0.04, 0.08)


def bamboo(midi, dur, vel, rng, bend=-0.6, breath=0.13):
    """An end-blown bamboo flute: it leans up into every note, full of breath, with a slow wide waver at the end."""
    return _blown(midi, dur, vel, rng, [1, 0.42, 0.18, 0.09, 0.03], bend, 0.09, 0.4, 0.28, 4.2, breath, 0.25, 0.7, 0.05)


def lips(midi, dur, vel, rng, bend=0.0):
    """Somebody whistling: nearly a pure tone, sliding from note to note."""
    return _blown(midi, dur, vel, rng, [1, 0.02], bend, 0.05, 0.18, 0.22, 5.6, 0.03, 0.03, 0.25, 0.05)


def clarinet(midi, dur, vel, rng, bend=0.0, attack=0.05):
    """A clarinet: hollow and warm down low."""
    return _blown(midi, dur, vel, rng, [1, 0.04, 0.55, 0.06, 0.3, 0.05, 0.14, 0.03, 0.07], bend, attack, 0.14, 0.03, 5.0, 0.015, 0.03)


def bassoon(midi, dur, vel, rng, bend=0.0, attack=0.03):
    """A bassoon: grumbly, comic when short, noble when long."""
    y = _blown(midi, dur, vel, rng, [0.7, 1, 0.9, 0.7, 0.45, 0.3, 0.2, 0.12, 0.08], bend, attack, 0.12, 0.05, 5.0, 0.012, 0.03)
    return 0.6 * fx.resonate(y, [(480, 6, 1.6), (1150, 2, 1.6), (3000, -8, 0.8)])


def oboe(midi, dur, vel, rng, bend=0.0, attack=0.04):
    y = _blown(midi, dur, vel, rng, [0.5, 0.8, 1, 0.6, 0.4, 0.25, 0.16, 0.1, 0.06], bend, attack, 0.12, 0.10, 5.2, 0.01, 0.03)
    return 0.6 * fx.resonate(y, [(1050, 5, 1.5), (2900, 3, 1.4)])


def horn(midi, dur, vel, rng, bend=0.0, attack=0.12):
    """A french horn, far off: it gets brighter as it swells."""
    f = hz(midi)
    t = secs(dur + 0.5)
    ph = curve(midi, t, rng, bend, 0.05, 0.04, 4.8, 0.5, 0.02)
    e = env(t, dur, attack, 0.5, 0.8, 0.5)
    y = sum(np.sin(k * ph) / k ** 1.1 * e ** (0.7 + 0.35 * k) for k in range(1, 9) if f * k < 5000)
    return 0.45 * vel * fx.lowpass(y, 1700)


def muted(midi, dur, vel, rng, bend=-0.4, attack=0.05):
    """A trumpet with a harmon mute: small, smoky, close."""
    y = _blown(midi, dur, vel, rng, [0.5, 0.7, 0.9, 1, 0.8, 0.6, 0.45, 0.3, 0.2, 0.15], bend, attack, 0.16, 0.12, 5.2, 0.03, 0.04, 0.4)
    return 0.5 * fx.resonate(fx.highpass(y, 350), [(1500, 5, 1.6), (3200, 3, 1.6), (700, -5, 1.4)])


def concertina(midi, dur, vel, rng, bellows=0.25, attack=0.04):
    """A concertina or accordion: two reeds that beat against each other, the bellows leaning on the note."""
    f = hz(midi)
    t = secs(dur + 0.15)
    y = np.zeros_like(t)
    for c, a in ((0.0, 1.0), (0.09, 0.8)):
        y += a * harmonics(curve(midi + c, t, rng) + rng.uniform(0, 6.28), [1, 0.7, 0.75, 0.4, 0.42, 0.25, 0.22, 0.14, 0.12, 0.08], 8000, f)
    lean = 1 - bellows + bellows * np.sin(np.pi * np.clip(t / max(dur, 0.1), 0, 1)) ** 0.7
    return 0.28 * vel * fx.resonate(y, [(900, 3, 1.2), (3500, -4, 1)]) * lean * env(t, dur, attack, 0.2, 0.95, 0.1)


def harmonium(midi, dur, vel, rng, attack=0.18):
    """A pump organ: reeds, wood and a little wheeze."""
    f = hz(midi)
    t = secs(dur + 0.4)
    y = harmonics(curve(midi, t, rng, drift=0.02), [1, 0.5, 0.42, 0.3, 0.2, 0.16, 0.1, 0.08], 5500, f)
    y += 0.45 * harmonics(curve(midi + 12.03, t, rng, drift=0.02), [1, 0.4, 0.2, 0.1], 5500, 2 * f)
    y += 0.05 * hiss(len(t), 400, 2500, rng)
    return 0.32 * vel * fx.resonate(y, [(500, 3, 1.2), (1300, 2, 1.4), (4000, -6, 1)]) * env(t, dur, attack, 0.3, 0.95, 0.35)


def pipes(midi, dur, vel, rng, attack=0.06):
    """A small church organ's flute stops."""
    f = hz(midi)
    t = secs(dur + 0.5)
    y = sum(a * np.sin(TAU * f * r * t + rng.uniform(0, 6.28)) for r, a in ((0.5, 0.25), (1, 1), (2, 0.5), (3, 0.12), (4, 0.2)) if f * r < 8000)
    return 0.4 * vel * y * env(t, dur, attack, 0.2, 0.96, 0.4)


VOWELS = {0: [(320, 9, 2.2), (800, 5, 2.2), (2400, -6, 1.4)],       # oo
          1: [(700, 9, 2.0), (1150, 7, 2.2), (2700, 1, 1.6)],       # ah
          2: [(450, 9, 2.0), (820, 6, 2.2), (2600, -2, 1.6)],       # oh
          3: [(250, 8, 1.8), (1000, -10, 0.8), (2500, -16, 0.8)]}   # mm


def choir(midi, dur, vel, rng, vowel=0, attack=0.45, singers=6, bend=0.0):
    """Voices singing one vowel: 0 oo, 1 ah, 2 oh, 3 mm (humming). singers=1 is one person."""
    f = hz(midi)
    t = secs(dur + 0.9)
    y = np.zeros_like(t)
    for _ in range(int(singers)):
        ph = curve(midi + (rng.normal(0, 0.07) if singers > 1 else 0), t, rng, bend, 0.12, 0.16, rng.uniform(4.7, 5.9), 0.3, 0.05) + rng.uniform(0, 6.28)
        y += harmonics(ph, [1 / k ** 1.15 for k in range(1, 22)], 5500, f)
    y = fx.resonate(y / np.sqrt(singers), VOWELS[int(vowel)]) + 0.03 * hiss(len(t), 1500, 6000, rng) * (vowel != 3)
    return 0.22 * vel * y * env(t, dur, attack, 0.4, 0.9, 0.9)


# -------------------------------------------------------------------------------------- electronic

def fmbell(midi, dur, vel, rng, ratio=1.41, index=2.6, life=2.6):
    """A bell that never was: one tone shaking another. ratio sets its metal, index how strange it starts."""
    f = hz(midi)
    t = secs(life * 2.6)
    y = np.sin(TAU * f * t + index * np.exp(-t / (life * 0.35)) * np.sin(TAU * f * ratio * t)) * np.exp(-t / life)
    return 0.7 * vel * y * np.clip(t / 0.003, 0, 1)


def saws(midi, dur, vel, rng, open=1800.0, attack=0.4, spread=0.12, release=1.2):
    """Seven saw waves side by side behind a filter that opens a little as they swell."""
    f = hz(midi)
    t = secs(dur + release)
    e = env(t, dur, attack, 0.6, 0.85, release)
    y = np.zeros_like(t)
    for c in np.linspace(-spread, spread, 7):
        ph = TAU * f * 2 ** (c / 12) * t + rng.uniform(0, 6.28)
        y += harmonics(ph, [1 / k / (1 + (f * k / open) ** 2) for k in range(1, 26)], 9000, f)
    return 0.12 * vel * y * e


def arp(midi, dur, vel, rng, open=3200.0, snap=0.12):
    """A synth pluck: a saw whose filter shuts at once."""
    f = hz(midi)
    t = secs(min(dur, 0.6) + 0.35)
    y = np.zeros_like(t)
    for k in range(1, 30):
        if f * k > 11000:
            break
        cut = 200 + open * np.exp(-t / snap)
        y += np.sin(TAU * f * k * t) / k / (1 + (f * k / cut) ** 4) ** 0.5
    return 0.5 * vel * y * env(t, min(dur, 0.5), 0.002, 0.18, 0.35, 0.25)


def chip(midi, dur, vel, rng, duty=0.25, bend=0.0):
    """A sound chip's square wave: duty 0.5 hollow, 0.25 reedy, 0.125 thin."""
    f = hz(midi)
    t = secs(dur + 0.04)
    ph = curve(midi, t, rng, bend, 0.03, 0.12, 6.0, 0.25)
    y = sum(np.sin(np.pi * k * duty) / k * np.cos(k * ph) for k in range(1, 24) if f * k < 9000)
    return 0.45 * vel * y * env(t, dur, 0.002, 0.1, 0.7, 0.05)


def sub(midi, dur, vel, rng, attack=0.02):
    """A pure low tone with just enough above it to be heard on a phone."""
    t = secs(dur + 0.2)
    y = np.sin(TAU * hz(midi) * t)
    return 0.8 * vel * (np.tanh(1.8 * y) * 0.6 + 0.2 * y) * env(t, dur, attack, 0.4, 0.8, 0.2)


def ribbon(midi, dur, vel, rng, bend=0.0):
    """A theremin-like singing tone with a wide, slow vibrato."""
    t = secs(dur + 0.5)
    ph = curve(midi, t, rng, bend, 0.16, 0.3, 5.0, 0.3, 0.05)
    return 0.5 * vel * harmonics(ph, [1, 0.18, 0.06, 0.02], 8000, hz(midi)) * env(t, dur, 0.12, 0.3, 0.9, 0.45)


# ----------------------------------------------------------------------------------------- drums
# In a score an unpitched hit is `x` (it plays the voice's `note=`, default 60, which tunes the drum: 60 is as written).

def _at(midi):
    return 2.0 ** ((midi - 60) / 12.0)


def kick(midi, dur, vel, rng, soft=0.5):
    """A bass drum: soft=1 is a felt beater in the next room, 0 a dance floor."""
    t = secs(0.5)
    f = 48 * _at(midi) * (1 + (2.2 - 1.2 * soft) * np.exp(-t / 0.035))
    y = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.13)
    return 1.1 * vel * (y + (1 - soft) * 0.3 * hiss(len(t), 1500, 6000, rng) * np.exp(-t / 0.004)) * np.clip(t / (0.001 + 0.006 * soft), 0, 1)


def snare(midi, dur, vel, rng, snap=0.6):
    t = secs(0.35)
    y = 0.6 * np.sin(TAU * 185 * _at(midi) * t) * np.exp(-t / 0.05) + snap * hiss(len(t), 900, 8000, rng) * np.exp(-t / 0.075)
    return 0.8 * vel * y


def rim(midi, dur, vel, rng):
    """A stick laid across the rim: a dry tock."""
    return 0.8 * vel * modes(430 * _at(midi), [(1, 1, 0.02), (2.7, 0.7, 0.014), (4.6, 0.4, 0.008)], 0.14, 0.0006)


def brush(midi, dur, vel, rng, tap=0.0):
    """Wire brushes on a snare: a swish as long as the note; tap=1 for the pat at the end."""
    d = max(dur, 0.08)
    t = secs(d + 0.08)
    e = (np.sin(np.pi * np.clip(t / d, 0, 1)) ** 0.8) * (1 - tap) + tap * np.exp(-t / 0.045)
    return 0.45 * vel * hiss(len(t), 1200 * _at(midi), 7000, rng) * e


def hat(midi, dur, vel, rng, open=0.0):
    t = secs(0.06 + 0.5 * open)
    return 0.4 * vel * hiss(len(t), 6000 * _at(midi), 13000, rng) * np.exp(-t / (0.016 + 0.13 * open)) * np.clip(t / 0.001, 0, 1)


def ride(midi, dur, vel, rng):
    """A ride cymbal: the stick, then a long quiet wash."""
    t = secs(1.6)
    y = sum(np.sin(TAU * f * _at(midi) * t + rng.uniform(0, 6)) for f in (2790, 3340, 4170, 5230, 6120, 7480))
    return 0.09 * vel * (y * np.exp(-t / 0.38) + 5 * hiss(len(t), 5000, 12000, rng) * (0.5 * np.exp(-t / 0.35) + np.exp(-t / 0.01)))


def shaker(midi, dur, vel, rng):
    t = secs(0.12)
    return 0.4 * vel * hiss(len(t), 4500 * _at(midi), 11000, rng) * np.sin(np.pi * t / t[-1]) ** 1.5


def tambourine(midi, dur, vel, rng):
    t = secs(0.3)
    y = sum(np.sin(TAU * f * t + rng.uniform(0, 6)) for f in (6200, 7450, 8900, 10300))
    return 0.14 * vel * (y * np.exp(-t / 0.07) + 2 * hiss(len(t), 6000, 12000, rng) * np.exp(-t / 0.03))


def clap(midi, dur, vel, rng):
    t = secs(0.25)
    e = sum(np.exp(-np.maximum(t - d, 0) / (0.008 if d < 0.02 else 0.05)) * (t >= d) for d in (0, 0.011, 0.023))
    return 0.35 * vel * hiss(len(t), 800 * _at(midi), 3800, rng) * e


def snapf(midi, dur, vel, rng):
    """A finger snap."""
    t = secs(0.12)
    return 0.7 * vel * (hiss(len(t), 1500 * _at(midi), 4500, rng) * np.exp(-t / 0.012) + 0.5 * np.sin(TAU * 2100 * _at(midi) * t) * np.exp(-t / 0.01))


def block(midi, dur, vel, rng):
    """A woodblock or temple block; `note=` tunes it."""
    return 0.8 * vel * modes(620 * _at(midi), [(1, 1, 0.045), (1.52, 0.4, 0.03), (3.1, 0.25, 0.01)], 0.3, 0.0008)


def tomtom(midi, dur, vel, rng, life=0.28):
    """A tuned hand drum or tom: round, with a skin."""
    t = secs(life * 5)
    f = 110 * _at(midi) * (1 + 0.25 * np.exp(-t / 0.03))
    y = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / life) + 0.35 * np.sin(TAU * 1.59 * np.cumsum(f) / SR) * np.exp(-t / (life * 0.4))
    return 0.9 * vel * (y + 0.2 * hiss(len(t), 300, 2500, rng) * np.exp(-t / 0.012)) * np.clip(t / 0.002, 0, 1)


def taiko(midi, dur, vel, rng):
    """A great barrel drum, heard from a distance."""
    t = secs(1.6)
    f = 62 * _at(midi) * (1 + 0.35 * np.exp(-t / 0.04))
    y = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.42) + 0.4 * np.sin(TAU * 1.6 * np.cumsum(f) / SR) * np.exp(-t / 0.16)
    return 1.0 * vel * (y + 0.25 * hiss(len(t), 150, 1400, rng) * np.exp(-t / 0.02)) * np.clip(t / 0.003, 0, 1)


def doum(midi, dur, vel, rng):
    """A goblet drum's low stroke, in the middle of the skin."""
    t = secs(0.6)
    f = 88 * _at(midi) * (1 + 0.18 * np.exp(-t / 0.03))
    return 1.0 * vel * (np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.15) + 0.15 * hiss(len(t), 200, 1500, rng) * np.exp(-t / 0.01)) * np.clip(t / 0.002, 0, 1)


def tek(midi, dur, vel, rng):
    """A goblet drum's high stroke, on the rim."""
    return 0.8 * vel * (modes(560 * _at(midi), [(1, 0.8, 0.03), (1.9, 1, 0.045), (3.3, 0.6, 0.02)], 0.25, 0.0006)
                        + 0.3 * hiss(int(0.25 * SR), 2000, 7000, rng) * np.exp(-np.arange(int(0.25 * SR)) / (0.006 * SR)))


def zill(midi, dur, vel, rng):
    """Finger cymbals: tiny, bright, long."""
    return 0.4 * vel * modes(2350 * _at(midi), [(1, 1, 0.7), (1.004, 0.7, 0.7), (2.4, 0.5, 0.3), (3.9, 0.3, 0.12)], 2.2, 0.0008)


def triangle(midi, dur, vel, rng):
    return 0.35 * vel * modes(3100 * _at(midi), [(1, 0.6, 1.2), (1.63, 1, 0.9), (2.4, 0.6, 0.6), (3.5, 0.3, 0.3)], 3.0, 0.0008)


def bubble(midi, dur, vel, rng):
    """A bubble or a drip: a small sine that bends upward as it goes. Pitched by its note."""
    f = hz(midi)
    t = secs(0.22)
    fr = f * (1 + 0.55 * (1 - np.exp(-t / 0.05)))
    return 0.8 * vel * np.sin(TAU * np.cumsum(fr) / SR) * np.exp(-t / 0.045) * np.clip(t / 0.003, 0, 1)


def click(midi, dur, vel, rng):
    """A key, a brick, a latch: a tick with a little body."""
    t = secs(0.06)
    return 0.7 * vel * (hiss(len(t), 1800 * _at(midi), 7000, rng) * np.exp(-t / 0.0025) + 0.6 * np.sin(TAU * 900 * _at(midi) * t) * np.exp(-t / 0.007))


PALETTE = {k: v for k, v in list(globals().items()) if callable(v) and getattr(v, "__module__", "") == __name__
           and k not in ("hz", "secs", "curve", "harmonics", "modes", "env", "hiss", "string", "slide", "damp", "bow_body")
           and not k.startswith("_")}
