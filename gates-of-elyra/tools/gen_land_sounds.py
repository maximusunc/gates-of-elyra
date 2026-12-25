#!/usr/bin/env python3
"""The hammer's tink and the net's swish: two tiny .ogg files in assets/audio/, numpy only, made as the chimes are
(tools/gen_chimes.py).

  python3 gates-of-elyra/tools/gen_land_sounds.py
"""
import numpy as np

from gen_chimes import SR, write


def tink():
    """A small clear strike of metal on stone: a knock underneath, a ring on top."""
    t = np.arange(int(SR * 0.45)) / SR
    ring = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in
               ((1320.0, 1.0, 0.11), (2140.0, 0.5, 0.07), (3390.0, 0.3, 0.04)))
    knock = np.random.default_rng(3).standard_normal(len(t)) * np.exp(-t / 0.006) * 0.9 + np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.03) * 0.8
    x = (ring + knock) * np.minimum(1.0, t / 0.001)
    return x / np.max(np.abs(x)) * 0.6


def swish():
    """Air through a net: hushed noise that rises and falls, brighter in the middle of the swing."""
    n = int(SR * 0.34)
    t = np.arange(n) / SR
    noise = np.random.default_rng(5).standard_normal(n)
    out, low, lower = np.zeros(n), 0.0, 0.0
    for i in range(n):
        k = 0.06 + 0.28 * np.sin(np.pi * i / n) ** 2
        low += k * (noise[i] - low)
        lower += 0.03 * (low - lower)
        out[i] = low - lower
    out *= np.sin(np.pi * np.minimum(1.0, t / t[-1])) ** 1.6
    return out / np.max(np.abs(out)) * 0.45


if __name__ == "__main__":
    write("land_tink", tink(), False)
    write("land_swish", swish(), False)
