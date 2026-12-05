#!/usr/bin/env python3
"""Bake the Riverbank's pixel art for LIVING BY THE RIVER (docs/worlds/riverbank.md) into game assets.

Writes, each with a .import sidecar (the same recipe as the other bakers):

  assets/sprites/rb_drift.png                 what the current carries, nine 32x16 cells (foam, leaf, ducks,
                                              dragonfly, lily, branch, apple, feather, float), facing downstream (west)
  assets/sprites/rb_brook.png                 the brook from the woods to the river, laid along the seed's
                                              riverbank.brook.path (so run tools/gen_riverbank_world.py first)
  assets/sprites/rb_bridge.png                the Brook Bridge's deck and upstream rail
  assets/sprites/rb_bridge_front.png          its downstream rail (stood in the scenery, so you stand behind it)
  assets/sprites/prop_rb_sun_stone_base.png   a long flat sunning stone (the props.py convention)
  assets/sprites/items/rb_*.png               the river's own items: a windfall apple, a heron's feather, a red float

Pillow only (tools-only); the PNGs are committed. After regenerating run
`godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_riverbank.py
"""
import json
import math
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))
SEED = os.path.normpath(os.path.join(ROOT, "..", "server", "priv", "world_seeds", "riverbank.json"))

OUTLINE = (44, 38, 34, 255)
WATER = (89, 135, 161, 255)
WATER_DEEP = (74, 118, 146, 255)
WATER_LIGHT = (163, 204, 214, 255)


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


def _h(x, y, s=0):
    """A small stable hash of a pixel, 0..1."""
    n = (x * 374761393 + y * 668265263 + s * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


class Canvas:
    def __init__(self, w, h):
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.w, self.h = w, h

    def px(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.img.putpixel((int(x), int(y)), c)

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.img.getpixel((int(x), int(y)))
        return (0, 0, 0, 0)

    def ellipse(self, cx, cy, rx, ry, c, shade=None, light=None):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                dx = (x + 0.5 - cx) / max(rx, 0.01)
                dy = (y + 0.5 - cy) / max(ry, 0.01)
                d = dx * dx + dy * dy
                if d <= 1.0:
                    col = c
                    if shade and (dy > 0.35 or (dx > 0.55 and dy > -0.1)):
                        col = shade
                    if light and dy < -0.35 and dx < 0.2:
                        col = light
                    self.px(x, y, col)

    def line(self, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n + 1):
            t = i / max(n, 1)
            self.px(round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t), c)

    def rect(self, x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.px(xx, yy, c)

    def outline(self, c=OUTLINE, x0=0, y0=0, x1=None, y1=None):
        x1 = self.w if x1 is None else x1
        y1 = self.h if y1 is None else y1
        add = []
        for y in range(y0, y1):
            for x in range(x0, x1):
                if self.get(x, y)[3] > 0:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if x0 <= x + dx < x1 and y0 <= y + dy < y1 and self.get(x + dx, y + dy)[3] > 0 \
                            and self.get(x + dx, y + dy) != c:
                        add.append((x, y))
                        break
        for x, y in add:
            self.px(x, y, c)


# ── what the current carries ───────────────────────────────────────────────────────────────────────────────────────
def drift_atlas():
    cv = Canvas(32 * 9, 16)

    def cell(i):
        return i * 32

    # foam: a raft of soft white bubbles, no dark edge (foam has none)
    ox = cell(0)
    for (dx, dy, r) in [(-5, 0, 2.6), (-1, -1, 3.0), (3, 0, 2.4), (6, 1, 1.8), (-2, 2, 2.0), (1, 2, 1.6), (-7, 1, 1.4)]:
        cv.ellipse(ox + 16 + dx, 8 + dy, r, r * 0.75, (236, 242, 240, 255), shade=(196, 214, 216, 255))
    for (dx, dy) in [(-2, -2), (2, -1), (-6, 0), (5, 0)]:
        cv.px(ox + 16 + dx, 8 + dy, (255, 255, 255, 255))
    cv.outline((150, 182, 194, 255), ox, 0, ox + 32, 16)

    # leaf: a yellow leaf, its stem trailing upstream (east)
    ox = cell(1)
    cv.ellipse(ox + 15, 8, 5.0, 3.0, (226, 184, 66, 255), shade=(196, 146, 46, 255), light=(246, 214, 112, 255))
    cv.line(ox + 11, 8, ox + 22, 8, (164, 116, 40, 255))
    cv.px(ox + 21, 8, (120, 86, 40, 255))
    cv.outline(OUTLINE, ox, 0, ox + 32, 16)

    # ducks: a brown duck heading west, three ducklings strung out behind her
    ox = cell(2)
    cv.ellipse(ox + 9, 9, 4.5, 2.6, (140, 104, 70, 255), shade=(108, 78, 54, 255), light=(168, 132, 94, 255))
    cv.ellipse(ox + 5, 6, 2.0, 1.8, (92, 70, 52, 255))
    cv.px(ox + 2, 6, (232, 160, 60, 255))
    cv.px(ox + 3, 6, (232, 160, 60, 255))
    cv.px(ox + 5, 5, (20, 20, 20, 255))
    cv.px(ox + 13, 8, (90, 70, 50, 255))
    for k, x in enumerate([17, 22, 27]):
        cv.ellipse(ox + x, 9, 1.8, 1.4, (226, 196, 112, 255), shade=(190, 160, 86, 255))
        cv.px(ox + x - 2, 8, (210, 150, 60, 255))
        cv.px(ox + x - 1, 8, (60, 50, 40, 255))
    cv.outline(OUTLINE, ox, 0, ox + 32, 16)

    # dragonfly on a twig
    ox = cell(3)
    cv.line(ox + 8, 10, ox + 24, 8, (124, 92, 60, 255))
    cv.line(ox + 9, 11, ox + 23, 9, (96, 70, 48, 255))
    cv.line(ox + 18, 9, ox + 21, 12, (124, 92, 60, 255))
    cv.line(ox + 12, 7, ox + 18, 7, (60, 120, 200, 255))
    cv.px(ox + 12, 7, (40, 70, 130, 255))
    cv.outline(OUTLINE, ox, 0, ox + 32, 16)
    for (x0, y0, x1, y1) in [(14, 5, 16, 3), (14, 9, 16, 11), (13, 5, 12, 3), (13, 9, 12, 11)]:
        cv.line(ox + x0, y0, ox + x1, y1, (214, 232, 244, 255))

    # lily pad with a frog
    ox = cell(4)
    cv.ellipse(ox + 16, 9, 6.0, 4.0, (92, 150, 72, 255), shade=(70, 124, 58, 255), light=(124, 178, 92, 255))
    cv.line(ox + 16, 9, ox + 21, 7, (0, 0, 0, 0))
    cv.line(ox + 16, 9, ox + 22, 8, (0, 0, 0, 0))
    cv.ellipse(ox + 15, 8, 2.4, 1.8, (110, 160, 70, 255), shade=(84, 130, 56, 255))
    cv.px(ox + 13, 7, (240, 230, 120, 255))
    cv.px(ox + 13, 6, (20, 20, 20, 255))
    cv.px(ox + 16, 6, (20, 20, 20, 255))
    cv.outline(OUTLINE, ox, 0, ox + 32, 16)

    # a branch: pale driftwood, a side twig
    ox = cell(5)
    for x in range(6, 26):
        y = 8 + (1 if x > 18 else 0)
        cv.px(ox + x, y, (196, 176, 146, 255))
        cv.px(ox + x, y + 1, (160, 140, 112, 255))
        if x % 5 == 0:
            cv.px(ox + x, y, (176, 156, 126, 255))
    cv.line(ox + 12, 7, ox + 9, 4, (186, 166, 136, 255))
    cv.line(ox + 20, 10, ox + 23, 12, (176, 156, 126, 255))
    cv.px(ox + 7, 8, (220, 204, 176, 255))
    cv.outline(OUTLINE, ox, 0, ox + 32, 16)

    # a windfall apple
    ox = cell(6)
    cv.ellipse(ox + 16, 9, 3.4, 3.0, (206, 62, 48, 255), shade=(156, 40, 36, 255), light=(236, 120, 96, 255))
    cv.px(ox + 15, 7, (250, 190, 170, 255))
    cv.px(ox + 16, 5, (96, 70, 40, 255))
    cv.px(ox + 17, 5, (98, 150, 64, 255))
    cv.px(ox + 18, 5, (98, 150, 64, 255))
    cv.outline(OUTLINE, ox, 0, ox + 32, 16)

    # a heron's grey feather
    ox = cell(7)
    for x in range(8, 24):
        w = 1 if x < 10 or x > 21 else 2
        for y in range(8 - w + 1, 8 + w):
            cv.px(ox + x, y, (196, 202, 210, 255) if y < 8 else (164, 170, 180, 255))
    cv.line(ox + 8, 8, ox + 25, 8, (236, 238, 240, 255))
    cv.outline((96, 100, 110, 255), ox, 0, ox + 32, 16)

    # a lost red float: red cap, white band, sitting up in the water
    ox = cell(8)
    cv.px(ox + 16, 3, (30, 30, 30, 255))
    cv.rect(ox + 15, 4, 3, 3, (216, 44, 36, 255))
    cv.px(ox + 15, 4, (246, 120, 100, 255))
    cv.rect(ox + 15, 7, 3, 2, (240, 236, 226, 255))
    cv.rect(ox + 15, 9, 3, 1, (168, 132, 90, 255))
    cv.outline(OUTLINE, ox, 0, ox + 32, 16)
    return cv.img


# ── the river's own items (16x16 icons) ────────────────────────────────────────────────────────────────────────────
def item_apple():
    cv = Canvas(16, 16)
    cv.ellipse(8, 9.5, 5.0, 4.6, (206, 62, 48, 255), shade=(156, 40, 36, 255), light=(236, 120, 96, 255))
    cv.px(6, 7, (252, 200, 182, 255))
    cv.line(8, 5, 8, 3, (96, 70, 40, 255))
    cv.ellipse(10.5, 3.5, 1.8, 1.0, (98, 150, 64, 255))
    cv.outline()
    return cv.img


def item_feather():
    cv = Canvas(16, 16)
    for i in range(12):
        x, y = 3 + i, 13 - i
        w = 1 if i < 2 or i > 10 else (2 if i < 4 or i > 8 else 3)
        for k in range(0, w):
            cv.px(x + k, y + k - 1, (198, 204, 214, 255))
            cv.px(x - k, y - k + 1, (160, 166, 178, 255))
    cv.line(2, 14, 14, 2, (238, 240, 242, 255))
    cv.outline((90, 94, 104, 255))
    return cv.img


def item_float():
    cv = Canvas(16, 16)
    cv.line(8, 1, 8, 2, (30, 30, 30, 255))
    cv.ellipse(8, 5.5, 2.6, 2.8, (216, 44, 36, 255), shade=(170, 30, 28, 255), light=(246, 120, 100, 255))
    cv.rect(6, 7, 5, 3, (240, 236, 226, 255))
    cv.rect(7, 10, 3, 2, (226, 220, 206, 255))
    cv.line(8, 12, 8, 14, (168, 132, 90, 255))
    cv.outline()
    return cv.img


# ── the sunning stone ──────────────────────────────────────────────────────────────────────────────────────────────
def sun_stone():
    cv = Canvas(46, 13)
    cv.ellipse(23, 7, 21.0, 5.2, (170, 164, 150, 255), shade=(138, 132, 120, 255), light=(204, 196, 178, 255))
    for x, y in [(8, 6), (14, 8), (22, 7), (27, 8), (11, 9), (24, 5), (34, 7), (38, 9)]:
        cv.px(x, y, (150, 146, 134, 255))
    for x, y in [(9, 4), (16, 3), (25, 4), (33, 3)]:
        cv.px(x, y, (226, 218, 196, 255))
    cv.px(5, 7, (110, 140, 96, 255))
    cv.px(40, 9, (110, 140, 96, 255))
    cv.outline()
    return cv.img


# ── the brook and its bridge ───────────────────────────────────────────────────────────────────────────────────────
def _dist_to_path(px, py, pts):
    best = 1e9
    along = 0.0
    run = 0.0
    for i in range(1, len(pts)):
        ax, ay = pts[i - 1]
        bx, by = pts[i]
        vx, vy = bx - ax, by - ay
        L = math.hypot(vx, vy)
        t = 0.0 if L == 0 else max(0.0, min(1.0, ((px - ax) * vx + (py - ay) * vy) / (L * L)))
        qx, qy = ax + vx * t, ay + vy * t
        d = math.hypot(px - qx, py - qy)
        if d < best:
            best, along = d, run + t * L
        run += L
    return best, along


def _waterline(x):
    seed = math.fmod(-200 * 0.013 + 30 * 0.021, 2 * math.pi) % (2 * math.pi)
    return 30.0 + 7.0 * math.sin(x * 0.017 + seed) + 3.5 * math.sin(x * 0.011 - seed * 1.6)


def brook(spec):
    pts = spec["path"]
    ox, oy = spec["sprite_at"]
    w = 40
    h = int(pts[-1][1] + 12 - oy)
    cv = Canvas(w, h)
    for y in range(h):
        wy = oy + y
        for x in range(w):
            wx = ox + x
            d, along = _dist_to_path(wx + 0.5, wy + 0.5, pts)
            half = 4.6 + 1.2 * math.sin(along * 0.09)
            wl = _waterline(wx)
            fade = 1.0
            if wy < -222:
                fade = max(0.0, 1.0 - (-222 - wy) / 10.0)
            in_river = wy > wl - 1
            if d < half:
                if d < half * 0.45:
                    col = WATER_DEEP
                else:
                    col = WATER
                # light flecks along the flow, a few per row
                if _h(x, int(along), 3) > 0.93 and d < half - 1:
                    col = WATER_LIGHT
                a = 255
                if in_river:
                    a = int(255 * max(0.0, 1.0 - (wy - wl + 1) / 9.0))
                cv.px(x, y, (col[0], col[1], col[2], int(a * fade)))
            elif d < half + 2.2 and not in_river:
                # wet bank: dark earth with a few pebbles
                col = (88, 82, 58, 255) if d < half + 1.1 else (98, 104, 62, 255)
                r = _h(x, y, 7)
                if r > 0.86:
                    col = (150, 148, 138, 255)
                elif r > 0.80:
                    col = (120, 118, 110, 255)
                cv.px(x, y, (col[0], col[1], col[2], int(235 * fade)))
            elif d < half + 3.2 and not in_river and _h(x, y, 9) > 0.5:
                cv.px(x, y, (84, 104, 56, int(120 * fade)))
    # a few stones in the stream itself (sticks catch on these)
    for (sx, sy) in [(792, -150), (787, -92), (791, -28), (785, -6)]:
        cx, cy = sx - ox, sy - oy
        for dy in range(-1, 2):
            for dx in range(-2, 2):
                if abs(dx + 0.5) + abs(dy) < 2.6:
                    cv.px(cx + dx, cy + dy, (150, 146, 136, 255) if dy < 1 else (112, 110, 104, 255))
        cv.px(cx - 1, cy - 1, (196, 192, 180, 255))
        cv.px(cx + 2, cy + 1, WATER_LIGHT)
    return cv.img


PLANK = (164, 122, 78, 255)
PLANK_LIGHT = (190, 148, 98, 255)
PLANK_DARK = (110, 78, 52, 255)
RAIL = (128, 92, 60, 255)
RAIL_LIGHT = (162, 120, 80, 255)


def bridge():
    """The deck (planks across the way you walk) and the upstream rail: 34 x 26, top-left at bridge_at."""
    cv = Canvas(34, 26)
    # deck: rows 5..24, planks 4 px wide running north-south
    for y in range(5, 24):
        for x in range(1, 33):
            k = (x - 1) % 4
            col = PLANK_DARK if k == 3 else (PLANK_LIGHT if k == 0 else PLANK)
            if _h(x, y, 21) > 0.93 and k != 3:
                col = PLANK_DARK
            cv.px(x, y, col)
    # the deck's edges (bearers) north and south
    for x in range(0, 34):
        cv.px(x, 4, PLANK_DARK)
        cv.px(x, 24, PLANK_DARK)
        cv.px(x, 25, (80, 58, 40, 255))
    # the upstream rail: two posts and a rail standing up from the north edge
    for px_ in (1, 16, 32):
        for y in range(0, 6):
            cv.px(px_, y, RAIL)
        cv.px(px_, 0, RAIL_LIGHT)
    for x in range(1, 33):
        cv.px(x, 1, RAIL_LIGHT)
        cv.px(x, 2, RAIL)
    cv.outline()
    return cv.img


def bridge_front():
    """The downstream rail, stood in the scenery so you're drawn behind it: 34 x 9, its foot on the bottom row."""
    cv = Canvas(34, 9)
    for px_ in (1, 16, 32):
        for y in range(1, 9):
            cv.px(px_, y, RAIL)
        cv.px(px_, 1, RAIL_LIGHT)
    for x in range(1, 33):
        cv.px(x, 2, RAIL_LIGHT)
        cv.px(x, 3, RAIL)
    cv.outline()
    return cv.img


def export_all():
    with open(SEED) as f:
        spec = json.load(f)["riverbank"]
    _save(drift_atlas(), "assets/sprites/rb_drift.png")
    _save(brook(spec["brook"]), "assets/sprites/rb_brook.png")
    _save(bridge(), "assets/sprites/rb_bridge.png")
    _save(bridge_front(), "assets/sprites/rb_bridge_front.png")
    _save(sun_stone(), "assets/sprites/prop_rb_sun_stone_base.png")
    _save(item_apple(), "assets/sprites/items/rb_windfall_apple.png")
    _save(item_feather(), "assets/sprites/items/rb_heron_feather.png")
    _save(item_float(), "assets/sprites/items/rb_red_float.png")


if __name__ == "__main__":
    export_all()
