#!/usr/bin/env python3
"""Render Hollowsong's living sounds (docs/worlds/hollowsong.md) to short .ogg files in assets/audio/.

  hs_harp_<i>.ogg   the seven WIND-HARPS strung across the canyon: a plucked string that the wind then takes up,
                    so the note blooms into a soft airy ring of its own overtones before it dies away
  hs_hum_<i>.ogg    the "hum" gesture, sat on the Choir's ledges (gen_chimes.py's hum)

Every note is from E minor pentatonic (E G A B D), inside E dorian, the key of Hollowsong's music
(tools/music/scores/hollowsong.score), so anything played together by anyone sounds right. The synth is numpy
only, like gen_music.py and gen_chimes.py (whose hum and writer this reuses); ffmpeg with libvorbis makes the .ogg.
The .ogg files are committed, so the game never needs Python. Run `godot --headless --path gates-of-elyra --import`
after regenerating.

Run from anywhere:  python3 gates-of-elyra/tools/gen_hollowsong_sounds.py [--wav]
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import gen_chimes as gc  # noqa: E402

# E4 G4 A4 B4 D5 E5 G5: one harp per note, west to east across the canyon (low at the landing, high at the bend)
HARPS = [64, 67, 69, 71, 74, 76, 79]
# a hum on the ledges sits low: E3, G3, B3
HUMS = [52, 55, 59]


def harp(midi, seconds=4.2):
    """A wind-harp: a soft pluck (bright harmonics dying fast), then the wind takes the string, so its upper
    partials swell back in, gently beating, and everything fades."""
    f = gc.hz(midi)
    t = np.arange(int(gc.SR * seconds)) / gc.SR
    y = np.zeros_like(t)
    for k, (amp, decay) in enumerate([(1.0, 1.6), (0.45, 0.9), (0.28, 0.6), (0.16, 0.4), (0.08, 0.25)], start=1):
        y += amp * np.sin(2 * np.pi * f * k * t) * np.exp(-t / decay)
    # the wind: harmonics 2 and 3 come back as a slow airy swell, a hair out of tune so they shimmer
    swell = np.clip((t - 0.25) / 1.1, 0.0, 1.0) * np.exp(-np.clip(t - 1.35, 0.0, None) / 1.1)
    y += 0.20 * swell * (np.sin(2 * np.pi * f * 2.004 * t) + 0.7 * np.sin(2 * np.pi * f * 2.996 * t))
    attack = np.clip(t / 0.006, 0.0, 1.0)
    tail = np.clip((seconds - t) / 0.4, 0.0, 1.0)
    return y * attack * tail


def main(argv):
    keep_wav = "--wav" in argv
    os.makedirs(gc.OUT, exist_ok=True)
    for i, m in enumerate(HARPS):
        gc.write("hs_harp_%d" % i, harp(m), keep_wav)
    for i, m in enumerate(HUMS):
        gc.write("hs_hum_%d" % i, gc.hum(m), keep_wav)


if __name__ == "__main__":
    main(sys.argv[1:])
