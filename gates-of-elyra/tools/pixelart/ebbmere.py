"""
Ebbmere -- the tidal flats -- pixel art: the sand the tide goes out over (five moods of it, with ripple
marks), the small litter lying on it (shells, wrack, a starfish, lugworm coils), windswept dune trees, a few
weathered props (a stranded rowboat, driftwood, barnacled rocks, groyne posts, a buoy) and the lighthouse.

The water itself is NOT baked here: the tide covers the flats with a shader that reads the world's baked
seabed (assets/eb_tide.gdshader), so what you see of the sea is drawn live, not painted.

Built on the machinery the other worlds already have:
  * trees   -- trees.make_grove_parts with new weathered foliage/bark ramps (so the shapes are the grove's);
  * ground  -- a seamless terrain atlas in ground.py's layout (R = shade role, G = accent), plus a detail
               atlas of shore litter;
  * props   -- small procedural sprites on nocthollow.py's Canvas (BASE + optional grayscale TINT);
  * the lighthouse -- one tall Canvas drawn as a trunk (the tower) and a canopy (the gallery, lamp room and
               roof), so Scenery can treat it as a landmark you walk behind.

Deterministic (seeded by name): re-running reproduces the PNGs byte for byte. Baked by tools/gen_ebbmere.py.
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
    # wind-bent dune pines: blue-green, dusty
    "dune_pine": ((40, 68, 66), (66, 100, 94), (118, 150, 136)),
    # sea-buckthorn / thorn scrub: grey-green with a silvery light side
    "thorn":     ((70, 88, 70), (110, 130, 98), (170, 188, 144)),
    # tamarisk: soft sage with feathery light
    "tamarisk":  ((74, 96, 82), (118, 144, 118), (178, 202, 168)),
})
trees.BARK.update({
    "bleached": ((92, 82, 70), (150, 138, 120), (206, 196, 178)),
})

GROVE = {
    "dune_pine_a": ("pine", 11, "dune_pine", "bleached", None),
    "dune_pine_b": ("pine", 12, "dune_pine", "bleached", None),
    "thorn_a":     ("round", 21, "thorn", "bleached", None),
    "thorn_b":     ("round", 22, "thorn", "bleached", None),
    "thorn_c":     ("round", 23, "thorn", "bleached", None),
    "tamarisk_a":  ("willow", 31, "tamarisk", "bleached", "blossom"),
    "tamarisk_b":  ("willow", 32, "tamarisk", "bleached", "blossom"),
}
UNDERSTORY = {
    "bush_a": ("bush", 41, "thorn", "bleached", None),
    "bush_b": ("bush", 42, "tamarisk", "bleached", None),
    "stump":  ("stump", 43, "thorn", "bleached", None),
}


def tree_parts(spec):
    return trees.make_grove_parts(*spec)


# ------------------------------------------------------------------ the ground
TILE = ground.TILE
KINDS = ground.KINDS    # grass, lush, meadow, dirt, sand: re-grown as the sand's moods


def _ripple(g, y0, amp, k, phase, x0, length, rows=(1, 3)):
    """One ripple mark: a wavy dark line with a light lip above it, periodic across the tile (an integer
    number of waves, `k`, per tile width) so it leaves no seam."""
    dark, light = rows
    for i in range(length):
        x = (x0 + i) % TILE
        y = int(round(y0 + amp * math.sin(math.tau * k * x / TILE + phase)))
        g[y % TILE][x] = dark
        g[(y - 1) % TILE][x] = light


def _terrain(kind):
    """(shade_grid, accent_grid) for one mood of the sand. Only FINE detail is baked in; the broad swells of
    light and dark are painted by the shader from world-space noise."""
    rng = random.Random("ebbmere-ground-" + kind)
    g = [[2] * TILE for _ in range(TILE)]
    acc = [[0] * TILE for _ in range(TILE)]
    if kind == "grass":          # dry sand: fine grain and a few short ripple dashes
        for _ in range(120):
            ground._stamp(g, [(0, 0, 1)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(90):
            ground._stamp(g, [(0, 0, 3)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(9):
            _ripple(g, rng.randrange(TILE), 1.2, rng.choice([2, 3]), rng.random() * 6.28, rng.randrange(TILE), rng.randint(14, 30))
    elif kind == "lush":         # damp sand: darker grain, longer streaks
        for _ in range(190):
            ground._stamp(g, [(0, 0, 1)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(60):
            ground._stamp(g, [(0, 0, 3)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(8):
            _ripple(g, rng.randrange(TILE), 1.6, rng.choice([2, 3, 4]), rng.random() * 6.28, rng.randrange(TILE), rng.randint(28, 60))
    elif kind == "meadow":       # dune grass: straw blades standing in sand
        for _ in range(70):
            ground._stamp(g, [(0, 0, 1)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(130):
            ground._stamp(g, [(0, 0, 3), (0, 1, 2), (0, 2, 1)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(60):
            ground._stamp(g, [(0, 0, 3), (1, 1, 2)], rng.randrange(TILE), rng.randrange(TILE))
    elif kind == "dirt":         # wet sand: the sea's long ripple marks, edge to edge
        for _ in range(60):
            ground._stamp(g, [(0, 0, 1)], rng.randrange(TILE), rng.randrange(TILE))
        for row in range(0, TILE, 9):
            _ripple(g, row + rng.randint(0, 2), 1.7, rng.choice([2, 3]), rng.random() * 6.28, 0, TILE)
        for _ in range(10):
            ground._stamp(g, [(0, 0, 3), (1, 0, 3)], rng.randrange(TILE), rng.randrange(TILE))
    else:                        # "sand": shell grit, pale and sparkly
        for _ in range(220):
            ground._stamp(g, [(0, 0, 3)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(100):
            ground._stamp(g, [(0, 0, 1)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(26):
            ground._stamp(g, [(0, 0, 3), (1, 0, 3), (0, 1, 1)], rng.randrange(TILE), rng.randrange(TILE))
    return g, acc


def terrain_atlas():
    img = Image.new("RGBA", (TILE * len(KINDS), TILE), (0, 0, 0, 255))
    px = img.load()
    for k, kind in enumerate(KINDS):
        g, acc = _terrain(kind)
        for y in range(TILE):
            for x in range(TILE):
                px[k * TILE + x, y] = (g[y][x] * 85, 255 if acc[y][x] else 0, 0, 255)
    return img


# Fine litter: ASCII maps in ground.py's format ('1' dark, '2' base, '3' light, '.' clear). (ramp, outlined, rows)
SHELL = ((176, 150, 128), (228, 208, 184), (255, 246, 232))
SHELL_PINK = ((176, 120, 120), (232, 178, 170), (255, 226, 214))
WHELK = ((120, 96, 76), (190, 160, 128), (240, 220, 190))
STAR = ((176, 86, 60), (226, 134, 86), (250, 190, 130))
WRACKC = ((54, 60, 36), (86, 96, 52), (130, 142, 80))
PEBBLE = ((96, 98, 100), (150, 152, 154), (210, 210, 206))
DRIFT = ((110, 98, 84), (164, 150, 130), (214, 202, 182))
WORM = ((104, 90, 70), (128, 112, 88), (160, 142, 112))
MARRAM = ((96, 100, 56), (142, 146, 78), (198, 198, 122))
THRIFT = ((176, 86, 120), (230, 140, 170), (255, 205, 220))
FOAMC = ((176, 188, 190), (226, 234, 234), (255, 255, 255))

DETAILS = {
    "cockle": (SHELL, True, [
        ".333.",
        "32322",
        "22212",
        ".211.",
    ]),
    "cockle_pink": (SHELL_PINK, True, [
        ".333.",
        "32322",
        "22212",
        ".211.",
    ]),
    "whelk": (WHELK, True, [
        "..33.",
        ".3222",
        "32212",
        "2221.",
        ".11..",
    ]),
    "razor": (SHELL, True, [
        "3333332",
        "2222211",
    ]),
    "scallop": (SHELL_PINK, True, [
        "..33..",
        ".3232.",
        "323232",
        "222222",
        ".2112.",
    ]),
    "starfish": (STAR, True, [
        "...3...",
        "...2...",
        "3322233",
        ".22322.",
        "..222..",
        ".22.22.",
        ".2...2.",
    ]),
    "wrack": (WRACKC, False, [
        "..3.....",
        ".32.32..",
        "32232.3.",
        "221222.2",
        ".1.11221",
    ]),
    "wrack_small": (WRACKC, False, [
        ".3.3..",
        "3232.3",
        "22122.",
        ".1.1..",
    ]),
    "pebbles": (PEBBLE, False, [
        ".33..3",
        ".21.31",
        "......",
        "..32..",
        "..21..",
    ]),
    "driftchip": (DRIFT, False, [
        "3.33...",
        ".2232.3",
        "..2221.",
        "....11.",
    ]),
    "lugworm": (WORM, False, [
        ".3223.",
        "322122",
        ".2112.",
        "..22..",
    ]),
    "pinholes": (WORM, False, [
        "1....1..",
        "..1.....",
        "....1..1",
        ".1......",
    ]),
    "marram": (MARRAM, False, [
        "..3...3.",
        ".32..32.",
        ".32..32.",
        "3223.322",
        "2222.222",
        ".122.221",
        "..12.21.",
    ]),
    "thrift": (THRIFT, False, [
        ".3.3.",
        "32323",
        ".222.",
        "..1..",
        "..1..",
    ]),
    "foam": (FOAMC, False, [
        ".33.3.",
        "322323",
        ".2.22.",
    ]),
}


def _detail(name):
    ramp, outlined, rows = DETAILS[name]
    h, w = len(rows), max(len(r) for r in rows)
    pad = 1 if outlined else 0
    img = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
    px = img.load()
    solid = set()
    for y, row in enumerate(rows):
        assert len(row) == w, "%s row %d is %d cols, wanted %d" % (name, y, len(row), w)
        for x, ch in enumerate(row):
            if ch == '.':
                continue
            px[x + pad, y + pad] = tuple(ramp[int(ch) - 1]) + (255,)
            solid.add((x + pad, y + pad))
    if outlined:
        for (x, y) in list(solid):
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (x + dx, y + dy)
                if n not in solid and 0 <= n[0] < img.width and 0 <= n[1] < img.height:
                    px[n] = ground.OUTLINE
    return img


def detail_atlas():
    """(image, index) with index {name: [x, y, w, h]}, the shape data/ground_details.json uses."""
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
ROCKC = ((0.30, 0.29, 0.30), (0.50, 0.48, 0.47), (0.76, 0.74, 0.70))
BARNACLE = (0.94, 0.92, 0.86)
WOODC = ((0.42, 0.36, 0.30), (0.64, 0.57, 0.48), (0.86, 0.80, 0.70))
WRACKP = ((0.16, 0.20, 0.09), (0.28, 0.34, 0.15), (0.44, 0.50, 0.25))
SHELLP = ((0.60, 0.52, 0.44), (0.86, 0.80, 0.70), (0.98, 0.95, 0.88))
HULL = ((0.16, 0.26, 0.34), (0.28, 0.44, 0.54), (0.48, 0.64, 0.72))
PLANK = ((0.40, 0.30, 0.22), (0.60, 0.46, 0.34), (0.80, 0.66, 0.50))
RED = ((0.50, 0.14, 0.12), (0.80, 0.24, 0.20), (0.96, 0.52, 0.44))
WHITE = ((0.62, 0.62, 0.60), (0.88, 0.88, 0.84), (1.0, 1.0, 0.98))
GRASS = ((0.36, 0.38, 0.20), (0.56, 0.58, 0.30), (0.78, 0.78, 0.48))
SCRATCH = (0.26, 0.24, 0.22)


def _p_rock(c):
    gy = c.h - 2
    pts = [(2, gy), (1, 10), (4, 4), (10, 2), (16, 4), (19, 10), (18, gy)]
    c.poly(pts, lambda x, y, dx, dy: c.put(x, y, lit(ROCKC, dx, dy * 0.7, 9)))
    for (bx, by) in [(6, 7), (7, 8), (13, 6), (12, 11), (9, 13), (15, 9), (5, 12)]:
        c.put(bx, by, BARNACLE, solid=False)


def _p_rock_big(c):
    gy = c.h - 2
    pts = [(2, gy), (0, 16), (4, 8), (10, 3), (20, 2), (28, 6), (32, 14), (30, gy)]
    c.poly(pts, lambda x, y, dx, dy: c.put(x, y, lit(ROCKC, dx, dy * 0.7, 15)))
    for (bx, by) in [(8, 10), (9, 11), (20, 8), (24, 14), (14, 16), (6, 17), (27, 10), (17, 12)]:
        c.put(bx, by, BARNACLE, solid=False)
    c.line((10, 6), (14, 14), lambda x, y, dx, dy: c.put(x, y, ROCKC[0], solid=False))


def _p_shellheap(c):
    gy = c.h - 2
    c.ellipse(10, gy - 2, 9, 4, lambda x, y, dx, dy: c.put(x, y, lit(SHELLP, dx, dy * 1.4, 8)))
    for (bx, by, col) in [(5, gy - 4, 2), (9, gy - 6, 2), (13, gy - 4, 1), (8, gy - 3, 0), (12, gy - 2, 2), (4, gy - 2, 1), (10, gy - 4, 0)]:
        c.put(bx, by, SHELLP[col], solid=False)
    for (bx, by) in [(7, gy - 5), (11, gy - 5), (6, gy - 3)]:
        c.put(bx, by, (0.82, 0.60, 0.58), solid=False)


def _p_driftwood(c):
    gy = c.h - 2
    c.ellipse(15, gy - 3, 14, 3.4, lambda x, y, dx, dy: c.put(x, y, lit(WOODC, dx * 0.6, dy * 1.6, 7)))
    c.ellipse(2, gy - 3, 2.4, 3.2, lambda x, y, dx, dy: c.put(x, y, WOODC[2] if dx < 0 else WOODC[0]))
    c.line((9, gy - 5), (13, gy - 9), lambda x, y, dx, dy: c.put(x, y, WOODC[1]))
    c.line((20, gy - 5), (23, gy - 10), lambda x, y, dx, dy: c.put(x, y, WOODC[1]))
    c.line((14, gy - 3), (16, gy - 3), lambda x, y, dx, dy: c.put(x, y, WOODC[0], solid=False))


def _p_wrack(c):
    gy = c.h - 2
    c.ellipse(11, gy - 2, 10, 3, lambda x, y, dx, dy: c.put(x, y, lit(WRACKP, dx, dy * 1.5, 8)))
    for (x0, h) in [(4, 6), (7, 8), (11, 7), (15, 5), (9, 4)]:
        for k in range(h):
            c.put(x0 + (k // 3), gy - 3 - k, WRACKP[2] if k % 3 == 0 else WRACKP[1], solid=False)
    c.put(6, gy - 6, (0.62, 0.52, 0.22), solid=False)
    c.put(13, gy - 7, (0.62, 0.52, 0.22), solid=False)


def _p_rowboat(c):
    """A clinker rowboat stranded on its side-keel, half sunk, its blue paint gone to chalk."""
    gy = c.h - 2
    hull = [(1, gy - 8), (4, gy - 2), (12, gy), (26, gy), (34, gy - 3), (38, gy - 10), (30, gy - 8), (10, gy - 8)]
    c.poly(hull, lambda x, y, dx, dy: c.put(x, y, lit(HULL, dx * 0.6, dy * 1.2, 10)))
    # a plank line or two, and the gunwale
    for (x0, x1, y) in [(5, 34, gy - 4), (9, 30, gy - 2)]:
        c.line((x0, y), (x1, y), lambda x, y, dx, dy: c.put(x, y, HULL[0], solid=False))
    c.line((1, gy - 9), (37, gy - 11), lambda x, y, dx, dy: c.put(x, y, PLANK[2]))
    # the inside you can see over the rim, and a thwart
    c.poly([(5, gy - 9), (33, gy - 11), (31, gy - 8), (8, gy - 8)], lambda x, y, dx, dy: c.put(x, y, PLANK[1]))
    c.line((18, gy - 11), (18, gy - 8), lambda x, y, dx, dy: c.put(x, y, PLANK[2]))
    c.ellipse(19, gy, 18, 1.6, lambda x, y, dx, dy: c.put(x, y, WOODC[0]) if y >= gy else None)


def _p_groyne(c):
    """A weathered sea-defence post, barnacled at the foot."""
    gy = c.h - 2
    c.poly([(3, gy), (3, 5), (5, 2), (8, 2), (10, 5), (10, gy)], lambda x, y, dx, dy: c.put(x, y, lit(WOODC, dx, dy * 0.5, 6)))
    for (bx, by) in [(4, gy - 2), (6, gy - 3), (8, gy - 2), (5, gy - 5), (9, gy - 5)]:
        c.put(bx, by, BARNACLE, solid=False)
    for y in range(4, gy - 6, 3):
        c.put(7, y, WOODC[0], solid=False)


def _p_tide_stone(c):
    """The slab by the landing: a tall thin stone with wavy lines cut into its face."""
    gy = c.h - 2
    c.poly([(2, gy), (2, 6), (4, 2), (9, 1), (12, 4), (12, gy)], lambda x, y, dx, dy: c.put(x, y, lit(ROCKC, dx * 0.8, dy * 0.5, 9)))
    for (y, ph) in [(6, 0), (10, 1), (14, 2), (18, 3)]:
        for x in range(4, 11):
            c.put(x, y + (1 if (x + ph) % 4 < 2 else 0), SCRATCH, solid=False)
    c.ellipse(7, gy, 7, 1.6, lambda x, y, dx, dy: c.put(x, y, ROCKC[0]) if y >= gy else None)


def _p_cairn(c):
    gy = c.h - 2
    for cx, cy, rx, ry in [(8, gy - 3, 7.2, 3.4), (8, gy - 8, 5.4, 2.8), (8, gy - 12, 3.4, 2.4)]:
        c.ellipse(cx, cy, rx, ry, lambda x, y, dx, dy: c.put(x, y, lit(ROCKC, dx, dy, rx)))


def _p_marram(c):
    gy = c.h - 2
    for x0, h, lean in [(4, 12, -2), (7, 17, -1), (10, 19, 0), (13, 16, 1), (16, 11, 2), (9, 8, 0), (12, 9, 1)]:
        for k in range(h):
            x = x0 + (lean * k) // 5
            c.put(x, gy - k, GRASS[2] if k > h - 4 else (GRASS[1] if (x0 + k) % 3 else GRASS[0]), solid=False)
    c.ellipse(10, gy, 8, 1.6, lambda x, y, dx, dy: c.put(x, y, GRASS[0], solid=False) if y >= gy else None)


def _p_buoy(c):
    gy = c.h - 2
    c.ellipse(6, gy - 6, 5, 6, lambda x, y, dx, dy: c.put(x, y, lit(RED if dy > -2 else WHITE, dx, dy, 5)))
    c.line((6, gy - 12), (6, gy - 15), lambda x, y, dx, dy: c.put(x, y, WOODC[1]))
    c.line((2, gy - 7), (10, gy - 7), lambda x, y, dx, dy: c.put(x, y, WHITE[1], solid=False))


def _p_sand_dollar(c):
    """The secret's sand-dollar: a pale disc with a five-petal flower pressed into it."""
    gy = c.h - 2
    c.ellipse(8, gy - 5, 7.2, 5.4, lambda x, y, dx, dy: c.put(x, y, lit(SHELLP, dx, dy * 1.3, 8)))
    for a in range(5):
        ang = math.tau * a / 5 - math.pi / 2
        px, py = 8 + math.cos(ang) * 3.2, gy - 5 + math.sin(ang) * 2.4
        c.put(px, py, SHELLP[0], solid=False)
        c.put(8 + math.cos(ang) * 2.0, gy - 5 + math.sin(ang) * 1.5, SHELLP[0], solid=False)
    c.put(8, gy - 5, SHELLP[0], solid=False)


# ------------------------------------------------------------------ living on the flats (docs/worlds/ebbmere.md)
DAMP = ((0.42, 0.37, 0.30), (0.52, 0.46, 0.38), (0.62, 0.56, 0.46))
SANDC = ((0.56, 0.48, 0.36), (0.72, 0.64, 0.50), (0.88, 0.82, 0.68))     # damp building sand
SANDW = ((0.44, 0.38, 0.30), (0.56, 0.50, 0.40), (0.68, 0.62, 0.50))     # the same sand, soaked by the sea
STONE = ((0.36, 0.36, 0.36), (0.54, 0.53, 0.50), (0.72, 0.70, 0.66))
WEED = (0.30, 0.38, 0.18)


def _mask_bevel(c, mask, ramp):
    """Shade a thick shape from its own mask: light on the upper-left rim, dark on the lower-right."""
    for (x, y) in mask:
        up = (x, y - 1) not in mask or (x - 1, y) not in mask
        down = (x, y + 1) not in mask or (x + 1, y) not in mask
        c.put(x, y, ramp[2] if up and not down else (ramp[0] if down and not up else ramp[1]))


def _mask_line(c, pts, width, mask):
    for a, b in zip(pts[:-1], pts[1:]):
        c.line(a, b, lambda x, y, dx, dy: mask.add((x, y)), width=width)


def _p_watch_bench(c):
    """THE LAMPLIGHTERS' BENCH: two thick ship's planks on stubby posts, worn pale and smooth on top, seen from the
    landward side (you sit on it facing out to sea)."""
    gy = c.h - 2
    for x0 in (4, c.w - 7):
        for y in range(gy - 7, gy + 1):
            for x in range(x0, x0 + 3):
                c.put(x, y, WOODC[0] if x == x0 + 2 else WOODC[1])
        c.put(x0, gy, BARNACLE, solid=False)
    for y, ramp_row in ((gy - 10, 2), (gy - 9, 2), (gy - 8, 1), (gy - 7, 0)):
        for x in range(1, c.w - 1):
            col = WOODC[ramp_row]
            if ramp_row == 2 and (x * 7 + y) % 11 == 0:
                col = WOODC[1]
            c.put(x, y, col)
    for x in range(1, c.w - 1):
        c.put(x, gy - 11, mix(WOODC[2], (1.0, 0.98, 0.92), 0.5))
    c.put(c.w // 2, gy - 8, WOODC[0])
    c.put(c.w // 2, gy - 9, WOODC[0])


def _p_spade(c):
    """A CHILD'S WOODEN SPADE stuck upright in the sand by the groynes: a short handle with a crossbar grip, the
    blade half buried, a little heap of dug sand at its foot."""
    gy = c.h - 2
    cx = c.w // 2
    c.ellipse(cx, gy - 1, 5.5, 2.2, lambda x, y, dx, dy: c.put(x, y, lit(SANDC, dx, dy * 1.6, 5)))
    for y in range(gy - 9, gy - 1):
        for x in range(cx - 2, cx + 3):
            c.put(x, y, WOODC[2] if x == cx - 2 else (WOODC[0] if x == cx + 2 else WOODC[1]))
    for y in range(4, gy - 9):
        c.put(cx, y, WOODC[1])
        c.put(cx - 1, y, WOODC[2])
    for x in range(cx - 3, cx + 3):
        c.put(x, 3, WOODC[1])
        c.put(x, 2, WOODC[2])
    c.ellipse(cx + 3, gy - 1, 2.2, 1.2, lambda x, y, dx, dy: c.put(x, y, SANDC[2], solid=False))


def _p_slipway(c):
    """THE OLD SLIPWAY, from above: worn stone steps going north down into the head of the creek, the lower ones
    green with weed (the high water's line), barnacles where the sea sits longest."""
    steps = 6
    for k in range(steps):
        y0 = 2 + k * 5
        inset = (steps - 1 - k) * 1
        for y in range(y0, y0 + 5):
            for x in range(2 + inset, c.w - 2 - inset):
                lower = k < 3
                col = STONE[1]
                if y == y0:
                    col = STONE[0]                       # the drop to the step below (north)
                elif y == y0 + 1:
                    col = STONE[2]                       # the worn front edge
                if lower and (x * 3 + y * 5) % 7 == 0:
                    col = WEED
                if (x + k * 3) % 9 == 0 and y > y0:
                    col = STONE[0]                       # the joint between two blocks
                c.put(x, y, col)
        if k < 2:
            for bx in range(4 + inset, c.w - 4 - inset, 5):
                c.put(bx, y0 + 3, BARNACLE, solid=False)


PROP_BUILDERS = {
    "eb_watch_bench": ((38, 16), _p_watch_bench),
    "eb_spade": ((14, 24), _p_spade),
    "eb_slipway": ((34, 34), _p_slipway),
    "eb_rock": ((21, 17), _p_rock),
    "eb_rock_big": ((35, 26), _p_rock_big),
    "eb_shellheap": ((22, 14), _p_shellheap),
    "eb_driftwood": ((32, 18), _p_driftwood),
    "eb_wrack": ((22, 14), _p_wrack),
    "eb_rowboat": ((42, 24), _p_rowboat),
    "eb_groyne": ((14, 26), _p_groyne),
    "eb_tide_stone": ((15, 26), _p_tide_stone),
    "eb_cairn": ((16, 24), _p_cairn),
    "eb_marram": ((22, 24), _p_marram),
    "eb_buoy": ((14, 20), _p_buoy),
    "eb_sand_dollar": ((18, 14), _p_sand_dollar),
}


# ------------------------------------------------------------------ sandcastles (the Building Sands)
# eb_castles.png: one row per design, one column per stage: 0 standing, 1 the sea at its foot, 2 slumping, 3 a soft
# mound. Each frame CASTLE_W x CASTLE_H, the castle's foot (its middle, on the sand) at CASTLE_FOOT.
CASTLE_W, CASTLE_H = 30, 28
CASTLE_FOOT = (15, 24)
CASTLE_DESIGNS = [
    # towers: (x offset, height, radius), then a flag on tower k (or -1), then decorations
    {"towers": [(0, 12, 4.5)], "flag": 0, "gate": True},
    {"towers": [(-6, 8, 3.5), (6, 8, 3.5), (0, 13, 4.0)], "flag": 2, "gate": True},
    {"towers": [(-8, 7, 3.2), (0, 10, 3.8), (8, 7, 3.2)], "flag": -1, "gate": True, "shells": True},
    {"towers": [(-4, 9, 4.0), (5, 14, 3.6)], "flag": 1, "gate": False, "shells": True},
]
FLAG = ((0.62, 0.20, 0.18), (0.86, 0.36, 0.30), (0.98, 0.62, 0.52))
FEATHER = ((0.70, 0.70, 0.70), (0.90, 0.90, 0.88), (1.0, 1.0, 0.98))


def _castle(c, design, stage):
    fx, fy = CASTLE_FOOT
    ramp = SANDC if stage == 0 else SANDW
    if stage == 3:
        c.ellipse(fx, fy - 2, 9.5, 3.6, lambda x, y, dx, dy: c.put(x, y, lit(SANDW, dx, dy * 1.4, 9)))
        c.ellipse(fx - 2, fy - 3, 3.0, 1.2, lambda x, y, dx, dy: c.put(x, y, SANDW[2], solid=False))
        return
    melt = {0: 0.0, 1: 0.25, 2: 0.6}[stage]
    # the base: a broad patted mound the towers stand on
    c.ellipse(fx, fy - 2, 12.0 + melt * 2, 4.2, lambda x, y, dx, dy: c.put(x, y, lit(ramp, dx, dy * 1.4, 11)))
    for (ox, hgt, r) in design["towers"]:
        h = max(2, int(round(hgt * (1.0 - melt))))
        tx = fx + ox
        top = fy - 3 - h
        rr = r + melt * 1.5
        for y in range(top, fy - 1):
            for x in range(int(tx - rr), int(tx + rr) + 1):
                u = (x - (tx - rr)) / max(1.0, 2 * rr)
                if stage == 2 and y < top + 3 and abs(x - tx) > rr - 1 - (y - top):
                    continue                              # slumped: the shoulders are gone
                c.put(x, y, ramp[2 if u < 0.3 else (0 if u > 0.75 else 1)])
        if stage == 0:
            for x in range(int(tx - rr), int(tx + rr) + 1, 2):   # crenellations
                c.put(x, top - 1, ramp[2])
            c.put(int(tx), top + 3, SANDC[0], solid=False)        # a window poked with a finger
    if design.get("gate") and stage < 2:
        for y in range(fy - 5, fy - 1):
            for x in range(fx - 1, fx + 2):
                c.put(x, y, SANDC[0] if stage == 0 else SANDW[0])
    if stage == 0:
        k = design.get("flag", -1)
        if k >= 0:
            ox, hgt, r = design["towers"][k]
            tx, top = fx + ox, fy - 3 - hgt
            for y in range(top - 7, top - 1):
                c.put(tx, y, WOODC[0])
            for (x, y) in [(tx + 1, top - 7), (tx + 2, top - 7), (tx + 1, top - 6), (tx + 2, top - 6), (tx + 3, top - 6), (tx + 1, top - 5)]:
                c.put(x, y, FEATHER[1] if k % 2 else FLAG[1])
        if design.get("shells"):
            for (x, y) in [(fx - 9, fy - 2), (fx - 4, fy - 1), (fx + 3, fy - 1), (fx + 9, fy - 2)]:
                c.put(x, y, SHELLP[2], solid=False)
                c.put(x + 1, y, (0.84, 0.62, 0.60), solid=False)


def castle_atlas():
    atlas = Image.new("RGBA", (CASTLE_W * 4, CASTLE_H * len(CASTLE_DESIGNS)), (0, 0, 0, 0))
    for row, design in enumerate(CASTLE_DESIGNS):
        for stage in range(4):
            c = Canvas(CASTLE_W, CASTLE_H)
            _castle(c, design, stage)
            c.outline()
            atlas.paste(c.img, (stage * CASTLE_W, row * CASTLE_H), c.img)
    return atlas


# ------------------------------------------------------------------ the pools' life
# eb_pool_life.png: one 16 x 16 cell per creature, in the order of the spec's `pools.common` then `pools.rare`, seen
# from above through the water, each centred in its cell.
POOL_CELL = 16
SHRIMP = ((0.62, 0.52, 0.46), (0.82, 0.72, 0.64), (0.96, 0.90, 0.84))
BLENNY = ((0.30, 0.28, 0.22), (0.48, 0.44, 0.34), (0.66, 0.62, 0.48))
ANEMONE = ((0.50, 0.08, 0.12), (0.78, 0.18, 0.22), (0.96, 0.46, 0.44))
STARP = ((0.62, 0.30, 0.18), (0.86, 0.48, 0.28), (0.98, 0.72, 0.48))
HERMIT = ((0.48, 0.38, 0.30), (0.70, 0.56, 0.42), (0.90, 0.78, 0.62))
WINKLE = ((0.18, 0.20, 0.22), (0.30, 0.32, 0.34), (0.48, 0.50, 0.52))
GOBY = ((0.38, 0.36, 0.30), (0.58, 0.56, 0.46), (0.78, 0.76, 0.64))
PRAWN = ((0.60, 0.62, 0.62), (0.80, 0.84, 0.84), (0.96, 0.98, 0.98))
SEAHORSE = ((0.66, 0.42, 0.10), (0.92, 0.68, 0.24), (1.0, 0.88, 0.52))
OCTO = ((0.50, 0.20, 0.26), (0.74, 0.36, 0.40), (0.94, 0.62, 0.62))
JELLY = ((0.70, 0.74, 0.90), (0.84, 0.88, 0.98), (0.98, 0.98, 1.0))
PIPE = ((0.36, 0.42, 0.22), (0.56, 0.64, 0.34), (0.78, 0.84, 0.54))

POOL_SPRITES = {
    "a shrimp": (SHRIMP, ["", "...3.", "..322..", ".32221.", "3222211", ".1.1.1.", ""]),
    "a blenny": (BLENNY, ["", ".....3...", "..33222..", ".322221122", "3212222211", ".1122211..", "....11..."]),
    "a beadlet anemone": (ANEMONE, [".3.3.3.", "3232323", ".22222.", "3221223", ".22122.", "..222..", ".3.3.3."]),
    "a starfish": (STARP, ["...3...", "...2...", "3322233", ".22322.", "..222..", ".22.22.", ".2...2."]),
    "a hermit crab": (HERMIT, ["..333..", ".32222.", "3221122", ".22112.", "1.222.1", ".1.1.1."]),
    "a periwinkle": (WINKLE, [".33.", "3222", "2212", ".11."]),
    "a goby": (GOBY, ["......3..", "..3322222", ".32222211.", "3222221...", ".1111....."]),
    "a prawn": (PRAWN, ["3.......3", ".3.....3.", "..32222..", ".3222221.", "..22221..", "...1.1..."]),
    "a seahorse": (SEAHORSE, ["..33.", ".3223", "..22.", ".222.", "3221.", ".22..", "..21.", "...2.", "..21.", ".11.."]),
    "a little octopus": (OCTO, ["..333..", ".32222.", "3223222", "2222222", ".21212.", "2.2.2.2", "1.1.1.1"]),
    "a moon jelly": (JELLY, ["..333..", ".32323.", "3222222", "2232322", ".22222.", ".2.2.2.", "..2.2.."]),
    "a pipefish": (PIPE, ["3............", ".322222222222", "..1111111112."]),
}
POOL_ORDER = ["a shrimp", "a blenny", "a beadlet anemone", "a starfish", "a hermit crab", "a periwinkle", "a goby", "a prawn",
              "a seahorse", "a little octopus", "a moon jelly", "a pipefish"]


def pool_life_atlas():
    atlas = Image.new("RGBA", (POOL_CELL * len(POOL_ORDER), POOL_CELL), (0, 0, 0, 0))
    for i, name in enumerate(POOL_ORDER):
        ramp, rows = POOL_SPRITES[name]
        rows = [r for r in rows if r] or ["2"]
        w = max(len(r) for r in rows)
        c = Canvas(POOL_CELL, POOL_CELL)
        ox = (POOL_CELL - w) // 2
        oy = (POOL_CELL - len(rows)) // 2
        for y, r in enumerate(rows):
            for x, ch in enumerate(r):
                if ch in "123":
                    c.put(ox + x, oy + y, ramp[int(ch) - 1])
        c.outline()
        atlas.paste(c.img, (i * POOL_CELL, 0), c.img)
    return atlas


# ------------------------------------------------------------------ the little boats (the old slipway)
# eb_boat.png: two 16 x 16 frames: 0 the driftwood hull and its mast, 1 the sail alone in white (the view tints it).
BOAT_FOOT = (8, 12)


def boat_atlas():
    atlas = Image.new("RGBA", (32, 16), (0, 0, 0, 0))
    c = Canvas(16, 16)
    hull = [(2, 10), (14, 10), (12, 13), (4, 13)]
    c.poly(hull, lambda x, y, dx, dy: c.put(x, y, lit(WOODC, dx * 0.6, dy * 1.4, 6)))
    for x in range(3, 14):
        c.put(x, 10, WOODC[2])
    for y in range(2, 10):
        c.put(8, y, WOODC[0])
    c.outline()
    atlas.paste(c.img, (0, 0), c.img)
    s = Canvas(16, 16)
    s.poly([(9, 2), (9, 9), (14, 9)], lambda x, y, dx, dy: s.put(x, y, (1.0, 1.0, 1.0) if dx < 1 else (0.82, 0.82, 0.82)))
    s.poly([(7, 3), (7, 9), (3, 9)], lambda x, y, dx, dy: s.put(x, y, (0.9, 0.9, 0.9)))
    s.outline()
    atlas.paste(s.img, (16, 0), s.img)
    return atlas



# ------------------------------------------------------------------ message bottles (docs/worlds/ebbmere.md)
GLASS = ((0.20, 0.42, 0.38), (0.36, 0.62, 0.54), (0.66, 0.88, 0.80))
CORK = ((0.46, 0.32, 0.20), (0.66, 0.48, 0.30), (0.84, 0.68, 0.46))
NOTE = ((0.78, 0.72, 0.58), (0.92, 0.87, 0.74), (1.0, 0.98, 0.90))
INK = (0.26, 0.20, 0.16)


def _bottle(c, a, b, note=True):
    """A stoppered glass bottle from its base `a` to its neck `b` (a cork beyond), with a note curled up inside."""
    ax, ay = a
    bx, by = b
    L = math.hypot(bx - ax, by - ay)
    ux, uy = (bx - ax) / L, (by - ay) / L
    body = (ax + ux * L * 0.62, ay + uy * L * 0.62)
    mask = set()
    c.line(a, body, lambda x, y, dx, dy: mask.add((x, y)), width=4.6)
    c.line(body, b, lambda x, y, dx, dy: mask.add((x, y)), width=2.2)
    for (x, y) in mask:
        up = (x, y - 1) not in mask or (x - 1, y) not in mask
        down = (x, y + 1) not in mask or (x + 1, y) not in mask
        c.put(x, y, GLASS[2] if up and not down else (GLASS[0] if down and not up else GLASS[1]))
    if note:   # the note: a little curl of paper seen through the glass
        for t in (0.22, 0.32, 0.42, 0.52):
            c.put(ax + ux * L * t, ay + uy * L * t, NOTE[1])
        c.put(ax + ux * L * 0.32 - uy, ay + uy * L * 0.32 + ux, NOTE[0])
    # a gleam down the glass, and the cork
    c.put(ax + ux * L * 0.25 + uy * 1.4, ay + uy * L * 0.25 - ux * 1.4, (0.94, 1.0, 0.96), solid=False)
    c.put(ax + ux * L * 0.4 + uy * 1.4, ay + uy * L * 0.4 - ux * 1.4, (0.94, 1.0, 0.96), solid=False)
    c.line((bx, by), (bx + ux * 2.0, by + uy * 2.0), lambda x, y, dx, dy: c.put(x, y, CORK[1]), width=2.0)
    c.put(bx + ux * 2.0, by + uy * 2.0 - 1, CORK[2])


def bottle_icon():
    """assets/sprites/items/eb_bottle.png: the bag's and the hotbar's bottle."""
    c = Canvas(16, 16)
    _bottle(c, (3.5, 12.5), (10.5, 5.5))
    c.outline()
    return c.img


def bottle_atlas():
    """eb_bottle.png: 0 a bottle lying in the wrack on the strandline (a damp patch, a strand of weed); 1 a bottle afloat,
    bobbing neck up as the ebb takes it; each 20 x 16, its foot at (10, 12)."""
    atlas = Image.new("RGBA", (40, 16), (0, 0, 0, 0))
    c = Canvas(20, 16)
    c.ellipse(10, 12, 8.5, 2.6, lambda x, y, dx, dy: c.put(x, y, DAMP[1] if dy < 0.5 else DAMP[0], solid=False, alpha=0.55))
    c.line((2, 13), (7, 12), lambda x, y, dx, dy: c.put(x, y, WRACKP[1], solid=False))
    c.line((13, 13), (18, 12), lambda x, y, dx, dy: c.put(x, y, WRACKP[0], solid=False))
    _bottle(c, (4.0, 11.0), (14.0, 8.5))
    c.outline()
    atlas.paste(c.img, (0, 0), c.img)
    f = Canvas(20, 16)
    _bottle(f, (8.0, 12.0), (12.5, 3.5))
    f.outline()
    atlas.paste(f.img, (20, 0), f.img)
    return atlas


def doodle_atlas():
    """eb_doodles.png: the little drawings you can add to a message, in ink, 16 x 16 each: none, a shell, a star, a
    little boat, a wave, a heart."""
    atlas = Image.new("RGBA", (16 * 6, 16), (0, 0, 0, 0))

    def pen(c):
        return lambda x, y, dx, dy: c.put(x, y, INK, solid=False)

    cells = [Canvas(16, 16)]       # none
    c = Canvas(16, 16)             # a scallop shell: a fan of ribs from the hinge
    for k in range(7):
        ang = math.pi * (0.12 + 0.76 * k / 6.0)
        c.line((8, 13), (8 - math.cos(ang) * 7, 13 - math.sin(ang) * 9), pen(c))
    for k in range(15):
        ang = math.pi * (0.1 + 0.8 * k / 14.0)
        c.put(8 - math.cos(ang) * 7, 13 - math.sin(ang) * 9, INK, solid=False)
    c.line((6, 14), (10, 14), pen(c))
    cells.append(c)
    c = Canvas(16, 16)             # a five-pointed star, drawn in one go
    pts = [(8 + math.cos(-math.pi / 2 + k * 4 * math.pi / 5) * 6.5, 8.5 + math.sin(-math.pi / 2 + k * 4 * math.pi / 5) * 6.5) for k in range(6)]
    for a, b in zip(pts[:-1], pts[1:]):
        c.line(a, b, pen(c))
    cells.append(c)
    c = Canvas(16, 16)             # a little boat with a sail, on a line of water
    for a, b in (((2, 10), (14, 10)), ((2, 10), (4, 13)), ((14, 10), (12, 13)), ((4, 13), (12, 13)), ((8, 10), (8, 2)),
                 ((8, 2), (13, 9)), ((9, 9), (13, 9))):
        c.line(a, b, pen(c))
    for x in range(1, 16, 2):
        c.put(x, 15, INK, solid=False)
    cells.append(c)
    c = Canvas(16, 16)             # waves: two rows of them
    for row in (6, 11):
        prev = None
        for k in range(31):
            t = k / 30.0
            p = (1 + t * 14, row - math.sin(t * math.tau * 2.0) * 1.6)
            if prev:
                c.line(prev, p, pen(c))
            prev = p
    cells.append(c)
    c = Canvas(16, 16)             # a heart
    for k in range(48):
        t = k / 48.0 * math.tau
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        c.put(8 + x * 0.38, 7.5 - y * 0.38, INK, solid=False)
    cells.append(c)
    for i, cell in enumerate(cells):
        atlas.paste(cell.img, (i * 16, 0), cell.img)
    return atlas



def make_prop(name):
    """(base, tint_or_None) for an Ebbmere prop. None has a tint layer: their colours are fixed."""
    (w, h), fn = PROP_BUILDERS[name]
    c = Canvas(w, h)
    fn(c)
    c.outline()
    return c.img, (c.tint if c.has_tint else None)


# ------------------------------------------------------------------ the lighthouse
CREAM = ((0.66, 0.62, 0.56), (0.86, 0.82, 0.74), (0.98, 0.96, 0.90))
SEABLUE = ((0.16, 0.28, 0.40), (0.26, 0.44, 0.58), (0.44, 0.64, 0.76))
SLATE = ((0.20, 0.22, 0.28), (0.32, 0.35, 0.42), (0.52, 0.56, 0.64))
LAMP = (1.0, 0.88, 0.48)
LAMP_DEEP = (0.96, 0.66, 0.26)
LH_W, LH_H = 52, 152
LH_SPLIT = 48        # rows above this are the canopy (gallery, lamp room, roof); the rest is the tower


def lighthouse():
    """(trunk, canopy): one tall tower in two layers of the same size, so they line up when TreeView
    plants the pair on the ground. The lamp room is lit warm from within."""
    c = Canvas(LH_W, LH_H)
    gy = LH_H - 2
    cx = LH_W // 2
    top_y = 50
    bands = [(72, 84), (108, 120)]
    # the tower: a tapering drum, lit from the left, with two sea-blue bands
    for y in range(top_y, gy + 1):
        t = (y - top_y) / (gy - top_y)
        half = 8.0 + 5.5 * t
        ramp = SEABLUE if any(a <= y <= b for a, b in bands) else CREAM
        for x in range(int(cx - half), int(cx + half) + 1):
            u = (x - (cx - half)) / (2.0 * half)
            c.put(x, y, ramp[2 if u < 0.26 else (0 if u > 0.76 else 1)])
    # the stone plinth it stands on
    for y in range(gy - 5, gy + 1):
        half = 15.0 + (y - (gy - 5)) * 0.2
        for x in range(int(cx - half), int(cx + half) + 1):
            u = (x - (cx - half)) / (2.0 * half)
            c.put(x, y, ROCKC[2 if u < 0.22 else (0 if u > 0.78 else 1)])
    # a door with an arched head, a couple of small windows
    for y in range(gy - 17, gy - 5):
        for x in range(cx - 3, cx + 4):
            c.put(x, y, (0.16, 0.12, 0.10))
    for x in range(cx - 2, cx + 3):
        c.put(x, gy - 18, (0.16, 0.12, 0.10))
    c.put(cx + 2, gy - 11, (0.86, 0.66, 0.34), solid=False)
    for wy in (62, 96, 130):
        for x in range(cx - 1, cx + 2):
            for y in range(wy, wy + 4):
                c.put(x, y, (0.12, 0.16, 0.22))
        c.put(cx, wy + 1, (0.96, 0.82, 0.46), solid=False)
    # the gallery: a dark platform with a railing
    for y in range(44, 49):
        half = 15.0 - (y - 44) * 0.4
        for x in range(int(cx - half), int(cx + half) + 1):
            u = (x - (cx - half)) / (2.0 * half)
            c.put(x, y, SLATE[2 if u < 0.2 else (0 if u > 0.8 else 1)])
    for x in range(cx - 15, cx + 16, 3):
        for y in range(38, 44):
            c.put(x, y, SLATE[1], solid=False)
    for x in range(cx - 15, cx + 16):
        c.put(x, 38, SLATE[2])
    # the lamp room: warm glass between thin mullions
    for y in range(24, 38):
        for x in range(cx - 7, cx + 8):
            u = (x - (cx - 7)) / 14.0
            col = mix(LAMP, LAMP_DEEP, 0.6 * u + (0.2 if (y - 24) % 7 > 4 else 0.0))
            c.put(x, y, col, solid=False)
    for x in (cx - 7, cx - 2, cx + 3, cx + 7):
        for y in range(24, 38):
            c.put(x, y, SLATE[0])
    c.put(cx - 4, 30, (1.0, 0.98, 0.84), solid=False)
    c.put(cx - 3, 30, (1.0, 0.98, 0.84), solid=False)
    # the roof: a slate cone with a ball and a vane
    for y in range(12, 24):
        t = (y - 12) / 11.0
        half = 1.0 + 9.5 * t
        for x in range(int(cx - half), int(cx + half) + 1):
            u = (x - (cx - half)) / max(1.0, 2.0 * half)
            c.put(x, y, SLATE[2 if u < 0.3 else (0 if u > 0.78 else 1)])
    c.ellipse(cx, 10, 2.2, 2.2, lambda x, y, dx, dy: c.put(x, y, lit(SLATE, dx, dy, 2)))
    c.line((cx, 8), (cx, 2), lambda x, y, dx, dy: c.put(x, y, SLATE[0]))
    c.line((cx, 3), (cx + 4, 4), lambda x, y, dx, dy: c.put(x, y, SLATE[1]))
    c.outline()
    img = c.img
    trunk, canopy = img.copy(), img.copy()
    tp, cp = trunk.load(), canopy.load()
    for y in range(LH_H):
        for x in range(LH_W):
            if y < LH_SPLIT:
                tp[x, y] = (0, 0, 0, 0)
            else:
                cp[x, y] = (0, 0, 0, 0)
    return trunk, canopy


# ------------------------------------------------------------------ preview
def preview(path, scale=3):
    """A contact sheet: every tree, understory, prop, the litter and the lighthouse."""
    bg = (196, 184, 160, 255)
    items = []
    for spec in list(GROVE.values()) + list(UNDERSTORY.values()):
        t, cnp = tree_parts(spec)
        im = cnp.copy() if t is None else t.copy()
        if t is not None:
            im.alpha_composite(cnp)
        items.append(im)
    for name in PROP_BUILDERS:
        items.append(make_prop(name)[0])
    lt, lc = lighthouse()
    lt.alpha_composite(lc)
    items.append(lt)
    atlas, _ = detail_atlas()
    items.append(atlas)
    items.append(terrain_atlas().resize((TILE * 5 // 2, TILE // 2), Image.NEAREST))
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
