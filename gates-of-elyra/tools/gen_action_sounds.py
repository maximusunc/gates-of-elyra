#!/usr/bin/env python3
"""The sounds of the things you do most (chopping, fishing, picking up, digging, paying), rendered to short .ogg files in
assets/audio/act_*.ogg. numpy only, with ffmpeg (libvorbis) for the .ogg; the files are committed, so the game never needs
Python. scripts/presentation/action_sounds.gd plays them, and says how loud each is and how many takes it has.

  chop_0..2    an axe biting into a trunk         pomf_0..1   an axe biting into a pillow (Dozewood)
  timber       a tree going over                  flump       a stuffed one going over
  cast         the rod's swish and the reel's whir as the line runs out
  plip         the bobber landing                 reel        winding the line back in
  bite         a small bell: something's on
  ring_0..3    four notes climbing as the timing ring closes, then ring_4, brighter, as it meets the circle
  land         it's out of the water              rare        ... and it's a rare one
  oddment      ... and it's an old boot           slip        it got away
  stone, stick, sprig (_0.._1)    picked up       dig_0..1    a spade going in
  rustle       a tree shaken                      catch       a nut caught
  coin         a coin on a counter                coins       a few, into your hand

The fishing notes are all D E G A, so they sit together, and climb so that you can hear where the ring is with your eyes shut.
Every file is brought to the same loudness, so the levels in action_sounds.gd can be compared with each other.

Run from anywhere:  python3 gates-of-elyra/tools/gen_action_sounds.py [name ...]
"""
import os
import subprocess
import sys
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "music"))

import fx  # noqa: E402
from palette import hiss, hz, modes, secs  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "assets", "audio"))
SR = 44100
TAU = 2 * np.pi
LOUD = -17.0      # every file's loudest fifth of a second, LUFS-like
PEAK = 0.85


def mix(*parts):
    """[(sound, seconds in, level), ...] added together."""
    n = max(int(at * SR) + len(y) for y, at, _ in parts)
    out = np.zeros(n)
    for y, at, a in parts:
        i = int(at * SR)
        out[i:i + len(y)] += a * y
    return out


def fall(t, d):
    return np.exp(-t / d)


def rise(t, a):
    return np.clip(t / a, 0, 1)


def sweep(t, f0, f1, d):
    """The phase of a tone going from f0 to f1, most of the way in d seconds."""
    return TAU * np.cumsum(f1 + (f0 - f1) * fall(t, d)) / SR


def warm(x):
    """Overtones for a low thump: a phone's speaker can't play the thump itself, but the ear hears it in these."""
    return 0.55 * x + 0.6 * np.tanh(3.0 * x + 0.6) - 0.6 * np.tanh(0.6)


def blip(f0, f1, d, seconds=0.25):
    """A drop of water: a small sine that bends upward as it dies."""
    t = secs(seconds)
    return np.sin(sweep(t, f0, f1, d * 1.2)) * fall(t, d) * rise(t, 0.003)


def splash(seconds, size, rng):
    """Water thrown up and falling back: a soft burst, then drops."""
    t = secs(seconds)
    y = hiss(len(t), 500, 2600, rng) * rise(t, 0.012) * fall(t, 0.07 + 0.09 * size)
    y += 0.5 * hiss(len(t), 2200, 6000, rng) * rise(t, 0.03) * fall(t, 0.10 * size + 0.03)
    parts = [(y, 0, 0.8), (blip(150, 420, 0.07), 0, 0.7 * size)]
    for _ in range(int(3 + 5 * size)):
        f = rng.uniform(600, 1300)
        parts.append((blip(f, f * 1.7, 0.03, 0.12), rng.uniform(0.08, seconds * 0.6), rng.uniform(0.08, 0.22)))
    return mix(*parts)


def bell(midi, life=0.6, bright=0.5):
    """A small round bell, more wood than glass."""
    return modes(hz(midi), [(1, 1, life), (2.0, 0.28 * bright, life * 0.5), (2.76, 0.30 * bright, life * 0.35), (5.4, 0.12 * bright, life * 0.12)], life * 4, 0.003)


def clicks(times, f, d, rng, spread=0.08):
    """A ratchet: one small hard tick at each time."""
    return mix(*[(modes(f * rng.uniform(1 - spread, 1 + spread), [(1, 1, d), (1.72, 0.7, d * 0.7), (2.9, 0.35, d * 0.4)], d * 9 + 0.01, 0.0004), at, a) for at, a in times])


# ------------------------------------------------------------------------------------------- the axe

def chop(k):
    rng = np.random.default_rng(20 + k)
    f = (168, 154, 181)[k]
    t = secs(0.32)
    body = warm(np.sin(sweep(t, f * 1.35, f, 0.018)) * fall(t, 0.055))                          # the trunk's thump
    wood = modes(f * 2.62, [(1, 1, 0.034), (1.58, 0.7, 0.024), (2.41, 0.45, 0.014), (3.6, 0.3, 0.008)], 0.3, 0.0006)
    edge = hiss(len(t), 1800, 6500, rng) * fall(t, 0.006) + 0.35 * hiss(len(t), 900, 3200, rng) * fall(t, 0.028)   # the bite, and splinters
    chips = [(hiss(500, 1500, 5000, rng) * np.hanning(500), rng.uniform(0.05, 0.15), 0.10) for _ in range(4)]
    return mix((body, 0, 0.7), (wood, 0, 1.0), (edge, 0, 0.75), *chips)


def pomf(k):
    rng = np.random.default_rng(30 + k)
    t = secs(0.4)
    thump = warm(np.sin(sweep(t, 170 - 16 * k, 92, 0.03)) * fall(t, 0.07) * rise(t, 0.006))
    air = fx.lowpass(hiss(len(t), 260, 1500, rng), 1500) * rise(t, 0.012) * fall(t, 0.06)
    out = hiss(len(t), 700, 2400, rng) * np.sin(np.pi * np.clip((t - 0.03) / 0.3, 0, 1)) ** 2                    # the breath it lets out
    return mix((thump, 0, 0.7), (air, 0, 1.4), (out, 0, 0.4))


def timber(_=0):
    rng = np.random.default_rng(41)
    # The game's tree takes 0.55 s to go over: it creaks, goes, and lands on that.
    at, creak = 0.0, []
    while at < 0.42:
        creak.append((at, 0.25 + 0.75 * at / 0.42))
        at += 1.0 / (26 + 120 * at) * rng.uniform(0.7, 1.35)
    groan = fx.resonate(clicks(creak, 520, 0.006, rng, 0.2), [(480, 8, 2), (1150, 6, 2)])
    t = secs(0.55)
    air = hiss(len(t), 500, 3000, rng) * (t / t[-1]) ** 2.2
    t = secs(1.3)
    thud = warm(np.sin(sweep(t, 140, 66, 0.05)) * fall(t, 0.13) * rise(t, 0.004)) + 0.7 * hiss(len(t), 120, 900, rng) * fall(t, 0.05)
    gusts = 0.6 + 0.4 * np.sin(TAU * 13 * t) * np.sin(TAU * 7.3 * t + 1)
    leaves = hiss(len(t), 1600, 6500, rng) * rise(t, 0.015) * fall(t, 0.24) * gusts
    snaps = [(modes(rng.uniform(700, 1500), [(1, 1, 0.012), (2.3, 0.6, 0.006)], 0.1, 0.0005), 0.55 + rng.uniform(0.02, 0.35), rng.uniform(0.1, 0.3)) for _ in range(6)]
    return mix((groan, 0, 0.45), (air, 0, 0.28), (thud, 0.55, 0.8), (leaves, 0.54, 0.6), *snaps)


def flump(_=0):
    rng = np.random.default_rng(43)
    t = secs(0.5)
    air = hiss(len(t), 250, 1300, rng) * (t / t[-1]) ** 2
    t = secs(1.1)
    thump = warm(np.sin(sweep(t, 125, 64, 0.05)) * fall(t, 0.12) * rise(t, 0.012)) + 1.6 * hiss(len(t), 220, 1200, rng) * rise(t, 0.015) * fall(t, 0.11)
    sigh = hiss(len(t), 600, 2200, rng) * np.sin(np.pi * np.clip(t / 0.9, 0, 1)) ** 1.5 * fall(t, 0.4)
    return mix((air, 0, 0.18), (thump, 0.48, 0.8), (sigh, 0.5, 0.6))


# ------------------------------------------------------------------------------------------- fishing

def cast(_=0):
    rng = np.random.default_rng(51)
    t = secs(0.26)
    lo = hiss(len(t), 350, 1200, rng) * np.sin(np.pi * t / t[-1]) ** 2
    hi = hiss(len(t), 1200, 4200, rng) * np.sin(np.pi * np.clip(t / t[-1] * 1.4 - 0.4, 0, 1)) ** 2
    # The whir: the reel's pawl running free, fast at first and slowing as the line settles, over a hum that sinks with it.
    ticks, at = [], 0.10
    while at < 0.80:
        k = (at - 0.10) / 0.70
        ticks.append((at, (1 - k) ** 1.1 * min(1, k * 14 + 0.2)))
        at += 1.0 / (118 - 84 * k ** 0.8)
    whir = fx.lowpass(clicks(ticks, 1500, 0.0035, rng, 0.03), 4200)
    t = secs(0.75)
    k = t / t[-1]
    ph = TAU * np.cumsum(118 - 84 * k ** 0.8) / SR
    hum = sum(np.sin(h * ph) / h ** 0.8 for h in range(2, 9)) * (1 - k) ** 1.2 * rise(t, 0.05)
    return mix((lo, 0, 0.7), (hi, 0, 0.5), (whir, 0, 0.55), (fx.bandpass(hum, 250, 1100), 0.10, 0.16))


def plip(_=0):
    rng = np.random.default_rng(52)
    return mix((blip(330, 820, 0.05), 0, 1.0), (splash(0.3, 0.15, rng), 0, 0.3), (blip(620, 1150, 0.03, 0.12), 0.11, 0.35))


def reel(_=0):
    rng = np.random.default_rng(53)
    ticks = [(0.004 + 0.052 * i + rng.uniform(-0.003, 0.003), 0.55 + 0.45 * np.sin(np.pi * (i % 5) / 5 + 0.4)) for i in range(11)]
    return fx.lowpass(clicks(ticks, 1250, 0.005, rng, 0.04), 4000)


def bite(_=0):
    rng = np.random.default_rng(54)
    return mix((blip(240, 640, 0.06), 0, 0.5), (splash(0.35, 0.25, rng), 0, 0.22), (bell(81, 0.42, 0.7), 0.04, 0.75), (bell(86, 0.6, 0.7), 0.15, 0.9))


def ring(k):
    if k == 4:       # now!
        return mix((bell(86, 0.45, 1.0), 0, 1.0), (bell(93, 0.3, 0.6), 0.0, 0.35))
    return modes(hz((74, 76, 79, 81)[k]), [(1, 1, 0.12), (3.9, 0.16, 0.03), (9.0, 0.05, 0.008)], 0.6, 0.003)


def land(_=0):
    rng = np.random.default_rng(56)
    return mix((splash(0.7, 0.8, rng), 0, 0.75), *[(bell(m, 0.5, 0.6), 0.10 + 0.085 * i, 0.5 + 0.1 * i) for i, m in enumerate((74, 79, 81, 86))])


def rare(_=0):
    rng = np.random.default_rng(57)
    notes = [(bell(m, 0.8, 0.8), 0.10 + 0.095 * i, 0.45 + 0.07 * i) for i, m in enumerate((74, 79, 81, 86, 88, 91))]
    dust = [(bell(m, 0.5, 0.3), 0.75 + 0.07 * i, 0.10 - 0.01 * i) for i, m in enumerate((98, 95, 100, 103, 98, 105))]
    return mix((splash(0.8, 1.0, rng), 0, 0.6), *notes, *dust)


def oddment(_=0):
    rng = np.random.default_rng(58)
    t = secs(0.3)
    squelch = np.sin(sweep(t, 95, 210, 0.09)) * np.sin(np.pi * np.clip(t / 0.2, 0, 1)) ** 2
    knock = modes(330, [(1, 1, 0.05), (1.6, 0.6, 0.035), (2.9, 0.25, 0.015)], 0.4, 0.001)
    return mix((splash(0.6, 0.7, rng), 0, 0.7), (squelch, 0.12, 0.7), (knock, 0.34, 0.7))


def slip(_=0):
    rng = np.random.default_rng(59)
    soft = lambda m: modes(hz(m), [(1, 1, 0.16), (3.9, 0.12, 0.03)], 0.7, 0.006)
    return mix((splash(0.35, 0.3, rng), 0, 0.4), (soft(76), 0.05, 0.7), (soft(69), 0.20, 0.7))


# -------------------------------------------------------------------------------- hands, spade, coins

def stone(k):
    rng = np.random.default_rng(60 + k)
    tap = lambda f: modes(f, [(1, 1, 0.022), (1.47, 0.8, 0.017), (2.3, 0.5, 0.010), (3.7, 0.3, 0.005)], 0.2, 0.0005)
    t = secs(0.12)
    grit = hiss(len(t), 1500, 5000, rng) * np.sin(np.pi * t / t[-1]) ** 2
    return mix((grit, 0, 0.12), (tap(880 + 130 * k), 0.05, 1.0), (tap(1010 + 90 * k), 0.12, 0.45))


def stick(k):
    knock = lambda f: modes(f, [(1, 1, 0.05), (2.7, 0.4, 0.02), (5.1, 0.15, 0.007)], 0.35, 0.001)
    return mix((knock(355 + 50 * k), 0, 1.0), (knock(430 + 40 * k), 0.075, 0.5))


def sprig(k):
    rng = np.random.default_rng(70 + k)
    t = secs(0.22)
    leaf = hiss(len(t), 2200, 7000, rng) * np.sin(np.pi * np.clip(t / 0.16, 0, 1)) ** 2 * (0.6 + 0.4 * np.sin(TAU * 31 * t))
    return mix((leaf, 0, 0.5), (blip(420 + 60 * k, 700 + 80 * k, 0.03, 0.15), 0.10, 0.9))


def dig(k):
    rng = np.random.default_rng(80 + k)
    t = secs(0.45)
    crunch = hiss(len(t), 500, 3400, rng) * (np.abs(hiss(len(t), 30, 90 + 30 * k, rng)) ** 0.7) * np.sin(np.pi * np.clip(t / 0.2, 0, 1)) ** 0.8
    thud = warm(np.sin(sweep(t, 150, 82, 0.03)) * fall(t, 0.05) * rise(t, 0.004))
    crumbs = [(hiss(700, 700, 3000, rng) * np.hanning(700), 0.2 + rng.uniform(0, 0.18), rng.uniform(0.08, 0.2)) for _ in range(6)]
    return mix((crunch, 0, 0.9), (thud, 0.03, 0.5), *crumbs)


def rustle(_=0):
    rng = np.random.default_rng(90)
    t = secs(0.8)
    shakes = sum(np.exp(-((t - at) / 0.06) ** 2) * a for at, a in ((0.10, 1.0), (0.26, 0.8), (0.40, 0.9), (0.55, 0.45)))
    return mix((hiss(len(t), 1700, 7000, rng) * shakes, 0, 0.8), (hiss(len(t), 500, 1700, rng) * shakes, 0, 0.35))


def catch(_=0):
    t = secs(0.2)
    pat = warm(np.sin(sweep(t, 260, 150, 0.02)) * fall(t, 0.035) * rise(t, 0.003))
    return mix((pat, 0, 1.0), (bell(86, 0.16, 0.3), 0.03, 0.4))


def ping(f, life):
    return modes(f, [(1, 1, life), (1.52, 0.7, life * 0.7), (2.31, 0.5, life * 0.45), (3.4, 0.25, life * 0.2)], life * 6, 0.0006)


def coin(_=0):
    return mix((ping(2350, 0.05), 0, 0.7), (ping(2490, 0.16), 0.055, 1.0), (modes(300, [(1, 1, 0.03)], 0.2, 0.001), 0.05, 0.5))


def coins(_=0):
    rng = np.random.default_rng(95)
    return mix(*[(ping(rng.uniform(2050, 3000), rng.uniform(0.05, 0.13)), at, a) for at, a in ((0, 0.6), (0.06, 0.8), (0.11, 0.7), (0.18, 1.0), (0.27, 0.6))])


TAKES = {chop: 3, pomf: 2, timber: 1, flump: 1, cast: 1, plip: 1, reel: 1, bite: 1, ring: 5, land: 1, rare: 1, oddment: 1, slip: 1,
         stone: 2, stick: 2, sprig: 2, dig: 2, rustle: 1, catch: 1, coin: 1, coins: 1}


def loudest(y):
    """The loudest fifth of a second, K-weighted."""
    k = fx.highpass(np.pad(y, (0, SR // 2)), 60, 1)
    k = k + 0.585 * fx.highpass(k, 1500, 1)
    m = int(0.2 * SR)
    s = np.cumsum(k ** 2)
    p = np.max(s[m:] - s[:-m]) / m
    return -0.691 + 10 * np.log10(p + 1e-12)


def write(name, y):
    n = int(SR * 0.012)
    y = fx.highpass(np.append(y, np.zeros(SR // 50)), 40, 1)
    y[-n:] *= np.linspace(1, 0, n)
    # As loud as the rest. A sharp knock would need too high a peak for that, so its very tip is rounded off on the way.
    lo, hi = -30.0, 60.0
    for _ in range(24):
        mid = (lo + hi) / 2
        if loudest(PEAK * np.tanh(y * 10 ** (mid / 20) / PEAK)) < LOUD:
            lo = mid
        else:
            hi = mid
    y = PEAK * np.tanh(y * 10 ** (lo / 20) / PEAK)
    wav = os.path.join(OUT, "act_%s.wav" % name)
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())
    ogg = wav[:-4] + ".ogg"
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", ogg], check=True)
    os.remove(wav)
    f = np.abs(np.fft.rfft(y)) ** 2
    hzs = np.fft.rfftfreq(len(y), 1 / SR)
    print("act_%-9s %.2f s  peak %.2f  loudest %.1f  middle %4.0f Hz  %4.1f KB" % (name, len(y) / SR, np.max(np.abs(y)), loudest(y),
          np.sum(f * hzs) / np.sum(f), os.path.getsize(ogg) / 1024))


if __name__ == "__main__":
    only = sys.argv[1:]
    for fn, takes in TAKES.items():
        if only and fn.__name__ not in only:
            continue
        for i in range(takes):
            write(fn.__name__ + ("_%d" % i if takes > 1 else ""), fn(i))
