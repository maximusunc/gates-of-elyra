#!/usr/bin/env python3
"""The water tools' little sounds (docs/shops-kit.md), rendered to short .ogg files in assets/audio/. numpy only, with
ffmpeg (libvorbis) for the .ogg; the files are committed, so the game never needs Python.

  water_swish.ogg  grit and water going round a pan
  water_plop.ogg   something going into the water (a crab pot, a magnet)
  water_haul.ogg   a pot coming up, streaming
  water_tug.ogg    the magnet's pull through the string
  water_clank.ogg  iron meeting the magnet
  water_glint.ogg  something bright in the pan

Run from anywhere:  python3 gates-of-elyra/tools/gen_water_sounds.py
"""
import os
import subprocess
import wave

import numpy as np

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio"))
SR = 44100
RNG = np.random.default_rng(7)


def t_for(seconds):
    return np.arange(int(SR * seconds)) / SR


def band(y, lo, hi):
    f = np.fft.rfft(y)
    hz = np.fft.rfftfreq(len(y), 1.0 / SR)
    f *= np.clip((hz - lo * 0.6) / (lo * 0.4), 0, 1) * np.clip((hi * 1.6 - hz) / (hi * 0.6), 0, 1)
    return np.fft.irfft(f, len(y))


def noise(t, lo, hi):
    return band(RNG.standard_normal(len(t)), lo, hi)


def drop(t, at, f0, f1, decay):
    """A water drop: a sine that bends upward as it dies."""
    u = np.clip(t - at, 0, None)
    f = f0 + (f1 - f0) * np.clip(u / decay, 0, 1)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-u / decay) * (t >= at)


def ring(t, f, partials):
    return sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / d) for r, a, d in partials)


def swish():
    t = t_for(0.55)
    env = np.sin(np.pi * t / t[-1]) ** 2
    grit = noise(t, 2500, 7000) * (np.abs(noise(t, 20, 45)) > 0.012)
    return noise(t, 350, 1500) * env + 0.35 * grit * env


def plop():
    t = t_for(0.6)
    return drop(t, 0.0, 190, 560, 0.09) + 0.25 * noise(t, 700, 3500) * np.exp(-t / 0.08) + 0.3 * drop(t, 0.17, 600, 1300, 0.04)


def haul():
    t = t_for(1.3)
    y = noise(t, 600, 3000) * np.exp(-((t - 0.15) / 0.22) ** 2) * 0.5
    for at in (0.3, 0.45, 0.56, 0.74, 0.98):
        y += 0.5 * drop(t, at, 500 + 400 * RNG.random(), 1400, 0.045)
    return y


def tug():
    t = t_for(0.22)
    return ring(t, 150.0, [(1.0, 1.0, 0.05), (2.3, 0.3, 0.03)]) * np.clip(t / 0.006, 0, 1)


def clank():
    t = t_for(1.1)
    return ring(t, 620.0, [(1.0, 1.0, 0.35), (2.4, 0.6, 0.22), (3.9, 0.35, 0.12), (6.1, 0.15, 0.06)]) \
        + 0.4 * noise(t, 1500, 5000) * np.exp(-t / 0.015)


def glint():
    t = t_for(1.0)
    one = ring(t, 1318.5, [(1.0, 1.0, 0.28), (2.0, 0.2, 0.12)])
    u = np.clip(t - 0.12, 0, None)
    two = np.sin(2 * np.pi * 1760.0 * u) * np.exp(-u / 0.35) * (t >= 0.12)
    return (one + two) * np.clip(t / 0.003, 0, 1)


def write(name, y):
    y = y * np.clip((len(y) - np.arange(len(y))) / (SR * 0.01), 0, 1)
    y = y / np.max(np.abs(y)) * 0.7
    wav = os.path.join(OUT, name + ".wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "3",
                    os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(wav)
    print("wrote", name + ".ogg")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for fn in (swish, plop, haul, tug, clank, glint):
        write("water_" + fn.__name__, fn())
