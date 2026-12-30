#!/usr/bin/env python3
"""Icons for the furniture (server/priv/items/home.json): assets/sprites/items/<key>.png, 24x24 pixel art, each a
little picture of the piece as it looks in the house (scripts/presentation/house_pieces.gd). Flat shapes shaded
from the upper left, then a dark outline round everything.

    python3 gates-of-elyra/tools/items/home.py [sheet.png]    # sheet.png: an 8x contact sheet to look at
"""
import math
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "sprites", "items")
N = 24
INK = (38, 26, 20, 255)

OAK, WALNUT, BRASS = (173, 122, 66), (107, 66, 43), (219, 173, 77)
WHITE, CREAM, LEAF = (248, 246, 238), (245, 234, 209), (82, 143, 76)
CLAY, STONE, IRON = (196, 112, 66), (184, 181, 168), (90, 90, 100)
RED, BLUE, TEAL, MOSS = (204, 72, 62), (62, 108, 176), (66, 156, 150), (102, 140, 62)
GOLD, PINK, PLUM, OCHRE = (240, 190, 64), (235, 135, 150), (133, 62, 118), (204, 126, 52)
NIGHT, GLASS = (42, 44, 96), (176, 222, 228)


def mix(c, t, k):
    return tuple(int(round(a + (b - a) * k)) for a, b in zip(c, t))


def hi(c, k=0.3):
    return mix(c, (255, 252, 232), k)


def lo(c, k=0.28):
    return mix(c, (40, 20, 40), k)


class Icon:
    def __init__(self):
        self.im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def px(self, x, y, c):
        if 0 <= x < N and 0 <= y < N:
            self.im.putpixel((int(x), int(y)), c + (255,))

    def dot(self, c, *pts):
        for x, y in pts:
            self.px(x, y, c)

    def rect(self, x0, y0, x1, y1, c, shade=True):
        """Inclusive corners; lit along the top and left, shaded along the bottom and right."""
        self.d.rectangle([x0, y0, x1, y1], fill=c + (255,))
        if shade and x1 > x0 and y1 > y0:
            self.d.line([x0, y0, x1, y0], fill=hi(c) + (255,))
            self.d.line([x0, y0 + 1, x0, y1], fill=hi(c, 0.15) + (255,))
            self.d.line([x1, y0 + 1, x1, y1], fill=lo(c) + (255,))
            self.d.line([x0 + 1, y1, x1, y1], fill=lo(c) + (255,))

    def oval(self, x0, y0, x1, y1, c, shade=True):
        self.d.ellipse([x0, y0, x1, y1], fill=c + (255,))
        if shade and x1 - x0 >= 4 and y1 - y0 >= 3:
            self.d.arc([x0, y0, x1, y1], 160, 280, fill=hi(c, 0.35) + (255,))
            self.d.arc([x0, y0, x1, y1], -20, 100, fill=lo(c) + (255,))

    def poly(self, pts, c):
        self.d.polygon(pts, fill=c + (255,))

    def line(self, pts, c, w=1):
        self.d.line(pts, fill=c + (255,), width=w)

    def bloom(self, x, y, petal, heart=GOLD):
        self.dot(petal, (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
        self.px(x - 1, y - 1, hi(petal))
        self.px(x, y, heart)

    def finish(self):
        src = self.im.copy()
        for y in range(N):
            for x in range(N):
                if src.getpixel((x, y))[3] < 128:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < N and 0 <= ny < N and src.getpixel((nx, ny))[3] >= 128:
                            self.im.putpixel((x, y), INK)
                            break
        return self.im


ICONS = {}


def icon(fn):
    ICONS[fn.__name__] = fn
    return fn


# ── beds ────────────────────────────────────────────────────────────────────────────────────────────────
def bed(i, head, quilt, posts=None):
    i.rect(5, 3, 18, 7, head)
    i.rect(5, 7, 18, 20, CREAM)
    i.rect(6, 8, 10, 10, WHITE)
    i.rect(13, 8, 17, 10, WHITE)
    i.rect(5, 12, 18, 19, quilt)
    i.rect(5, 12, 18, 13, hi(quilt, 0.55), False)
    i.rect(5, 20, 18, 21, head)
    if posts:
        for x in (3, 19):
            i.rect(x, 3, x + 1, 22, posts)
            i.oval(x - 0, 1, x + 1, 3, hi(posts), False)


@icon
def home_bed(i):
    bed(i, OAK, (224, 143, 122))
    i.dot(hi((224, 143, 122)), (7, 15), (8, 15), (11, 17), (12, 17), (15, 15), (16, 15))


@icon
def bed_oak(i):
    bed(i, OAK, (98, 140, 76), OAK)
    for y in (14, 17):
        for x in range(6, 18, 3):
            i.rect(x, y, x + 1, y + 1, (150, 178, 98) if (x + y) % 2 else (72, 112, 62), False)
    i.dot(lo(OAK), (8, 5), (11, 5), (12, 4), (12, 6), (13, 5), (16, 5))


@icon
def bed_painted(i):
    bed(i, TEAL, CREAM, TEAL)
    i.poly([(5, 4), (8, 1), (15, 1), (18, 4)], TEAL)
    i.dot(WHITE, (8, 4), (9, 4), (14, 3), (15, 3))
    i.dot(OCHRE, (9, 5), (14, 4), (12, 2))
    for x, y in ((8, 15), (14, 15), (11, 17)):
        i.bloom(x, y, RED if x != 14 else BLUE)


@icon
def bed_canopy(i):
    bed(i, WALNUT, PLUM, WALNUT)
    i.rect(2, 1, 21, 3, PLUM)
    i.line([(2, 4), (21, 4)], GOLD)
    i.dot(PLUM, (4, 5), (8, 5), (12, 5), (16, 5), (19, 5))
    i.poly([(5, 5), (7, 5), (5, 11)], lo(PLUM))
    i.poly([(18, 5), (16, 5), (18, 11)], lo(PLUM))
    i.dot(GOLD, (9, 15), (14, 15), (12, 17), (9, 18), (14, 18))


@icon
def bed_feather(i):
    LILAC = (163, 143, 219)
    bed(i, LILAC, LILAC)
    for x in (4, 8, 12, 16):
        i.rect(x, 3, x + 3, 7, LILAC)
        i.rect(x + 1, 2, x + 2, 2, hi(LILAC, 0.5), False)
    i.oval(4, 6, 11, 11, WHITE)
    i.oval(12, 6, 19, 11, WHITE)
    i.oval(3, 11, 20, 21, LILAC)
    for x, y in ((7, 15), (12, 15), (17, 15), (9, 18), (14, 18)):
        i.dot(hi(LILAC, 0.6), (x, y), (x - 1, y), (x, y - 1))
    i.dot(WHITE, (5, 12), (6, 12), (8, 12), (10, 12), (12, 12), (14, 12), (16, 12), (18, 12))
    i.rect(5, 21, 18, 22, (115, 84, 79), False)


# ── sitting ─────────────────────────────────────────────────────────────────────────────────────────────
def couch(i, c):
    i.rect(3, 7, 20, 15, c)
    i.rect(2, 11, 5, 18, c)
    i.rect(18, 11, 21, 18, c)
    i.rect(5, 14, 18, 18, lo(c, 0.12))
    i.line([(12, 8), (12, 13)], lo(c))
    i.rect(3, 19, 4, 20, WALNUT)
    i.rect(19, 19, 20, 20, WALNUT)


@icon
def home_couch(i):
    couch(i, (128, 158, 100))
    i.rect(14, 9, 18, 14, (232, 184, 96))


@icon
def couch_moss(i):
    couch(i, MOSS)
    for x in (4, 9, 14):
        i.oval(x, 4, x + 6, 10, hi(MOSS, 0.22))
    i.oval(5, 9, 10, 14, CREAM)
    i.bloom(15, 15, WHITE)
    i.dot(hi(MOSS), (8, 16), (11, 17), (17, 13))


def armchair(i, x, c, s):
    i.rect(x + 1, 11, x + 8, 18, c)
    back = x + 1 if s > 0 else x + 6
    i.rect(back, 5, back + 2, 18, c)
    i.rect(x + 1, 13, x + 8, 15, hi(c, 0.1))
    i.dot(WALNUT, (x + 2, 19), (x + 2, 20), (x + 7, 19), (x + 7, 20))


@icon
def home_armchairs(i):
    armchair(i, 1, (98, 134, 160), 1)
    armchair(i, 13, (176, 122, 78), -1)


@icon
def armchairs_wing(i):
    armchair(i, 1, OCHRE, 1)
    armchair(i, 13, OCHRE, -1)
    i.oval(2, 3, 7, 10, OCHRE)
    i.oval(16, 3, 21, 10, OCHRE)
    i.dot(lo(OCHRE, 0.45), (3, 7), (4, 9), (20, 7), (19, 9))


@icon
def home_chairs(i):
    for x, up in ((3, 0), (13, 3)):
        i.rect(x, 4 + up, x + 6, 6 + up, OAK)
        for k in (0, 3, 6):
            i.line([(x + k, 6 + up), (x + k, 12 + up)], OAK)
        i.rect(x - 1, 12 + up, x + 7, 14 + up, RED)
        i.line([(x, 15 + up), (x, 19 + up)], lo(OAK))
        i.line([(x + 6, 15 + up), (x + 6, 19 + up)], lo(OAK))


@icon
def chairs_painted(i):
    for x, up, c in ((3, 0, RED), (13, 3, BLUE)):
        i.oval(x - 1, 2 + up, x + 7, 7 + up, c)
        i.bloom(x + 3, 4 + up, CREAM)
        for k in (0, 3, 6):
            i.line([(x + k, 6 + up), (x + k, 12 + up)], c)
        i.oval(x - 1, 11 + up, x + 7, 15 + up, hi(c, 0.15))
        i.line([(x, 15 + up), (x, 19 + up)], lo(c))
        i.line([(x + 6, 15 + up), (x + 6, 19 + up)], lo(c))


# ── tables ──────────────────────────────────────────────────────────────────────────────────────────────
@icon
def home_table(i):
    i.rect(2, 9, 21, 13, OAK)
    i.rect(3, 14, 5, 20, lo(OAK, 0.15))
    i.rect(18, 14, 20, 20, lo(OAK, 0.15))
    i.rect(9, 9, 14, 15, CREAM)
    i.rect(11, 6, 12, 9, BLUE)
    i.bloom(11, 4, PINK)


@icon
def table_round(i):
    i.rect(10, 13, 13, 19, lo(OAK))
    i.line([(6, 21), (11, 18), (12, 18), (17, 21)], lo(OAK), 2)
    i.oval(1, 8, 22, 16, lo(OAK, 0.2))
    i.oval(1, 6, 22, 14, OAK)
    i.oval(7, 7, 16, 11, BLUE)
    for x, y in ((9, 6), (13, 6), (11, 4)):
        i.oval(x - 1, y - 1, x + 2, y + 2, (240, 148, 40))


def low_table(i):
    i.rect(2, 9, 21, 15, OAK)
    i.rect(3, 16, 5, 19, lo(OAK, 0.15))
    i.rect(18, 16, 20, 19, lo(OAK, 0.15))


@icon
def home_coffee_table(i):
    low_table(i)
    i.rect(7, 6, 10, 10, WHITE)
    i.dot(WHITE, (11, 7), (11, 8))
    i.rect(13, 9, 18, 11, RED)


@icon
def coffee_table_tile(i):
    low_table(i)
    for x in range(3, 21, 3):
        for y in (10, 13):
            i.rect(x, y, x + 1, y + 1, BLUE if (x // 3 + y) % 2 else (100, 168, 204), False)
    i.poly([(12, 8), (14, 11), (19, 12), (14, 13), (12, 16), (10, 13), (5, 12), (10, 11)], CREAM)
    i.px(12, 12, GOLD)


# ── storage ─────────────────────────────────────────────────────────────────────────────────────────────
def books(i, x0, x1, base, seed):
    cols = [RED, BLUE, GOLD, LEAF, PLUM, CREAM]
    x, k = x0, seed
    while x <= x1:
        h = 3 + (k * 5) % 2
        i.line([(x, base - h + 1), (x, base)], cols[k % 6])
        x += 1
        k += 1


@icon
def home_bookshelf(i):
    i.rect(4, 4, 19, 21, OAK)
    i.rect(6, 6, 17, 19, lo(OAK, 0.5), False)
    for n, b in enumerate((10, 15, 19)):
        books(i, 6, 16, b, n * 2)
        i.line([(5, b + 1), (18, b + 1)], OAK)


@icon
def bookshelf_tall(i):
    i.rect(6, 3, 17, 22, WALNUT)
    i.rect(7, 4, 16, 21, lo(WALNUT, 0.45), False)
    for n, b in enumerate((8, 13, 17, 21)):
        books(i, 8, 15, b, n * 3 + 1)
        i.line([(7, b + 1), (16, b + 1)], hi(WALNUT, 0.1))
    i.rect(10, 1, 13, 2, CLAY)
    i.dot(LEAF, (9, 1), (14, 1), (15, 2), (18, 3), (18, 4), (19, 6), (18, 7))


@icon
def home_wardrobe(i):
    i.rect(4, 3, 19, 20, OAK)
    i.line([(11, 5), (11, 19)], lo(OAK))
    i.line([(12, 5), (12, 19)], hi(OAK))
    i.dot(BRASS, (9, 11), (9, 12), (14, 11), (14, 12))
    i.rect(5, 21, 6, 22, WALNUT)
    i.rect(17, 21, 18, 22, WALNUT)


@icon
def wardrobe_carved(i):
    wood = (140, 78, 52)
    i.oval(4, 1, 19, 9, wood)
    i.rect(4, 5, 19, 21, wood)
    i.line([(11, 7), (11, 20)], lo(wood, 0.4))
    i.oval(10, 2, 13, 5, RED)
    i.dot(LEAF, (8, 4), (9, 4), (14, 4), (15, 4))
    for x, s in ((8, 1), (15, -1)):
        i.line([(x, 19), (x + s, 16), (x - s, 12), (x, 8)], (150, 150, 70))
        i.dot(LEAF, (x + 2 * s, 16), (x - 2 * s, 12), (x + s, 9))
        i.oval(x - 1, 17, x + 1, 19, RED, False)
        i.oval(x - 1, 9, x + 1, 11, RED, False)


@icon
def home_nightstands(i):
    for x in (2, 14):
        i.rect(x, 11, x + 7, 19, OAK)
        i.line([(x + 1, 15), (x + 6, 15)], lo(OAK))
        i.dot(BRASS, (x + 3, 13), (x + 4, 13))
        i.rect(x + 3, 7, x + 4, 10, CREAM)
        i.dot(GOLD, (x + 3, 5), (x + 3, 6))


@icon
def nightstands_drum(i):
    for x in (1, 13):
        i.oval(x, 17, x + 9, 21, lo(RED))
        i.rect(x, 12, x + 9, 19, RED)
        i.line([(x + 1, 13), (x + 3, 18), (x + 5, 13), (x + 7, 18), (x + 8, 15)], (245, 208, 128))
        i.oval(x, 9, x + 9, 13, CREAM)
        i.rect(x + 4, 7, x + 5, 10, WHITE)
        i.dot(GOLD, (x + 4, 5), (x + 4, 6))


# ── rugs ────────────────────────────────────────────────────────────────────────────────────────────────
def rug(i, edge, field):
    i.rect(2, 5, 21, 18, edge)
    i.rect(4, 7, 19, 16, field)
    for x in range(3, 22, 3):
        i.dot(CREAM, (x, 3), (x, 20))


@icon
def home_rug(i):
    rug(i, (150, 58, 46), (184, 74, 58))
    i.poly([(7, 11), (12, 8), (17, 11), (12, 14)], (230, 160, 120))


@icon
def rug_sun(i):
    rug(i, GOLD, (170, 62, 46))
    for dx, dy in ((0, -4), (0, 4), (-6, 0), (6, 0), (-4, -3), (4, -3), (-4, 3), (4, 3)):
        i.line([(12, 11), (12 + dx, 11 + dy)], GOLD)
    i.oval(9, 9, 15, 14, (255, 218, 112))


@icon
def rug_river(i):
    rug(i, (190, 224, 232), (48, 84, 144))
    for y, c in ((9, (96, 160, 200)), (12, (150, 200, 220)), (15, (78, 138, 190))):
        i.line([(x, y + (1 if (x // 3) % 2 else 0)) for x in range(4, 20)], c)
    i.dot(CREAM, (9, 10), (10, 10), (11, 10), (8, 9), (8, 11))


@icon
def rug_meadow(i):
    rug(i, CREAM, (102, 148, 72))
    for x, y, c in ((6, 9, PINK), (12, 10, WHITE), (17, 9, GOLD), (8, 14, GOLD), (15, 14, (164, 140, 232))):
        i.bloom(x, y, c, GOLD if c != GOLD else CLAY)


@icon
def rug_stars(i):
    rug(i, (92, 92, 160), NIGHT)
    i.oval(9, 8, 15, 14, (250, 230, 154), False)
    i.oval(12, 7, 17, 12, NIGHT, False)
    i.dot(WHITE, (6, 9), (7, 14), (17, 14), (18, 9))
    i.dot((250, 230, 154), (6, 12), (5, 13), (7, 13), (6, 14), (15, 15))


# ── walls and windows ───────────────────────────────────────────────────────────────────────────────────
@icon
def home_painting(i):
    i.rect(2, 4, 21, 19, BRASS)
    i.rect(4, 6, 19, 17, (168, 208, 236), False)
    i.rect(4, 13, 19, 17, (122, 170, 102), False)
    i.poly([(6, 13), (11, 8), (17, 13)], (148, 164, 190))
    i.oval(15, 7, 17, 9, (255, 234, 152), False)


@icon
def wall_hanging(i):
    i.line([(2, 3), (21, 3)], WALNUT)
    i.dot(BRASS, (2, 2), (21, 2))
    i.rect(4, 4, 19, 19, (184, 76, 56))
    i.rect(6, 6, 17, 16, (245, 200, 122), False)
    i.oval(13, 7, 16, 10, (224, 100, 52), False)
    for x in (7, 12):
        c = (92, 50, 44)
        i.rect(x, 11, x + 3, 12, c, False)
        i.dot(c, (x + 1, 10), (x + 4, 10), (x + 4, 9), (x, 13), (x, 14), (x + 3, 13), (x + 3, 14))
    for x in range(5, 20, 2):
        i.dot((245, 208, 128), (x, 20), (x, 21))


@icon
def mirror_round(i):
    i.line([(8, 5), (12, 1), (15, 5)], lo(BRASS))
    i.oval(3, 4, 20, 21, BRASS)
    i.oval(6, 7, 17, 18, (178, 214, 230), False)
    i.line([(8, 11), (11, 8)], WHITE, 2)
    i.px(9, 14, WHITE)


def window(i):
    i.rect(5, 5, 18, 17, WALNUT)
    i.rect(6, 6, 17, 16, (160, 204, 234), False)
    i.rect(6, 13, 17, 16, (140, 186, 126), False)
    i.line([(11, 6), (11, 16)], WALNUT)
    i.line([(6, 11), (17, 11)], WALNUT)
    i.rect(4, 18, 19, 19, OAK)


@icon
def home_curtains(i):
    window(i)
    i.poly([(3, 4), (10, 4), (5, 17), (3, 17)], (230, 143, 133))
    i.poly([(20, 4), (13, 4), (18, 17), (20, 17)], (230, 143, 133))
    i.line([(5, 6), (4, 15)], hi((230, 143, 133)))


@icon
def curtains_blue(i):
    window(i)
    i.line([(1, 2), (22, 2)], BRASS)
    for s, x in ((1, 2), (-1, 21)):
        i.poly([(x, 3), (x + 8 * s, 3), (x + 2 * s, 12), (x + 5 * s, 21), (x, 21)], BLUE)
        i.line([(x + s, 11), (x + 3 * s, 11)], CREAM)
        i.line([(x + 5 * s, 3), (x + s, 9)], hi(BLUE))


@icon
def curtains_rust(i):
    window(i)
    rust = (190, 90, 46)
    i.line([(1, 2), (22, 2)], WALNUT)
    i.poly([(3, 3), (20, 3), (18, 7), (12, 5), (5, 7)], hi(rust, 0.12))
    for x in (2, 17):
        i.rect(x, 3, x + 4, 20, rust)
        i.line([(x + 2, 4), (x + 2, 19)], lo(rust))
        i.line([(x, 17), (x + 4, 17)], GOLD)


@icon
def glass_rose(i):
    i.rect(2, 3, 21, 20, (56, 40, 52), False)
    for x, y, c in ((3, 4, GOLD), (17, 4, PINK), (3, 16, PINK), (17, 16, GOLD)):
        i.rect(x, y, x + 3, y + 3, c, False)
    for k in range(8):
        a0, a1 = math.tau * k / 8, math.tau * (k + 1) / 8
        i.poly([(12, 12), (12 + math.cos(a0) * 8, 12 + math.sin(a0) * 8), (12 + math.cos(a1) * 8, 12 + math.sin(a1) * 8)],
               RED if k % 2 else (235, 80, 108))
    i.oval(8, 8, 16, 16, (250, 168, 172))
    i.oval(10, 10, 14, 14, GOLD)
    i.line([(4, 9), (8, 5)], WHITE)


@icon
def glass_sea(i):
    i.rect(2, 3, 21, 20, (32, 56, 66), False)
    i.rect(3, 4, 20, 19, (168, 230, 224), False)
    i.oval(14, 5, 18, 9, (252, 234, 152), False)
    for y, c in ((10, (92, 194, 178)), (13, (52, 148, 168)), (16, (36, 108, 142))):
        i.poly([(3, y + 1), (7, y - 1), (11, y + 1), (15, y - 1), (20, y + 1), (20, 19), (3, 19)], c)
        i.line([(3, y + 1), (7, y - 1), (11, y + 1), (15, y - 1), (20, y + 1)], (32, 56, 66))
    i.line([(11, 4), (11, 19)], (32, 56, 66))
    i.line([(4, 9), (7, 6)], WHITE)


# ── pots, plants and pretty things ──────────────────────────────────────────────────────────────────────
@icon
def home_plant(i):
    for x, y in ((4, 6), (15, 6), (6, 2), (13, 2), (10, 0), (3, 10), (16, 10)):
        i.line([(12, 15), (x + 2, y + 3)], lo(LEAF))
        i.oval(x, y + 1, x + 5, y + 5, LEAF)
    i.poly([(7, 15), (17, 15), (15, 22), (9, 22)], CLAY)
    i.rect(6, 14, 18, 16, hi(CLAY, 0.12))


@icon
def vase_tall(i):
    for x, y in ((9, 2), (13, 1), (16, 4)):
        i.line([(12, 11), (x, y)], (138, 154, 76))
        i.rect(x - 1, y, x, y + 3, WALNUT, False)
    i.line([(11, 11), (5, 6)], LEAF)
    i.oval(6, 11, 17, 22, CLAY)
    i.rect(9, 9, 14, 13, CLAY)
    i.rect(8, 8, 15, 9, hi(CLAY, 0.2))
    i.line([(6, 16), (17, 16)], lo(CLAY, 0.5))
    i.dot(CREAM, (8, 18), (11, 18), (14, 18))


@icon
def vase_painted(i):
    for x, y, c in ((5, 6, PINK), (17, 5, GOLD), (11, 2, RED), (19, 10, (184, 132, 230)), (4, 11, WHITE)):
        i.line([(12, 13), (x, y)], LEAF)
        i.bloom(x, y, c)
    i.dot(LEAF, (8, 9), (9, 9), (15, 9), (14, 10), (10, 7))
    i.oval(6, 12, 17, 21, BLUE)
    i.rect(9, 10, 14, 13, BLUE)
    i.rect(7, 16, 16, 18, CREAM, False)
    i.dot(BLUE, (8, 17), (11, 17), (14, 17))
    i.rect(9, 22, 14, 22, lo(BLUE), False)


@icon
def pot_tree(i):
    i.line([(12, 11), (12, 17)], WALNUT, 2)
    i.oval(4, 4, 13, 12, lo(LEAF, 0.15))
    i.oval(10, 3, 19, 12, lo(LEAF, 0.15))
    i.oval(7, 1, 16, 9, hi(LEAF, 0.12))
    for x, y in ((6, 9), (16, 8), (12, 3), (9, 5), (13, 11)):
        i.oval(x, y, x + 2, y + 2, (245, 148, 36), False)
    i.poly([(7, 16), (17, 16), (15, 22), (9, 22)], TEAL)
    i.rect(6, 15, 18, 17, hi(TEAL, 0.15))


@icon
def mended_pot(i):
    brown, gold = (116, 80, 68), (255, 214, 92)
    i.line([(12, 9), (17, 3)], WALNUT)
    i.line([(13, 7), (8, 2)], WALNUT)
    for x, y in ((17, 3), (8, 2), (15, 6)):
        i.bloom(x, y, (250, 196, 208), RED)
    i.oval(3, 9, 20, 22, brown)
    i.oval(7, 7, 16, 11, hi(brown, 0.15))
    i.oval(9, 8, 14, 10, lo(brown, 0.5), False)
    i.line([(8, 10), (9, 14), (6, 17), (8, 21)], gold)
    i.line([(9, 14), (15, 15), (16, 20)], gold)
    i.line([(15, 15), (19, 13)], gold)


@icon
def tea_set(i):
    i.oval(1, 15, 22, 22, OAK)
    i.oval(6, 7, 15, 16, WHITE)
    i.line([(7, 11), (14, 11)], BLUE)
    i.rect(9, 5, 12, 7, WHITE)
    i.px(10, 4, BLUE)
    i.line([(15, 11), (19, 7)], WHITE, 2)
    i.line([(6, 9), (3, 10), (3, 13), (6, 14)], WHITE)
    for x in (3, 9, 16):
        y = 18 if x == 9 else 17
        i.rect(x, y - 2, x + 3, y + 1, WHITE)
        i.line([(x, y - 1), (x + 3, y - 1)], BLUE)


# ── lamps ───────────────────────────────────────────────────────────────────────────────────────────────
def stand(i, c, top=11):
    i.line([(11, top), (11, 20)], c)
    i.line([(12, top), (12, 20)], hi(c, 0.15))
    i.oval(7, 19, 16, 22, c)


@icon
def home_lamp(i):
    stand(i, IRON)
    i.poly([(5, 11), (18, 11), (15, 3), (8, 3)], (250, 220, 158))
    i.line([(8, 4), (6, 10)], (255, 244, 205))
    i.line([(5, 11), (18, 11)], GOLD)


@icon
def lamp_brass(i):
    stand(i, lo(BRASS, 0.15), 15)
    i.oval(6, 4, 17, 16, BRASS)
    i.poly([(8, 5), (15, 5), (12, 1), (11, 1)], lo(BRASS, 0.1))
    i.rect(7, 15, 16, 16, lo(BRASS))
    for x, y in ((9, 8), (12, 7), (14, 9), (10, 11), (13, 12), (9, 13), (15, 12)):
        i.px(x, y, (255, 244, 180))
    i.dot((255, 224, 128), (2, 6), (21, 4), (20, 14), (3, 13))


@icon
def lamp_paper(i):
    i.line([(11, 16), (6, 22)], WALNUT)
    i.line([(12, 16), (17, 22)], WALNUT)
    i.line([(11, 16), (11, 22)], WALNUT)
    i.oval(4, 2, 19, 18, (245, 224, 178))
    i.oval(8, 5, 15, 15, (255, 244, 208), False)
    for y in (6, 10, 14):
        i.line([(5, y), (18, y)], (206, 170, 118))
    i.rect(9, 1, 14, 2, WALNUT)
    i.rect(9, 17, 14, 18, WALNUT)


@icon
def lamp_gem(i):
    stand(i, (66, 56, 72), 14)
    top, l, mid, r, bl, br = (12, 1), (4, 7), (12, 9), (20, 7), (8, 15), (16, 15)
    for pts, c in (((top, l, mid), (174, 110, 224)), ((top, mid, r), (68, 188, 180)), ((l, bl, mid), (246, 176, 68)),
                   ((mid, bl, br), (230, 92, 130)), ((mid, br, r), (92, 140, 230)), ((l, (5, 12), bl), (146, 200, 96)),
                   ((r, br, (19, 12)), (174, 110, 224))):
        i.poly(pts, c)
        i.line(list(pts) + [pts[0]], (60, 46, 66))
    i.dot(WHITE, (9, 5), (11, 3))


@icon
def lamp_shell(i):
    i.oval(2, 18, 21, 22, WALNUT)
    for x0, y0, c in ((3, 8, (82, 176, 130)), (9, 4, (80, 140, 210)), (16, 11, (222, 148, 52))):
        i.rect(x0, y0 + 3, x0 + 4, 19, c)
        i.rect(x0 + 1, y0, x0 + 3, y0 + 3, hi(c, 0.15))
        i.line([(x0 + 1, y0 + 5), (x0 + 1, 17)], hi(c, 0.55))
        i.dot((255, 196, 76), (x0 + 2, 15), (x0 + 2, 16), (x0 + 3, 16))
        i.px(x0 + 2, 17, (255, 244, 190))


# ── the great tank, the glass garden, and the garden by the door ────────────────────────────────────────
@icon
def tank_big(i):
    i.rect(2, 18, 21, 21, WALNUT)
    i.rect(2, 5, 21, 17, (112, 178, 204))
    i.rect(3, 15, 20, 16, (232, 210, 158), False)
    i.rect(1, 3, 22, 5, BRASS)
    i.line([(1, 3), (1, 18)], BRASS)
    i.line([(22, 3), (22, 18)], lo(BRASS))
    for x, y, c in ((5, 8, (245, 148, 56)), (12, 12, (226, 120, 214))):
        i.oval(x, y, x + 5, y + 2, c, False)
        i.dot(c, (x - 1, y), (x - 1, y + 2))
        i.px(x + 4, y + 1, INK[:3])
    i.line([(17, 14), (18, 11), (17, 8)], LEAF)


@icon
def glass_garden(i):
    i.rect(3, 18, 20, 20, WALNUT)
    i.line([(3, 18), (20, 18)], BRASS)
    i.d.pieslice([3, 3, 20, 20], 180, 360, fill=GLASS + (255,))
    i.rect(3, 11, 20, 17, GLASS, False)
    i.line([(6, 9), (9, 5)], WHITE)
    i.oval(4, 14, 11, 18, LEAF)
    i.oval(9, 13, 19, 18, hi(LEAF, 0.15))
    i.bloom(7, 13, PINK)
    i.bloom(16, 12, GOLD)
    i.dot(PLUM, (12, 6), (13, 7), (15, 6), (14, 7))
    i.dot((190, 140, 240), (11, 7), (12, 8), (16, 7), (15, 8))
    i.rect(11, 1, 12, 2, BRASS)
    i.rect(4, 21, 5, 22, WALNUT)
    i.rect(18, 21, 19, 22, WALNUT)


def planter(i):
    i.rect(3, 16, 20, 22, (142, 94, 56))
    i.rect(2, 15, 21, 16, (178, 128, 76))
    i.line([(8, 17), (8, 21)], WALNUT)
    i.line([(15, 17), (15, 21)], WALNUT)


@icon
def planter_tulips(i):
    planter(i)
    for x, y, c in ((5, 7, RED), (11, 4, GOLD), (17, 7, PINK)):
        i.line([(x, y), (x, 14)], LEAF)
        i.line([(x, 14), (x - 2, 11)], hi(LEAF, 0.2))
        i.rect(x - 2, y - 2, x + 2, y + 1, c)
        i.dot(c, (x - 2, y - 3), (x, y - 3), (x + 2, y - 3))


@icon
def planter_sunflowers(i):
    planter(i)
    for x, y, r in ((6, 8, 3), (16, 7, 4)):
        i.line([(x, y), (x, 14)], LEAF, 2)
        i.oval(x - r - 1, y - r - 1, x + r + 1, y + r + 1, GOLD)
        i.oval(x - r + 2, y - r + 2, x + r - 2, y + r - 2, WALNUT, False)
        i.dot(GOLD, (x - r - 2, y), (x + r + 2, y), (x, y - r - 2))
    i.oval(9, 11, 13, 14, LEAF)


@icon
def herb_barrel(i):
    for x, y, c in ((3, 6, (146, 170, 134)), (7, 2, (160, 118, 220)), (13, 6, (80, 156, 78))):
        i.oval(x, y + 1, x + 7, y + 8, c)
        i.dot(hi(c, 0.4), (x + 2, y + 3), (x + 4, y + 2))
    i.rect(4, 12, 19, 22, (150, 98, 58))
    for x in (8, 12, 16):
        i.line([(x, 13), (x, 21)], WALNUT)
    i.line([(4, 14), (19, 14)], IRON)
    i.line([(4, 20), (19, 20)], IRON)


@icon
def birdbath(i):
    i.oval(7, 19, 16, 22, lo(STONE, 0.15))
    i.poly([(10, 14), (14, 14), (13, 18), (15, 20), (9, 20), (11, 18)], STONE)
    i.oval(3, 11, 20, 16, lo(STONE, 0.1))
    i.oval(3, 9, 20, 14, STONE)
    i.oval(5, 10, 18, 13, (110, 168, 204), False)
    i.line([(7, 11), (9, 11)], WHITE)
    brown = (124, 88, 66)
    i.oval(12, 4, 18, 9, brown)
    i.oval(10, 2, 14, 6, brown)
    i.oval(12, 6, 15, 8, (240, 142, 82), False)
    i.dot(GOLD, (9, 4))
    i.dot(INK[:3], (11, 3))
    i.line([(18, 6), (21, 4)], lo(brown))


def main():
    os.makedirs(OUT, exist_ok=True)
    made = {}
    for key, fn in ICONS.items():
        i = Icon()
        fn(i)
        made[key] = i.finish()
        made[key].save(os.path.join(OUT, key + ".png"))
    print("%d icons" % len(made))
    if len(sys.argv) > 1:
        cols = 8
        rows = (len(made) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * 25 * 8, rows * 25 * 8), (22, 40, 58, 255))
        for k, (key, im) in enumerate(made.items()):
            sheet.alpha_composite(im.resize((N * 8, N * 8), Image.NEAREST), ((k % cols) * 200 + 4, (k // cols) * 200 + 4))
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
