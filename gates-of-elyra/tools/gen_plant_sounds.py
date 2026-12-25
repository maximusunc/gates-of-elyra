#!/usr/bin/env python3
"""The plant tools' two sounds, as short .ogg files in assets/audio/ (numpy and ffmpeg, like gen_chimes.py).

  pt_snip.ogg   one long snip: blades drawing softly through a stem, closing with a small click (1.2 s)
  pt_pour.ogg   water from a rose: a soft patter that loops

Run from anywhere:  python3 gates-of-elyra/tools/gen_plant_sounds.py
"""
import numpy as np

from gen_chimes import SR, write


def smooth(x, n):
    return np.convolve(x, np.ones(n) / n, mode="same")


def snip(seconds=1.2):
    r = np.random.default_rng(7)
    t = np.arange(int(SR * seconds)) / SR
    noise = r.standard_normal(len(t))
    hiss = smooth(noise, 3) - smooth(noise, 14)               # a papery band
    grain = 0.65 + 0.35 * np.sin(2 * np.pi * (26 + 8 * t) * t)      # the fibres giving, a little faster as it goes
    env = np.clip(t / 0.12, 0, 1) * np.clip((seconds - 0.06 - t) / 0.08, 0, 1) * (0.55 + 0.45 * t / seconds)
    y = hiss * grain * env
    k = t - (seconds - 0.07)                                  # the blades meet
    click = np.where(k >= 0, np.sin(2 * np.pi * 2600 * k) * np.exp(-k / 0.008), 0.0)
    return y + 0.7 * click


def pour(seconds=1.6):
    r = np.random.default_rng(11)
    n = int(SR * seconds)
    noise = r.standard_normal(n)
    y = (smooth(noise, 6) - smooth(noise, 40)) * 0.5
    for _ in range(150):                                      # drops
        at = r.integers(0, n)
        k = np.arange(int(SR * 0.025)) / SR
        f = r.uniform(900, 2400)
        d = np.sin(2 * np.pi * (f + 9000 * k) * k) * np.exp(-k / 0.006) * r.uniform(0.15, 0.6)
        idx = (at + np.arange(len(k))) % n                    # wrapped, so the loop has no seam
        y[idx] += d
    return y


if __name__ == "__main__":
    write("pt_snip", snip(), False)
    write("pt_pour", pour(), False)
