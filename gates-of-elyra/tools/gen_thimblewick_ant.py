#!/usr/bin/env python3
"""Paints the few pictures Thimblewick's 3D garden wears (assets/ant3d/): its soil, its sand, the fence's old paint and the garden
far off. Everything else there is made by the game itself (scripts/presentation/ant3d/). Needs numpy, scipy and Pillow.
    python3 gates-of-elyra/tools/gen_thimblewick_ant.py [name ...]"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from antart import land
from antart.ant import *          # noqa: F401,F403

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ant3d")


def picket(name, seed, lean=0.0, moss=0.0):
    """A picket is a cliff of old paint: chalk-blue, split along the grain, with green in the cracks."""
    w, h = 26, 190
    s = Sheet(w, h, foot=3, seed=seed)
    X = s.X - lean * np.clip(s.Y, 0, None) / h; Y = s.Y
    half = np.where(Y > h - 28, 6.4 * np.clip((h - 12 - Y) / 16, 0, 1), 6.4)
    a = np.clip((half - np.abs(X)) * PX + 0.5, 0, 1) * (Y > -3)
    r = np.random.default_rng(seed)
    grain = np.zeros_like(X)
    for i in range(9):
        x0 = r.uniform(-6, 6); f = r.uniform(0.02, 0.05); p = r.uniform(0, 6)
        grain += np.exp(-((X - x0 - 0.8 * np.sin(Y * f + p)) / 0.28) ** 2) * ss(0.35, 0.65, noise(s.H, s.W, 60, seed + i)) * r.uniform(0.3, 1)
    worn = ss(0.70, 0.78, noise(s.H, s.W, 26, seed + 30) * 0.7 + s.grain * 0.3)
    c = mix(np.array([0.50, 0.58, 0.86]), np.array([0.90, 0.93, 1.0]), np.clip(ss(-6, 3, X) * 0.75 + (s.grain - 0.5) * 0.35, 0, 1))
    c = mix(c, np.array([0.26, 0.24, 0.40]), worn * 0.7)
    c = mix(c, np.array([0.13, 0.14, 0.30]), np.clip(grain, 0, 1) * 0.65)
    c = mix(c, np.array([1.0, 1.0, 1.0]), np.exp(-((half - X) / 0.7) ** 2) * 0.7)
    c = mix(c, np.array([0.16, 0.16, 0.38]), np.exp(-((half + X) / 1.0) ** 2) * 0.75)
    g = ss(0.45, 0.75, noise(s.H, s.W, 14, seed + 50) + (0.5 - Y / 60) * 0.8 + moss * 0.4)
    c = mix(c, mix(np.array(MID), np.array(LIT), s.grain), g * 0.85)
    for y in (46, 138):
        c = mix(c, c * 0.45, np.exp(-((Y - y + 9) / 2.2) ** 2) * 0.8)
        nail = np.hypot(X, Y - y)
        c = mix(c, np.array([0.12, 0.10, 0.22]), np.clip(1.6 - nail, 0, 1))
    s.lay((slice(None), slice(None)), np.clip(c, 0, 1), a)
    s.save(f"{OUT}/{name}.png", dark_foot=60)


ALL = {
    "picket0": lambda: picket("picket0", 20), "picket1": lambda: picket("picket1", 24), "picket2": lambda: picket("picket2", 28, moss=1),
    "soil": lambda: land.soil(f"{OUT}/soil.png"), "sand": lambda: land.sand(f"{OUT}/sand.png"), "far": lambda: land.far_garden(f"{OUT}/far.png"),
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or list(ALL):
        ALL[name]()
