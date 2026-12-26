#!/usr/bin/env python3
"""The plant tools' pictures (shears, picking pole, tap and pail, watering can, and what they gather).

  assets/sprites/items/<key>.png        24x24 icons
  assets/sprites/items/held/<key>.png   in the hand (2 picture px to a game px, pointing up)
  assets/sprites/plants/                tufts (standing and cut), the pail on its tree, and the watered flowers' sheet

Shapes are painted flat, then lit from the upper left in three tones and given a dark outline.

  python3 gates-of-elyra/tools/items/plants.py [--sheet out.png]
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
SPRITES = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "sprites"))
OUTLINE = (38, 26, 24, 255)

STEEL = (176, 184, 192)
WOOD = (168, 122, 78)
RED = (196, 72, 62)
TIN = (150, 162, 172)
BLUE = (94, 158, 190)
STEM = (104, 140, 72)
REED = (168, 164, 90)
STRAW = (222, 196, 104)
WOOL = (232, 228, 220)


def tone(c, k):
    if k > 0:
        return tuple(int(v + (255 - v) * k) for v in c[:3]) + (255,)
    return tuple(int(v * (1 + k)) for v in c[:3]) + (255,)


class Art:
    """Flat shapes; `done` shades each pixel by where it sits against its own colour's edge, then outlines."""

    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def poly(self, pts, c):
        self.d.polygon(pts, fill=c + (255,))

    def line(self, pts, c, w=1):
        self.d.line(pts, fill=c + (255,), width=w)

    def oval(self, x0, y0, x1, y1, c):
        self.d.ellipse((x0, y0, x1, y1), fill=c + (255,))

    def rect(self, x0, y0, x1, y1, c):
        self.d.rectangle((x0, y0, x1, y1), fill=c + (255,))

    def px(self, x, y, c):
        self.im.putpixel((x, y), c + (255,))

    def done(self, outline=True, shade=True):
        a = np.array(self.im)
        h, w = a.shape[:2]
        out = a.copy()
        if shade:
            def other(y, x, c):
                return not (0 <= y < h and 0 <= x < w) or a[y, x, 3] == 0 or not np.array_equal(a[y, x, :3], c)
            for y in range(h):
                for x in range(w):
                    if a[y, x, 3] == 0:
                        continue
                    c = a[y, x, :3]
                    lit = other(y - 1, x, c) or other(y, x - 1, c)
                    dark = other(y + 1, x, c) or other(y, x + 1, c)
                    if lit and not dark:
                        out[y, x] = tone(tuple(c), 0.3)
                    elif dark and not lit:
                        out[y, x] = tone(tuple(c), -0.28)
        if outline:
            solid = a[:, :, 3] > 0
            grow = solid.copy()
            grow[1:] |= solid[:-1]
            grow[:-1] |= solid[1:]
            grow[:, 1:] |= solid[:, :-1]
            grow[:, :-1] |= solid[:, 1:]
            out[grow & ~solid] = OUTLINE
        return Image.fromarray(out)


# ── icons ──

def shears():
    a = Art(24, 24)
    a.poly([(9, 13), (19, 2), (21, 3), (13, 15)], STEEL)
    a.poly([(11, 10), (3, 2), (2, 4), (9, 14)], (140, 148, 160))
    for x0 in (3, 14):
        a.oval(x0, 15, x0 + 6, 21, RED)
    a.line([(8, 16), (11, 12)], RED, 2)
    a.line([(15, 16), (12, 12)], RED, 2)
    a.oval(10, 11, 12, 13, (90, 92, 104))
    im = a.done()
    for c in ((6, 18), (17, 18)):
        ImageDraw.Draw(im).ellipse((c[0] - 1, c[1] - 1, c[0] + 1, c[1] + 1), fill=OUTLINE)
    return im


def picking_pole():
    a = Art(24, 24)
    a.line([(4, 21), (16, 7)], WOOD, 2)
    a.line([(16, 8), (18, 3), (21, 4), (21, 8), (19, 9)], STEEL, 2)
    a.line([(5, 20), (8, 17)], (110, 76, 50), 3)
    return a.done()


def tap_pail():
    a = Art(24, 24)
    a.line([(6, 11), (8, 5), (15, 5), (18, 11)], (110, 118, 128), 1)
    a.poly([(5, 10), (19, 10), (17, 21), (7, 21)], TIN)
    a.rect(5, 10, 19, 11, (190, 198, 206))
    a.rect(6, 17, 18, 17, (112, 122, 134))
    a.rect(1, 4, 5, 6, (176, 132, 70))      # the tap
    a.rect(4, 6, 5, 8, (176, 132, 70))
    a.px(10, 14, (214, 140, 44))
    a.px(10, 15, (214, 140, 44))
    return a.done()


def watering_can():
    a = Art(24, 24)
    a.line([(9, 8), (12, 4), (17, 4), (19, 9)], (70, 126, 156), 2)
    a.rect(8, 9, 18, 20, BLUE)
    a.line([(19, 11), (22, 13), (21, 17), (19, 18)], (70, 126, 156), 2)
    a.line([(8, 17), (3, 9)], BLUE, 3)
    a.poly([(1, 8), (5, 5), (6, 7), (2, 10)], (190, 200, 210))
    a.rect(8, 12, 18, 12, (180, 220, 232))
    return a.done()


def fibre():
    a = Art(24, 24)
    for x0, x1, c in ((5, 9, REED), (8, 11, (188, 184, 108)), (11, 13, REED), (14, 14, (148, 146, 78)), (18, 16, REED), (21, 17, (188, 184, 108))):
        a.line([(x0, 3), (x1, 12), (x0 + 1, 21)], c, 2)
    a.rect(7, 11, 18, 13, (150, 104, 62))
    return a.done()


def dye_flower():
    a = Art(24, 24)
    a.line([(12, 12), (11, 17), (13, 22)], STEM, 2)
    a.poly([(11, 18), (5, 15), (6, 19)], STEM)
    for cx, cy in ((12, 4), (17, 8), (15, 13), (8, 13), (7, 8)):
        a.oval(cx - 3, cy - 3, cx + 3, cy + 3, (210, 88, 138))
    a.oval(9, 6, 15, 12, (246, 206, 80))
    return a.done()


def straw():
    a = Art(24, 24)
    for i, (x0, x1) in enumerate(((2, 17), (5, 20), (9, 13), (14, 9), (18, 4), (22, 7), (12, 12))):
        a.line([(x0, 3 + (i % 3)), (12, 13), (x1, 21)], STRAW if i % 2 else (236, 214, 128), 1)
    for x in (9, 10, 11, 12, 13, 14):
        a.line([(x, 8), (12, 13), (24 - x, 19)], STRAW, 1)
    a.rect(9, 12, 15, 14, (160, 108, 60))
    return a.done()


def wool_tuft():
    a = Art(24, 24)
    a.line([(2, 20), (21, 16)], (120, 88, 66), 2)
    for x, y in ((6, 17), (17, 14)):
        a.line([(x, y), (x - 1, y - 3)], (120, 88, 66), 1)
    for cx, cy, r in ((9, 11, 4), (14, 9, 5), (16, 13, 4), (11, 15, 3)):
        a.oval(cx - r, cy - r, cx + r, cy + r, WOOL)
    for x, y in ((11, 9), (14, 12), (9, 13), (17, 10)):
        a.px(x, y, (200, 196, 190))
    return a.done(shade=True)


def apple():
    a = Art(24, 24)
    a.oval(3, 7, 14, 20, (214, 70, 58))
    a.oval(9, 7, 20, 20, (214, 70, 58))
    a.line([(12, 8), (13, 3)], (110, 76, 50), 2)
    a.poly([(14, 4), (19, 2), (17, 6)], STEM)
    im = a.done()
    ImageDraw.Draw(im).rectangle((6, 10, 7, 11), fill=(250, 190, 170, 255))
    return im


def hazelnut():
    a = Art(24, 24)
    for cx, cy in ((8, 14), (16, 15), (12, 9)):
        a.oval(cx - 4, cy - 4, cx + 4, cy + 5, (176, 118, 62))
        a.poly([(cx - 4, cy - 2), (cx, cy - 6), (cx + 4, cy - 2), (cx, cy - 1)], (142, 158, 90))
    return a.done()


def big_cone():
    a = Art(24, 24)
    a.oval(6, 4, 18, 21, (110, 74, 48))
    for row, y in enumerate(range(5, 20, 3)):
        for x in range(6 + (row % 2) * 2, 18, 4):
            if 4 < y < 20:
                a.poly([(x, y), (x + 3, y), (x + 1, y + 2)], (164, 118, 76))
    a.line([(12, 4), (13, 2)], (110, 74, 48), 2)
    return a.done()


def empty_nest():
    a = Art(24, 24)
    a.oval(2, 9, 21, 20, (150, 118, 72))
    a.oval(5, 9, 18, 15, (92, 68, 46))
    for x0, y0, x1, y1 in ((2, 13, 10, 19), (8, 20, 20, 14), (3, 16, 15, 17), (13, 19, 22, 12), (4, 11, 1, 9), (19, 11, 22, 8)):
        a.line([(x0, y0), (x1, y1)], (186, 154, 96), 1)
    a.poly([(10, 12), (15, 8), (14, 12)], (222, 228, 234))     # a small feather left behind
    return a.done()


def syrup():
    a = Art(24, 24)
    a.rect(9, 3, 14, 5, (150, 104, 62))
    a.rect(10, 6, 13, 8, (206, 222, 226))
    a.poly([(10, 8), (13, 8), (18, 13), (18, 20), (16, 22), (7, 22), (5, 20), (5, 13)], (190, 112, 34))
    a.rect(7, 14, 16, 18, (238, 222, 186))
    a.line([(12, 15), (10, 17), (14, 17), (12, 15)], (176, 84, 40), 1)
    im = a.done()
    ImageDraw.Draw(im).line([(7, 11), (7, 12)], fill=(250, 214, 140, 255))
    return im


def resin():
    a = Art(24, 24)
    a.poly([(8, 6), (15, 4), (20, 10), (18, 18), (11, 21), (4, 16), (4, 10)], (222, 150, 46))
    a.poly([(8, 8), (14, 7), (13, 12), (7, 13)], (244, 190, 84))
    a.poly([(14, 13), (18, 12), (16, 17)], (188, 112, 34))
    im = a.done()
    d = ImageDraw.Draw(im)
    d.line([(8, 9), (10, 8)], fill=(255, 238, 190, 255))
    d.point((13, 17), fill=(96, 60, 30, 255))
    return im


ICONS = {f.__name__: f for f in (shears, picking_pole, tap_pail, watering_can, fibre, dye_flower, straw, wool_tuft, apple,
                                  hazelnut, big_cone, empty_nest, syrup, resin)}


# ── in the hand ──

def held_shears(open_):
    a = Art(14, 24)
    spread = 4 if open_ else 1
    a.poly([(6, 14), (7 - spread, 1), (8 - spread, 1), (8, 13)], STEEL)
    a.poly([(8, 14), (7 + spread, 1), (6 + spread, 1), (6, 13)], (148, 156, 168))
    a.line([(6, 14), (4, 19)], RED, 2)
    a.line([(8, 14), (9, 19)], RED, 2)
    a.oval(2, 18, 5, 22, RED)
    a.oval(8, 18, 11, 22, RED)
    a.px(7, 13, (80, 80, 92))
    return a.done()


def held_pole():
    a = Art(12, 58)
    a.line([(5, 56), (5, 10)], WOOD, 2)
    a.line([(5, 11), (5, 3), (7, 1), (9, 3), (9, 8)], STEEL, 2)
    a.rect(4, 46, 7, 55, (110, 76, 50))
    return a.done()


def held_can():
    a = Art(26, 22)
    a.line([(9, 8), (12, 2), (18, 2), (20, 8)], (70, 126, 156), 2)
    a.rect(9, 8, 19, 19, BLUE)
    a.line([(20, 10), (23, 12), (22, 16), (20, 17)], (70, 126, 156), 2)
    a.line([(9, 16), (3, 8)], BLUE, 3)
    a.poly([(1, 7), (5, 4), (6, 6), (2, 9)], (190, 200, 210))
    a.rect(9, 11, 19, 11, (180, 220, 232))
    return a.done()


def pail(full=None):
    """The pail as it's carried (and, at 1 px to a game px, hung on a tree)."""
    a = Art(14, 17)
    a.line([(3, 8), (4, 3), (9, 3), (11, 8)], (110, 118, 128), 1)
    a.poly([(2, 7), (12, 7), (11, 15), (3, 15)], TIN)
    a.rect(2, 7, 12, 7, (196, 204, 212))
    a.rect(3, 12, 11, 12, (112, 122, 134))
    if full:
        a.rect(3, 6, 11, 7, full)
        a.rect(4, 5, 9, 5, full)
        a.px(10, 9, full)
        a.px(10, 10, full)
    return a.done()


def hung(full=None):
    """The pail with its tap, as it hangs from a trunk (1 px to a game px)."""
    a = Art(14, 16)
    a.rect(1, 1, 5, 2, (176, 132, 70))
    a.px(4, 3, (176, 132, 70))
    a.line([(3, 7), (4, 4), (8, 4), (10, 7)], (110, 118, 128), 1)
    a.poly([(2, 7), (11, 7), (10, 14), (3, 14)], TIN)
    a.rect(2, 7, 11, 7, (196, 204, 212))
    a.rect(3, 11, 10, 11, (112, 122, 134))
    if full:
        a.rect(3, 6, 10, 7, full)
        a.rect(4, 5, 8, 5, full)
        a.px(9, 8, full)
        a.px(9, 9, full)
    return a.done()


# ── tufts (1 px to a game px, feet at the bottom middle) ──

def tuft(kind, cut):
    a = Art(22, 24)
    top = 15 if cut else 0
    blades = {"reed": (REED, (6, 8, 11, 13, 16), 2), "grass": ((112, 158, 80), (4, 7, 9, 11, 13, 15, 18), 8),
              "straw": (STRAW, (5, 8, 10, 12, 14, 17), 6), "flower": (STEM, (6, 11, 16), 7), "bramble": ((96, 110, 70), (), 0)}
    colour, xs, tip = blades[kind]
    for i, x in enumerate(xs):
        y = max(tip + (i * 3) % 5, top)
        lean = (x - 11) // 3
        a.line([(11 + (x - 11) // 2, 22), (x, (22 + y) // 2), (x + (0 if cut else lean), y)], colour if i % 2 else tone(colour, 0.12)[:3], 1)
        if cut:
            a.px(x, y, (232, 226, 180))                       # the pale cut end
        elif kind == "reed" and i % 2 == 0:
            a.rect(x + lean, y, x + lean + 1, y + 4, (130, 86, 52))
        elif kind == "straw":
            a.rect(x + lean, y, x + lean + 1, y + 2, (240, 218, 130))
        elif kind == "flower":
            petal = [(226, 100, 148), (246, 214, 92), (150, 128, 224)][i]
            a.oval(x + lean - 3, y - 3, x + lean + 2, y + 2, petal)
            a.px(x + lean - 1, y - 1, (252, 244, 210) if i != 1 else (206, 110, 60))
    if kind == "bramble":
        if cut:
            for x0, y0 in ((5, 18), (9, 16), (14, 17), (17, 19)):
                a.line([(11, 22), (x0, y0)], (120, 90, 68), 1)
                a.px(x0, y0, (226, 204, 168))
        else:
            for cx, cy in ((7, 17), (15, 17), (11, 13)):
                a.oval(cx - 5, cy - 4, cx + 4, cy + 4, (88, 112, 66))
            for x, y in ((5, 15), (9, 13), (13, 15), (16, 18), (8, 19), (12, 11), (3, 18), (18, 17), (11, 17)):
                a.rect(x, y, x + 1, y, (128, 152, 84))
                a.px(x + 1, y + 1, (58, 76, 46))
            a.line([(3, 20), (8, 8), (13, 12)], (110, 80, 62), 1)
            a.line([(19, 20), (15, 9), (10, 10)], (110, 80, 62), 1)
            for x, y in ((7, 9), (14, 8), (17, 15), (5, 15)):
                a.rect(x, y, x + 1, y + 1, WOOL)
    else:
        a.line([(7, 22), (15, 22)], tone(colour, -0.15)[:3], 1)
    return soft_edge(a.done(outline=False), (kind == "flower" and not cut) or kind == "bramble")


def soft_edge(im, outlined):
    """A tuft stands among the world's own grass: only a faint shadow to its right and under it (no dark outline)."""
    a = np.array(im)
    solid = a[:, :, 3] > 0
    grow = np.zeros_like(solid)
    grow[:, 1:] |= solid[:, :-1]
    if outlined:
        grow[1:] |= solid[:-1]
        grow[:, :-1] |= solid[:, 1:]
        grow[:-1] |= solid[1:]
    a[grow & ~solid] = (34, 46, 26, 120 if outlined else 80)
    return Image.fromarray(a)


# ── the watered flowers: one sheet, a row a style, [bud, then 4 flowers] of 12x12, feet at (6, 10) ──

STYLES = ["meadow", "ice", "wet", "glow", "glyph", "brick", "light"]


def bloom(style, k):
    """k 0 is the bud; 1..4 the flowers."""
    hues = {"meadow": [(246, 242, 236), (232, 112, 152), (248, 206, 76), (150, 134, 228)],
            "ice": [(58, 92, 146), (200, 76, 84), (98, 138, 192), (222, 138, 150)],      # (printed colours: white is the snow)
            "glow": [(120, 244, 224), (196, 150, 255), (255, 150, 214), (140, 200, 255)],
            "brick": [(214, 60, 56), (246, 196, 50), (60, 120, 208), (236, 238, 240)],
            "light": [(90, 250, 255), (255, 92, 214), (140, 255, 160), (255, 214, 90)],
            "glyph": [(240, 224, 150), (240, 140, 170), (150, 210, 240), (188, 170, 244)]}
    a = Art(12, 12)
    d = a.d
    if style == "wet":
        w = [2, 4, 3, 5, 4][k]
        d.ellipse((6 - w, 8 - w // 2, 6 + w, 9 + w // 3), fill=(30, 60, 92, 110))
        if k:
            d.line([(5 - w // 2, 8), (6, 8)], fill=(230, 248, 255, 200))
            d.point((7 + k % 3, 9), fill=(230, 248, 255, 170))
        return a.im
    if k == 0:
        c = (74, 92, 124) if style == "ice" else (108, 160, 84)
        a.px(6, 10, c)
        a.px(6, 9, c)
        a.px(5, 8, c)
        return soft_edge(a.done(outline=False, shade=False), False) if style in ("meadow", "brick") else a.im
    c = hues[style][k - 1]
    h = [4, 5, 3, 6][k - 1]
    cy = 10 - h
    if style == "ice":
        a.line([(6, 10), (6, cy)], (62, 76, 104), 1)
        for dx, dy in ((1, 0), (0, 1), (1, 1), (1, -1)):
            r = 3 if dx * dy == 0 else 2
            d.line([(6 - dx * r, cy - dy * r), (6 + dx * r, cy + dy * r)], fill=c + (255,))
        d.point((6, cy), fill=(250, 246, 236, 255))
        return a.im
    if style == "glow":
        d.ellipse((1, cy - 3, 11, cy + 5), fill=c + (50,))
        d.ellipse((3, cy - 1, 9, cy + 3), fill=c + (90,))
    if style == "light":
        d.point([(6, cy), (6, cy - 1), (6, cy + 1), (5, cy), (7, cy)], fill=c + (255,))
        d.point([(6, cy - 3), (6, cy + 3), (3, cy), (9, cy), (4, cy - 2), (8, cy + 2), (8, cy - 2), (4, cy + 2)], fill=c + (130,))
        d.line([(6, cy + 4), (6, 10)], fill=c + (90,))
        return a.im
    if style == "glyph":
        mark = [["#.#", ".#.", "#.#"], [".#.", "###", ".#."], ["#.#", ".#.", ".#."], ["###", "#.#", "###"]][k - 1]
        for j, row in enumerate(mark):
            for i, ch in enumerate(row):
                if ch == "#":
                    a.px(5 + i, cy - 1 + j, c)
        a.px(6, 10, (120, 180, 110))
        a.px(6, 9, (120, 180, 110))
        return a.done(shade=False)
    shapes = [
        [".#.#.", "##o##", ".###.", "##.##"],        # a five-petalled one
        ["#.#.#", "#####", "#####", ".###."],        # a little cup
        [".###.", "##o##", ".###."],                 # a round daisy
        ["..#..", ".#o#.", "#o#o#", ".#.#."],        # a sprig
    ]
    shape = shapes[k - 1]
    if style == "brick":
        shape = [".#.#.", "#####", "#####"]
    top = cy - 2
    a.line([(6, 10), (6, top + len(shape))], (92, 148, 76), 1)
    a.px(5 if k % 2 else 7, 9, (116, 170, 88))
    for j, row in enumerate(shape):
        for i, ch in enumerate(row):
            if ch != ".":
                col = (250, 232, 120) if ch == "o" and k != 3 else ((214, 120, 50) if ch == "o" else c)
                if ch == "#" and j >= len(shape) - 1:
                    col = tone(c, -0.18)[:3]
                a.px(4 + i, top + j, col)
    return soft_edge(a.done(outline=False, shade=False), True) if style != "glow" else a.im


def blooms():
    sheet = Image.new("RGBA", (12 * 5, 12 * len(STYLES)), (0, 0, 0, 0))
    for r, style in enumerate(STYLES):
        for k in range(5):
            sheet.paste(bloom(style, k), (k * 12, r * 12))
    return sheet


def save(im, *path):
    p = os.path.join(SPRITES, *path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p)


def main():
    made = {}
    for key, f in ICONS.items():
        made[key] = f()
        save(made[key], "items", key + ".png")
    for key, im in (("shears", held_shears(True)), ("shears_shut", held_shears(False)), ("picking_pole", held_pole()),
                    ("tap_pail", pail()), ("watering_can", held_can())):
        made["held_" + key] = im
        save(im, "items", "held", key + ".png")
    for kind in ("reed", "grass", "flower", "straw", "bramble"):
        for cut in (False, True):
            name = "tuft_%s%s" % (kind, "_cut" if cut else "")
            made[name] = tuft(kind, cut)
            save(made[name], "plants", name + ".png")
    for name, c in (("pail", None), ("pail_syrup", (214, 132, 40)), ("pail_resin", (240, 186, 70))):
        made[name] = hung(c)
        save(made[name], "plants", name + ".png")
    made["blooms"] = blooms()
    save(made["blooms"], "plants", "blooms.png")

    if "--sheet" in sys.argv:
        out = sys.argv[sys.argv.index("--sheet") + 1]
        sheet = Image.new("RGBA", (7 * 232, 8 * 232), (60, 96, 84, 255))
        for i, im in enumerate(made.values()):
            k = min(8, 480 // max(im.size) if max(im.size) > 24 else 8)
            big = im.resize((im.width * k, im.height * k), Image.NEAREST)
            if big.height > 228:
                big = im.resize((im.width * 4, im.height * 4), Image.NEAREST)
            sheet.alpha_composite(big, ((i % 7) * 232 + 4, (i // 7) * 232 + 4))
        sheet.save(out)
    print("wrote", len(made), "pictures")


if __name__ == "__main__":
    main()
