#!/usr/bin/env python3
"""Render Drifthallow's living sounds (docs/worlds/drifthallow.md) to short .ogg files in assets/audio/.

  dh_ice_sing_<i>.ogg   GLASSWATER SINGING: the sound a big sheet of lake ice really makes when the cold tightens it.
                        A crack far off sends a ripple through the ice, and because high notes travel through ice
                        faster than low ones, it arrives as a long falling whistle ("peeoo"), with a soft thud
                        under it and a ringing tail. Three takes, each a different length and pitch.

The synth is numpy only, like gen_chimes.py (whose writer this reuses); ffmpeg with libvorbis makes the .ogg. The
.ogg files are committed, so the game never needs Python. Run `godot --headless --path gates-of-elyra --import`
after regenerating.

Run from anywhere:  python3 gates-of-elyra/tools/gen_drifthallow_sounds.py [--wav]
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import gen_chimes as gc  # noqa: E402

# (seconds, start Hz, end Hz, sweep time, seed): three songs of the ice
SONGS = [(3.4, 2600.0, 180.0, 1.3, 1), (4.2, 1900.0, 140.0, 1.9, 2), (2.8, 3200.0, 260.0, 0.9, 3)]


def ice_sing(seconds, f0, f1, sweep, seed):
    rng = np.random.default_rng(seed)
    t = np.arange(int(gc.SR * seconds)) / gc.SR
    # the falling whistle: the frequency drops exponentially, then holds low and rings out
    k = np.clip(t / sweep, 0.0, 1.0)
    f = f0 * (f1 / f0) ** (k ** 0.6)
    phase = 2 * np.pi * np.cumsum(f) / gc.SR
    y = np.sin(phase) * np.exp(-t / (sweep * 1.1)) * np.clip(t / 0.01, 0.0, 1.0)
    # an echo of it a moment later, quieter (the far shore)
    d = int(gc.SR * 0.21)
    y2 = np.zeros_like(y)
    y2[d:] = 0.34 * y[:-d]
    y += y2
    # a soft thud under it: low and short
    y += 0.55 * np.sin(2 * np.pi * 48 * t) * np.exp(-t / 0.18)
    # the ice ringing after: a few faint inharmonic partials of the low end, slowly dying
    for r, a in [(1.0, 0.16), (2.31, 0.08), (3.7, 0.04)]:
        y += a * np.sin(2 * np.pi * f1 * r * t + rng.uniform(0, 6)) * np.exp(-t / 1.4) * np.clip((t - sweep * 0.6) / 0.3, 0.0, 1.0)
    # a breath of hiss at the crack itself
    y += 0.05 * rng.standard_normal(len(t)) * np.exp(-t / 0.05)
    y *= np.clip((seconds - t) / 0.5, 0.0, 1.0)
    return y


def main(argv):
    keep_wav = "--wav" in argv
    os.makedirs(gc.OUT, exist_ok=True)
    for i, s in enumerate(SONGS):
        gc.write("dh_ice_sing_%d" % i, ice_sing(*s), keep_wav)


if __name__ == "__main__":
    main(sys.argv[1:])
