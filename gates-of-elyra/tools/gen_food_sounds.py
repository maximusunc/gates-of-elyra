#!/usr/bin/env python3
"""The small sounds of eating (mechanics/items/eat.gd, treat.gd): a bite and a sip, as .ogg files in assets/audio/.
numpy and ffmpeg only, like gen_chimes.py; the files are committed. Run:  python3 gates-of-elyra/tools/gen_food_sounds.py
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "audio")
SR = 44100
RNG = np.random.default_rng(7)


def t_for(s):
    return np.arange(int(s * SR)) / SR


def band(y, lo, hi):
    f = np.fft.rfft(y)
    hz = np.fft.rfftfreq(len(y), 1.0 / SR)
    f *= np.clip((hz - lo * 0.6) / (lo * 0.4), 0, 1) * np.clip((hi * 1.6 - hz) / (hi * 0.6), 0, 1)
    return np.fft.irfft(f, len(y))


def bite():
    """A crisp little crunch: a few grains of noise close together, then softer chewing."""
    t = t_for(0.42)
    y = np.zeros_like(t)
    for at, a, d in ((0.0, 1.0, 0.018), (0.028, 0.7, 0.012), (0.055, 0.5, 0.016), (0.2, 0.35, 0.025), (0.3, 0.25, 0.025)):
        u = np.clip(t - at, 0, None)
        y += a * band(RNG.standard_normal(len(t)), 900, 4200) * np.exp(-u / d) * (t >= at)
    return y


def sip():
    """A soft draw of air through a warm drink, and a small swallow."""
    t = t_for(0.62)
    env = np.sin(np.pi * np.clip(t / 0.36, 0, 1)) ** 2
    y = band(RNG.standard_normal(len(t)), 1200, 3400) * env * (0.55 + 0.45 * np.sin(2 * np.pi * 23 * t)) * 0.55
    u = np.clip(t - 0.44, 0, None)
    y += 0.8 * np.sin(2 * np.pi * np.cumsum(150 + 260 * np.clip(u / 0.07, 0, 1)) / SR) * np.exp(-u / 0.05) * (t >= 0.44) \
        * np.clip(u / 0.004, 0, 1)
    return y


def write(name, y):
    y = y / np.max(np.abs(y)) * 0.6
    y[-200:] *= np.linspace(1, 0, 200)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, name + ".wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((y * 32767).astype("<i2").tobytes())
        ogg = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg],
                       check=True)
    print("wrote", name)


write("food_bite", bite())
write("food_sip", sip())
