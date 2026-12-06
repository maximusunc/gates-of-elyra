"""
Loftreach -- the sky-island world -- pixel art: bright, breezy and high.

Built on the machinery the other worlds already have (nothing shared is edited; the new ramps are registered
on the imported modules at run time, as stillglass.py does):
  * trees      -- trees.make_grove_parts with fresh, sunlit ramps (so the shapes are the grove's);
  * ground     -- a seamless sunlit TURF tile and a stratified ROCK tile (the islands' cliff faces and the
                  stone under them), both opaque and tiling; the client fills each island's outline with them;
  * litter     -- a small detail atlas for the islands' grass (tufts, clover, daisies, windflowers, feathers);
  * clouds     -- soft pixel clouds in a few sizes (the sea of cloud under the islands) and bright high clouds
                  (the ones that, seen from far above, make the picture);
  * props      -- small procedural sprites on nocthollow.py's Canvas: the windmill tower (its sails are drawn by
                  the client so they turn), kite stakes, weathervanes, signs, hay, barrels, a bird-perch ...

Deterministic (seeded by name): re-running reproduces the PNGs byte for byte. Baked by tools/gen_loftreach.py.
"""

import math
import random

from PIL import Image

import ground
import nocthollow as noc
import trees
from nocthollow import Canvas, lit, mix  # noqa: F401

# ------------------------------------------------------------------ palettes (0..255 for trees)
trees.FOLIAGE.update({
    "lr_green":   ((46, 108, 70), (92, 168, 84), (170, 220, 116)),
    "lr_lime":    ((70, 130, 70), (128, 190, 84), (206, 238, 124)),
    "lr_pine":    ((30, 84, 84), (60, 130, 112), (124, 188, 146)),
    "lr_blossom": ((160, 70, 110), (232, 128, 164), (255, 208, 220)),
    "lr_gold":    ((172, 104, 36), (228, 164, 56), (252, 220, 116)),
    "lr_birch":   ((70, 130, 84), (126, 186, 100), (196, 234, 138)),
})
trees.BARK.update({
    "lr_bark": ((84, 62, 48), (126, 94, 68), (176, 140, 102)),
    "lr_pale": ((120, 112, 104), (214, 208, 196), (246, 244, 236)),
})

GROVE = {
    "round_a":   ("round", 1, "lr_green", "lr_bark", None),
    "round_b":   ("round", 2, "lr_lime", "lr_bark", None),
    "oak_a":     ("oak", 1, "lr_green", "lr_bark", None),
    "birch_a":   ("birch", 1, "lr_birch", "lr_pale", None),
    "birch_b":   ("birch", 2, "lr_birch", "lr_pale", None),
    "pine_a":    ("pine", 1, "lr_pine", "lr_bark", None),
    "pine_b":    ("pine", 2, "lr_pine", "lr_bark", None),
    "blossom_a": ("round", 5, "lr_blossom", "lr_bark", None),
    "blossom_b": ("round", 3, "lr_blossom", "lr_bark", None),
    "fruit_a":   ("round", 4, "lr_lime", "lr_bark", "fruit"),
    "gold_a":    ("oak", 3, "lr_gold", "lr_bark", None),
}
GREAT = {
    "great_apple": ("great_round", 8, "lr_lime", "lr_bark", "fruit"),
    "great_oak":   ("great_oak", 7, "lr_green", "lr_bark", None),
}
UNDERSTORY = {
    "bush_a": ("bush", 1, "lr_green", "lr_bark", None),
    "bush_b": ("bush", 2, "lr_lime", "lr_bark", None),
    "bush_bloom": ("bush", 5, "lr_green", "lr_bark", "blossom"),
    "stump": ("stump", 1, "lr_green", "lr_bark", None),
}


def tree_parts(spec):
    return trees.make_grove_parts(*spec)


# ------------------------------------------------------------------ seamless tiles
TILE = ground.TILE   # 128


def _periodic(seed, waves=6, fmax=5):
    """A periodic scalar field over the tile as a function (x, y) -> roughly 0..1: a few integer-frequency
    sines, so the tile repeats with no seam."""
    rng = random.Random(seed)
    parts = [(rng.randint(1, fmax), rng.randint(0, fmax), rng.random() * math.tau, rng.random() * math.tau) for _ in range(waves)]

    def f(x, y):
        s = 0.0
        for (kx, ky, p1, p2) in parts:
            s += math.sin(math.tau * (kx * x + ky * y) / TILE + p1) * math.cos(math.tau * (ky * x - kx * y) / TILE + p2)
        return 0.5 + 0.5 * max(-1.0, min(1.0, s / (waves * 0.55)))
    return f


BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

TURF = ((78, 148, 78), (104, 176, 88), (140, 206, 100), (190, 232, 126))   # dark, base, light, glint


def turf_tile():
    """Seamless sunlit turf: broad soft light and dark swells dithered into three greens, short blades, a few
    bright glints. Opaque."""
    rng = random.Random("loftreach-turf")
    swell = _periodic("turf-swell", 7, 3)
    img = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 255))
    px = img.load()
    grid = [[1] * TILE for _ in range(TILE)]
    for y in range(TILE):
        for x in range(TILE):
            v = swell(x, y)
            d = (BAYER[y % 4][x % 4] / 16.0 - 0.5) * 0.22
            v += d
            grid[y][x] = 0 if v < 0.30 else (2 if v > 0.72 else 1)
    # blades: little 'v' strokes of the lighter and darker greens
    for _ in range(330):
        x, y = rng.randrange(TILE), rng.randrange(TILE)
        c = rng.choice([0, 0, 2, 2, 3])
        grid[y % TILE][x % TILE] = c
        if rng.random() < 0.7:
            grid[(y - 1) % TILE][x % TILE] = max(c, 1) if c != 0 else 0
        if rng.random() < 0.3:
            grid[(y - 2) % TILE][(x + rng.choice([-1, 1])) % TILE] = c
    for y in range(TILE):
        for x in range(TILE):
            r, g, b = TURF[grid[y][x]]
            px[x, y] = (r, g, b, 255)
    return img


ROCK = ((92, 78, 74), (134, 114, 98), (176, 154, 124), (214, 194, 156))


def rock_tile():
    """Seamless stratified rock: horizontal bands of warm stone, vertical cracks, chips. Opaque."""
    rng = random.Random("loftreach-rock")
    bands = _periodic("rock-bands", 5, 2)
    img = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 255))
    px = img.load()
    grid = [[1] * TILE for _ in range(TILE)]
    for y in range(TILE):
        # strata: the band index depends mostly on y, wobbled by x
        for x in range(TILE):
            v = 0.5 + 0.5 * math.sin(math.tau * (y * 3 + 4.0 * math.sin(math.tau * x / TILE * 2)) / TILE)
            v = 0.6 * v + 0.4 * bands(x, y)
            v += (BAYER[y % 4][x % 4] / 16.0 - 0.5) * 0.18
            grid[y][x] = 0 if v < 0.34 else (2 if v > 0.66 else 1)
    for _ in range(26):   # cracks
        x, y = rng.randrange(TILE), rng.randrange(TILE)
        for _k in range(rng.randint(4, 14)):
            grid[y % TILE][x % TILE] = 0
            y += 1
            x += rng.choice([-1, 0, 0, 1])
    for _ in range(90):   # chips
        x, y = rng.randrange(TILE), rng.randrange(TILE)
        grid[y][x] = 3
        grid[y][(x + 1) % TILE] = 2
    for y in range(TILE):
        for x in range(TILE):
            r, g, b = ROCK[grid[y][x]]
            px[x, y] = (r, g, b, 255)
    return img


# ------------------------------------------------------------------ clouds
def _cloud(w, h, seed, top, mid, bot, flat=0.55):
    """One pixel cloud: round lobes of different sizes on a flat bottom, lit from above (each lobe shaded by its
    own height), with a dithered edge. RGBA."""
    rng = random.Random(seed)
    base_y = h * 0.86
    lobes = []
    x = w * 0.10
    while x < w * 0.90:
        r = rng.uniform(h * 0.32, h * 0.62)
        # the taller lobes in the middle, small ones at the ends
        mid_k = 1.0 - abs((x / w) - 0.5) * 1.1
        r *= max(0.55, mid_k)
        lobes.append((x, base_y - r * 0.55, r))
        x += r * rng.uniform(0.9, 1.35)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            best = None
            for (cx, cy, r) in lobes:
                d = ((x - cx) ** 2 + (y - cy) ** 2) / (r * r)
                if d <= 1.0 and y <= base_y and (best is None or (1.0 - d) > best[0]):
                    best = (1.0 - d, cy, r)
            if best is None:
                continue
            inside, cy, r = best
            if inside < 0.12 and BAYER[y % 4][x % 4] / 16.0 > inside * 8.0:
                continue
            t = (y - (cy - r)) / (2.0 * r)
            col = top if t < 0.34 else (mid if t < 0.66 else bot)
            px[x, y] = (col[0], col[1], col[2], 255)
    return img


CLOUD_LOW = {   # the sea below the islands: pale blue-white, a cool underside
    "lr_cloud_a": (176, 56, 11), "lr_cloud_b": (232, 72, 12), "lr_cloud_c": (128, 44, 13), "lr_cloud_d": (288, 84, 14),
}
CLOUD_HIGH = {   # the high clouds that make the picture: brighter, warmer underside
    "lr_hicloud_a": (120, 44, 21), "lr_hicloud_b": (168, 56, 22),
}


CLOUD_PUFF = {   # one round puff of high cloud: the day's pictures are drawn in lines of these (docs/worlds/loftreach.md)
    "lr_hicloud_puff": (40, 34, 23),
}


def _puff(w, h, seed):
    """A round puff of cloud: a few overlapping lobes clustered on a ball, lit from the top left, dithered edge."""
    rng = random.Random(seed)
    cx, cy = w * 0.5, h * 0.54
    lobes = [(cx, cy, h * 0.40)]
    for k in range(5):
        a = math.tau * k / 5 + rng.uniform(-0.3, 0.3)
        r = h * rng.uniform(0.22, 0.30)
        d = h * 0.24
        lobes.append((cx + math.cos(a) * d * 1.25, cy + math.sin(a) * d * 0.85 - 2, r))
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    top, mid, bot = (255, 255, 255), (244, 247, 255), (206, 220, 246)
    for y in range(h):
        for x in range(w):
            best = None
            for (lx, ly, r) in lobes:
                d = ((x - lx) ** 2 + (y - ly) ** 2) / (r * r)
                if d <= 1.0 and (best is None or (1.0 - d) > best[0]):
                    best = (1.0 - d, lx, ly, r)
            if best is None:
                continue
            inside, lx, ly, r = best
            if inside < 0.14 and BAYER[y % 4][x % 4] / 16.0 > inside * 7.0:
                continue
            # lit from the upper left, over the whole ball and each lobe
            t = 0.6 * (y - (cy - h * 0.4)) / (h * 0.8) + 0.4 * (y - (ly - r)) / (2.0 * r) + 0.12 * (x - cx) / w
            col = top if t < 0.40 else (mid if t < 0.70 else bot)
            px[x, y] = (col[0], col[1], col[2], 255)
    return img


def cloud_sprite(name):
    if name in CLOUD_PUFF:
        w, h, seed = CLOUD_PUFF[name]
        return _puff(w, h, "lr-%s-%d" % (name, seed))
    if name in CLOUD_LOW:
        w, h, seed = CLOUD_LOW[name]
        return _cloud(w, h, "lr-%s-%d" % (name, seed), (252, 253, 255), (222, 235, 250), (186, 208, 238))
    w, h, seed = CLOUD_HIGH[name]
    return _cloud(w, h, "lr-%s-%d" % (name, seed), (255, 255, 255), (246, 248, 255), (214, 226, 248))


# ------------------------------------------------------------------ litter on the grass
GRASS_T = ((70, 132, 74), (112, 178, 92), (176, 224, 120))
CLOVER = ((60, 124, 78), (100, 166, 96), (150, 206, 120))
DAISY = ((220, 220, 206), (252, 252, 244), (255, 214, 92))
WIND = ((150, 96, 200), (206, 150, 240), (250, 226, 255))
POPPY = ((190, 52, 48), (240, 98, 80), (255, 190, 150))
BUTTER = ((214, 160, 36), (250, 208, 70), (255, 244, 170))
PEBBLE = ((110, 100, 96), (160, 148, 136), (214, 202, 184))
FEATHER = ((150, 160, 176), (212, 220, 232), (250, 252, 255))

DETAILS = {
    "tuft_a": (GRASS_T, False, [
        "..3..3.",
        ".23.32.",
        ".22.22.",
        "122.221",
        "1221221",
    ]),
    "tuft_b": (GRASS_T, False, [
        "...3...",
        "..32.3.",
        ".322.2.",
        "12222.1",
    ]),
    "clover": (CLOVER, False, [
        ".3.3.",
        "32323",
        ".222.",
        "..1..",
    ]),
    "daisy": (DAISY, False, [
        ".1.1.",
        "1.3.1",
        ".131.",
        "..1..",
        "..1..",
    ]),
    "windflower": (WIND, False, [
        "..3..",
        ".323.",
        "..2..",
        "..1..",
        "..1..",
    ]),
    "poppy": (POPPY, False, [
        ".3.3.",
        "32223",
        ".212.",
        "..1..",
        "..1..",
    ]),
    "buttercup": (BUTTER, False, [
        "..3..",
        ".323.",
        "..2..",
        "..1..",
    ]),
    "pebbles": (PEBBLE, False, [
        ".33..3",
        ".21.31",
        "......",
        "..32..",
        "..21..",
    ]),
    "feather": (FEATHER, False, [
        "...33",
        "..32.",
        ".32..",
        "32...",
        "1....",
    ]),
}


def _detail(name):
    ramp, outlined, rows = DETAILS[name]
    h, w = len(rows), max(len(r) for r in rows)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows):
        assert len(row) == w, "%s row %d is %d cols, wanted %d" % (name, y, len(row), w)
        for x, ch in enumerate(row):
            if ch == '.':
                continue
            px[x, y] = tuple(ramp[int(ch) - 1]) + (255,)
    return img


def detail_atlas():
    """(image, index) with index {name: [x, y, w, h]}."""
    imgs = {n: _detail(n) for n in DETAILS}
    width = sum(i.width + 1 for i in imgs.values())
    height = max(i.height for i in imgs.values())
    atlas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    index, x = {}, 0
    for n, im in imgs.items():
        atlas.paste(im, (x, 0), im)
        index[n] = [x, 0, im.width, im.height]
        x += im.width + 1
    return atlas, index


# ------------------------------------------------------------------ props
STONE = ((0.46, 0.44, 0.44), (0.66, 0.63, 0.60), (0.88, 0.85, 0.80))
STONE_WARM = ((0.52, 0.44, 0.38), (0.74, 0.64, 0.52), (0.94, 0.86, 0.72))
WASH = ((0.70, 0.66, 0.62), (0.90, 0.88, 0.84), (1.00, 0.99, 0.95))   # whitewash
WOOD = ((0.36, 0.26, 0.18), (0.56, 0.42, 0.28), (0.78, 0.62, 0.42))
WOOD_PALE = ((0.50, 0.40, 0.30), (0.72, 0.60, 0.44), (0.92, 0.82, 0.62))
ROOF = ((0.50, 0.22, 0.20), (0.76, 0.34, 0.28), (0.94, 0.54, 0.42))
STRAW = ((0.70, 0.54, 0.24), (0.90, 0.74, 0.36), (1.00, 0.92, 0.58))
IRON = ((0.20, 0.22, 0.28), (0.34, 0.38, 0.46), (0.56, 0.62, 0.72))
SKY_BLUE = ((0.28, 0.48, 0.74), (0.46, 0.68, 0.92), (0.74, 0.88, 1.00))
LEAFC = ((0.22, 0.46, 0.28), (0.36, 0.64, 0.34), (0.62, 0.84, 0.46))
GOLD = ((0.80, 0.56, 0.14), (0.98, 0.78, 0.26), (1.00, 0.94, 0.58))
SCRATCH = (0.30, 0.26, 0.24)


def _p_windmill(c):
    """The tower of a windmill: a round whitewashed stone tower with a red cap, a door and two windows. The sails
    are drawn by the client (they turn) from the hub, which sits at pixel (32, 30) of this 64 x 110 sprite."""
    gy = c.h - 2
    # base: wide stone plinth
    c.poly([(10, gy), (14, gy - 14), (50, gy - 14), (54, gy)], lambda x, y, dx, dy: c.put(x, y, lit(STONE_WARM, dx * 0.8, dy * 0.4, 30)))
    # tower: tapering whitewash
    for y in range(30, gy - 12):
        t = (y - 30) / float(gy - 42)
        half = 11 + 9 * t
        for x in range(int(32 - half), int(32 + half) + 1):
            dx = x - 32
            c.put(x, y, WASH[2] if dx < -half * 0.45 else (WASH[0] if dx > half * 0.55 else WASH[1]))
    # courses of stone showing through
    for y in range(40, gy - 14, 9):
        t = (y - 30) / float(gy - 42)
        half = 11 + 9 * t
        for x in range(int(32 - half) + 2, int(32 + half) - 1, 4):
            c.put(x, y, WASH[0], solid=False)
    # cap
    c.poly([(18, 32), (22, 18), (32, 10), (42, 18), (46, 32)], lambda x, y, dx, dy: c.put(x, y, lit(ROOF, dx * 0.8, dy * 0.8, 14)))
    c.ellipse(32, 31, 15, 3, lambda x, y, dx, dy: c.put(x, y, WOOD[0]) if y >= 31 else None)
    # the hub
    c.disc(32, 30, 3, lambda x, y, dx, dy: c.put(x, y, lit(IRON, dx, dy, 3)))
    # door and windows
    c.poly([(27, gy - 14), (27, gy - 26), (32, gy - 31), (37, gy - 26), (37, gy - 14)], lambda x, y, dx, dy: c.put(x, y, WOOD[1] if dx < 3 else WOOD[0]))
    c.put(36, gy - 21, GOLD[1], solid=False)
    for (wx, wy) in [(26, 56), (38, 56)]:
        c.poly([(wx - 2, wy + 5), (wx - 2, wy), (wx, wy - 2), (wx + 2, wy), (wx + 2, wy + 5)], lambda x, y, dx, dy: c.put(x, y, SKY_BLUE[1] if dy < 1 else SKY_BLUE[0]))
    c.ellipse(32, gy, 22, 2, lambda x, y, dx, dy: c.put(x, y, STONE_WARM[0]) if y >= gy else None)


def _p_kite_stake(c):
    """A stake with a spool of line and a couple of spare kites folded against it."""
    gy = c.h - 2
    c.poly([(7, gy), (7, 6), (9, 3), (11, 6), (11, gy)], lambda x, y, dx, dy: c.put(x, y, lit(WOOD, dx * 0.7, dy * 0.4, 6)))
    c.ellipse(9, 12, 4, 5, lambda x, y, dx, dy: c.put(x, y, lit(WOOD_PALE, dx, dy, 4)))
    for y in range(8, 17, 2):
        for x in range(6, 13):
            c.put(x, y, SKY_BLUE[2] if (x + y) % 3 else SKY_BLUE[1], solid=False)
    c.ellipse(9, gy, 5, 1.6, lambda x, y, dx, dy: c.put(x, y, STONE[0]) if y >= gy else None)


def _p_vane(c):
    """A weathervane: a tall iron pole and the four letters' crossbar, with a gold finial at the top. Its ARROW is
    drawn by the client (the world director), so it can swing in the wind and, one day in six, turn right round.
    The arrow's pivot is pixel (11, 8) of this 26 x 46 sprite."""
    gy = c.h - 2
    for y in range(9, gy):
        c.put(10, y, IRON[1])
        c.put(11, y, IRON[2] if y % 3 else IRON[1])
    for x in range(5, 18):
        c.put(x, 16, IRON[1])
    for (x, y) in [(5, 15), (17, 15), (11, 12), (11, 20)]:
        c.put(x, y, GOLD[1])
    c.disc(11, 8, 1.6, lambda x, y, dx, dy: c.put(x, y, GOLD[2] if dx + dy < 0 else GOLD[1]))
    c.ellipse(10, gy, 6, 1.6, lambda x, y, dx, dy: c.put(x, y, STONE[0]) if y >= gy else None)


def _p_sign(c):
    gy = c.h - 2
    c.poly([(7, gy), (7, 5), (9, 4), (11, 5), (11, gy)], lambda x, y, dx, dy: c.put(x, y, lit(WOOD, dx * 0.7, dy * 0.4, 6)))
    c.poly([(1, 5), (13, 3), (16, 6), (13, 9), (1, 9)], lambda x, y, dx, dy: c.put(x, y, lit(WOOD_PALE, dx * 0.5, dy, 8)))
    for x in range(3, 12):
        c.put(x, 6, SCRATCH, solid=False)
    for x in range(3, 9):
        c.put(x, 8, SCRATCH, solid=False)
    c.ellipse(9, gy, 5, 1.6, lambda x, y, dx, dy: c.put(x, y, STONE[0]) if y >= gy else None)


def _p_boulder(c):
    gy = c.h - 2
    pts = [(2, gy), (1, 9), (4, 4), (10, 2), (16, 4), (19, 9), (18, gy)]
    c.poly(pts, lambda x, y, dx, dy: c.put(x, y, lit(STONE_WARM, dx, dy * 0.7, 9)))
    for (x, y) in [(5, 6), (6, 6), (7, 5), (14, 4), (15, 5)]:
        c.put(x, y, LEAFC[1], solid=False)
    c.ellipse(10, gy, 10, 2, lambda x, y, dx, dy: c.put(x, y, STONE_WARM[0]) if y >= gy else None)


def _p_barrel(c):
    gy = c.h - 2
    c.ellipse(7, gy - 6, 6, 8, lambda x, y, dx, dy: c.put(x, y, lit(WOOD, dx * 0.9, dy * 0.5, 6)))
    for y in (gy - 11, gy - 2):
        for x in range(2, 13):
            if c.inside(x, y):
                c.put(x, y, IRON[1], solid=False)
    c.ellipse(7, gy - 13, 5, 1.8, lambda x, y, dx, dy: c.put(x, y, WOOD_PALE[1]))


def _p_haystack(c):
    gy = c.h - 2
    c.poly([(1, gy), (3, 9), (8, 3), (14, 2), (20, 4), (23, 10), (24, gy)], lambda x, y, dx, dy: c.put(x, y, lit(STRAW, dx * 0.8, dy * 0.6, 12)))
    for (x, y) in [(6, 8), (9, 6), (13, 7), (17, 9), (11, 12), (7, 14)]:
        c.put(x, y, STRAW[0], solid=False)
    c.ellipse(12, gy, 12, 2, lambda x, y, dx, dy: c.put(x, y, STRAW[0]) if y >= gy else None)


def _p_planter(c):
    """A wooden planter of mixed flowers."""
    gy = c.h - 2
    c.poly([(1, gy), (1, gy - 6), (21, gy - 6), (21, gy)], lambda x, y, dx, dy: c.put(x, y, WOOD[2] if dy < -1 else WOOD[1]))
    rng = random.Random("planter")
    for x in range(2, 21):
        c.put(x, gy - 7, LEAFC[1])
        c.put(x, gy - 8, LEAFC[0] if x % 2 else LEAFC[1])
    for x in range(3, 20, 3):
        col = rng.choice([POPPY[1], WIND[1], BUTTER[1], DAISY[1]])
        h = rng.randint(2, 5)
        c.put(x, gy - 9 - h, col)
        c.put(x - 1, gy - 8 - h, col, solid=False)
        c.put(x + 1, gy - 8 - h, col, solid=False)
        c.put(x, gy - 8 - h + 1, GOLD[1], solid=False)


def _p_lamp(c):
    """A lamp-post with a hanging lantern, swaying in no wind in particular."""
    gy = c.h - 2
    for y in range(8, gy):
        c.put(5, y, IRON[1])
        c.put(6, y, IRON[2] if y % 4 else IRON[1])
    for x in range(5, 12):
        c.put(x, 6, IRON[1])
    c.poly([(9, 9), (9, 14), (13, 14), (13, 9), (11, 7)], lambda x, y, dx, dy: c.put(x, y, GOLD[1] if dy > -2 else GOLD[2]))
    c.glow(11, 11, (1.0, 0.96, 0.72))
    c.ellipse(5, gy, 5, 1.6, lambda x, y, dx, dy: c.put(x, y, STONE[0]) if y >= gy else None)


def _p_bench(c):
    gy = c.h - 2
    c.poly([(1, gy - 6), (1, gy - 9), (24, gy - 9), (24, gy - 6)], lambda x, y, dx, dy: c.put(x, y, lit(WOOD_PALE, 0, dy, 4)))
    c.poly([(2, gy), (2, gy - 6), (4, gy - 6), (4, gy)], lambda x, y, dx, dy: c.put(x, y, WOOD[0]))
    c.poly([(21, gy), (21, gy - 6), (23, gy - 6), (23, gy)], lambda x, y, dx, dy: c.put(x, y, WOOD[0]))
    c.poly([(2, gy - 9), (2, gy - 14), (23, gy - 14), (23, gy - 9)], lambda x, y, dx, dy: c.put(x, y, lit(WOOD, 0, dy, 4)))


def _p_pennant(c):
    """A pole with a string of bright bunting."""
    gy = c.h - 2
    for y in range(4, gy):
        c.put(4, y, WOOD[1])
        c.put(5, y, WOOD[2] if y % 3 else WOOD[1])
    c.ellipse(5, 3, 2, 2, lambda x, y, dx, dy: c.put(x, y, GOLD[1]))
    cols = [POPPY[1], BUTTER[1], SKY_BLUE[1], WIND[1], LEAFC[2]]
    for i in range(5):
        x0 = 7 + i * 3
        yy = 6 + (i % 2)
        c.poly([(x0, yy), (x0 + 3, yy), (x0 + 1.5, yy + 5)], lambda x, y, dx, dy, col=cols[i]: c.put(x, y, col))
    c.ellipse(5, gy, 5, 1.6, lambda x, y, dx, dy: c.put(x, y, STONE[0]) if y >= gy else None)


def _p_perch(c):
    """A small dovecote on a post: a pitched box with a round door and a perch."""
    gy = c.h - 2
    for y in range(14, gy):
        c.put(10, y, WOOD[1])
        c.put(11, y, WOOD[2] if y % 3 else WOOD[1])
    c.poly([(3, 14), (3, 5), (18, 5), (18, 14)], lambda x, y, dx, dy: c.put(x, y, lit(WASH, dx * 0.7, dy * 0.4, 10)))
    c.poly([(1, 6), (10, 0), (20, 6)], lambda x, y, dx, dy: c.put(x, y, lit(ROOF, dx * 0.6, dy * 0.6, 10)))
    c.disc(10, 9, 2, lambda x, y, dx, dy: c.put(x, y, WOOD[0]))
    for x in range(7, 14):
        c.put(x, 13, WOOD[1], solid=False)
    c.ellipse(10, gy, 5, 1.6, lambda x, y, dx, dy: c.put(x, y, STONE[0]) if y >= gy else None)


def _p_standing_stone(c):
    """A standing stone with a bird scratched into it, wings up."""
    gy = c.h - 2
    c.poly([(2, gy), (2, 8), (5, 2), (11, 1), (14, 5), (14, gy)], lambda x, y, dx, dy: c.put(x, y, lit(STONE, dx * 0.8, dy * 0.5, 9)))
    for (x, y) in [(5, 9), (6, 10), (7, 11), (8, 10), (9, 9), (7, 12), (7, 13), (6, 14), (8, 14)]:
        c.put(x, y, SCRATCH, solid=False)
    c.ellipse(8, gy, 7, 1.6, lambda x, y, dx, dy: c.put(x, y, STONE[0]) if y >= gy else None)


def _p_hammock(c):
    """Two posts and a hammock between them."""
    gy = c.h - 2
    for x0 in (2, 26):
        for y in range(6, gy):
            c.put(x0, y, WOOD[1])
            c.put(x0 + 1, y, WOOD[2])
    for x in range(3, 27):
        t = (x - 3) / 23.0
        y = 9 + int(5 * math.sin(math.pi * t))
        c.put(x, y, SKY_BLUE[1])
        c.put(x, y + 1, SKY_BLUE[0] if x % 2 else SKY_BLUE[1])
        c.put(x, y + 2, SKY_BLUE[0], solid=False)
    c.ellipse(2, gy, 4, 1.4, lambda x, y, dx, dy: c.put(x, y, STONE[0]) if y >= gy else None)
    c.ellipse(27, gy, 4, 1.4, lambda x, y, dx, dy: c.put(x, y, STONE[0]) if y >= gy else None)


def _p_kite_table(c):
    """The kite-maker's table (your own kite, a paper bird): a trestle table weighted with stones, a stack of paper in sky
    colours, a half-made diamond kite lying on it, reels of ribbon and the honesty tin (34 x 26)."""
    gy = c.h - 2
    # trestle legs
    for x0 in (4, 27):
        c.line((x0, gy), (x0 + 2, 12), lambda x, y, dx, dy: c.put(x, y, WOOD[0]))
        c.line((x0 + 3, gy), (x0 + 1, 12), lambda x, y, dx, dy: c.put(x, y, WOOD[1]))
    # the top, seen a little from above
    c.poly([(1, 13), (4, 8), (32, 8), (32, 13)], lambda x, y, dx, dy: c.put(x, y, lit(WOOD_PALE, dx * 0.2, dy * 0.9, 5)))
    for x in range(1, 33):
        c.put(x, 13, WOOD[0])
    # a stack of paper, in the sky's colours
    for i, col in enumerate([SKY_BLUE[2], (1.0, 0.80, 0.84), (1.0, 0.94, 0.64), (0.80, 0.96, 0.84)]):
        c.poly([(5, 11 - i), (7, 9 - i), (14, 9 - i), (12, 11 - i)], lambda x, y, dx, dy, col=col: c.put(x, y, col))
    c.put(9, 5, STONE[1])
    c.put(10, 5, STONE[2])
    # a half-made diamond kite: red paper on its cross of spars
    top, right, bot, left = (21, 3), (26, 7), (21, 11), (16, 7)
    c.poly([top, right, bot, left], lambda x, y, dx, dy: c.put(x, y, KITE_RED[2] if dy < 0 else KITE_RED[1]))
    c.line(top, bot, lambda x, y, dx, dy: c.put(x, y, WOOD[1], solid=False))
    c.line(left, right, lambda x, y, dx, dy: c.put(x, y, WOOD[1], solid=False))
    # reels of ribbon and the tin
    c.disc(29, 10, 1.6, lambda x, y, dx, dy: c.put(x, y, KITE_YEL[1]))
    c.disc(29, 7, 1.4, lambda x, y, dx, dy: c.put(x, y, (0.58, 0.38, 0.84)))
    c.poly([(2, 12), (2, 9), (5, 9), (5, 12)], lambda x, y, dx, dy: c.put(x, y, IRON[2] if dx < 0 else IRON[1]))
    c.put(3, 9, GOLD[2])
    c.ellipse(16, gy, 15, 1.6, lambda x, y, dx, dy: c.put(x, y, STONE[0]) if y >= gy else None)


PROP_BUILDERS = {
    "lr_windmill": ((64, 110), _p_windmill),
    "lr_kite_stake": ((18, 26), _p_kite_stake),
    "lr_vane": ((26, 46), _p_vane),
    "lr_sign": ((18, 28), _p_sign),
    "lr_boulder": ((21, 17), _p_boulder),
    "lr_barrel": ((14, 18), _p_barrel),
    "lr_haystack": ((26, 20), _p_haystack),
    "lr_planter": ((23, 20), _p_planter),
    "lr_lamp": ((16, 34), _p_lamp),
    "lr_bench": ((26, 18), _p_bench),
    "lr_pennant": ((26, 40), _p_pennant),
    "lr_perch": ((22, 36), _p_perch),
    "lr_standing_stone": ((16, 28), _p_standing_stone),
    "lr_hammock": ((30, 24), _p_hammock),
    "lr_kite_table": ((34, 26), _p_kite_table),
}


def make_prop(name):
    """(base, tint_or_None) for a Loftreach prop. Colours are fixed (no tint layer)."""
    (w, h), fn = PROP_BUILDERS[name]
    c = Canvas(w, h)
    fn(c)
    c.outline()
    return c.img, (c.tint if c.has_tint else None)


# ------------------------------------------------------------------ living in Loftreach (docs/worlds/loftreach.md)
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


def lost_kite():
    """The kite the turned wind brought down (a daily find's sprite: 28 x 24, foot (14, 22))."""
    c = Canvas(28, 24)
    c.ellipse(14, 22, 11, 1.6, lambda x, y, dx, dy: c.put(x, y, (0.30, 0.50, 0.30), solid=False) if y >= 22 else None)
    _lost_kite(c, 3, 1)
    for (x, y) in [(4, 21), (6, 20), (21, 21), (24, 20), (9, 22)]:
        c.put(x, y, (0.42, 0.68, 0.36), solid=False)
        c.put(x, y - 1, (0.66, 0.86, 0.46), solid=False)
    c.outline()
    return c.img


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


def cloudwool_tuft():
    """A tuft of cloud come down into the grass (22 x 15, foot (11, 13)): soft, white, with a little blade or two
    of grass poking through it."""
    c = Canvas(22, 15)
    c.ellipse(11, 13, 9, 1.4, lambda x, y, dx, dy: c.put(x, y, (0.36, 0.56, 0.40), solid=False) if y >= 13 else None)
    _wool(c, 11, 8, 18, 10, "lr-wool-tuft")
    for (x, y) in [(5, 11), (5, 10), (15, 10), (16, 9), (16, 8)]:
        c.put(x, y, (0.42, 0.70, 0.38), solid=False)
    c.outline()
    return c.img


def cloudwool_icon():
    c = Canvas(16, 16)
    _wool(c, 8, 8, 10, 10, "lr-wool-icon")
    c.outline()
    return c.img


def below_world(w=480, h=320, seed="lr-below"):
    """THE WORLD BELOW (docs/worlds/loftreach.md, "Over the drop"): seen through a gap in the cloud from a hammock,
    very far down. A patchwork of fields with hedgerows, two little woods, a river winding to a lake, a road, and a
    village of tiny roofs round a spire. Hazed toward the sky's blue (it is a long way off) and fading out at its
    edges, dithered, so it melts into the sky round it. RGBA, drawn at world scale by SkyLayer."""
    rng = random.Random(seed)
    haze = (0.70, 0.82, 0.96)
    fields_c = [(0.50, 0.70, 0.36), (0.62, 0.76, 0.38), (0.80, 0.74, 0.40), (0.86, 0.80, 0.50), (0.56, 0.62, 0.34),
                (0.66, 0.54, 0.38), (0.44, 0.64, 0.38), (0.74, 0.82, 0.48)]
    seeds = [(rng.uniform(0, w), rng.uniform(0, h), rng.choice(fields_c), rng.randint(0, 2)) for _ in range(120)]
    river = []
    x, y = -10.0, h * 0.30
    while x < w + 10:
        river.append((x, y))
        x += 6
        y += math.sin(x * 0.021) * 2.6 + math.sin(x * 0.007 + 1.3) * 1.4
    lake = (w * 0.70, h * 0.62, 34.0, 20.0)
    village = (w * 0.36, h * 0.56)
    woods = [(w * 0.16, h * 0.70, 30.0), (w * 0.82, h * 0.24, 26.0), (w * 0.55, h * 0.18, 18.0)]
    road = [(w * 0.02, h * 0.86), (w * 0.20, h * 0.74), village, (w * 0.52, h * 0.48), (w * 0.62, h * 0.40), (w * 1.0, h * 0.42)]

    def seg_d(p, a, b):
        dx, dy = b[0] - a[0], b[1] - a[1]
        t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / max(1e-9, dx * dx + dy * dy)))
        return math.hypot(p[0] - (a[0] + dx * t), p[1] - (a[1] + dy * t))

    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for yy in range(h):
        for xx in range(w):
            # the two nearest field seeds: a hedge where they meet
            d1 = d2 = 1e9
            f = None
            for (sx, sy, col, stripe) in seeds:
                d = (xx - sx) ** 2 + ((yy - sy) * 1.3) ** 2
                if d < d1:
                    d2, d1, f = d1, d, (col, stripe, sx, sy)
                elif d < d2:
                    d2 = d
            col, stripe, sx, sy = f
            if stripe == 1 and (xx + yy) % 4 == 0:
                col = mix(col, (0.30, 0.40, 0.22), 0.25)
            elif stripe == 2 and yy % 3 == 0:
                col = mix(col, (1.0, 0.95, 0.75), 0.18)
            if math.sqrt(d2) - math.sqrt(d1) < 1.4:
                col = (0.26, 0.42, 0.24)
            p = (xx, yy)
            for (wx, wy, wr) in woods:
                dd = math.hypot(xx - wx, (yy - wy) * 1.2)
                if dd < wr and (dd < wr * 0.7 or BAYER[yy % 4][xx % 4] / 16.0 < (wr - dd) / (wr * 0.3)):
                    col = (0.20, 0.38, 0.22) if (xx * 3 + yy * 5) % 7 else (0.34, 0.54, 0.30)
            if min(seg_d(p, a, b) for a, b in zip(road, road[1:])) < 1.0:
                col = (0.86, 0.78, 0.60)
            lx = (xx - lake[0]) / lake[2]
            ly = (yy - lake[1]) / lake[3]
            rd = min(seg_d(p, a, b) for a, b in zip(river, river[1:]) if abs(a[0] - xx) < 12)
            if lx * lx + ly * ly < 1.0 or rd < 2.2:
                col = (0.44, 0.66, 0.86) if (xx + yy * 2) % 9 else (0.80, 0.90, 1.0)
            vd = math.hypot(xx - village[0], (yy - village[1]) * 1.3)
            if vd < 26:
                # little houses on a loose grid: two rows of roof (red or slate) over a row of white wall
                gx, gy2 = xx // 5, yy // 4
                h2 = (gx * 7919 + gy2 * 104729) % 7
                lx2, ly2 = xx % 5, yy % 4
                if h2 < 4 and lx2 < 4 and ly2 < 3 and vd < 26 - h2 * 2:
                    roof = (0.80, 0.36, 0.28) if h2 % 2 else (0.52, 0.54, 0.62)
                    col = roof if ly2 < 2 else (0.96, 0.94, 0.88)
            if abs(xx - village[0]) <= 1 and village[1] - 12 < yy < village[1] + 1:
                col = (0.62, 0.60, 0.64) if yy > village[1] - 10 else (0.80, 0.40, 0.30)
            col = mix(col, haze, 0.30)
            # seen through a gap in the cloud: a soft, lumpy oval, hazing then dithering out at its rim
            dx, dy = (xx - w / 2) / (w / 2), (yy - h / 2) / (h / 2)
            ang = math.atan2(dy, dx)
            rim = 1.0 + 0.07 * math.sin(5 * ang + 1.0) + 0.05 * math.sin(9 * ang + 2.3) - 0.06
            e = (1.0 - math.hypot(dx, dy) / rim) / 0.34
            if e < 1.0:
                if e <= 0.0 or BAYER[yy % 4][xx % 4] / 16.0 > e:
                    continue
                col = mix(col, haze, (1.0 - e) * 0.55)
            px[xx, yy] = (int(col[0] * 255), int(col[1] * 255), int(col[2] * 255), 255)
    return img


# ------------------------------------------------------------------ preview
def preview(path, scale=3):
    """A contact sheet: every tree, the understory, the props, the clouds, the litter and both tiles."""
    bg = (150, 196, 236, 255)
    items = []
    for spec in list(GROVE.values()) + list(GREAT.values()) + list(UNDERSTORY.values()):
        t, cnp = tree_parts(spec)
        im = cnp.copy() if t is None else t.copy()
        if t is not None:
            im.alpha_composite(cnp)
        items.append(im)
    for name in PROP_BUILDERS:
        items.append(make_prop(name)[0])
    for name in list(CLOUD_LOW) + list(CLOUD_HIGH):
        items.append(cloud_sprite(name))
    atlas, _ = detail_atlas()
    items.append(atlas)
    items.append(turf_tile())
    items.append(rock_tile())
    pad = 8
    rows, row, rw = [], [], pad
    for im in items:
        if rw + im.width + pad > 900:
            rows.append(row)
            row, rw = [], pad
        row.append(im)
        rw += im.width + pad
    rows.append(row)
    H = sum(max(i.height for i in r) + pad for r in rows) + pad
    sheet = Image.new("RGBA", (900, H), bg)
    y = pad
    for r in rows:
        x = pad
        for im in r:
            sheet.alpha_composite(im, (x, y + max(i.height for i in r) - im.height))
            x += im.width + pad
        y += max(i.height for i in r) + pad
    sheet = sheet.resize((sheet.width * scale // 1, sheet.height * scale // 1), Image.NEAREST)
    sheet.save(path)
    print("wrote preview", path)


# ------------------------------------------------------------------ your own kite and a paper bird (the owner's yes, 2026-12-06)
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
