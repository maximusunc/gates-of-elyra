"""Filters, effects, rooms and background beds for the music (numpy only).

Everything here that takes a whole track works on the finished LOOP and wraps round its end (the FFT is circular and the
echoes roll), so whatever you do to a loop with these stays seamless. Arrays are (2, n) stereo unless said otherwise.

For a kit (kits/<world>.py) the useful ones are: lowpass / highpass / peak (tone), echo, chorus, tremolo, tape (wow and
flutter), crush, drive, noise_loop and swell (beds of wind, water, rain), place (put a mono sound into a loop at a time).
"""

import numpy as np

SR = 44100


# ------------------------------------------------------------------------------------------- tone

def _shape(x, curve):
    """Multiply x's spectrum by curve(freqs)."""
    n = m = x.shape[-1]
    if n % 4410:                     # one note, not a loop: a longer length the FFT is quick at (and nothing wraps round)
        m = 1 << int(np.ceil(np.log2(n + 512)))
        if m * 3 // 4 >= n + 512:
            m = m * 3 // 4
    fr = np.fft.rfftfreq(m, 1 / SR)
    return np.fft.irfft(np.fft.rfft(x, m) * curve(fr), m)[..., :n]


def lowpass(x, hz, order=2):
    return _shape(x, lambda f: 1.0 / np.sqrt(1.0 + (f / hz) ** (2 * order)))


def highpass(x, hz, order=2):
    return _shape(x, lambda f: (f / hz) ** order / np.sqrt(1.0 + (f / hz) ** (2 * order)))


def bandpass(x, lo, hi, order=2):
    return lowpass(highpass(x, lo, order), hi, order)


def peak(x, hz, db, q=1.0):
    """A bell-shaped boost or cut round hz (q: higher is narrower)."""
    return _shape(x, lambda f: 10 ** (db / 20 * np.exp(-(np.log2(np.maximum(f, 1.0) / hz) * q * 1.4) ** 2)))


def resonate(x, peaks):
    """A body or a vowel: peaks = [(hz, db, q), ...], all in one pass."""
    def curve(f):
        db = np.zeros_like(f)
        lf = np.log2(np.maximum(f, 1.0))
        for hz, gain, q in peaks:
            db += gain * np.exp(-((lf - np.log2(hz)) * q * 1.4) ** 2)
        return 10 ** (db / 20)
    return _shape(x, curve)


# ---------------------------------------------------------------------------------------- effects

def cycles(rate, n):
    """The nearest rate (Hz) that fits a whole number of cycles in n samples, so a wobble loops too."""
    return max(1, round(rate * n / SR)) * SR / n


def echo(x, seconds, feedback=0.4, mix=0.35, pingpong=True, tone=3500.0):
    """Repeats that get quieter and duller, bouncing from side to side."""
    out = x.copy()
    rep, gain, k = x, mix, 0
    d = int(seconds * SR)
    while gain > 0.01 and k < 24:
        rep = lowpass(np.roll(rep, d, axis=-1), tone, 1)
        if pingpong and rep.ndim == 2:
            rep = rep[::-1]
        out = out + gain * rep
        gain *= feedback
        k += 1
    return out


def _warp(x, delay):
    """Read x at (now - delay) samples, delay an array; wraps round."""
    n = x.shape[-1]
    pos = (np.arange(n) - delay) % n
    i = pos.astype(np.int64)
    fr = pos - i
    i %= n
    j = (i + 1) % n
    return x[..., i] * (1 - fr) + x[..., j] * fr


def chorus(x, depth_ms=3.0, rate=0.6, mix=0.5):
    n = x.shape[-1]
    t = np.arange(n) / SR
    r = cycles(rate, n)
    out = np.empty_like(x)
    for c in range(2):
        d = (12.0 + depth_ms * np.sin(2 * np.pi * r * t + c * np.pi / 2)) * SR / 1000
        out[c] = (1 - mix * 0.5) * x[c] + mix * _warp(x[c], d)
    return out


def tremolo(x, rate=5.0, depth=0.5, pan=0.0):
    """The level wavering; with `pan` > 0 it swings from side to side instead (a rotary, an auto-pan)."""
    n = x.shape[-1]
    ph = 2 * np.pi * cycles(rate, n) * np.arange(n) / SR
    out = x * (1.0 - depth * (0.5 + 0.5 * np.sin(ph)) * (1 - pan))
    if pan > 0:
        out = np.stack([out[0] * (1 - pan * depth * (0.5 + 0.5 * np.sin(ph))),
                        out[1] * (1 - pan * depth * (0.5 - 0.5 * np.sin(ph)))])
    return out


def tape(x, wow=1.0, flutter=0.4):
    """An old tape or a tired music box: the pitch drifts slowly (wow) and trembles a little (flutter)."""
    n = x.shape[-1]
    t = np.arange(n) / SR
    d = 90 + 60 * wow * np.sin(2 * np.pi * cycles(0.45, n) * t) + 34 * wow * np.sin(2 * np.pi * cycles(0.77, n) * t + 1.3)
    d += 2.6 * flutter * np.sin(2 * np.pi * cycles(6.3, n) * t)
    return _warp(x, d)


def drive(x, amount=0.5):
    """Warm saturation: rounds the peaks and adds a little grit."""
    g = 1.0 + 6.0 * amount
    m = np.max(np.abs(x)) + 1e-9
    return np.tanh(g * x / m) / np.tanh(g) * m


def crush(x, bits=8, hold=4):
    """An old game's sound chip: fewer steps in level, and in time."""
    m = np.max(np.abs(x)) + 1e-9
    q = 2.0 ** (bits - 1)
    y = np.round(x / m * q) / q * m
    n = y.shape[-1]
    return y[..., (np.arange(n) // hold) * hold]


def duck(x, starts, depth=0.5, release=0.3):
    """Dip x at each start time (seconds) and let it back up: a pad breathing round a kick drum."""
    n = x.shape[-1]
    env = np.zeros(n)
    m = int(release * 3 * SR)
    curve = np.exp(-np.arange(m) / (release * SR)) * np.clip(np.arange(m) / (0.012 * SR), 0, 1)
    for s in starts:
        i = (int(s * SR) + np.arange(m)) % n
        env[i] = np.maximum(env[i], curve)
    return x * (1.0 - depth * env)


def width(x, amount=1.0):
    """0 is mono, 1 leaves it be, over 1 spreads it."""
    mid, side = (x[0] + x[1]) / 2, (x[0] - x[1]) / 2
    return np.stack([mid + amount * side, mid - amount * side])


# ------------------------------------------------------------------------------------------- beds

def noise_loop(n, lo, hi, rng, stereo=True, slope=0.0):
    """Noise between lo and hi Hz, n samples, that loops without a seam (it's built in the frequency domain).
    slope: dB per octave (-3 is pink, -6 brown). RMS is 1; scale it yourself (0.01 to 0.05 is a bed)."""
    fr = np.fft.rfftfreq(n, 1 / SR)
    mag = np.zeros_like(fr)
    ok = fr > 0
    mag[ok] = (1 / (1 + (lo / fr[ok]) ** 6)) * (1 / (1 + (fr[ok] / hi) ** 6)) * (fr[ok] / 1000.0) ** (slope / 6.02)
    ch = []
    for _ in range(2 if stereo else 1):
        y = np.fft.irfft(mag * np.exp(1j * rng.uniform(0, 2 * np.pi, len(fr))), n)
        ch.append(y / (np.sqrt(np.mean(y ** 2)) + 1e-12))
    return np.stack(ch) if stereo else ch[0]


def swell(n, times, rng=None, low=0.2):
    """A slow, looping 0..1 envelope that rises and falls `times` times over the loop, unevenly if rng is given
    (gusts, breaths, waves)."""
    t = np.arange(n) / n
    y = 0.5 - 0.5 * np.cos(2 * np.pi * times * t)
    if rng is not None:
        for k in (max(1, times // 2), times + 1, times * 2 + 1):
            y += 0.35 * np.sin(2 * np.pi * k * t + rng.uniform(0, 6.28))
        y = (y - y.min()) / (y.max() - y.min())
    return low + (1 - low) * y


def place(loop, sig, seconds, gain=1.0, pan=0.0):
    """Add a mono sound into a stereo loop at a time, wrapping round the end."""
    n = loop.shape[1]
    gl, gr = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
    i = int(seconds * SR) % n
    k = 0
    while k < len(sig):
        m = min(len(sig) - k, n - i)
        loop[0, i:i + m] += gain * gl * sig[k:k + m]
        loop[1, i:i + m] += gain * gr * sig[k:k + m]
        k += m
        i = 0
    return loop


# ------------------------------------------------------------------------------------------ rooms

# rt: seconds to die away. pre: seconds before it answers. tone: how bright (Hz). early: how strong the first separate
# reflections are (walls near you). wet: how loud the room is against the dry sound.
ROOMS = {
    "soft":      dict(rt=2.6, pre=0.025, tone=3000, early=0.0, wet=0.9),    # the old one, everywhere until 2026-12
    "dry":       dict(rt=0.25, pre=0.004, tone=5000, early=0.8, wet=0.5),   # right beside you, a small carpeted room
    "parlour":   dict(rt=0.7, pre=0.008, tone=4200, early=0.7, wet=0.7),    # a cosy wooden room
    "club":      dict(rt=1.0, pre=0.012, tone=3200, early=0.5, wet=0.7),    # low ceiling, soft seats
    "hall":      dict(rt=2.2, pre=0.03, tone=5000, early=0.35, wet=0.85),   # a small concert hall
    "cathedral": dict(rt=6.0, pre=0.05, tone=2600, early=0.1, wet=1.1),     # stone, enormous
    "cave":      dict(rt=3.6, pre=0.04, tone=1500, early=0.9, wet=1.0),     # dark, close walls, drips
    "outdoors":  dict(rt=0.9, pre=0.06, tone=2400, early=0.15, wet=0.45),   # hardly a room at all: air, a far treeline
    "canyon":    dict(rt=2.8, pre=0.19, tone=2200, early=1.4, wet=0.9),     # late, separate answers off far walls
    "plate":     dict(rt=1.8, pre=0.0, tone=9000, early=0.0, wet=0.8),      # studio shimmer, bright and dense
    "void":      dict(rt=8.0, pre=0.08, tone=5500, early=0.0, wet=1.2),     # space: a tail that hardly ends
}


def room_ir(rt=2.2, pre=0.03, tone=4000, early=0.3, seed=3, **_):
    """A stereo room: a few separate early reflections, then a tail whose highs die first."""
    rng = np.random.default_rng(int(seed))
    n = int((rt * 1.15 + pre + 0.1) * SR)
    t = np.arange(n) / SR
    after = np.maximum(t - pre, 0)
    chans = []
    for _ in range(2):
        noise = rng.standard_normal(n)
        lo = lowpass(noise, tone * 0.3, 1)
        hi = lowpass(noise - lo, tone, 2)
        ir = lo * np.exp(-6.91 * after / rt) + 0.75 * hi * np.exp(-6.91 * after / (rt * 0.5))
        ir *= np.clip(after / min(0.03, 0.05 * rt + 0.002), 0, 1)
        ir /= np.sqrt(np.sum(ir ** 2)) + 1e-12
        spread = max(pre, 0.012)
        for k in range(6):
            at = int((pre * 0.6 + spread * (0.35 * k + rng.uniform(0.05, 0.3))) * SR)
            if early > 0 and at + 40 < n:
                ir[at:at + 40] += early * 0.32 * 0.72 ** k * rng.choice((-1, 1)) * np.hanning(40) / 4.0
        chans.append(ir)
    return np.stack(chans)


def reverb(x, ir):
    """Convolve a loop with a room, wrapping round the end."""
    n = x.shape[1]
    if ir.shape[1] > n:
        ir = ir[:, :n]
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir, n), n)


# --------------------------------------------------------------------------------------- loudness

def loudness(x, gate=True):
    """How loud a loop (or one voice of it) SOUNDS, in LUFS-like dB: K-weighted, and measured only while it is actually
    playing, so a voice with a few notes and a lot of rests is judged by its notes."""
    if x.ndim == 1:
        x = np.stack([x, x]) / np.sqrt(2)
    k = _shape(x, lambda f: (f / 60.0) ** 2 / (1 + (f / 60.0) ** 2) * (1 + 0.585 * (f / 1500.0) ** 2 / (1 + (f / 1500.0) ** 2)))
    size = int(0.4 * SR)
    m = max(1, k.shape[1] // size)
    p = np.array([np.mean(k[:, i * size:(i + 1) * size] ** 2) * 2 for i in range(m)]) + 1e-14
    if gate:
        p = p[10 * np.log10(p) > -70]
        if len(p) == 0:
            return -99.0
        p = p[p > np.mean(p) * 0.1]
    return float(-0.691 + 10 * np.log10(np.mean(p)))


def limit(x, ceiling=0.89):
    """Hold the few highest peaks under the ceiling, smoothly, so a track with drums can be as loud as one without."""
    n = x.shape[1]
    b = 64
    m = -(-n // b)
    a = np.abs(x).max(axis=0)
    blocks = np.pad(a, (0, m * b - n)).reshape(m, b).max(axis=1)
    g = np.minimum(1.0, ceiling / (blocks + 1e-9))
    held = g.copy()
    for k in range(1, 5):   # hold each dip a few blocks either side, then smooth it
        held = np.minimum(held, np.minimum(np.roll(g, k), np.roll(g, -k)))
    win = np.hanning(9)[1:-1]
    win /= win.sum()
    s = sum(w * np.roll(held, i - 3) for i, w in enumerate(win))
    env = np.interp(np.arange(n), (np.arange(m) + 0.5) * b, s, period=m * b)
    return np.clip(x * env, -ceiling, ceiling)
