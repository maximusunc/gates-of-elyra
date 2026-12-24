#!/usr/bin/env python3
"""Bakes Thimblewick as an ant would see it (assets/sprites/ant/, three texels a game px). Needs numpy, scipy and Pillow.
    python3 gates-of-elyra/tools/gen_thimblewick_ant.py [name ...]"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from antart import land
from antart.ant import *          # noqa: F401,F403

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sprites", "ant")
VIOLET = (0.62, 0.36, 1.00); ELECTRIC = (0.30, 0.52, 1.00); PALE = (0.86, 0.84, 1.00); INK = (0.13, 0.05, 0.36); HOT = (1.00, 0.36, 0.86)


def grass(name, seed, n, w, h, wide):
    """A tuft: blades out of one crown, the back ones upright and dark, the front ones arching over, short shoots round the foot."""
    s = Sheet(w, h, foot=7, seed=seed)
    r = np.random.default_rng(seed)
    for i in range(n):
        k = i / max(n - 1, 1)
        o = (-1 if i % 2 else 1) * r.uniform(0.15, 1.0) * (0.45 + 0.55 * k)
        top = (h - 14) * (1.0 - 0.46 * k * r.uniform(0.6, 1.0)) * r.uniform(0.86, 1.0)
        x0 = o * w * 0.055 + r.normal() * 2.0
        reach = o * w * 0.44
        arch = abs(o) * r.uniform(0.10, 0.42)
        blade(s, bend(x0, r.uniform(-4, 3) - 2 * k, reach, top, -reach * 0.30, n=30, droop=top * arch), wide * r.uniform(0.6, 1.15), sun=0.22 + 0.72 * k * r.uniform(0.55, 1.15), seed=seed + i, tip=1.0)
    for i in range(9):
        o = r.uniform(-1, 1)
        blade(s, bend(o * w * 0.12, r.uniform(-5, 0), o * w * 0.12 + o * 26 + r.normal() * 5, r.uniform(22, 62), -o * 5, n=10, droop=8 * abs(o)), wide * 0.42, sun=r.uniform(0.3, 0.75), seed=seed + 40 + i)
    s.save(f"{OUT}/{name}@3x.png")


def clover(name, seed, h, lucky=False):
    w = 170
    s = Sheet(w, h, seed=seed)
    top = h - 40
    stem(s, bend(0, -2, 4, top, 7), 5.5, hairs=0.5)
    n = 4 if lucky else 3
    heads = [(-62, 8), (60, 14), (2, -34)] if not lucky else [(-62, 10), (62, 12), (-26, -34), (34, -32)]
    for i, (x, y) in enumerate(heads):
        for side in (1, -1):                            # each leaflet is two halves, folded along the middle
            leaf(s, (4, top), (4 + x + side * (8 if abs(x) > 30 else 15), top + y - side * (8 if abs(x) > 30 else 0)), 44, sun=0.62 + 0.16 * side + 0.08 * i, mark=(0.72, 0.80, 1.0))
    s.save(f"{OUT}/{name}@3x.png")


def tall(name, seed, w, h, stemw, head, hairs=0.4, leaves=(), lean=9):
    s = Sheet(w, h, seed=seed)
    line_ = bend(0, -2, head[0], head[1], lean)
    for y, side, L, wd in leaves:
        k = np.argmin(abs(line_[:, 1] - y))
        p = line_[k]
        blade(s, bend(p[0], p[1], p[0] + side * L, p[1] + L * 0.42, 0, droop=L * 0.28), wd, sun=0.75, veins=3)
    stem(s, line_, stemw, hairs=hairs)
    return s


def daisy():
    s = tall("daisy", 11, 150, 300, 7, (6, 236), leaves=[(60, -1, 50, 15), (104, 1, 46, 13)])
    flower(s, (6, 240), 58, 19, 0.30, [(0, INK), (0.36, (0.22, 0.10, 0.62)), (0.52, VIOLET), (0.72, PALE), (1, (0.97, 0.98, 1.0))], squash=0.62, seed=11, heart=0.27)
    s.save(f"{OUT}/daisy@3x.png")


def poppy():
    s = tall("poppy", 12, 150, 270, 5, (-6, 214), hairs=1.3, leaves=[(46, 1, 40, 14)], lean=-10)
    flower(s, (-6, 218), 56, 5, 1.20, [(0, (0.95, 0.95, 0.5)), (0.2, (0.05, 0.02, 0.16)), (0.42, (0.16, 0.03, 0.30)), (0.7, (0.46, 0.08, 0.52)), (1, (0.98, 0.30, 0.62))], squash=0.66,
           seed=12, heart=0.20, rows=1, lines=17, heart_color=(0.55, 0.85, 0.70), turn=0.3)
    s.save(f"{OUT}/poppy@3x.png")


def cosmos():
    s = tall("cosmos", 13, 140, 310, 4.5, (8, 252), leaves=[(70, -1, 44, 5), (76, 1, 40, 5), (130, -1, 38, 5), (138, 1, 34, 4)])
    flower(s, (8, 254), 52, 8, 0.74, [(0, HOT), (0.26, HOT), (0.40, INK), (0.52, ELECTRIC), (0.8, (0.50, 0.72, 1.0)), (1, (0.80, 0.92, 1.0))], squash=0.6, seed=13, rows=1, notch=0.5, heart=0.2, lines=9, turn=0.2)
    s.save(f"{OUT}/cosmos@3x.png")


def sunflower(name, seed, tint):
    s = tall(name, seed, 330, 470, 17, (0, 350), hairs=1.2, leaves=[], lean=12)
    for (y, side) in ((120, -1), (190, 1)):
        leaf(s, (side * 6, y), (side * 128, y + 46), 78, sun=0.72, cup=-side * 8)
    flower(s, (0, 352), 128, 21, 0.34, [(0, INK), (0.42, INK), (0.60, tint), (0.76, (0.98, 0.82, 0.36)), (1, (1.0, 0.95, 0.62))], squash=0.72, seed=seed, heart=0.40, heart_color=(0.42, 0.24, 0.62), lines=9)
    s.save(f"{OUT}/{name}@3x.png")


def dandelion():
    s = tall("dandelion", 14, 160, 310, 6, (4, 236), hairs=0.0, leaves=[(14, -1, 58, 17), (12, 1, 60, 18)])
    r = np.random.default_rng(14)
    c = np.array([4.0, 240.0]); R = 56
    X, Y = s.X - c[0], s.Y - c[1]
    d = np.hypot(X, Y) / R
    full = (slice(None), slice(None))
    s.lay(full, np.broadcast_to(np.array([0.72, 0.80, 1.0]), s.rgb.shape).copy(), 0.30 * ss(1.02, 0.86, d) * (0.45 + 0.55 * ss(0.2, 1.0, d)))
    for i in range(130):
        th = r.random() * 2 * np.pi; k = np.sqrt(r.random()) * 0.96
        p = c + R * k * np.array([np.cos(th), np.sin(th)])
        q = c + R * 0.14 * np.array([np.cos(th), np.sin(th)])
        line(s, [q, p], 0.30, (0.66, 0.72, 0.95), 0.55)
        for j in range(9):
            a = th + (j - 4) * 0.42 + r.normal() * 0.08
            L = 8 * (1.1 - 0.4 * k)
            line(s, [p, p + L * np.array([np.cos(a), np.sin(a)])], 0.30, (0.95, 0.97, 1.0), 0.75)
    flower(s, tuple(c), 9, 9, 0.5, [(0, (0.35, 0.22, 0.4)), (1, (0.6, 0.5, 0.75))], squash=0.9, heart=0.5, heart_color=(0.6, 0.45, 0.6), rows=1)
    s.save(f"{OUT}/dandelion@3x.png")


def bells(name, seed, h, n, big, color, throat, both):
    s = Sheet(130, h, seed=seed)
    line_ = bend(0, -2, 10 if both else 26, h - 22, 6, droop=0 if both else 26)
    for side in (-1, 1):
        blade(s, bend(0, -2, side * 48, 92, -side * 8, droop=22), 13, sun=0.7)
    stem(s, line_, 6, hairs=0.3)
    for i in range(n):
        t = 0.40 + 0.57 * i / n
        k = int(t * (len(line_) - 1)); p = line_[k]
        size = big * (1.12 - 0.72 * i / n)
        side = (-1 if i % 2 else 1) if both else 1
        a = np.array([side * 0.62, -0.78]); a /= np.hypot(*a)
        bell(s, p + np.array([side * 2, 0]), a, size, color, throat, seed + i)
    s.save(f"{OUT}/{name}@3x.png")


def bell(s, at, way, L, color, throat, seed):
    n = np.array([way[1], -way[0]])
    b = s.box(at[0] - L * 1.4, at[1] - L * 1.5, at[0] + L * 1.4, at[1] + L * 0.6)
    dx, dy = s.X[b] - at[0], s.Y[b] - at[1]
    t = (dx * way[0] + dy * way[1]) / L; v = dx * n[0] + dy * n[1]
    half = L * (0.16 + 0.22 * ss(0, 0.4, t) + 0.16 * ss(0.75, 1.0, t))
    edge = 1.0 + 0.09 * np.cos(v / L * 16)
    a = np.clip((half - np.abs(v)) * PX * 0.8 + 0.5, 0, 1) * np.clip((edge - t) * L * PX + 0.5, 0, 1) * (t > 0)
    q = v / half
    c = np.asarray(color)[None, None] * (0.42 + 0.72 * np.exp(-((q + 0.25) / 0.55) ** 2) + 0.18 * (0.5 - 0.5 * np.cos(q * 9)))[..., None]
    c = mix(c, np.array([0.93, 0.95, 1.0]), ss(0.80, 1.05, t) * 0.55)
    s.lay(b, np.clip(c, 0, 1), a)
    e = np.hypot((t - 1.0) * L / (0.17 * L), v / (0.40 * L))                 # its mouth, and the dots leading in
    m = np.clip((1 - e) * 4, 0, 1)
    spots = ss(0.25, 0.6, np.cos(v * 2.6) * np.cos((t - 1) * L * 2.6))
    s.lay(b, mix(np.broadcast_to(np.array(INK), c.shape), np.asarray(throat), np.clip(0.25 + spots, 0, 1)), m)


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
    s.save(f"{OUT}/{name}@3x.png", dark_foot=60)


ALL = {
    "grass0": lambda: grass("grass0", 1, 8, 190, 330, 12), "grass1": lambda: grass("grass1", 2, 6, 170, 400, 13), "grass2": lambda: grass("grass2", 3, 10, 210, 250, 10),
    "clover0": lambda: clover("clover0", 4, 190), "clover1": lambda: clover("clover1", 5, 150, True),
    "daisy": daisy, "poppy": poppy, "cosmos": cosmos, "dandelion": dandelion,
    "great_gold": lambda: sunflower("great_gold", 15, (0.98, 0.55, 0.30)), "great_ember": lambda: sunflower("great_ember", 16, (0.95, 0.30, 0.45)),
    "foxglove": lambda: bells("foxglove", 17, 320, 13, 30, (0.86, 0.34, 0.92), (0.80, 1.0, 0.65), True), "bluebell": lambda: bells("bluebell", 18, 230, 8, 25, (0.30, 0.55, 1.0), (0.95, 0.9, 1.0), False),
    "picket0": lambda: picket("picket0", 20), "picket1": lambda: picket("picket1", 24), "picket2": lambda: picket("picket2", 28, moss=1), "picket_lean": lambda: picket("picket_lean", 33, lean=7),
    "soil": lambda: land.soil(f"{OUT}/soil.png"), "sand": lambda: land.sand(f"{OUT}/sand.png"), "far": lambda: land.far_garden(f"{OUT}/far.png"),
    "cup": lambda: land.cup(f"{OUT}/cup@3x.png"), "dew": lambda: land.dew(f"{OUT}/dew@3x.png"),
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    from concurrent.futures import ProcessPoolExecutor
    names = sys.argv[1:] or list(ALL)
    if len(names) == 1:
        ALL[names[0]]()
    else:
        import subprocess
        ps = []
        for n in names:
            ps.append(subprocess.Popen([sys.executable, os.path.abspath(__file__), n]))
            if len(ps) >= 4:
                ps.pop(0).wait()
        for p in ps:
            p.wait()
