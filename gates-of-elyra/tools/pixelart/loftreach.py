"""
Loftreach's item icons, in the bag and on the item bar: the kite the wind brought down, a tuft of cloudwool, your own kite and a folded paper bird. The world itself
is an oil painting (tools/oilpaint/); item icons are pixel art in every world. Drawn on nocthollow.py's Canvas. Deterministic: re-running reproduces the PNGs
byte for byte. Baked by tools/gen_loftreach.py.
"""

import math
import random

from nocthollow import Canvas

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
WASH = ((0.70, 0.66, 0.62), (0.90, 0.88, 0.84), (1.00, 0.99, 0.95))   # whitewash
WOOD = ((0.36, 0.26, 0.18), (0.56, 0.42, 0.28), (0.78, 0.62, 0.42))
KITE_RED = ((0.62, 0.20, 0.18), (0.94, 0.40, 0.32), (1.00, 0.70, 0.58))
KITE_YEL = ((0.74, 0.54, 0.12), (0.98, 0.80, 0.26), (1.00, 0.94, 0.62))
CLOUDW = ((0.74, 0.80, 0.92), (0.92, 0.95, 1.00), (1.00, 1.00, 1.00))


def _lost_kite(c, ox=0, oy=0, k=1.0):
    """A diamond kite lying tilted in the grass, red and yellow quarters, its tail in a loose tangle."""
    top, right, bot, left = (ox + 9 * k, oy + 1 * k), (ox + 19 * k, oy + 7 * k), (ox + 13 * k, oy + 19 * k), (ox + 2 * k, oy + 10 * k)
    mid = (ox + 11 * k, oy + 9 * k)
    c.poly([top, right, mid], lambda x, y, dx, dy: c.put(x, y, KITE_RED[2] if dy < -1 else KITE_RED[1]))
    c.poly([right, bot, mid], lambda x, y, dx, dy: c.put(x, y, KITE_YEL[1]))
    c.poly([bot, left, mid], lambda x, y, dx, dy: c.put(x, y, KITE_RED[0]))
    c.poly([left, top, mid], lambda x, y, dx, dy: c.put(x, y, KITE_YEL[2]))
    c.line(top, bot, lambda x, y, dx, dy: c.put(x, y, WOOD[1], solid=False))
    c.line(left, right, lambda x, y, dx, dy: c.put(x, y, WOOD[1], solid=False))
    # the tail, looping off through the grass, with little bows
    pts = [bot]
    for i in range(1, 7):
        pts.append((bot[0] + i * 2.0 * k + math.sin(i * 1.7) * 2.0 * k, bot[1] + math.cos(i * 1.3) * 1.5 * k + 1))
    for a, b in zip(pts, pts[1:]):
        c.line(a, b, lambda x, y, dx, dy: c.put(x, y, WASH[1], solid=False))
    for i, p in enumerate(pts[2::2]):
        col = (KITE_YEL if i % 2 else KITE_RED)[1]
        c.put(int(p[0]), int(p[1]), col)
        c.put(int(p[0]) + 1, int(p[1]), col)


def lost_kite_icon():
    c = Canvas(18, 18)
    _lost_kite(c, 0, 0, 0.8)
    c.outline()
    return c.img


def _wool(c, cx, cy, w, h, seed):
    rng = random.Random(seed)
    lobes = [(cx + rng.uniform(-w * 0.32, w * 0.32), cy + rng.uniform(-h * 0.2, h * 0.15), rng.uniform(h * 0.32, h * 0.5)) for _ in range(5)]
    for y in range(c.h):
        for x in range(c.w):
            best = None
            for (lx, ly, r) in lobes:
                d = ((x - lx) ** 2 + (y - ly) ** 2) / (r * r)
                if d <= 1.0 and (best is None or 1 - d > best):
                    best = 1 - d
            if best is None:
                continue
            if best < 0.18 and BAYER[y % 4][x % 4] / 16.0 > best * 5.0:
                continue
            t = (y - (cy - h * 0.5)) / h
            c.put(x, y, CLOUDW[2] if t < 0.38 else (CLOUDW[1] if t < 0.72 else CLOUDW[0]))


def cloudwool_icon():
    c = Canvas(16, 16)
    _wool(c, 8, 8, 10, 10, "lr-wool-icon")
    c.outline()
    return c.img


def kite_icon():
    """Your kite in the bag and on the item bar (18 x 18): a diamond in two colours on its spars, a bowed tail. Its
    real look (shape, colour, tail) is drawn in the sky by the client from the item's chosen look."""
    c = Canvas(18, 18)
    top, right, bot, left = (8, 1), (14, 6), (8, 12), (2, 6)
    mid = (8, 6)
    c.poly([top, right, mid], lambda x, y, dx, dy: c.put(x, y, KITE_RED[2]))
    c.poly([right, bot, mid], lambda x, y, dx, dy: c.put(x, y, KITE_RED[1]))
    c.poly([bot, left, mid], lambda x, y, dx, dy: c.put(x, y, KITE_RED[0]))
    c.poly([left, top, mid], lambda x, y, dx, dy: c.put(x, y, KITE_YEL[2]))
    c.line(top, bot, lambda x, y, dx, dy: c.put(x, y, WOOD[1], solid=False))
    c.line(left, right, lambda x, y, dx, dy: c.put(x, y, WOOD[1], solid=False))
    pts = [bot, (9, 14), (11, 15), (13, 16), (15, 16)]
    for a, b in zip(pts, pts[1:]):
        c.line(a, b, lambda x, y, dx, dy: c.put(x, y, WASH[1], solid=False))
    for (x, y) in [(9, 14), (13, 16)]:
        c.put(x, y, KITE_YEL[1])
        c.put(x + 1, y, KITE_YEL[1])
    c.outline()
    return c.img


def paper_bird_icon():
    """A folded paper bird (16 x 16): a dart of creased paper, wings up, cream with a shaded fold."""
    c = Canvas(16, 16)
    paper = ((0.70, 0.68, 0.62), (0.90, 0.88, 0.82), (1.00, 0.99, 0.95))
    c.poly([(1, 9), (13, 4), (8, 10)], lambda x, y, dx, dy: c.put(x, y, paper[2]))      # near wing
    c.poly([(8, 10), (13, 4), (11, 12)], lambda x, y, dx, dy: c.put(x, y, paper[1]))    # body fold
    c.poly([(4, 3), (13, 4), (8, 8)], lambda x, y, dx, dy: c.put(x, y, paper[0]))        # far wing, up and back
    c.line((1, 9), (13, 4), lambda x, y, dx, dy: c.put(x, y, paper[2]))
    c.put(14, 4, paper[1])
    c.put(15, 3, paper[1])
    c.outline()
    return c.img
