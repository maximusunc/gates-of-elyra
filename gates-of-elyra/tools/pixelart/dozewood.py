"""
Dozewood -- the drowsy forest -- pixel art: round, heavy-crowned trees and willows trailing their
vines, mossy understory, the soft moss the ground is made of and the small litter on it, a still
dark pond, and the props of a place built for napping: hanging lamps, hammocks, cushioned hollows,
a crooked arch, a sleeping boulder. Plus the little DREAM PICTURES a dozing companion sees in its
thought bubble, one per landmark.

The look is the meadow worlds' own language (a lit blob under the upper-left light, the shared 1px
outline) in a dusky palette: moss green with a lavender shade, warm paper-pale lamps, no hard
contrast anywhere. Built from the machinery the other worlds already have:
  * trees   -- trees.make_grove_parts with new dusky foliage/bark ramps, so the shapes are the grove's;
  * ground  -- the seamless terrain atlas in ground.py's layout (R = shade role, G = accent), here soft
               moss grain, plus a detail atlas of small litter;
  * water   -- one new ramp for water.py: a still, dark pond with lamp-warm glints;
  * props   -- small procedural sprites on nocthollow.py's Canvas (ellipses/polygons/lines), BASE only.

Everything is deterministic (seeded by name), so re-running reproduces the PNGs byte for byte.
Baked by tools/gen_dozewood.py.
"""

import math
import random

from PIL import Image

import ground
import nocthollow as noc
import trees
import water
from nocthollow import Canvas, lit, mix  # noqa: F401

# ------------------------------------------------------------------ palettes (0..255 for trees)
trees.FOLIAGE.update({
    # heavy, dusky crowns: the shade side leans lavender, the lit side is soft sage
    "doze_moss":  ((40, 66, 62), (76, 112, 92), (140, 176, 134)),
    "doze_deep":  ((34, 56, 60), (62, 94, 86), (112, 150, 118)),
    "doze_fern":  ((48, 78, 64), (92, 128, 94), (164, 192, 136)),
    "doze_willow": ((52, 80, 76), (96, 130, 108), (168, 196, 150)),
})
trees.BARK.update({
    "doze": ((52, 42, 52), (88, 72, 76), (132, 112, 108)),
})

# (design, seed, foliage ramp, bark ramp, dots) -- the grove catalog, trees.GROVE's shape.
GROVE = {
    "round_a":  ("round", 11, "doze_moss", "doze", None),
    "round_b":  ("round", 12, "doze_deep", "doze", None),
    "round_c":  ("round", 13, "doze_fern", "doze", None),
    "oak_a":    ("oak", 11, "doze_moss", "doze", None),
    "oak_b":    ("oak", 12, "doze_deep", "doze", None),
    "willow_a": ("willow", 11, "doze_willow", "doze", None),
    "willow_b": ("willow", 12, "doze_willow", "doze", None),
    "willow_c": ("willow", 13, "doze_fern", "doze", None),
}
GREAT = {
    "great_oak":    ("great_oak", 17, "doze_deep", "doze", None),
    "great_willow": ("great_willow", 19, "doze_willow", "doze", None),
}
UNDERSTORY = {
    "bush_a": ("bush", 11, "doze_deep", "doze", None),
    "bush_b": ("bush", 12, "doze_fern", "doze", None),
    "stump":  ("stump", 11, "doze_moss", "doze", None),
}


def tree_parts(spec):
    return trees.make_grove_parts(*spec)


# ------------------------------------------------------------------ the ground
TILE = ground.TILE
KINDS = ground.KINDS    # grass, lush, meadow, dirt, sand: re-grown as the moss's moods


def _terrain(kind):
    """(shade_grid, accent_grid) for one moss mood: base shade 2 with a fine grain of dimples (1) and
    soft lights (3). Like ground.make_terrain, only FINE detail is baked in; the broad swells are painted
    by the shader from world-space noise."""
    rng = random.Random("dozewood-ground-" + kind)
    g = [[2] * TILE for _ in range(TILE)]
    acc = [[0] * TILE for _ in range(TILE)]
    # (dimples, lights, hairs): moss is dense and soft; deep moss is darker and smoother; the pale mood
    # is dry lichen, the dirt kind is soft loam, the sand kind is a bed of old leaves.
    mix_by_kind = {
        "grass":  (170, 70, 30),     # moss
        "lush":   (120, 40, 12),     # deep, cushiony moss
        "meadow": (90, 90, 44),      # pale lichen and fern litter
        "dirt":   (230, 36, 8),      # soft loam
        "sand":   (110, 60, 18),     # leaf litter
    }
    n_dim, n_light, n_hair = mix_by_kind[kind]
    base = 1 if kind == "dirt" else 2
    for y in range(TILE):
        for x in range(TILE):
            g[y][x] = base
    for _ in range(n_dim):
        ground._stamp(g, [(0, 0, 1)], rng.randrange(TILE), rng.randrange(TILE))
    for _ in range(n_dim // 3):
        ground._stamp(g, [(0, 0, 1), (1, 0, 1)], rng.randrange(TILE), rng.randrange(TILE))
    for _ in range(n_light):
        ground._stamp(g, [(0, 0, 3)], rng.randrange(TILE), rng.randrange(TILE))
    for _ in range(n_hair):
        # a short curl of moss: two or three pale pixels climbing, with a shadow beside
        x0, y0 = rng.randrange(TILE), rng.randrange(TILE)
        ground._stamp(g, [(0, 0, 3), (0, -1, 3), (1, -2, 3), (1, 0, 1)], x0, y0)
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


# Fine litter: ASCII maps in ground.py's format ('1' dark, '2' base, '3' light, '.' clear).
# (ramp, outlined, rows)
MOSSG = ((40, 70, 56), (78, 118, 84), (140, 180, 124))
FERN = ((44, 84, 66), (84, 130, 92), (150, 190, 132))
LEAF = ((120, 84, 52), (176, 130, 72), (222, 178, 104))
PEBBLE = ((70, 74, 92), (118, 122, 140), (172, 176, 192))
CAP = ((150, 84, 106), (214, 146, 150), (246, 214, 204))
STEM = ((190, 176, 156), (232, 222, 200), (252, 248, 236))
BUD = ((120, 104, 168), (170, 154, 210), (218, 208, 240))
TWIG = ((52, 42, 48), (92, 76, 76), (140, 120, 112))

DETAILS = {
    "mosstuft_a": (MOSSG, False, [
        "..3...",
        ".32.3.",
        ".2.32.",
        "12.21.",
        "1211..",
    ]),
    "mosstuft_b": (MOSSG, False, [
        ".3..3..",
        ".2.32..",
        "32.2.3.",
        "2.12.2.",
        "21121..",
    ]),
    "fernlet": (FERN, False, [
        "...33.",
        "..32..",
        ".322..",
        "3221..",
        "221...",
        "21....",
    ]),
    "fernlet_b": (FERN, False, [
        ".33...",
        "..23..",
        "..223.",
        "...122",
        "....21",
        "....1.",
    ]),
    "fallenleaf": (LEAF, False, [
        ".33.",
        "3221",
        ".21.",
    ]),
    "leafpair": (LEAF, False, [
        "33...",
        "321.3",
        ".1.32",
        "...21",
    ]),
    "mosspebble": (PEBBLE, True, [
        ".332.",
        "32221",
        ".211.",
    ]),
    "toadlet": (CAP, False, [
        ".33.",
        "3221",
        ".22.",
    ]),
    "sleepbud": (BUD, False, [
        ".3.",
        "321",
        ".2.",
        ".2.",
    ]),
    "drowsetwig": (TWIG, False, [
        "3.3....",
        ".23..3.",
        "..2232.",
        "....21.",
    ]),
    "reedlet": (FERN, False, [
        "..3.",
        ".32.",
        ".2..",
        ".2..",
        "32..",
        "2...",
        "2.3.",
        "21..",
        "21..",
        "21..",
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


# ------------------------------------------------------------------ water
# A still, dark pond: deep green-grey water whose only glints are the lamps' warm light.
water.RAMPS["doze_pond"] = ((0.10, 0.20, 0.24), (0.17, 0.30, 0.34), (0.62, 0.70, 0.50))


def pond_tile():
    return water.make_water_tile("doze_pond")


# ------------------------------------------------------------------ props
MOSS = ((0.14, 0.26, 0.22), (0.27, 0.44, 0.32), (0.48, 0.66, 0.44))
MOSS_DEEP = ((0.10, 0.20, 0.19), (0.19, 0.34, 0.29), (0.34, 0.52, 0.40))
STONE = ((0.22, 0.24, 0.32), (0.38, 0.40, 0.50), (0.58, 0.60, 0.70))
WOOD = ((0.20, 0.15, 0.17), (0.34, 0.26, 0.26), (0.54, 0.43, 0.38))
PAPER = ((0.80, 0.70, 0.54), (0.96, 0.88, 0.70), (1.00, 0.97, 0.86))
CLOTH = ((0.40, 0.31, 0.54), (0.58, 0.47, 0.72), (0.78, 0.69, 0.90))
CAPS = ((0.62, 0.34, 0.46), (0.86, 0.58, 0.62), (0.98, 0.84, 0.80))
STEMS = ((0.74, 0.68, 0.60), (0.90, 0.86, 0.78), (0.99, 0.97, 0.92))
EARTH = ((0.10, 0.08, 0.12), (0.16, 0.13, 0.19), (0.24, 0.20, 0.28))
LAMP_GLOW = (1.0, 0.92, 0.66)


def _bevel(c, mask, ramp):
    """Shade a thick-line shape from its own mask: light on the upper-left rim, dark on the lower-right."""
    for (x, y) in mask:
        up = (x, y - 1) not in mask or (x - 1, y) not in mask
        down = (x, y + 1) not in mask or (x + 1, y) not in mask
        c.put(x, y, ramp[2] if up and not down else (ramp[0] if down and not up else ramp[1]))


def _thick(c, pts, width, mask):
    """Add a thick polyline to `mask` (a set of pixels)."""
    for a, b in zip(pts[:-1], pts[1:]):
        c.line(a, b, lambda x, y, dx, dy: mask.add((x, y)), width=width)


def _p_hanging_lamp(c):
    """A crook of wood with a paper lamp hanging from it. The lamp's own light is the world's prop light."""
    gy = c.h - 2
    mask = set()
    _thick(c, [(3, gy), (3, 9), (4, 5), (8, 3), (11, 4)], 2.2, mask)
    _bevel(c, mask, WOOD)
    c.ellipse(3, gy, 5, 1.6, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 5)) if y >= gy - 1 else None)
    # the chain and the lamp
    for y in range(5, 9):
        c.put(11, y, WOOD[2])
    c.ellipse(11, 14, 4.2, 5.4, lambda x, y, dx, dy: c.put(x, y, lit(PAPER, dx, dy, 5)))
    c.ellipse(11, 14, 2.4, 3.2, lambda x, y, dx, dy: c.glow(x, y, mix(LAMP_GLOW, (1, 1, 1), 0.25 * (1 - abs(dy) / 3.2))))
    c.put(11, 8, WOOD[0])
    c.put(10, 20, WOOD[1])
    c.put(11, 20, WOOD[1])
    c.put(12, 20, WOOD[1])


HAMMOCK_SAG = 7.0
HAMMOCK_PILLOW = (13, 12, 4.4, 2.2)   # (x, y, rx, ry)
HAMMOCK_FRONT_ROWS = 1                # the front lip starts this many rows below the cloth's top (hammock_front)


def _hammock_cloth_top(w, x):
    """The top row of the sling's cloth at column x (it sags HAMMOCK_SAG px in the middle)."""
    span = w - 8
    t = (x - 4) / span
    return int(round(6 + HAMMOCK_SAG * math.sin(math.pi * t)))


def _p_hammock(c):
    """Two posts and a sagging cloth hung between them, a pillow at one end. Nothing to collide with."""
    gy = c.h - 2
    posts = set()
    _thick(c, [(3, gy), (3, 4)], 2.4, posts)
    _thick(c, [(c.w - 4, gy), (c.w - 4, 4)], 2.4, posts)
    _bevel(c, posts, WOOD)
    span = c.w - 8
    cloth = set()
    for i in range(span + 1):
        x = 4 + i
        for dy in range(0, 4):
            cloth.add((x, _hammock_cloth_top(c.w, x) + dy))
    for (x, y) in cloth:
        top = (x, y - 1) not in cloth
        bottom = (x, y + 1) not in cloth
        c.put(x, y, CLOTH[2] if top else (CLOTH[0] if bottom else CLOTH[1]))
    # a pillow resting in the dip, and the ropes
    px_, py_, rx_, ry_ = HAMMOCK_PILLOW
    c.ellipse(px_, py_, rx_, ry_, lambda x, y, dx, dy: c.put(x, y, lit(PAPER, dx, dy, 4)))
    for i in range(0, span, 3):
        c.put(4 + i, _hammock_cloth_top(c.w, 4 + i) + 4, CLOTH[0])


def _p_nap_hollow(c):
    """A nap spot: a soft ring of moss around a dip, a little cushion of lavender cloth in the middle.
    Flat on the ground (nothing solid), deliberately inviting."""
    cx, cy = c.w // 2, c.h // 2
    c.ellipse(cx, cy + 1, 16, 6.8, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx * 0.5, dy * 1.2, 8), solid=False))
    c.ellipse(cx, cy + 1.5, 12.5, 4.6, lambda x, y, dx, dy: c.put(x, y, mix(MOSS_DEEP[1], MOSS_DEEP[0], 0.5 + 0.5 * (dy / 4.6)), solid=False))
    c.ellipse(cx - 0.5, cy + 1.5, 7.5, 2.8, lambda x, y, dx, dy: c.put(x, y, lit(CLOTH, dx, dy * 1.4, 6), solid=False))
    # two sleepy flowers on the rim
    for fx, fy in [(cx - 14, cy - 2), (cx + 13, cy)]:
        c.put(fx, fy, BUD_RGB[2], solid=False)
        c.put(fx, fy + 1, BUD_RGB[1], solid=False)


BUD_RGB = tuple(tuple(v / 255.0 for v in col) for col in BUD)


def _p_moss_mound(c):
    gy = c.h - 2
    c.ellipse(c.w // 2, gy, c.w // 2 - 1, c.h - 4, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 10)), top_only=True)
    for x, y in [(6, gy - 6), (11, gy - 9), (15, gy - 5)]:
        c.put(x, y, MOSS[2])


def _p_sleepy_log(c):
    """A fallen log, mossy on top, its cut end showing rings."""
    gy = c.h - 2
    body = set()
    _thick(c, [(4, gy - 4), (c.w - 5, gy - 4)], 8.0, body)
    _bevel(c, body, WOOD)
    c.ellipse(4, gy - 4, 3.2, 4.2, lambda x, y, dx, dy: c.put(x, y, WOOD[2] if (dx * dx + dy * dy) > 2.0 else WOOD[1]))
    c.put(4, gy - 4, WOOD[0])
    c.ellipse(c.w // 2 + 2, gy - 8, 9, 2.2, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 6)), top_only=True)


def _p_fern_clump(c):
    gy = c.h - 2
    for ang, ln in [(-1.1, 11), (-0.6, 13), (-0.1, 14), (0.4, 13), (0.9, 11)]:
        pts = [(c.w / 2, gy)]
        for k in range(1, 6):
            t = k / 5
            pts.append((c.w / 2 + math.sin(ang) * ln * t, gy - math.cos(ang) * ln * t + 3 * t * t))
        for a, b in zip(pts[:-1], pts[1:]):
            c.line(a, b, lambda x, y, dx, dy: c.put(x, y, FERN_RGB[1], solid=False), width=1.0)
        c.put(pts[-1][0], pts[-1][1], FERN_RGB[2], solid=False)
        c.put(pts[-2][0], pts[-2][1] - 1, FERN_RGB[2], solid=False)


FERN_RGB = tuple(tuple(v / 255.0 for v in col) for col in FERN)


def _toadstool(c, cx, gy, r):
    for y in range(int(gy - r * 1.4), int(gy) + 1):
        c.put(cx, y, STEMS[1], solid=True)
    c.ellipse(cx, gy - r * 1.4, r, r * 0.62, lambda x, y, dx, dy: c.put(x, y, lit(CAPS, dx, dy * 1.6, r)), top_only=False)
    c.put(cx - r * 0.4, gy - r * 1.7, CAPS[2])


def _p_toadstool_ring(c):
    """LANDMARK: a ring of seven small pale toadstools round a dip in the moss."""
    cx, cy = c.w / 2, c.h - 8
    c.ellipse(cx, cy + 1, 17, 5.2, lambda x, y, dx, dy: c.put(x, y, MOSS_DEEP[1], solid=False))
    spots = []
    for k in range(7):
        a = k / 7 * math.tau + 0.3
        spots.append((cx + math.cos(a) * 16.5, cy + math.sin(a) * 5.4))
    for x, y in sorted(spots, key=lambda p: p[1]):
        _toadstool(c, int(round(x)), int(round(y)) + 2, 3.0)


def _p_crooked_arch(c):
    """LANDMARK (the secret's): an arch of old grey roots grown crooked, its left leg leaning out, its
    peak off to the right, a mossy cap on top. Under it, the ground is a little brighter."""
    gy = c.h - 2
    mask = set()
    _thick(c, [(5, gy), (6, gy - 9), (9, 16), (14, 8), (22, 4), (29, 7), (32, 14), (31, gy)], 5.0, mask)
    _bevel(c, mask, WOOD)
    # a spur of root growing off the right leg, and moss capping the peak
    spur = set()
    _thick(c, [(33, gy - 6), (37, gy - 3), (38, gy)], 2.4, spur)
    _bevel(c, spur, WOOD)
    c.ellipse(21, 4, 7, 2.2, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 6)), top_only=True)
    c.ellipse(8, 14, 2.6, 1.6, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 3)), top_only=True)
    # a vine hanging from the peak
    for y in range(8, 16):
        c.put(23, y, FERN_RGB[1])
    c.put(23, 16, FERN_RGB[2])
    c.put(24, 12, FERN_RGB[2])
    # the ground beneath, paler where a lantern might sit
    c.ellipse(19, gy, 8, 2.0, lambda x, y, dx, dy: c.put(x, y, MOSS[2], solid=False))


def _p_still_stone(c):
    """One of the three stones of the pond: smooth, round, wet on top."""
    gy = c.h - 2
    c.ellipse(c.w // 2, gy - 4, c.w // 2 - 1, 5.4, lambda x, y, dx, dy: c.put(x, y, lit(STONE, dx, dy, 7)))
    c.ellipse(c.w // 2 - 2, gy - 6, 3, 1.1, lambda x, y, dx, dy: c.put(x, y, STONE[2]))


def _p_lantern_log(c):
    """LANDMARK: a big hollow log lying on its side, a lamp glowing inside the hollow."""
    gy = c.h - 2
    body = set()
    _thick(c, [(12, gy - 8), (c.w - 6, gy - 8)], 15.0, body)
    _bevel(c, body, WOOD)
    # the open end, facing us at left: a dark hollow with the lamp inside
    c.ellipse(11, gy - 8, 6.6, 8.2, lambda x, y, dx, dy: c.put(x, y, WOOD[2] if (dx * dx) / 43 + (dy * dy) / 67 > 0.62 else EARTH[1]))
    c.ellipse(11, gy - 7, 4.2, 5.4, lambda x, y, dx, dy: c.put(x, y, EARTH[0]))
    c.ellipse(11, gy - 6, 2.4, 3.0, lambda x, y, dx, dy: c.glow(x, y, mix(LAMP_GLOW, PAPER[1], 0.3 * (dy / 3.0 + 1) / 2)))
    c.ellipse(c.w // 2 + 6, gy - 15, 10, 2.4, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 6)), top_only=True)
    for x, y in [(c.w - 9, gy - 10), (c.w - 12, gy - 4)]:
        c.put(x, y, WOOD[0])


def _p_sleeper_stone(c):
    """LANDMARK: a boulder like a sleeping head under a blanket of moss, one closed eye showing."""
    gy = c.h - 2
    c.ellipse(c.w // 2, gy - 8, 20, 11.5, lambda x, y, dx, dy: c.put(x, y, lit(STONE, dx, dy * 0.8, 20)))
    # the moss blanket across the top, with a scalloped edge
    c.ellipse(c.w // 2 + 1, gy - 12, 19, 7.4, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 14)), top_only=True)
    for x in range(8, c.w - 6, 4):
        c.ellipse(x, gy - 12, 2.2, 2.4, lambda xx, yy, dx, dy: c.put(xx, yy, MOSS[1]))
    # the closed eye, a soft curve, and a heavy brow above it
    for dx in range(-3, 4):
        c.put(c.w // 2 - 7 + dx, gy - 6 + int(round(1.4 * (1 - (dx / 3.0) ** 2))), STONE[0])
    for dx in range(-4, 5):
        c.put(c.w // 2 - 7 + dx, gy - 9, STONE[2])
    # a nose-bump and a little smile of shadow
    c.ellipse(c.w // 2 - 1, gy - 4, 1.6, 1.0, lambda x, y, dx, dy: c.put(x, y, STONE[0]))
    c.ellipse(c.w // 2 + 12, gy, 8, 1.6, lambda x, y, dx, dy: c.put(x, y, MOSS[1], solid=False))


def _p_moss_stone(c):
    gy = c.h - 2
    c.ellipse(c.w // 2, gy - 4, c.w // 2 - 1, 5.2, lambda x, y, dx, dy: c.put(x, y, lit(STONE, dx, dy, 7)))
    c.ellipse(c.w // 2 - 1, gy - 7, 5, 1.8, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 4)), top_only=True)


def _p_cap_seat(c):
    """A flat-topped fungus a small creature could sit on."""
    gy = c.h - 2
    for y in range(gy - 8, gy + 1):
        for x in range(c.w // 2 - 3, c.w // 2 + 4):
            c.put(x, y, lit(STEMS, x - c.w // 2, y - (gy - 4), 5))
    c.ellipse(c.w // 2, gy - 9, 10, 3.6, lambda x, y, dx, dy: c.put(x, y, lit(CAPS, dx, dy * 1.8, 8)))
    for x, y in [(c.w // 2 - 4, gy - 10), (c.w // 2 + 3, gy - 9), (c.w // 2 - 1, gy - 11)]:
        c.put(x, y, CAPS[2])


ASH = ((0.16, 0.14, 0.18), (0.30, 0.27, 0.30), (0.46, 0.42, 0.44))
CHAR = ((0.10, 0.08, 0.10), (0.20, 0.15, 0.16), (0.36, 0.26, 0.24))
EMBER = (1.0, 0.56, 0.30)


def _p_fire_pit(c):
    """THE HOLLOW FIRE's pit (docs/dozewood-replay-design.md, third pass): a ring of mossy stones round a bed of
    ash, two charred logs crossed in it, a few embers. The flames themselves are drawn live (FireView), so the
    pit reads as a banked fire on its own."""
    cx, cy = c.w / 2, c.h - 8
    # the ash bed, darkest in the middle
    c.ellipse(cx, cy, 13, 5.2, lambda x, y, dx, dy: c.put(x, y, mix(ASH[1], ASH[0], 0.6 - 0.6 * ((dx / 13) ** 2 + (dy / 5.2) ** 2)), solid=False))
    # two charred logs, crossed
    for a, b in [((cx - 9, cy + 2), (cx + 7, cy - 2)), ((cx - 7, cy - 2), (cx + 9, cy + 2))]:
        logm = set()
        _thick(c, [a, b], 2.6, logm)
        _bevel(c, logm, CHAR)
    # embers glowing in the cracks
    for x, y in [(cx - 2, cy), (cx + 3, cy + 1), (cx - 5, cy + 1), (cx + 1, cy - 1), (cx + 6, cy)]:
        c.glow(int(x), int(y), EMBER)
    # the ring of stones: back ones first, so the front ones overlap them
    stones = []
    for k in range(13):
        a = k / 13 * math.tau + 0.2
        stones.append((cx + math.cos(a) * 17.0, cy + math.sin(a) * 6.6, 1.9 + 0.5 * ((k * 7) % 3) / 2))
    for x, y, r in sorted(stones, key=lambda s: s[1]):
        c.ellipse(x, y, r + 0.6, r * 0.8, lambda xx, yy, dx, dy: c.put(xx, yy, lit(STONE, dx, dy * 1.2, r + 0.6)))
        if y < cy:
            c.put(x - 0.5, y - r * 0.6, MOSS[2])


def _p_nook_pit(c):
    """A COTTAGE'S FIRE PIT (Your Nook, second pass): a small ring of mossy stones in front of the door round a bed of
    cold grey ash, with a couple of half-burnt sticks crossed in it. It is the same sprite lit or cold: while someone has
    made the cottage theirs the flames, the glow and the sparks are drawn live over it (NookFireView)."""
    cx, cy = c.w / 2, c.h - 8
    c.ellipse(cx, cy, 7.5, 3.0, lambda x, y, dx, dy: c.put(x, y, mix(ASH[2], ASH[1], 0.4 + 0.5 * ((dx / 7.5) ** 2 + (dy / 3.0) ** 2)), solid=False))
    c.ellipse(cx, cy, 3.5, 1.4, lambda x, y, dx, dy: c.put(x, y, ASH[1], solid=False))
    for a, b in [((cx - 5, cy + 1), (cx + 4, cy - 1)), ((cx - 4, cy - 1), (cx + 5, cy + 1))]:
        m = set()
        _thick(c, [a, b], 1.8, m)
        _bevel(c, m, CHAR)
    stones = []
    for k in range(10):
        a = k / 10 * math.tau + 0.3
        stones.append((cx + math.cos(a) * 10.0, cy + math.sin(a) * 4.2, 1.5 + 0.5 * ((k * 5) % 3) / 2))
    for x, y, r in sorted(stones, key=lambda s: s[1]):
        c.ellipse(x, y, r + 0.5, r * 0.8, lambda xx, yy, dx, dy: c.put(xx, yy, lit(STONE, dx, dy * 1.2, r + 0.5)))
        if y < cy:
            c.put(x - 0.5, y - r * 0.6, MOSS[2])


def _p_fire_log(c):
    """A log to sit on round the Hollow Fire, room for two: a low barked log, its cut ends showing rings,
    a pad of moss worn smooth where people sit."""
    gy = c.h - 2
    body = set()
    _thick(c, [(4, gy - 3), (c.w - 5, gy - 3)], 6.0, body)
    _bevel(c, body, WOOD)
    for ex in (4, c.w - 5):
        c.ellipse(ex, gy - 3, 2.6, 3.2, lambda x, y, dx, dy: c.put(x, y, WOOD[2] if (dx * dx + dy * dy) > 1.4 else WOOD[1]))
        c.put(ex, gy - 3, WOOD[0])
    # bark grooves along its length
    for x in range(8, c.w - 8, 5):
        c.put(x, gy - 2, WOOD[0])
        c.put(x + 2, gy - 4, WOOD[0])
    # two worn mossy pads, one per sitter
    for mx in (c.w // 2 - 11, c.w // 2 + 11):
        c.ellipse(mx, gy - 6, 4.2, 1.4, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 4)), top_only=True)


# ------------------------------------------------------------------ the Night Garden (issue #184)
# A small shared bed beside the Hollow Fire: dark turned soil in a border of moss lumps, a dimple of soil at each
# planting spot. What grows in it is an atlas of small sprites (garden_atlas): one row per flower kind, one column
# per stage (sprout, leafy, bud, open, wilted), each with the planter's little mossy name-tag on a stake beside it.
GARDEN_W, GARDEN_H = 92, 36
# The planting spots, relative to the bed's centre (the world generator lays them out from this too).
GARDEN_SPOTS = [(-32, -7), (-16, -7), (0, -7), (16, -7), (32, -7), (-24, 6), (-8, 6), (8, 6), (24, 6)]
SOIL = ((0.13, 0.10, 0.14), (0.23, 0.18, 0.22), (0.38, 0.30, 0.32))

# The night-flowers (dark, base, light, glow): each opens pale, with a soft light at its heart.
GARDEN_KINDS = {
    "moonbell":   ((0.52, 0.60, 0.80), (0.80, 0.88, 1.00), (0.96, 0.98, 1.00), (0.92, 0.96, 1.00)),
    "starcup":    ((0.46, 0.34, 0.66), (0.72, 0.58, 0.94), (0.90, 0.82, 1.00), (0.98, 0.90, 1.00)),
    "lampflower": ((0.66, 0.42, 0.22), (0.98, 0.74, 0.40), (1.00, 0.92, 0.66), (1.00, 0.96, 0.74)),
    "hushrose":   ((0.60, 0.32, 0.44), (0.92, 0.62, 0.72), (1.00, 0.84, 0.88), (1.00, 0.92, 0.94)),
    "sleepwort":  ((0.34, 0.58, 0.50), (0.66, 0.92, 0.78), (0.88, 1.00, 0.92), (0.92, 1.00, 0.96)),
}
GARDEN_STAGES = ["sprout", "leafy", "bud", "open", "wilted"]
GARDEN_FW, GARDEN_FH = 16, 24        # one frame of the atlas
GARDEN_FOOT = 21                     # the plant's foot row in a frame (the sprite's offset puts it on the spot)
LEAF = ((0.16, 0.30, 0.22), (0.30, 0.52, 0.34), (0.52, 0.74, 0.46))
DRY = ((0.26, 0.22, 0.20), (0.44, 0.38, 0.30), (0.60, 0.54, 0.42))


def _p_garden_bed(c):
    """THE NIGHT GARDEN's bed: a rounded patch of dark turned soil in a border of moss lumps, a little dimple of
    soil at each planting spot (so the spots read as places to plant), and two pale pebbles."""
    cx, cy = c.w / 2 - 0.5, c.h / 2 - 0.5
    rx, ry = c.w / 2 - 3, c.h / 2 - 3
    rng = random.Random("dz-garden-bed")

    def sq(x, y, ax, ay):
        return (abs(x - cx) / ax) ** 4 + (abs(y - cy) / ay) ** 4

    for y in range(c.h):
        for x in range(c.w):
            if sq(x, y, rx - 3, ry - 3) <= 1.0:
                t = (y - cy) / ry
                col = SOIL[1] if rng.random() > 0.16 else (SOIL[2] if rng.random() > 0.5 else SOIL[0])
                c.put(x, y, mix(col, SOIL[0], max(0.0, -t) * 0.5), solid=False)
    # the moss border: a ring of soft lumps, lit from the upper left
    n = 30
    for k in range(n):
        a = k / n * math.tau
        x = cx + math.cos(a) * (rx - 1.2)
        y = cy + math.sin(a) * (ry - 1.0)
        # follow the squircle rather than the ellipse, so the corners fill out
        ca, sa = math.cos(a), math.sin(a)
        r = (abs(ca) ** 4 + abs(sa) ** 4) ** -0.25
        x = cx + ca * r * (rx - 1.4)
        y = cy + sa * r * (ry - 1.2)
        lr = 2.6 + 0.6 * rng.random()
        c.ellipse(x, y, lr, lr * 0.8, lambda xx, yy, dx, dy: c.put(xx, yy, lit(MOSS, dx, dy * 1.2, lr)))
    # a dimple of loose soil at each spot
    for sx, sy in GARDEN_SPOTS:
        px_, py_ = cx + sx, cy + sy + 2
        # a little ring of turned earth (lit on its far lip and its near edge), dark in the middle
        c.ellipse(px_, py_, 4.2, 2.0, lambda x, y, dx, dy: c.put(x, y, SOIL[2], solid=False))
        c.ellipse(px_, py_ - 0.3, 2.6, 1.1, lambda x, y, dx, dy: c.put(x, y, SOIL[0], solid=False))
    for x, y in [(cx - 42, cy + 9), (cx + 41, cy - 9)]:
        c.ellipse(x, y, 1.6, 1.2, lambda xx, yy, dx, dy: c.put(xx, yy, lit(STONE, dx, dy, 1.6)))


def _garden_tag(c):
    """The planter's little mossy name-tag: a pale wooden label on a short twig, moss on its top. Small and quiet,
    so the plant is what you see."""
    x0, gy = 2, GARDEN_FOOT
    for y in range(gy - 2, gy + 1):
        c.put(x0 + 1, y, WOOD[2], solid=False)
    for y in range(gy - 5, gy - 2):
        for x in range(x0, x0 + 3):
            c.put(x, y, PAPER[0] if y == gy - 3 else PAPER[1])
    c.put(x0, gy - 5, MOSS[2])
    c.put(x0 + 1, gy - 5, MOSS[1])
    # the "name": a faint scratch
    c.put(x0 + 1, gy - 4, WOOD[2])


def _leaf(c, x, y, side, ramp, length=3):
    for k in range(length):
        c.put(x + side * (k + 1), y - (1 if k == length - 1 else 0), ramp[1] if k < length - 1 else ramp[2])
    c.put(x + side, y + 1, ramp[0])


def _stem(c, x, top, ramp, bend=0.0):
    for y in range(top, GARDEN_FOOT + 1):
        t = (GARDEN_FOOT - y) / max(1, GARDEN_FOOT - top)
        c.put(round(x + bend * t * t), y, ramp[1])


def _flower_head(c, kind, cx, cy):
    d, b, l, g = GARDEN_KINDS[kind]
    if kind == "moonbell":
        # two drooping bells on a curved stalk tip
        for bx, by in [(cx - 2, cy + 1), (cx + 3, cy)]:
            c.ellipse(bx, by, 2.2, 2.6, lambda x, y, dx, dy: c.put(x, y, lit((d, b, l), dx, dy, 2.6)))
            c.put(bx - 1, by + 3, l)
            c.put(bx + 1, by + 3, l)
            c.glow(bx, by + 2, g)
        c.put(cx, cy - 2, LEAF[1])
    elif kind == "starcup":
        for a in range(5):
            ang = a / 5 * math.tau - math.pi / 2
            for r in (1, 2, 3):
                c.put(round(cx + math.cos(ang) * r), round(cy + math.sin(ang) * r * 0.8), l if r == 3 else b)
        c.put(cx, cy, d)
        c.glow(cx, cy - 1, g)
    elif kind == "lampflower":
        # a round paper-pale lantern of petals, glowing from inside
        c.ellipse(cx, cy, 3.0, 3.4, lambda x, y, dx, dy: c.put(x, y, lit((d, b, l), dx, dy, 3.4)))
        c.ellipse(cx, cy + 0.5, 1.4, 1.8, lambda x, y, dx, dy: c.glow(x, y, g))
        c.put(cx, cy - 4, LEAF[2])
    elif kind == "hushrose":
        c.disc(cx, cy, 3.2, lambda x, y, dx, dy: c.put(x, y, lit((d, b, l), dx, dy, 3.2)))
        # the curl of petals
        for x, y in [(cx - 1, cy - 1), (cx, cy - 1), (cx + 1, cy), (cx, cy + 1)]:
            c.put(x, y, d)
        c.glow(cx, cy, g)
    else:  # sleepwort: a loose spray of tiny pale florets
        for x, y in [(cx - 3, cy), (cx - 1, cy - 2), (cx + 1, cy - 1), (cx + 3, cy - 2), (cx, cy + 1), (cx + 2, cy + 1), (cx - 2, cy - 3)]:
            c.put(x, y, b)
            c.glow(x, y - 1, l)
        c.glow(cx, cy - 1, g)


def garden_frame(kind, stage, tag=True):
    """One frame of the Night Garden's atlas: a planting of `kind` at `stage`, with its name-tag (unless `tag` False)."""
    c = Canvas(GARDEN_FW, GARDEN_FH)
    x = 9
    d, b, l, g = GARDEN_KINDS[kind]
    if stage == "sprout":
        c.put(x, GARDEN_FOOT, LEAF[1])
        c.put(x, GARDEN_FOOT - 1, LEAF[1])
        c.put(x - 1, GARDEN_FOOT - 2, LEAF[2])
        c.put(x - 2, GARDEN_FOOT - 2, LEAF[1])
        c.put(x + 1, GARDEN_FOOT - 2, LEAF[2])
        c.put(x + 2, GARDEN_FOOT - 3, LEAF[2])
    elif stage == "leafy":
        _stem(c, x, GARDEN_FOOT - 8, LEAF)
        _leaf(c, x, GARDEN_FOOT - 3, -1, LEAF)
        _leaf(c, x, GARDEN_FOOT - 5, 1, LEAF)
        _leaf(c, x, GARDEN_FOOT - 8, -1, LEAF, 2)
        c.put(x, GARDEN_FOOT - 9, LEAF[2])
    elif stage == "bud":
        _stem(c, x, GARDEN_FOOT - 12, LEAF)
        _leaf(c, x, GARDEN_FOOT - 3, -1, LEAF)
        _leaf(c, x, GARDEN_FOOT - 6, 1, LEAF)
        _leaf(c, x, GARDEN_FOOT - 9, -1, LEAF, 2)
        # a closed bud showing a hint of the flower's colour
        c.ellipse(x, GARDEN_FOOT - 14, 1.5, 2.4, lambda xx, yy, dx, dy: c.put(xx, yy, LEAF[1] if dy > 0.5 else (d if dx > 0 else b)))
        c.put(x, GARDEN_FOOT - 16, l)
    elif stage == "open":
        _stem(c, x, GARDEN_FOOT - 13, LEAF, bend=-1.0 if kind == "moonbell" else 0.0)
        _leaf(c, x, GARDEN_FOOT - 3, -1, LEAF)
        _leaf(c, x, GARDEN_FOOT - 6, 1, LEAF)
        _leaf(c, x, GARDEN_FOOT - 9, -1, LEAF, 2)
        _flower_head(c, kind, x - (1 if kind == "moonbell" else 0), GARDEN_FOOT - 16)
    else:  # wilted: the stalk bowed over, the head faded and hanging, the leaves dry
        for k in range(10):
            yy = GARDEN_FOOT - k
            xx = x + (k * k) // 18
            c.put(xx, yy, DRY[1])
        for k in range(3):
            c.put(x + 4, GARDEN_FOOT - 9 + k, DRY[1])
        faded = (mix(d, DRY[0], 0.6), mix(b, DRY[1], 0.6), mix(l, DRY[2], 0.6))
        c.ellipse(x + 4, GARDEN_FOOT - 5, 1.8, 2.2, lambda xx, yy, dx, dy: c.put(xx, yy, lit(faded, dx, dy, 2.2)))
        _leaf(c, x, GARDEN_FOOT - 2, -1, DRY)
        _leaf(c, x + 1, GARDEN_FOOT - 5, 1, DRY, 2)
    if tag:
        _garden_tag(c)
    c.outline()
    return c.img


def garden_atlas():
    """The Night Garden's plantings: rows are GARDEN_KINDS (in order), columns GARDEN_STAGES."""
    kinds = list(GARDEN_KINDS)
    img = Image.new("RGBA", (GARDEN_FW * len(GARDEN_STAGES), GARDEN_FH * len(kinds)), (0, 0, 0, 0))
    for r, kind in enumerate(kinds):
        for col, stage in enumerate(GARDEN_STAGES):
            img.alpha_composite(garden_frame(kind, stage), (col * GARDEN_FW, r * GARDEN_FH))
    return img


# ------------------------------------------------------------------ the moon-flowers (Deep Night, issue #189)
# Twelve night-flowers that only show at DEEP NIGHT (lie a while in a hammock): four are open on any UTC day, each
# kind at its own spot in the wood. One frame per kind (moon_atlas), and the Dream-book's own little atlas
# (dream_book_atlas): the pressed pictures and their faint outlines, plus the Night Garden's open blooms.
MOON_FW, MOON_FH = 18, 26
MOON_FOOT = 23
# key -> (dark, base, light, glow), in the order the world generator lists them (tools/gen_dozewood_world.py)
MOON_KINDS = {
    "moonpenny":    ((0.56, 0.60, 0.72), (0.84, 0.88, 0.96), (0.98, 0.99, 1.00), (0.94, 0.97, 1.00)),
    "owl_lantern":  ((0.62, 0.50, 0.30), (0.94, 0.84, 0.56), (1.00, 0.96, 0.80), (1.00, 0.94, 0.70)),
    "hushbell":     ((0.30, 0.40, 0.70), (0.54, 0.68, 0.96), (0.82, 0.90, 1.00), (0.80, 0.90, 1.00)),
    "silver_yawn":  ((0.50, 0.46, 0.66), (0.78, 0.74, 0.92), (0.96, 0.94, 1.00), (0.92, 0.90, 1.00)),
    "starmoss":     ((0.20, 0.44, 0.40), (0.52, 0.86, 0.74), (0.86, 1.00, 0.92), (0.86, 1.00, 0.92)),
    "dreamthistle": ((0.40, 0.26, 0.58), (0.66, 0.50, 0.90), (0.88, 0.78, 1.00), (0.90, 0.80, 1.00)),
    "lullaby_lily": ((0.52, 0.62, 0.74), (0.86, 0.92, 0.98), (1.00, 1.00, 1.00), (0.90, 0.96, 1.00)),
    "night_candle": ((0.60, 0.54, 0.34), (0.94, 0.90, 0.66), (1.00, 0.99, 0.88), (1.00, 0.98, 0.80)),
    "mothwing":     ((0.56, 0.40, 0.48), (0.86, 0.68, 0.76), (0.98, 0.88, 0.92), (1.00, 0.90, 0.94)),
    "sleepy_eye":   ((0.62, 0.58, 0.36), (0.96, 0.92, 0.62), (1.00, 1.00, 0.86), (1.00, 0.98, 0.78)),
    "drift_poppy":  ((0.62, 0.32, 0.36), (0.96, 0.62, 0.60), (1.00, 0.84, 0.80), (1.00, 0.86, 0.82)),
    "pillowcap":    ((0.58, 0.54, 0.72), (0.88, 0.86, 0.98), (1.00, 1.00, 1.00), (0.96, 0.94, 1.00)),
}
NIGHT_LEAF = ((0.12, 0.24, 0.22), (0.24, 0.42, 0.34), (0.42, 0.62, 0.48))


def _m_stem(c, x, top, bend=0.0):
    for y in range(top, MOON_FOOT + 1):
        t = (MOON_FOOT - y) / max(1, MOON_FOOT - top)
        c.put(round(x + bend * t * t), y, NIGHT_LEAF[1])


def _m_leaves(c, x, pairs):
    for y, side, n in pairs:
        for k in range(n):
            c.put(x + side * (k + 1), y - (1 if k == n - 1 else 0), NIGHT_LEAF[1] if k < n - 1 else NIGHT_LEAF[2])
        c.put(x + side, y + 1, NIGHT_LEAF[0])


def moon_frame(kind):
    """One moon-flower, open, on a dark stalk with a leaf or two, its heart glowing."""
    c = Canvas(MOON_FW, MOON_FH)
    d, b, l, g = MOON_KINDS[kind]
    ramp = (d, b, l)
    x, f = 9, MOON_FOOT

    def blob(cx, cy, rx, ry):
        c.ellipse(cx, cy, rx, ry, lambda xx, yy, dx, dy: c.put(xx, yy, lit(ramp, dx, dy, max(rx, ry))))

    if kind == "moonpenny":       # a round flat face of pale petals, like a coin held up to the moon
        _m_stem(c, x, f - 12)
        _m_leaves(c, x, [(f - 3, -1, 3), (f - 6, 1, 3)])
        blob(x, f - 16, 4.4, 4.0)
        c.ellipse(x, f - 16, 2.2, 2.0, lambda xx, yy, dx, dy: c.put(xx, yy, l))
        c.glow(x, f - 16, g)
        c.glow(x - 1, f - 17, g)
    elif kind == "owl_lantern":   # a round lantern hanging from a crook, glowing from inside
        _m_stem(c, x - 3, f - 18)
        for k in range(5):
            c.put(x - 3 + k, f - 19 - (1 if 0 < k < 4 else 0), NIGHT_LEAF[1])
        c.put(x + 2, f - 18, NIGHT_LEAF[1])
        _m_leaves(c, x - 3, [(f - 4, -1, 3), (f - 8, 1, 2)])
        blob(x + 2, f - 13, 3.0, 3.6)
        c.ellipse(x + 2, f - 13, 1.4, 2.0, lambda xx, yy, dx, dy: c.glow(xx, yy, g))
        c.put(x + 2, f - 9, d)
    elif kind == "hushbell":      # three blue bells hanging from an arching stalk
        _m_stem(c, x - 3, f - 16)
        for k in range(9):
            c.put(x - 3 + k, f - 17 - (1 if 1 < k < 7 else 0), NIGHT_LEAF[1])
        _m_leaves(c, x - 3, [(f - 4, -1, 3), (f - 8, -1, 2)])
        for bx, by in [(x - 1, f - 15), (x + 2, f - 15), (x + 5, f - 15)]:
            c.put(bx, by - 1, NIGHT_LEAF[2])
            c.put(bx, by, b)
            for yy, w in ((by + 1, 1), (by + 2, 1), (by + 3, 2)):
                for dx_ in range(-w, w + 1):
                    c.put(bx + dx_, yy, l if dx_ < 0 else (d if dx_ == w else b))
            c.glow(bx, by + 4, g)
    elif kind == "silver_yawn":   # a trumpet opening upward, as if yawning at the sky
        _m_stem(c, x, f - 11)
        _m_leaves(c, x, [(f - 3, 1, 3), (f - 7, -1, 3)])
        c.poly([(x - 1, f - 11), (x + 1, f - 11), (x + 4, f - 19), (x - 4, f - 19)],
               lambda xx, yy, dx, dy: c.put(xx, yy, lit(ramp, dx, dy, 4)))
        c.ellipse(x, f - 19, 4.5, 1.6, lambda xx, yy, dx, dy: c.put(xx, yy, l if dy < 0 else d))
        c.ellipse(x, f - 19, 2.4, 0.8, lambda xx, yy, dx, dy: c.glow(xx, yy, g))
    elif kind == "starmoss":      # a low cushion of dark moss starred with tiny lights
        c.ellipse(x, f - 3, 6.5, 3.4, lambda xx, yy, dx, dy: c.put(xx, yy, lit(MOSS_DEEP, dx, dy, 6)))
        for sx, sy in [(x - 4, f - 4), (x - 1, f - 6), (x + 3, f - 4), (x + 1, f - 2), (x - 3, f - 1), (x + 5, f - 6)]:
            c.put(sx - 1, sy, b, solid=False)
            c.put(sx + 1, sy, b, solid=False)
            c.put(sx, sy - 1, b, solid=False)
            c.put(sx, sy + 1, b, solid=False)
            c.glow(sx, sy, g)
        for sx, sy in [(x - 2, f - 10), (x + 3, f - 12), (x, f - 14)]:   # a few drifted up off it
            c.glow(sx, sy, l)
    elif kind == "dreamthistle":  # a soft spiky puff, like a thistle that has been asleep
        _m_stem(c, x, f - 11)
        _m_leaves(c, x, [(f - 3, -1, 3), (f - 5, 1, 3), (f - 8, -1, 2)])
        c.ellipse(x, f - 11, 2.4, 1.6, lambda xx, yy, dx, dy: c.put(xx, yy, lit(NIGHT_LEAF, dx, dy, 2)))
        for a in range(9):
            ang = math.pi + a / 8 * math.pi
            for r in (2, 3, 4, 5):
                c.put(round(x + math.cos(ang) * r), round(f - 13 + math.sin(ang) * r), l if r == 5 else b)
        c.glow(x, f - 15, g)
    elif kind == "lullaby_lily":  # three pale petals curled back, a lit heart
        _m_stem(c, x, f - 12, bend=1.0)
        _m_leaves(c, x, [(f - 3, -1, 4), (f - 7, 1, 3)])
        for ang in (-150, -90, -30):
            a = math.radians(ang)
            c.line((x, f - 14), (x + math.cos(a) * 5, f - 14 + math.sin(a) * 4.5),
                   lambda xx, yy, dx, dy: c.put(xx, yy, b), width=2.4)
            c.put(round(x + math.cos(a) * 5.5), round(f - 14 + math.sin(a) * 5), l)
        c.glow(x, f - 15, g)
        c.glow(x, f - 14, g)
    elif kind == "night_candle":  # a tall spike of tiny pale florets, lit from the tip down
        _m_stem(c, x, f - 21)
        _m_leaves(c, x, [(f - 3, -1, 3), (f - 3, 1, 3), (f - 7, -1, 2)])
        for k in range(9):
            yy = f - 10 - k
            w = 2 if k < 6 else 1
            for dx_ in range(-w, w + 1):
                c.put(x + dx_, yy, l if (k + dx_) % 3 == 0 else b)
        c.glow(x, f - 20, g)
        c.glow(x, f - 19, g)
    elif kind == "mothwing":      # two broad dusty petals, like a moth come to rest
        _m_stem(c, x, f - 11)
        _m_leaves(c, x, [(f - 3, 1, 3), (f - 6, -1, 3)])
        blob(x - 3, f - 14, 3.2, 2.6)
        blob(x + 3, f - 14, 3.2, 2.6)
        c.put(x - 4, f - 14, d)
        c.put(x + 4, f - 14, d)
        c.glow(x, f - 14, g)
        c.glow(x, f - 13, g)
    elif kind == "sleepy_eye":    # a daisy half shut, its dark eye heavy-lidded
        _m_stem(c, x, f - 12)
        _m_leaves(c, x, [(f - 3, -1, 3), (f - 6, 1, 3)])
        for a in range(10):
            ang = a / 10 * math.tau
            for r in (2, 3, 4):
                yy = f - 15 + math.sin(ang) * r * 0.55
                c.put(round(x + math.cos(ang) * r), round(yy), l if r == 4 else b)
        c.ellipse(x, f - 15, 1.6, 1.0, lambda xx, yy, dx, dy: c.put(xx, yy, (0.34, 0.26, 0.30)))
        c.glow(x, f - 16, g)
    elif kind == "drift_poppy":   # a soft cupped poppy, petals like paper
        _m_stem(c, x, f - 12, bend=-1.0)
        _m_leaves(c, x, [(f - 3, 1, 3), (f - 7, -1, 3)])
        blob(x - 1, f - 15, 4.4, 3.4)
        c.ellipse(x - 1, f - 16, 2.4, 1.2, lambda xx, yy, dx, dy: c.put(xx, yy, d))
        c.glow(x - 1, f - 16, g)
        c.put(x - 4, f - 18, l)
        c.put(x + 2, f - 18, l)
    else:  # pillowcap: a round puffy bloom like a little cloud
        _m_stem(c, x, f - 11)
        _m_leaves(c, x, [(f - 3, -1, 3), (f - 6, 1, 2)])
        for bx, by, r in [(x - 2, f - 14, 2.8), (x + 2, f - 14, 2.8), (x, f - 16, 3.0)]:
            blob(bx, by, r, r * 0.9)
        c.glow(x - 1, f - 16, g)
        c.glow(x, f - 16, g)
    c.outline()
    return c.img


def moon_atlas():
    """The moon-flowers in the wood: one row, one frame per kind (MOON_KINDS, in order)."""
    kinds = list(MOON_KINDS)
    img = Image.new("RGBA", (MOON_FW * len(kinds), MOON_FH), (0, 0, 0, 0))
    for i, kind in enumerate(kinds):
        img.alpha_composite(moon_frame(kind), (i * MOON_FW, 0))
    return img


def _faint_outline(img, rgb=(0.82, 0.84, 0.96), alpha=0.55):
    """Only the edge of a picture's silhouette, pale and faint: a flower not pressed yet."""
    w, h = img.size
    src = img.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dst = out.load()
    col = tuple(round(v * 255) for v in rgb) + (round(255 * alpha),)
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if not (0 <= nx < w and 0 <= ny < h) or src[nx, ny][3] == 0:
                    dst[x, y] = col
                    break
    return out


def dream_book_atlas():
    """The DREAM-BOOK's pictures (the journal's page; its own file so it ships with the game, not Dozewood's pack).
    Cells MOON_FW x MOON_FH. Row 0: the moon-flowers pressed; row 1: their faint outlines; row 2: the Night Garden's
    open flowers (no tag); row 3: their outlines."""
    kinds = list(MOON_KINDS)
    gk = list(GARDEN_KINDS)
    img = Image.new("RGBA", (MOON_FW * max(len(kinds), len(gk)), MOON_FH * 4), (0, 0, 0, 0))
    for i, kind in enumerate(kinds):
        f = moon_frame(kind)
        img.alpha_composite(f, (i * MOON_FW, 0))
        img.alpha_composite(_faint_outline(f), (i * MOON_FW, MOON_FH))
    for i, kind in enumerate(gk):
        f = garden_frame(kind, "open", tag=False)
        ox, oy = i * MOON_FW + (MOON_FW - GARDEN_FW) // 2, (MOON_FOOT - GARDEN_FOOT)
        img.alpha_composite(f, (ox, 2 * MOON_FH + oy))
        img.alpha_composite(_faint_outline(f), (ox, 3 * MOON_FH + oy))
    return img


MOONSTONE = ((0.40, 0.44, 0.58), (0.64, 0.68, 0.82), (0.86, 0.88, 0.96))


def _p_moon_hollow(c):
    """SHARED DREAMS (issue #188): the Moon-Hollow, a hidden glade in a corner of the wood. On an ordinary night it is
    only a wide, shallow dip in the moss, a little darker than the moss round it, with seven small pale stones set in
    its rim, half sunk. Flat on the ground (nothing solid). After a shared dream it lights up (MoonHollowView draws
    the light over it)."""
    cx, cy = c.w / 2, c.h / 2 + 1
    c.ellipse(cx, cy, 26, 9.5, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx * 0.5, dy * 1.4, 10), solid=False))
    c.ellipse(cx, cy + 0.5, 21, 7.0, lambda x, y, dx, dy: c.put(x, y, mix(MOSS_DEEP[1], MOSS_DEEP[0], 0.4 + 0.6 * max(0.0, dy / 7.0)), solid=False))
    c.ellipse(cx + 1, cy + 1, 14, 4.2, lambda x, y, dx, dy: c.put(x, y, mix(MOSS_DEEP[1], (0.16, 0.22, 0.30), 0.5), solid=False))
    for k in range(7):
        a = k / 7 * math.tau + 0.45
        sx, sy = cx + math.cos(a) * 23.0, cy + math.sin(a) * 8.2
        c.ellipse(sx, sy, 1.8, 1.1, lambda x, y, dx, dy: c.put(x, y, lit(MOONSTONE, dx, dy, 2)))


# ------------------------------------------------------------------ ODD NIGHTS (issue #190)
# THE SLEEPWALKER: a vast, slow, gentle creature that crosses the wood on a Sleepwalker night, fast asleep. A great round
# hill of soft lilac-grey fur with a blanket of moss on its back (ferns, a few small night-flowers glowing in it), a big
# drowsy head held low, long ears drooping, eyes shut in two soft curves, a pale snout, a striped nightcap flopped over
# with a glowing pom-pom, four short stumpy legs and a puff of a tail. Facing right; the game mirrors it. Frames: four
# of a slow, heavy walk (the legs in pairs, the body rolling a little), then one resting (legs folded under, head down on
# its paws). Its own sheet, dz_sleepwalker.png, SLEEPER_FW x SLEEPER_FH a frame.
SLEEPER_FW, SLEEPER_FH = 184, 124
SLEEPER_FOOT = SLEEPER_FH - 4          # the row its feet stand on (the game puts this on its ground point)
FUR5 = ((0.22, 0.20, 0.33), (0.31, 0.29, 0.44), (0.41, 0.39, 0.55), (0.52, 0.50, 0.66), (0.66, 0.64, 0.79))
SNOUT5 = ((0.42, 0.38, 0.50), (0.54, 0.50, 0.62), (0.66, 0.62, 0.72), (0.76, 0.72, 0.80), (0.86, 0.83, 0.88))
CAP_A = ((0.30, 0.34, 0.58), (0.44, 0.50, 0.76), (0.62, 0.68, 0.90))
CAP_B = ((0.62, 0.58, 0.72), (0.80, 0.76, 0.88), (0.94, 0.92, 0.98))
BLUSH = (0.86, 0.60, 0.70)
SHUT = (0.14, 0.11, 0.20)
BAYER2 = ((0.0, 0.5), (0.75, 0.25))


def _soft(ramp5, x, y, dx, dy, rx, ry, bias=0.0):
    """A big soft body's shade: five tones by how much it faces the upper-left light, dithered at the seams."""
    t = (-dx / max(1.0, rx) * 0.55 - dy / max(1.0, ry) * 0.85) * 0.5 + 0.5 + bias   # 0 shade .. 1 lit
    v = t * 4.0 + BAYER2[y % 2][x % 2] - 0.5
    return ramp5[max(0, min(4, int(round(v))))]


def _sleeper_frame(f):
    c = Canvas(SLEEPER_FW, SLEEPER_FH)
    gy = SLEEPER_FOOT
    resting = f >= 4
    ph = f / 4.0 * math.tau
    roll = 0 if resting else round(math.sin(ph * 2) * 1.2)    # the body rises a little as each pair of legs plants
    drop = 14 if resting else 0                                 # resting: folded down onto the moss
    bx, by, brx, bry = 82, 70 + roll + drop, 64, 40
    # the legs (behind the body's lower edge): two pairs, the far ones darker; the pairs swing in turn
    if not resting:
        for i, (lx, far) in enumerate(((42, True), (66, False), (104, True), (128, False))):
            swing = math.sin(ph + (0 if i % 2 == 0 else math.pi) + (0 if i < 2 else math.pi / 2))
            ox = round(swing * 4)
            lift = max(0, round(math.cos(ph + (0 if i % 2 == 0 else math.pi) + (0 if i < 2 else math.pi / 2)) * 3))
            top = by + 14
            for y in range(top, gy - lift + 1):
                k = (y - top) / max(1, gy - top)
                w = 7.5 - 1.0 * k
                for x in range(round(lx + ox * k - w), round(lx + ox * k + w) + 1):
                    col = _soft(FUR5, x, y, x - lx, 0, 8, 8, -0.28 if far else -0.1)
                    c.put(x, y, col)
            # a round soft foot
            c.ellipse(lx + ox, gy - lift - 1, 8.5, 3.2, lambda x, y, dx, dy: c.put(x, y, _soft(FUR5, x, y, dx, dy, 8, 3, -0.2 if far else 0.0)))
    # the puff of a tail
    c.ellipse(bx - brx + 4, by - 4, 11, 10, lambda x, y, dx, dy: c.put(x, y, _soft(FUR5, x, y, dx, dy, 11, 10, 0.1)))
    # the great round body
    c.ellipse(bx, by, brx, bry, lambda x, y, dx, dy: c.put(x, y, _soft(FUR5, x, y, dx, dy, brx, bry)))
    # a soft fringe of fur along its belly
    for x in range(bx - brx + 8, bx + brx - 8, 3):
        yy = by + int(bry * math.sqrt(max(0.0, 1 - ((x - bx) / brx) ** 2)))
        c.put(x, yy + 1, FUR5[1])
        c.put(x + 1, yy, FUR5[1])
    # the blanket of moss on its back, with ferns and a few small night-flowers glowing in it
    mcx, mcy = bx - 6, by - bry + 14
    c.ellipse(mcx, mcy, 46, 14, lambda x, y, dx, dy: c.put(x, y, _soft(tuple(MOSS[min(2, i // 2)] for i in range(5)), x, y, dx, dy, 46, 14)) if dy < 6 + 3 * math.cos(x * 0.7) else None)
    rng = random.Random(1907)
    for _ in range(9):
        fx = mcx + rng.uniform(-38, 38)
        fy = mcy - 10 + abs(fx - mcx) * 0.18 + rng.uniform(-2, 2)
        for k in range(4):
            c.put(fx + (k % 2) - 0.5 * k * (1 if fx > mcx else -1), fy - k, FERN_RGB[2 if k == 3 else 1])
    for fx, fy, col in ((mcx - 22, mcy - 9, (1.0, 0.92, 0.66)), (mcx + 8, mcy - 12, (0.80, 0.86, 1.0)),
                        (mcx + 30, mcy - 6, (0.92, 0.80, 1.0)), (mcx - 34, mcy - 2, (0.80, 1.0, 0.88))):
        for dx, dy in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)):
            c.glow(fx + dx, fy + dy, col if (dx, dy) == (0, 0) else mix(col, MOSS[2], 0.35))
    # the head, held low and a little forward (resting: down on its paws)
    hx, hy = (150, 76 + roll) if not resting else (150, 92)
    c.ellipse(hx, hy, 25, 21, lambda x, y, dx, dy: c.put(x, y, _soft(FUR5, x, y, dx, dy, 25, 21, 0.06)))
    # the pale snout and its nose
    c.ellipse(hx + 17, hy + 8, 12, 9, lambda x, y, dx, dy: c.put(x, y, _soft(SNOUT5, x, y, dx, dy, 12, 9)))
    c.ellipse(hx + 26, hy + 5, 3.2, 2.4, lambda x, y, dx, dy: c.put(x, y, SHUT if dy > -1 else FUR5[0]))
    # eyes shut: a soft downward curve, with a lash; a blush under it
    for dx, dy in ((-3, 0), (-2, 1), (-1, 1), (0, 1), (1, 1), (2, 0)):
        c.put(hx + 6 + dx, hy - 2 + dy, SHUT)
    c.put(hx + 9, hy - 3, SHUT)
    for dx in range(-2, 3):
        c.put(hx + 6 + dx, hy + 4, mix(BLUSH, FUR5[3], 0.35 if abs(dx) == 2 else 0.0))
    # the ears, long and soft, drooping back from the crown along the head (the near one over it, inked by its edge)
    for ex, ramp_i in ((-2, 0), (-12, 1)):
        pts = [(hx + ex, hy - 15), (hx + ex - 9, hy - 12), (hx + ex - 15, hy - 3), (hx + ex - 16, hy + 7)]
        mask = set()
        _thick(c, pts, 6.0, mask)
        for (x, y) in mask:
            edge = any((x + ddx, y + ddy) not in mask for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            c.put(x, y, FUR5[0] if edge else FUR5[ramp_i + 1])
    # the nightcap: a striped cone on the crown, its tip flopped over forward, a glowing pom-pom hanging from it
    cap = [(hx - 12, hy - 15), (hx + 8, hy - 18), (hx + 1, hy - 36), (hx + 14, hy - 40), (hx + 22, hy - 32)]
    capmask = set()
    for (ax, ay), (bx2, by2), wa, wb in ((cap[0], cap[2], 8.0, 5.0), (cap[1], cap[2], 8.0, 5.0), (cap[2], cap[3], 5.0, 3.6),
                                        (cap[3], cap[4], 3.6, 2.4)):
        steps = int(max(abs(bx2 - ax), abs(by2 - ay))) + 1
        for i in range(steps + 1):
            t = i / steps
            x0, y0 = ax + (bx2 - ax) * t, ay + (by2 - ay) * t
            r = (wa + (wb - wa) * t) * 0.5
            for yy in range(int(y0 - r) - 1, int(y0 + r) + 2):
                for xx in range(int(x0 - r) - 1, int(x0 + r) + 2):
                    if (xx - x0) ** 2 + (yy - y0) ** 2 <= r * r:
                        capmask.add((xx, yy))
    # fill the cone between its two base corners and the bend, so it's a cap and not two straps
    c_pts = [cap[0], cap[1], cap[2]]
    for yy in range(hy - 38, hy - 12):
        for xx in range(hx - 16, hx + 12):
            if _in_tri(xx + 0.5, yy + 0.5, c_pts):
                capmask.add((xx, yy))
    for (x, y) in capmask:
        stripe = ((y - x // 2) // 4) % 2 == 0
        ramp = CAP_A if stripe else CAP_B
        up = (x, y - 1) not in capmask or (x - 1, y) not in capmask
        dn = (x, y + 1) not in capmask or (x + 1, y) not in capmask
        c.put(x, y, ramp[2] if up and not dn else (ramp[0] if dn and not up else ramp[1]))
    for x in range(hx - 14, hx + 10):   # the cap's soft cuff
        yy = round(hy - 15 + (x - hx + 12) * -3 / 20)
        c.put(x, yy, CAP_B[2])
        c.put(x, yy + 1, CAP_B[1])
    px, py = cap[4]
    c.ellipse(px + 1, py + 3, 3.8, 3.6, lambda x, y, dx, dy: c.glow(x, y, mix(PAPER[2], (1.0, 0.95, 0.78), 0.6 - 0.1 * (dx + dy))))
    if resting:
        # front paws folded under the chin
        for ox in (-8, 10):
            c.ellipse(hx + ox, hy + 18, 9, 4.5, lambda x, y, dx, dy: c.put(x, y, _soft(FUR5, x, y, dx, dy, 9, 4.5, 0.05)))
    c.outline()
    return c.img


def _in_tri(x, y, pts):
    (x1, y1), (x2, y2), (x3, y3) = pts
    d1 = (x - x2) * (y1 - y2) - (x1 - x2) * (y - y2)
    d2 = (x - x3) * (y2 - y3) - (x2 - x3) * (y - y3)
    d3 = (x - x1) * (y3 - y1) - (x3 - x1) * (y - y1)
    return not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0))


def sleeper_sheet():
    """The Sleepwalker's sheet: four walking frames, then one resting, side by side."""
    img = Image.new("RGBA", (SLEEPER_FW * 5, SLEEPER_FH), (0, 0, 0, 0))
    for f in range(5):
        img.alpha_composite(_sleeper_frame(f), (f * SLEEPER_FW, 0))
    return img


def _p_sleeper_gift(c):
    """What the Sleepwalker leaves where it rested: a curl of warm moss from its back, a tuft of lilac fur caught in it and
    one small night-flower, still glowing."""
    cx, gy = c.w / 2, c.h - 3
    c.ellipse(cx, gy - 3, 8, 4.2, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 6)))
    c.ellipse(cx - 3, gy - 5, 4, 2.6, lambda x, y, dx, dy: c.put(x, y, _soft(FUR5, x, y, dx, dy, 4, 2.6, 0.2)))
    for k in range(4):
        c.put(cx + 3 + (k % 2), gy - 6 - k, FERN_RGB[1 if k < 3 else 2])
    for dx, dy in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)):
        c.glow(cx + 4 + dx, gy - 11 + dy, (1.0, 0.92, 0.70) if (dx, dy) == (0, 0) else (0.94, 0.80, 1.0))


# ------------------------------------------------------------------ YOUR NOOK: the tree-hollow cottages (issue #186)
# Each nook is a COTTAGE in a great old tree on the edge of the wood: a round doorway and two small round windows in
# its trunk, and one cosy room inside. Everything is drawn round the ROOM'S MIDDLE (the nook's point): in a cottage
# frame (COT_FW x COT_FH) that point is pixel (COT_FX, COT_FY). The trunk is an ellipse round the room (its outer bark
# COT_RX x COT_RY, its inner wall COT_IRX x COT_IRY) standing COT_WALL px tall before the crown takes over.
# THE COTTAGE ATLAS (dz_cottage.png) holds COT_FRAMES side by side, all on that same point:
#   trunk     the outside: bark, roots, the open doorway (dark inside), dark windows, an empty hook by the door
#   canopy_*  the crown over it (three, each a different moss), lifted away in the cutaway
#   lit       over the trunk while someone has made it theirs: warm windows, lamplight in the doorway
#   tag       the owner's little wooden tag on the hook
#   back      the cutaway's back: the inside of the trunk's back half, cut on a slant (tall at the back, low at the sides)
#   strip     the cutaway's front: the front half cut low, the doorway a gap in it
# The floor is a flat prop (dz_cottage_floor: planks, a rug, the doormat). What stands in the room (and the hammock
# outside, slung to the next tree) is the FURNISHING ATLAS (dz_nook.png).
COT_FW, COT_FH = 176, 204
COT_FX, COT_FY = 88, 150
COT_RX, COT_RY = 64, 40
COT_IRX, COT_IRY = 56, 32
COT_WALL = 50
COT_CUT = 36          # how tall the cut back wall stands at its middle (inside)
COT_STRIP = 7         # how tall the cut front wall stands
COT_DOOR = 12         # the doorway's half width
COT_DOOR_H = 27
COT_WINDOWS = [(-37, 4), (37, 4)]
COT_WINDOW_R = 5
COT_HOOK = (21, 11)
COT_FRAMES = ["trunk", "canopy_a", "canopy_b", "canopy_c", "lit", "tag", "back", "strip"]
COT_CANOPIES = {"canopy_a": ("doze_deep", 1), "canopy_b": ("doze_moss", 2), "canopy_c": ("doze_fern", 3)}
BARK = tuple(tuple(v / 255.0 for v in col) for col in trees.BARK["doze"])
GROOVE = (0.13, 0.10, 0.14)
HEART = ((0.40, 0.26, 0.22), (0.58, 0.40, 0.30), (0.76, 0.58, 0.42))     # the heartwood inside
PLANK = ((0.27, 0.18, 0.17), (0.40, 0.28, 0.24), (0.54, 0.40, 0.32))
DOORWOOD = ((0.26, 0.16, 0.22), (0.40, 0.26, 0.32), (0.56, 0.40, 0.44))
STRAW = ((0.46, 0.36, 0.24), (0.64, 0.52, 0.34), (0.80, 0.70, 0.48))
HOLLOW = (0.07, 0.05, 0.10)
WARM = (1.0, 0.80, 0.50)
DUSK_SKY = (0.50, 0.44, 0.68)


def _arc(x, rx, ry):
    """How far south of the middle an ellipse's front edge is at column x (0 past its side)."""
    return ry * math.sqrt(max(0.0, 1.0 - (x / rx) ** 2))


def _cut_h(yn):
    """How tall the cut-away wall stands at a point of the ring: COT_STRIP at the sides and front, rising to COT_CUT at
    the back (yn: -1 at the back .. 0 at the sides .. 1 at the front)."""
    return COT_STRIP + (COT_CUT - COT_STRIP) * (max(0.0, min(1.0, -yn)) ** 0.8)


def _cot_roots(c):
    """Roots spreading from the trunk's foot into the moss: short, thick and tapering, hugging the ground, mossy on top."""
    fx, fy = COT_FX, COT_FY
    roots = set()
    for (x0, dx, dy, w) in [(-60, -13, 5, 7.0), (-44, -8, 9, 6.0), (-22, -4, 10, 5.0), (26, 5, 10, 5.0), (47, 8, 8, 6.0),
                            (61, 13, 4, 7.0)]:
        y0 = _arc(x0, COT_RX, COT_RY) - 4
        n = 6
        for k in range(n):
            t0, t1 = k / n, (k + 1) / n
            a = (fx + x0 + dx * t0, fy + y0 + dy * t0 * t0 + t0 * 2)
            b = (fx + x0 + dx * t1, fy + y0 + dy * t1 * t1 + t1 * 2)
            _thick(c, [a, b], max(2.0, w * (1.0 - t0 * 0.8)), roots)
    _bevel(c, roots, BARK)
    rng = random.Random("dz-cottage-roots")
    for (x, y) in sorted(roots):
        if (x, y - 1) not in roots and rng.random() < 0.55:
            c.put(x, y, MOSS[2] if rng.random() < 0.5 else MOSS[1])


def _cot_face(c, top_of, seed):
    """The bark face of the trunk's front, from the ground up to top_of(x) (an offset above the ground), lit from the
    left, with wandering grooves."""
    fx, fy = COT_FX, COT_FY
    rng = random.Random(seed)
    for x in range(-COT_RX, COT_RX + 1):
        yb = _arc(x, COT_RX, COT_RY)
        nx = x / COT_RX
        for y in range(int(math.floor(yb - top_of(x))), int(round(yb)) + 1):
            c.put(fx + x, fy + y, BARK[2] if nx < -0.45 else (BARK[0] if nx > 0.52 else BARK[1]))
    for k in range(19):
        gx = -COT_RX + 5 + k * (2 * COT_RX - 10) / 18.0 + rng.uniform(-1.5, 1.5)
        ph = rng.uniform(0, math.tau)
        yb = _arc(gx, COT_RX, COT_RY)
        for y in range(int(yb - top_of(gx)) + 1, int(yb)):
            x = gx + math.sin(y * 0.17 + ph) * 1.3
            c.put(fx + x, fy + y, GROOVE)
            if x / COT_RX < 0.35:
                c.put(fx + x - 1, fy + y, BARK[2] if x / COT_RX < -0.2 else BARK[1])
    # moss creeping up from the ground
    for x in range(-COT_RX + 2, COT_RX - 1):
        yb = _arc(x, COT_RX, COT_RY)
        for y in range(int(yb) - 6, int(yb) + 1):
            if rng.random() < 0.10 + 0.08 * (y - (yb - 6)):
                c.put(fx + x, fy + y, MOSS[1] if rng.random() < 0.6 else MOSS[2])


def _in_door(x, y, grow=0.0):
    """Whether (x, y) (from the room's middle) is in the doorway: an arch on the trunk's front."""
    base = _arc(0, COT_RX, COT_RY)
    r = COT_DOOR + grow
    top_c = base - COT_DOOR_H + COT_DOOR
    if y > base + 0.5:
        return False
    if y >= top_c:
        return abs(x) <= r
    return x * x + (y - top_c) ** 2 <= r * r


COT_TOP_SPLIT = -36     # the trunk's top above this row (from the middle) fades with the crown; below it, it stays


def _cot_top(c, far):
    """The trunk's top, under the crown: dark and mossy, seen only when the crown fades as you walk behind it. Its far
    part (`far`) goes with the crown, so it fades too and never hides you; its near part stays with the trunk and keeps
    the room's floor out of sight."""
    fx, fy = COT_FX, COT_FY
    rng = random.Random("dz-cottage-top-%d" % far)

    def put(x, y, dx, dy):
        if (y < fy + COT_TOP_SPLIT) == far:
            c.put(x, y, MOSS_DEEP[0] if rng.random() < 0.7 else MOSS_DEEP[1])
    c.ellipse(fx, fy - COT_WALL, COT_RX, COT_RY, put)


def _cot_trunk(c):
    """THE OUTSIDE: a great old trunk with its roots, an open round doorway, two little round windows and a peg by the
    door for the owner's tag."""
    fx, fy = COT_FX, COT_FY
    # the near part of the trunk's top (the rest is the crown's: _cot_top)
    _cot_top(c, False)
    _cot_face(c, lambda x: COT_WALL, "dz-cottage-bark")
    _cot_roots(c)
    base = _arc(0, COT_RX, COT_RY)
    top_c = base - COT_DOOR_H + COT_DOOR
    # the doorway: a pale wooden frame round a dark inside
    for y in range(int(top_c - COT_DOOR - 3), int(base) + 1):
        for x in range(-COT_DOOR - 3, COT_DOOR + 4):
            if _in_door(x, y):
                c.put(fx + x, fy + y, mix(HOLLOW, BARK[0], 0.25 * max(0.0, (y - top_c) / COT_DOOR_H)))
            elif _in_door(x, y, 2.2):
                c.put(fx + x, fy + y, lit(HEART, x, y - top_c, COT_DOOR + 2))
    # the door itself, standing open against the trunk on the left: plum planks with an iron ring
    for y in range(int(top_c - 6), int(base)):
        for x in range(-COT_DOOR - 9, -COT_DOOR - 3):
            if y < top_c and (x + COT_DOOR + 6) ** 2 / 9.0 + (y - top_c) ** 2 / 36.0 > 1.0:
                continue
            c.put(fx + x, fy + y, DOORWOOD[2] if x == -COT_DOOR - 9 else (DOORWOOD[0] if x == -COT_DOOR - 4 else DOORWOOD[1]))
    c.put(fx - COT_DOOR - 5, fy + base - 12, (0.62, 0.60, 0.66))
    c.put(fx - COT_DOOR - 5, fy + base - 11, (0.40, 0.38, 0.46))
    # a flat stepping stone at the door
    c.ellipse(fx, fy + base + 3, 11, 3.2, lambda x, y, dx, dy: c.put(x, y, lit(STONE, dx, dy * 2, 9)))
    # the windows: round, a wooden frame and a cross, dark glass, a little sill with moss
    for (wx, wy) in COT_WINDOWS:
        c.ellipse(fx + wx, fy + wy, COT_WINDOW_R + 1.6, COT_WINDOW_R + 1.6,
                  lambda x, y, dx, dy: c.put(x, y, lit(HEART, dx, dy, COT_WINDOW_R + 1)))
        c.ellipse(fx + wx, fy + wy, COT_WINDOW_R, COT_WINDOW_R, lambda x, y, dx, dy: c.put(x, y, (0.13, 0.11, 0.19)))
        for d in range(-COT_WINDOW_R, COT_WINDOW_R + 1):
            c.put(fx + wx + d, fy + wy, HEART[0])
            c.put(fx + wx, fy + wy + d, HEART[0])
        for x in range(wx - 6, wx + 7):
            c.put(fx + x, fy + wy + COT_WINDOW_R + 2, HEART[2] if x < wx else HEART[1])
            c.put(fx + x, fy + wy + COT_WINDOW_R + 3, HEART[0])
        for x in (wx - 4, wx - 3, wx + 2, wx + 3, wx + 4):
            c.put(fx + x, fy + wy + COT_WINDOW_R + 1, MOSS[2] if x % 2 else MOSS[1])
    # the peg for a tag
    hx, hy = COT_HOOK
    c.put(fx + hx, fy + hy, HEART[2])
    c.put(fx + hx + 1, fy + hy, HEART[1])
    c.put(fx + hx + 1, fy + hy + 1, HEART[0])


def _cot_lit(c):
    """Someone's home: the windows glow warm and lamplight fills the doorway (light, so it isn't inked)."""
    fx, fy = COT_FX, COT_FY
    base = _arc(0, COT_RX, COT_RY)
    top_c = base - COT_DOOR_H + COT_DOOR
    for (wx, wy) in COT_WINDOWS:
        def glass(x, y, dx, dy):
            if abs(dx) < 0.5 or abs(dy) < 0.5:
                c.put(x, y, HEART[0])
            else:
                c.glow(x, y, mix(WARM, (1.0, 0.96, 0.84), 0.5 * max(0.0, 1.0 - (dx * dx + dy * dy) / 20.0)))
        c.ellipse(fx + wx, fy + wy, COT_WINDOW_R, COT_WINDOW_R, glass)
    for y in range(int(top_c - COT_DOOR), int(base) + 1):
        for x in range(-COT_DOOR, COT_DOOR + 1):
            if _in_door(x, y):
                t = max(0.0, min(1.0, (y - (top_c - COT_DOOR)) / (COT_DOOR_H + 0.0)))
                c.glow(fx + x, fy + y, mix((0.36, 0.22, 0.22), WARM, 0.25 + 0.6 * t))


def _cot_tag(c):
    """The owner's tag: a pale rounded label on twine from the peg, a name scratched on it."""
    fx, fy = COT_FX, COT_FY
    hx, hy = fx + COT_HOOK[0], fy + COT_HOOK[1]
    c.put(hx + 1, hy + 1, PAPER[0])
    c.put(hx + 1, hy + 2, PAPER[0])
    for y in range(hy + 3, hy + 8):
        for x in range(hx - 2, hx + 5):
            edge = y in (hy + 3, hy + 7) or x in (hx - 2, hx + 4)
            if edge and (x in (hx - 2, hx + 4)) and (y in (hy + 3, hy + 7)):
                continue
            c.put(x, y, WOOD[2] if edge else PAPER[1])
    for x in range(hx - 1, hx + 4):
        c.put(x, hy + 5, WOOD[1] if x % 2 else WOOD[0])
    c.put(hx - 1, hy + 3, MOSS[2])


def _cot_canopy(name):
    """The crown: big soft moss clumps over the whole room, lit as spheres (the grove's own shading), a few strands of
    hanging moss at its lower edge."""
    foliage, seed = COT_CANOPIES[name]
    rng = random.Random("dz-cottage-crown-%d" % seed)
    lobes = [(88, 80, 40), (52, 94, 30), (124, 94, 30), (28, 112, 20), (148, 112, 20), (64, 54, 28), (112, 54, 28),
             (88, 36, 26), (40, 74, 22), (136, 74, 22), (68, 122, 24), (108, 122, 24), (88, 128, 22), (22, 96, 14),
             (154, 96, 14)]
    lobes = [(x + rng.randint(-3, 3), y + rng.randint(-3, 2), r + rng.randint(-2, 1)) for x, y, r in lobes]
    layout = {"size": (COT_FW, COT_FH), "lobes": lobes}
    mask, shade = trees._sphere_canopy(layout, rng)
    leaves = trees._paint_part(shade, mask, trees.FOLIAGE[foliage])
    top = Canvas(COT_FW, COT_FH)
    _cot_top(top, True)
    img = top.img
    img.alpha_composite(leaves)
    px = img.load()
    dark = trees.FOLIAGE[foliage][0] + (255,)
    mid = trees.FOLIAGE[foliage][1] + (255,)
    for k in range(9):
        x = 30 + k * 15 + rng.randint(-4, 4)
        bottom = max((y for y in range(COT_FH) if mask[y][x]), default=0)
        for y in range(bottom, bottom + rng.randint(3, 8)):
            if 0 <= y < COT_FH:
                px[x, y] = mid if (y - bottom) % 3 else dark
    return img


def _cot_back(c):
    """THE CUTAWAY's BACK: the inside of the trunk's back half, warm heartwood, cut on a slant (tallest at the back,
    down to the strip's height at the sides), a round window looking out at the dusk."""
    fx, fy = COT_FX, COT_FY
    rng = random.Random("dz-cottage-back")
    grain = {int(-COT_IRX + 3 + k * 6 + rng.randint(-1, 1)) for k in range(19)}
    for x in range(-COT_IRX, COT_IRX + 1):
        yf = -_arc(x, COT_IRX, COT_IRY)
        h = _cut_h(yf / COT_IRY)
        t = abs(x) / COT_IRX
        for y in range(int(math.floor(yf - h)), int(round(yf)) + 1):
            col = mix(HEART[2], HEART[0], min(1.0, t ** 1.6 + 0.15))
            if x in grain:
                col = mix(col, HEART[0], 0.45)
            if y > yf - 3:
                col = mix(col, HEART[0], 0.5)
            c.put(fx + x, fy + y, col)
    # the window in the back wall, and what's outside it
    wx, wy = 0, -COT_IRY - 21
    c.ellipse(fx + wx, fy + wy, 7.6, 7.6, lambda x, y, dx, dy: c.put(x, y, lit(PLANK, dx, dy, 7)))
    c.ellipse(fx + wx, fy + wy, 6, 6, lambda x, y, dx, dy: c.put(x, y, mix(DUSK_SKY, (0.32, 0.30, 0.52), max(0.0, -dy / 6.0))))
    for d in range(-6, 7):
        c.put(fx + wx + d, fy + wy, PLANK[0])
        c.put(fx + wx, fy + wy + d, PLANK[0])
    c.glow(fx + wx - 3, fy + wy - 3, (1.0, 0.98, 0.86))
    c.put(fx + wx + 3, fy + wy + 3, (0.30, 0.44, 0.34))
    c.put(fx + wx + 2, fy + wy + 3, (0.30, 0.44, 0.34))
    # the cut top of the wall: a dark rind of bark outside, a pale ring of fresh wood
    for x in range(-COT_RX, COT_RX + 1):
        yo = -_arc(x, COT_RX, COT_RY)
        ho = _cut_h(yo / COT_RY)
        if abs(x) <= COT_IRX:
            yi = -_arc(x, COT_IRX, COT_IRY)
            hi = _cut_h(yi / COT_IRY)
        else:
            yi, hi = 0.0, COT_STRIP
        top, bottom = yo - ho, yi - hi
        for y in range(int(math.floor(top)), int(math.ceil(bottom)) + 1):
            rind = y < top + 2 or abs(x) > COT_RX - 2
            c.put(fx + x, fy + y, BARK[1] if rind else (PAPER[0] if y < bottom - 1 else HEART[2]))
        if abs(x) > COT_IRX:   # the sides' outer bark, down to the floor line
            for y in range(int(math.ceil(bottom)) + 1, int(round(yo)) + 1):
                c.put(fx + x, fy + y, BARK[0] if x > 0 else BARK[1])


def _cot_strip(c):
    """THE CUTAWAY's FRONT: the trunk's front half cut down to a low wall, its top showing the rind and the pale wood,
    the doorway a gap in it, the roots and the stepping stone as outside."""
    fx, fy = COT_FX, COT_FY
    _cot_face(c, lambda x: COT_STRIP, "dz-cottage-bark")
    _cot_roots(c)
    base = _arc(0, COT_RX, COT_RY)
    for x in range(-COT_RX, COT_RX + 1):
        yo = _arc(x, COT_RX, COT_RY)
        yi = _arc(x, COT_IRX, COT_IRY) if abs(x) <= COT_IRX else 0.0
        top, bottom = yi - COT_STRIP, yo - COT_STRIP
        for y in range(int(math.floor(top)), int(math.ceil(bottom)) + 1):
            c.put(fx + x, fy + y, BARK[1] if y > bottom - 2 else (PAPER[0] if y > top + 0.5 else HEART[2]))
    # the doorway: no wall at all, just its frame's two cut posts and the threshold
    for x in range(-COT_DOOR + 1, COT_DOOR):
        for y in range(int(base - COT_STRIP - 9), int(base) + 1):
            c.clear(fx + x, fy + y)
    for x in range(-COT_DOOR + 1, COT_DOOR):
        c.put(fx + x, fy + base, HEART[1])
    c.ellipse(fx, fy + base + 3, 11, 3.2, lambda x, y, dx, dy: c.put(x, y, lit(STONE, dx, dy * 2, 9)))


def cottage_frame(name):
    if name.startswith("canopy_"):
        return _cot_canopy(name)
    c = Canvas(COT_FW, COT_FH)
    {"trunk": _cot_trunk, "lit": _cot_lit, "tag": _cot_tag, "back": _cot_back, "strip": _cot_strip}[name](c)
    c.outline()
    return c.img


def cottage_atlas():
    """THE COTTAGE ATLAS: COT_FRAMES side by side, COT_FW x COT_FH each (the index in COT_FRAMES is the frame)."""
    img = Image.new("RGBA", (COT_FW * len(COT_FRAMES), COT_FH), (0, 0, 0, 0))
    for i, name in enumerate(COT_FRAMES):
        img.alpha_composite(cottage_frame(name), (i * COT_FW, 0))
    return img


FLOOR_W, FLOOR_H = 2 * COT_IRX + 4, 2 * COT_RY + 2
DOORMAT = (0, 23, 9, 3)     # (x, y, half width, half height) from the room's middle


def _p_cottage_floor(c):
    """A COTTAGE's FLOOR (flat, under everything): honey planks in the round, a lilac rug in the middle, darker toward
    the walls, and a straw doormat just inside the doorway."""
    cx, cy = c.w / 2.0 - 0.5, c.h / 2.0 - 0.5
    rng = random.Random("dz-cottage-floor")
    knots = {(rng.randint(0, c.w), rng.randint(0, c.h)) for _ in range(14)}
    for y in range(c.h):
        for x in range(c.w):
            e = ((x - cx) / (COT_IRX + 0.5)) ** 2 + ((y - cy) / (COT_IRY + 0.5)) ** 2
            threshold = abs(x - cx) <= COT_DOOR and cy < y <= cy + COT_RY
            if e > 1.0 and not threshold:
                continue
            e = min(e, 0.6)
            board = (y + 1) // 5
            seam = (y + 1) % 5 == 0 or (x + board * 13) % 37 == 0
            col = PLANK[1] if board % 2 else mix(PLANK[1], PLANK[2], 0.35)
            if seam:
                col = PLANK[0]
            if (x, y) in knots:
                col = PLANK[0]
            col = mix(col, PLANK[0], max(0.0, (e - 0.55) / 0.45) * 0.8)
            c.put(x, y, col, solid=False)
    # the rug
    rx, ry = 22, 9
    def rug(x, y, dx, dy):
        e = (dx / rx) ** 2 + (dy / ry) ** 2
        col = CLOTH[0] if e > 0.78 else (CLOTH[2] if 0.45 < e < 0.6 else CLOTH[1])
        if e < 0.2 and (int(x) + int(y)) % 3 == 0:
            col = CLOTH[2]
        c.put(x, y, col, solid=False)
    c.ellipse(cx, cy - 3, rx, ry, rug)
    # the doormat
    mx, my, mw, mh = DOORMAT
    for y in range(int(cy + my - mh), int(cy + my + mh) + 1):
        for x in range(int(cx + mx - mw), int(cx + mx + mw) + 1):
            edge = y in (int(cy + my - mh), int(cy + my + mh))
            c.put(x, y, STRAW[0] if edge else (STRAW[2] if (x + y) % 2 else STRAW[1]), solid=False)
    for x in range(int(cx + mx - mw), int(cx + mx + mw) + 1, 2):
        c.put(x, int(cy + my + mh) + 1, STRAW[1], solid=False)


# THE FURNISHING ATLAS (dz_nook.png): NOOK_FW x NOOK_FH frames, each standing on its ground point (NOOK_FOOT_X,
# NOOK_FOOT_Y). Inside: armchairs (three coverings) or a log bench, a lamp on the wall (paper, or a jar lantern on a
# little bracket shelf), a wall shelf with a bell-jar (the curio in it is tinted by the game), a pot. Outside: the
# hammock slung from the cottage to the next tree, and its front lip. And the PLAN (third pass): a little paper layout of
# the room pinned to the back wall, its owner's to tap to arrange the place.
NOOK_FW, NOOK_FH = 64, 52
NOOK_FOOT_X, NOOK_FOOT_Y = 32, 48
NOOK_FRAMES = ["armchair_lilac", "armchair_moss", "armchair_amber", "bench", "lamp_paper", "lamp_jar", "shelf", "curio",
               "pot_moss", "pot_sleepbud", "pot_fern", "hammock", "hammock_front", "plan"]
NOOK_CUSHIONS = {
    "lilac": ((0.44, 0.34, 0.58), (0.64, 0.52, 0.80), (0.84, 0.76, 0.96)),
    "moss": ((0.20, 0.34, 0.26), (0.36, 0.54, 0.38), (0.58, 0.74, 0.50)),
    "amber": ((0.60, 0.38, 0.22), (0.86, 0.60, 0.32), (0.98, 0.82, 0.52)),
}
CLAY = ((0.38, 0.22, 0.22), (0.58, 0.36, 0.30), (0.76, 0.52, 0.42))
GLASS = ((0.52, 0.60, 0.70), (0.72, 0.80, 0.88), (0.92, 0.96, 1.00))
JAR_GLOW = (0.86, 1.0, 0.62)
# The hammock outside, from its seat (the frame's ground point): its ropes run up to the cottage's trunk on the left and
# the neighbouring tree on the right; the sleeper lies on the ground point, head to the left, on the pillow.
NOOK_HAMMOCK_ENDS = (11, 53)          # the cloth's two ends (frame x)
NOOK_HAMMOCK_TOP = 38                 # the cloth's top row at its ends; it sags HAMMOCK_SAG in the middle
NOOK_HAMMOCK_TIES = ((4, 26), (59, 22))
NOOK_PILLOW = (17, 42, 4.6, 2.2)
PLAN_INK = (0.34, 0.30, 0.52)        # the plan's lines: a faded plum ink
PLAN_PIN = (0.86, 0.42, 0.40)


def _hm_top(x):
    a, b = NOOK_HAMMOCK_ENDS
    t = (x - a) / float(b - a)
    return int(round(NOOK_HAMMOCK_TOP + HAMMOCK_SAG * math.sin(math.pi * max(0.0, min(1.0, t)))))


def _nook_armchair(c, ramp):
    """A deep, cushioned armchair facing you: a tall rounded back, rolled arms, a plump seat, little wooden feet."""
    fx, gy = NOOK_FOOT_X, NOOK_FOOT_Y
    for x in (fx - 10, fx + 9):
        c.put(x, gy, WOOD[0])
        c.put(x, gy - 1, WOOD[1])
    for y in range(gy - 25, gy - 6):
        for x in range(fx - 11, fx + 12):
            if y < gy - 20 and ((x - fx) / 11.5) ** 2 + ((y - (gy - 20)) / 5.0) ** 2 > 1.0:
                continue
            c.put(x, y, lit(ramp, (x - fx) * 0.8, (y - (gy - 18)) * 0.6, 10))
    for x in (fx - 5, fx + 5):   # the back's buttons
        c.put(x, gy - 17, ramp[0])
    for y in range(gy - 9, gy - 1):
        for x in range(fx - 12, fx + 13):
            c.put(x, y, ramp[2] if y == gy - 9 else (ramp[0] if y >= gy - 3 else ramp[1]))
    for sx in (-1, 1):
        ax = fx + sx * 12
        for y in range(gy - 13, gy - 1):
            for x in range(ax - 2, ax + 3):
                c.put(x, y, lit(ramp, x - ax, 0, 2.5) if y > gy - 12 else ramp[2])
        c.ellipse(ax, gy - 13, 2.6, 1.6, lambda x, y, dx, dy: c.put(x, y, lit(ramp, dx, dy, 2.6)))


def _nook_bench(c):
    """A log bench: half a mossy log, flat side up, on two short stumps (wide enough to show either side of a sitter)."""
    fx, gy = NOOK_FOOT_X, NOOK_FOOT_Y
    for sx in (fx - 13, fx + 12):
        for y in range(gy - 4, gy + 1):
            for x in range(sx - 1, sx + 2):
                c.put(x, y, lit(WOOD, x - sx, 0, 2))
    for y in range(gy - 8, gy - 4):
        for x in range(fx - 18, fx + 18):
            top = y == gy - 8
            c.put(x, y, WOOD[2] if top else (WOOD[0] if y == gy - 5 else WOOD[1]))
    for x, y in [(fx - 18, gy - 7), (fx - 18, gy - 6)]:
        c.put(x, y, WOOD[2])
    c.ellipse(fx + 17, gy - 6, 1.2, 2, lambda x, y, dx, dy: c.put(x, y, PAPER[0]))
    for x in (fx - 14, fx - 13, fx + 7, fx + 8, fx + 9):
        c.put(x, gy - 9, MOSS[2] if x % 2 else MOSS[1])


def _nook_lamp(c, kind):
    """A lamp on the back wall (its foot is where the wall meets the floor): a paper lamp hanging from a little bracket,
    or a lantern in a jar on a small wall shelf, a firefly's green-gold light in it."""
    fx, gy = NOOK_FOOT_X, NOOK_FOOT_Y
    if kind == "paper":
        for y in range(gy - 33, gy - 28):
            c.put(fx - 3, y, WOOD[1])
        for x in range(fx - 3, fx + 3):
            c.put(x, gy - 33, WOOD[2])
        c.put(fx + 2, gy - 32, WOOD[1])
        lx, ly = fx + 2, gy - 25
        c.ellipse(lx, ly, 3.8, 4.8, lambda x, y, dx, dy: c.put(x, y, lit(PAPER, dx, dy, 4.5)))
        c.ellipse(lx, ly, 2.0, 2.8, lambda x, y, dx, dy: c.glow(x, y, mix(LAMP_GLOW, (1, 1, 1), 0.25 * (1 - abs(dy) / 2.8))))
        for x in (lx - 1, lx, lx + 1):
            c.put(x, ly + 5, WOOD[1])
    else:
        for x in range(fx - 6, fx + 7):
            c.put(x, gy - 19, WOOD[2] if x < fx else WOOD[1])
            c.put(x, gy - 18, WOOD[0])
        for x in (fx - 5, fx + 5):
            c.put(x, gy - 17, WOOD[0])
        lx, ly = fx, gy - 24
        for y in range(ly - 4, ly + 5):
            for x in range(lx - 3, lx + 4):
                edge = x in (lx - 3, lx + 3) or y == ly + 4
                c.put(x, y, GLASS[0] if edge else (GLASS[2] if x == lx - 2 else mix(GLASS[1], JAR_GLOW, 0.25)))
        for x in range(lx - 2, lx + 3):
            c.put(x, ly - 5, WOOD[1])
        c.ellipse(lx + 0.3, ly + 0.5, 1.6, 1.9, lambda x, y, dx, dy: c.glow(x, y, mix(JAR_GLOW, (1, 1, 1), 0.35 * (1 - abs(dx) / 1.6))))


def _nook_shelf(c):
    """A shelf on the back wall on two brackets, a glass bell-jar on it (what stands inside is the curio frame, tinted by
    the game with the owner's find), and a couple of tiny books."""
    fx, gy = NOOK_FOOT_X, NOOK_FOOT_Y
    sy = gy - 20
    for x in range(fx - 12, fx + 13):
        c.put(x, sy, WOOD[2] if x < fx else WOOD[1])
        c.put(x, sy + 1, WOOD[0])
    for bx in (fx - 9, fx + 9):
        for k in range(4):
            c.put(bx - (k if bx < fx else -k) // 2, sy + 2 + k, WOOD[1])
    for k, (bx, col) in enumerate([(fx + 7, CLOTH[1]), (fx + 9, (0.42, 0.56, 0.44)), (fx + 11, CLAY[1])]):
        for y in range(sy - 5 + (k % 2), sy):
            c.put(bx, y, col)
            c.put(bx + 1, y, mix(col, (0, 0, 0), 0.3))
    for y in range(sy - 11, sy):
        for x in range(fx - 6, fx + 4):
            dx, dy = x - fx + 1.5, y - (sy - 5)
            r = (dx / 5.0) ** 2 + (min(dy, 0) / 6.0) ** 2
            if 0.62 < r <= 1.0:
                c.put(x, y, GLASS[1], solid=False, alpha=0.85)
    for y in range(sy - 8, sy - 3):
        c.put(fx - 4, y, GLASS[2], solid=False)


def _nook_curio(c):
    """What stands in the bell-jar: a small rounded keepsake shape, pale so the game can tint it."""
    fx, gy = NOOK_FOOT_X, NOOK_FOOT_Y
    c.ellipse(fx - 1.5, gy - 23, 2.6, 2.8, lambda x, y, dx, dy: c.put(x, y, lit(STEMS, dx, dy, 3)))
    c.put(fx - 2, gy - 24, (1.0, 1.0, 1.0))


def _nook_pot(c, plant):
    """A small clay pot, and what grows in it: a cushion of moss, a sleepbud (closed lilac buds) or a fern."""
    fx, gy = NOOK_FOOT_X, NOOK_FOOT_Y
    for y in range(gy - 6, gy + 1):
        half = 3 + (gy - y) * 0.25
        for x in range(int(fx - half), int(fx + half) + 1):
            c.put(x, y, lit(CLAY, x - fx, 0, half))
    for x in range(fx - 5, fx + 6):
        c.put(x, gy - 7, CLAY[2] if x < fx else CLAY[1])
    if plant == "moss":
        c.ellipse(fx, gy - 9, 5, 3.2, lambda x, y, dx, dy: c.put(x, y, lit(MOSS, dx, dy, 5)), top_only=True)
        for x, y in [(fx - 2, gy - 11), (fx + 2, gy - 10)]:
            c.put(x, y, MOSS[2])
    elif plant == "sleepbud":
        for sx, top in [(-2, 15), (1, 18), (3, 13)]:
            for y in range(gy - top, gy - 7):
                c.put(fx + sx, y, LEAF[1])
            c.ellipse(fx + sx, gy - top - 1, 1.4, 2.0, lambda x, y, dx, dy: c.put(x, y, lit(BUD_RGB, dx, dy, 2)))
        c.put(fx - 3, gy - 10, LEAF[2])
        c.put(fx + 4, gy - 9, LEAF[2])
    else:
        for k, (ang, ln) in enumerate([(-1.0, 10), (-0.4, 13), (0.15, 14), (0.7, 11), (1.2, 8)]):
            for t in range(ln):
                x = fx + math.sin(ang) * t * 0.9
                y = gy - 7 - math.cos(ang) * t + (t * t) * 0.02 * abs(ang)
                c.put(x, y, FERN_RGB[1])
                if t % 2 == 0 and t > 2:
                    c.put(x + (1 if ang >= 0 else -1), y, FERN_RGB[2 if k % 2 else 0])


def _nook_hammock(c):
    """The hammock outside: a lilac sling with a pillow at the cottage end, its ropes running up to the trunk on the
    left and the next tree's trunk on the right (whose bark hides the knots). Nothing to collide with."""
    a, b = NOOK_HAMMOCK_ENDS
    (lx, ly), (rx, ry) = NOOK_HAMMOCK_TIES
    for (x0, y0), (x1, y1) in [((lx, ly), (a, _hm_top(a))), ((rx, ry), (b, _hm_top(b)))]:
        c.line((x0, y0), (x1, y1), lambda x, y, dx, dy: c.put(x, y, PAPER[0]))
    cloth = set()
    for x in range(a, b + 1):
        for dy in range(0, 4):
            cloth.add((x, _hm_top(x) + dy))
    for (x, y) in cloth:
        top = (x, y - 1) not in cloth
        bottom = (x, y + 1) not in cloth
        c.put(x, y, CLOTH[2] if top else (CLOTH[0] if bottom else CLOTH[1]))
    px_, py_, rx_, ry_ = NOOK_PILLOW
    c.ellipse(px_, py_, rx_, ry_, lambda x, y, dx, dy: c.put(x, y, lit(PAPER, dx, dy, 4)))
    for x in range(a, b, 3):
        c.put(x, _hm_top(x) + 4, CLOTH[0])


def nook_hammock_front():
    """The hammock's FRONT LIP: its lower cloth rows only (clear of the pillow), drawn just in front of whoever lies in it,
    so they lie IN the sling."""
    c = Canvas(NOOK_FW, NOOK_FH)
    _nook_hammock(c)
    c.outline()
    full = c.img
    front = Image.new("RGBA", full.size, (0, 0, 0, 0))
    src, dst = full.load(), front.load()
    pxc, pyc, rx, ry = NOOK_PILLOW
    a, b = NOOK_HAMMOCK_ENDS
    for x in range(a + 2, b - 1):
        for y in range(_hm_top(x) + HAMMOCK_FRONT_ROWS, NOOK_FH):
            if ((x - pxc) / (rx + 1.0)) ** 2 + ((y - pyc) / (ry + 1.0)) ** 2 <= 1.0:
                continue
            dst[x, y] = src[x, y]
    return front


def _nook_plan(c):
    """THE PLAN: a little sheet of paper pinned to the back wall (its foot is where the wall meets the floor), with the
    room drawn on it in faded ink: the round wall with a gap for the door, a chair at the left, a pot at the right, a
    dotted line out of the door to the hammock, and a pin at the top. One corner curls."""
    fx, gy = NOOK_FOOT_X, NOOK_FOOT_Y
    x0, x1, y0, y1 = fx - 7, fx + 7, gy - 25, gy - 13       # the sheet (15 x 13), its bottom 13 px over the floor
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if (x, y) == (x1, y1):
                continue   # (the curled corner, below)
            edge = x == x1 or y == y1
            c.put(x, y, PAPER[0] if edge else (PAPER[2] if (x - x0) + (y - y0) < 5 else PAPER[1]))
    c.put(x1 - 1, y1 - 1, PAPER[0])   # the corner curling up
    c.put(x1, y1 - 1, PAPER[2])
    c.put(x1 - 1, y1, PAPER[2])
    # the room: an ellipse of ink, a gap at the bottom for the door
    cx, cy, rx, ry = fx - 1.0, y0 + 5.0, 5.4, 3.4
    for k in range(48):
        a = k / 48.0 * math.tau
        x, y = cx + math.cos(a) * rx, cy + math.sin(a) * ry
        if abs(x - cx) < 1.0 and y > cy:
            continue
        c.put(round(x), round(y), PLAN_INK)
    for x, y in [(cx - 3, cy - 1), (cx - 2, cy - 1), (cx - 3, cy), (cx - 2, cy)]:   # the chair, coloured in
        c.put(round(x), round(y), CLOTH[1])
    c.put(round(cx + 3), round(cy), (0.36, 0.56, 0.38))                             # the pot
    for x, y in [(cx, cy + 5), (cx + 2, cy + 6), (cx + 4, cy + 6)]:                  # the way out, to the hammock
        c.put(round(x), round(y), mix(PLAN_INK, PAPER[1], 0.35))
    c.put(round(cx + 6), round(cy + 5), CLOTH[0])                                    # the hammock
    # the pin
    c.put(fx, y0 - 1, PLAN_PIN)
    c.put(fx, y0, mix(PLAN_PIN, (0, 0, 0), 0.35))
    c.put(fx - 1, y0 - 1, mix(PLAN_PIN, (1, 1, 1), 0.4))


def nook_frame(name):
    if name == "hammock_front":
        return nook_hammock_front()
    c = Canvas(NOOK_FW, NOOK_FH)
    if name.startswith("armchair_"):
        _nook_armchair(c, NOOK_CUSHIONS[name[9:]])
    elif name.startswith("lamp_"):
        _nook_lamp(c, name[5:])
    elif name == "bench":
        _nook_bench(c)
    elif name == "shelf":
        _nook_shelf(c)
    elif name == "curio":
        _nook_curio(c)
    elif name.startswith("pot_"):
        _nook_pot(c, name[4:])
    elif name == "hammock":
        _nook_hammock(c)
    elif name == "plan":
        _nook_plan(c)
    c.outline()
    return c.img


def nook_atlas():
    """THE FURNISHING ATLAS: NOOK_FRAMES side by side, NOOK_FW x NOOK_FH each (the index in NOOK_FRAMES is the frame)."""
    img = Image.new("RGBA", (NOOK_FW * len(NOOK_FRAMES), NOOK_FH), (0, 0, 0, 0))
    for i, name in enumerate(NOOK_FRAMES):
        img.alpha_composite(nook_frame(name), (i * NOOK_FW, 0))
    return img

# ------------------------------------------------------------------ THINGS MADE IN A NOOK (Nook activities)
# What a player knits (and, later, whittles) sitting in their nook can be put on show there: each standing on a small
# flat mossy STONE (the "stand" frame, drawn as it is) with the piece on top. Knitted pieces are drawn in pale greys so
# the game can tint them with the yarn's colour (a child sprite with a modulate; the stone stays stone). MADE_FW x
# MADE_FH frames, each standing on its ground point (MADE_FOOT_X, MADE_FOOT_Y).
MADE_FW, MADE_FH = 22, 22
MADE_FOOT_X, MADE_FOOT_Y = 11, 20
MADE_FRAMES = ["stand", "scarf", "beanie", "mittens", "throw",
               "carve_fox", "carve_cat", "carve_rabbit", "carve_bird", "carve_wolf", "carve_owl", "carve_mushroom",
               "carve_sleepwalker"]
# Whittled figures: pale fresh-cut wood with darker grain at the cuts, drawn as they are (not tinted).
CARVE = ((0.50, 0.36, 0.24), (0.72, 0.55, 0.37), (0.90, 0.76, 0.56))
CARVE_INK = (0.30, 0.20, 0.16)
YARN = ((0.56, 0.56, 0.62), (0.80, 0.80, 0.85), (0.97, 0.97, 1.00))
STAND_TOP = MADE_FOOT_Y - 3     # where a piece rests on the stone


def _made_stand(c):
    """A small flat stone in the moss, a cushion of moss on its back edge: something to set a made thing on."""
    fx, gy = MADE_FOOT_X, MADE_FOOT_Y
    c.ellipse(fx, gy - 1.5, 8.5, 2.6, lambda x, y, dx, dy: c.put(x, y, lit(STONE, dx, dy * 2.0, 8)))
    for x in range(fx - 7, fx + 8):
        c.put(x, gy - 3, STONE[2] if x < fx + 3 else STONE[1])
    for x, y in [(fx - 8, gy - 2), (fx - 7, gy - 3), (fx + 7, gy - 2)]:
        c.put(x, y, MOSS[1])
    c.put(fx - 6, gy - 4, MOSS[2])


def _made_scarf(c):
    """A scarf, folded in three on the stone, its fringed ends hanging over the front edge; knit in stripes."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    for y in range(ty - 4, ty):
        for x in range(fx - 6, fx + 6):
            band = (y - (ty - 4)) % 2 == 0
            c.put(x, y, YARN[2] if band else YARN[1])
    for x in range(fx - 6, fx + 6):
        c.put(x, ty - 4, YARN[2])
        c.put(x, ty, YARN[0])
    for y in range(ty - 4, ty + 1):
        c.put(fx - 6, y, YARN[0])
    # the two ends, hanging over the edge, with a fringe
    for x0 in (fx + 1, fx + 4):
        for y in range(ty, ty + 3):
            c.put(x0, y, YARN[1])
            c.put(x0 + 1, y, YARN[2])
        c.put(x0, ty + 3, YARN[0])
        c.put(x0 + 1, ty + 4, YARN[0])


def _made_beanie(c):
    """A knitted beanie, a turned-up ribbed brim and a pompom on top."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    c.ellipse(fx, ty - 4, 5.5, 5.0, lambda x, y, dx, dy: c.put(x, y, lit(YARN, dx, dy, 5)), top_only=True)
    for x in range(fx - 6, fx + 7):
        for y in range(ty - 3, ty + 1):
            c.put(x, y, YARN[1] if (x % 2) else YARN[2])
    c.disc(fx, ty - 10, 1.8, lambda x, y, dx, dy: c.put(x, y, lit(YARN, dx, dy, 2)))


def _made_mittens(c):
    """A pair of mittens, side by side, each with its thumb out and a ribbed cuff."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    for ox, side in ((-4, -1), (4, 1)):
        cx = fx + ox
        c.ellipse(cx, ty - 6, 2.6, 3.6, lambda x, y, dx, dy: c.put(x, y, lit(YARN, dx, dy, 3)))
        c.ellipse(cx + side * 3, ty - 5, 1.0, 1.4, lambda x, y, dx, dy: c.put(x, y, YARN[1]))
        for y in range(ty - 3, ty + 1):
            for x in range(cx - 2, cx + 3):
                c.put(x, y, YARN[2] if (x % 2) else YARN[1])


def _made_throw(c):
    """A little throw, folded into a square stack on the stone, a fold showing and tassels at its corners."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    for y in range(ty - 6, ty + 1):
        for x in range(fx - 8, fx + 8):
            check = ((x // 2) + (y // 2)) % 2 == 0
            c.put(x, y, YARN[2] if check else YARN[1])
    for x in range(fx - 8, fx + 8):
        c.put(x, ty - 3, YARN[0])      # the fold
    for x, y in [(fx - 9, ty), (fx + 8, ty), (fx - 9, ty - 6), (fx + 8, ty - 6)]:
        c.put(x, y, YARN[0])


def _wood(c, r=4):
    return lambda x, y, dx, dy: c.put(x, y, lit(CARVE, dx, dy, r))


def _carve_fox(c):
    """A little fox curled half round, sitting: a pointed head, two tall ears, its brush curling up its side."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    c.ellipse(fx, ty - 3, 4.0, 3.2, _wood(c))
    c.ellipse(fx - 2, ty - 8, 2.6, 2.4, _wood(c))
    for x, y in [(fx - 4, ty - 11), (fx - 4, ty - 10), (fx - 1, ty - 11), (fx - 1, ty - 10)]:
        c.put(x, y, CARVE[1])
    c.put(fx - 5, ty - 7, CARVE[1])           # the muzzle
    c.ellipse(fx + 4, ty - 5, 1.6, 3.4, _wood(c))   # the brush
    c.put(fx + 4, ty - 9, CARVE[2])
    c.put(fx - 3, ty - 8, CARVE_INK)


def _carve_cat(c):
    """A sitting cat: a round body, a round head with two little ears, its tail wrapped round its feet."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    c.ellipse(fx, ty - 3, 3.6, 3.6, _wood(c))
    c.disc(fx, ty - 8, 2.6, _wood(c))
    for x, y in [(fx - 2, ty - 11), (fx + 2, ty - 11)]:
        c.put(x, y, CARVE[1])
    for x in range(fx - 3, fx + 5):
        c.put(x, ty, CARVE[0])                  # the tail round its feet
    c.put(fx - 1, ty - 8, CARVE_INK)
    c.put(fx + 1, ty - 8, CARVE_INK)


def _carve_rabbit(c):
    """A rabbit sitting up: a round body, a round head, two long ears straight up."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    c.ellipse(fx, ty - 3, 3.8, 3.0, _wood(c))
    c.disc(fx - 1, ty - 7, 2.4, _wood(c))
    for x0 in (fx - 2, fx):
        for y in range(ty - 13, ty - 8):
            c.put(x0, y, CARVE[2] if y < ty - 11 else CARVE[1])
    c.put(fx + 4, ty - 3, CARVE[2])             # the scut
    c.put(fx - 2, ty - 7, CARVE_INK)


def _carve_bird(c):
    """A small round bird: a plump body, a round head, a short beak and a tail tipped up."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    c.ellipse(fx, ty - 3, 4.2, 3.0, _wood(c))
    c.disc(fx - 3, ty - 6, 2.2, _wood(c))
    c.put(fx - 6, ty - 6, CARVE[0])
    for x, y in [(fx + 4, ty - 5), (fx + 5, ty - 6), (fx + 6, ty - 7)]:
        c.put(x, y, CARVE[1])
    c.put(fx - 3, ty - 7, CARVE_INK)


def _carve_wolf(c):
    """A wolf sitting with its nose to the sky: a long body, its muzzle pointing up, ears back."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    c.ellipse(fx + 1, ty - 3, 4.4, 3.2, _wood(c))
    c.ellipse(fx - 2, ty - 7, 2.2, 3.0, _wood(c))
    for x, y in [(fx - 3, ty - 10), (fx - 3, ty - 11), (fx - 4, ty - 12)]:
        c.put(x, y, CARVE[2])                    # the muzzle, raised
    c.put(fx - 1, ty - 10, CARVE[1])            # an ear, laid back
    c.ellipse(fx + 5, ty - 1, 1.4, 1.2, _wood(c))
    c.put(fx - 2, ty - 8, CARVE_INK)


def _carve_owl(c):
    """An owl: an egg shape with two ear tufts and two big round eyes."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    c.ellipse(fx, ty - 5, 3.6, 5.0, _wood(c))
    for x, y in [(fx - 3, ty - 10), (fx + 3, ty - 10)]:
        c.put(x, y, CARVE[1])
    for ex in (fx - 1.5, fx + 1.5):
        c.put(ex, ty - 7, CARVE[2])
        c.put(ex, ty - 7 + 0.0, CARVE[2])
    c.put(fx - 2, ty - 7, CARVE_INK)
    c.put(fx + 1, ty - 7, CARVE_INK)
    c.put(fx, ty - 5, CARVE[0])                 # the beak


def _carve_mushroom(c):
    """A toadstool: a round cap with pale spots on a stout stem."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    for y in range(ty - 5, ty + 1):
        for x in range(fx - 1, fx + 2):
            c.put(x, y, CARVE[2] if x == fx - 1 else CARVE[1])
    c.ellipse(fx, ty - 6, 5.0, 3.6, _wood(c), top_only=True)
    for x in range(fx - 5, fx + 6):
        c.put(x, ty - 6, CARVE[0])
    for x, y in [(fx - 2, ty - 8), (fx + 2, ty - 9)]:
        c.put(x, y, CARVE[2])


def _carve_sleepwalker(c):
    """The Sleepwalker, small: a big round sleepy body, its eyes shut, a nightcap flopping over with a bobble."""
    fx, ty = MADE_FOOT_X, STAND_TOP
    c.ellipse(fx, ty - 4, 5.0, 4.4, _wood(c, 5))
    for x in (fx - 2, fx - 1, fx + 2, fx + 3):
        c.put(x, ty - 5, CARVE_INK)             # shut eyes
    for i, (x, y) in enumerate([(fx - 3, ty - 9), (fx - 2, ty - 9), (fx - 1, ty - 10), (fx, ty - 10), (fx + 1, ty - 11),
                                (fx + 2, ty - 11), (fx + 3, ty - 10), (fx + 4, ty - 9), (fx + 5, ty - 8)]):
        c.put(x, y, CARVE[1])
        c.put(x, y + 1, CARVE[1] if i < 7 else CARVE[0])
    c.put(fx + 6, ty - 7, CARVE[2])            # the bobble


def made_frame(name):
    c = Canvas(MADE_FW, MADE_FH)
    {"stand": _made_stand, "scarf": _made_scarf, "beanie": _made_beanie, "mittens": _made_mittens,
     "throw": _made_throw, "carve_fox": _carve_fox, "carve_cat": _carve_cat, "carve_rabbit": _carve_rabbit,
     "carve_bird": _carve_bird, "carve_wolf": _carve_wolf, "carve_owl": _carve_owl, "carve_mushroom": _carve_mushroom,
     "carve_sleepwalker": _carve_sleepwalker}[name](c)
    c.outline()
    return c.img


def made_atlas():
    """THE MADE-THINGS ATLAS (dz_nook_made.png): MADE_FRAMES side by side, MADE_FW x MADE_FH each."""
    img = Image.new("RGBA", (MADE_FW * len(MADE_FRAMES), MADE_FH), (0, 0, 0, 0))
    for i, name in enumerate(MADE_FRAMES):
        img.alpha_composite(made_frame(name), (i * MADE_FW, 0))
    return img


PROP_BUILDERS = {
    "dz_hanging_lamp": ((16, 34), _p_hanging_lamp),
    "dz_hammock": ((42, 22), _p_hammock),
    "dz_nap_hollow": ((36, 16), _p_nap_hollow),
    "dz_moss_mound": ((28, 18), _p_moss_mound),
    "dz_sleepy_log": ((34, 14), _p_sleepy_log),
    "dz_fern_clump": ((22, 16), _p_fern_clump),
    "dz_toadstool_ring": ((44, 22), _p_toadstool_ring),
    "dz_crooked_arch": ((42, 40), _p_crooked_arch),
    "dz_still_stone": ((16, 14), _p_still_stone),
    "dz_lantern_log": ((40, 26), _p_lantern_log),
    "dz_sleeper_stone": ((44, 30), _p_sleeper_stone),
    "dz_moss_stone": ((18, 14), _p_moss_stone),
    "dz_cap_seat": ((24, 18), _p_cap_seat),
    "dz_fire_pit": ((42, 18), _p_fire_pit),
    "dz_fire_log": ((46, 11), _p_fire_log),
    "dz_nook_pit": ((26, 14), _p_nook_pit),
    "dz_garden_bed": ((GARDEN_W, GARDEN_H), _p_garden_bed),
    "dz_moon_hollow": ((56, 22), _p_moon_hollow),
    "dz_sleeper_gift": ((20, 18), _p_sleeper_gift),
    "dz_cottage_floor": ((FLOOR_W, FLOOR_H), _p_cottage_floor),
}


def hammock_front(rows=HAMMOCK_FRONT_ROWS):
    """The hammock's FRONT LIP: the same picture as the prop, keeping only the sling's lower edge (from `rows`
    below the cloth's top down: the lower cloth rows, its outline and the rope knots), clear of the posts and the
    pillow. Drawn as a depth-sorted sprite just in front of whoever lies in the hammock, so they lie IN the sling;
    on an empty hammock it lands exactly on the prop's own pixels, so nothing changes."""
    base, _ = make_prop("dz_hammock")
    w, h = base.size
    front = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    src, dst = base.load(), front.load()
    pxc, pyc, rx, ry = HAMMOCK_PILLOW
    for x in range(6, w - 6):
        top = _hammock_cloth_top(w, x)
        for y in range(top + rows, h):
            # the pillow (and its outline ring) stays under the sleeper's head
            if ((x - pxc) / (rx + 1.0)) ** 2 + ((y - pyc) / (ry + 1.0)) ** 2 <= 1.0:
                continue
            dst[x, y] = src[x, y]
    return front


# Which props have a front lip (bake as prop_<name>_front.png), and the builder.
PROP_FRONTS = {"dz_hammock": hammock_front}


def make_prop(name):
    """(base, tint_or_None) for a Dozewood prop. None of them has a tint layer: their colours are
    moss, wood and stone, fixed."""
    (w, h), fn = PROP_BUILDERS[name]
    c = Canvas(w, h)
    fn(c)
    c.outline()
    return c.img, (c.tint if c.has_tint else None)


# ------------------------------------------------------------------ dream pictures
# What a dozing companion dreams: one small round vignette per landmark, hazed and soft at the edge so it
# reads as remembered rather than seen. Drawn from the landmark's own sprite on a patch of moss.
DREAM_SIZE = 56
DREAM_LANDMARKS = ["crooked_arch", "three_stones", "lantern_log", "toadstool_ring", "sleeper_stone", "moon_hollow"]


def _sprite(name):
    return make_prop(name)[0]


def dream_picture(landmark):
    n = DREAM_SIZE
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    px = img.load()
    cx = cy = (n - 1) / 2
    # the dream's sky: lavender at the heart, deeper violet-blue at the rim (the SHARED dream, the Moon-Hollow, is a
    # night: a deep blue sky with a moon in it)
    night = landmark == "moon_hollow"
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - cx, y - cy) / (n / 2)
            if night:
                sky = mix((0.42, 0.46, 0.78), (0.18, 0.20, 0.46), min(1.0, d * 0.8 + y / n * 0.4))
            else:
                sky = mix((0.86, 0.82, 0.98), (0.50, 0.48, 0.80), min(1.0, d))
            px[x, y] = tuple(int(round(v * 255)) for v in sky) + (255,)
    if night:
        _moon_sky(px, n)
    # the ground: a soft moss hill across the lower third
    ground_y = int(n * 0.66)
    for y in range(ground_y - 3, n):
        for x in range(n):
            bulge = int(3 * math.sin((x / n) * math.pi))
            if y >= ground_y - bulge:
                t = (y - (ground_y - bulge)) / max(1, n - ground_y)
                col = mix((0.42, 0.62, 0.50), (0.26, 0.44, 0.38), min(1.0, t * 1.4))
                px[x, y] = tuple(int(round(v * 255)) for v in col) + (255,)

    def paste(sprite, x, y):
        img.alpha_composite(sprite, (int(x), int(y)))

    if landmark == "moon_hollow":
        _moon_glade(img, px, n, ground_y)
    elif landmark == "three_stones":
        pond = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        ppx = pond.load()
        pcx, pcy = n / 2, ground_y + 5
        for y in range(n):
            for x in range(n):
                if ((x - pcx) / 21.0) ** 2 + ((y - pcy) / 7.5) ** 2 <= 1.0:
                    glint = ((x * 73856093) ^ (y * 19349663)) % 29 == 0
                    col = (0.62, 0.70, 0.54) if glint else (0.22, 0.38, 0.44)
                    ppx[x, y] = tuple(int(round(v * 255)) for v in col) + (255,)
        img.alpha_composite(pond)
        stone = _sprite("dz_still_stone")
        for sx, sy in [(n * 0.18, ground_y - 8), (n * 0.62, ground_y - 12), (n * 0.40, ground_y + 12)]:
            paste(stone, sx, sy)
    else:
        sprite = _sprite("dz_" + landmark)
        paste(sprite, (n - sprite.width) / 2, ground_y + 4 - sprite.height)
    # the haze: a pale wash over everything, then a few drifting motes
    rng = random.Random("dream-" + landmark)
    for y in range(n):
        for x in range(n):
            r, g, b, a = px[x, y]
            wash = 0.18
            px[x, y] = (int(r + (236 - r) * wash), int(g + (230 - g) * wash), int(b + (255 - b) * wash), a)
    for _ in range(9):
        x, y = rng.randrange(6, n - 6), rng.randrange(6, int(n * 0.6))
        px[x, y] = (255, 252, 226, 255)
    # round and soft at the edge
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - cx, y - cy)
            edge = (n / 2 - 0.5 - d) / 6.0
            a = max(0.0, min(1.0, edge))
            r, g, b, _ = px[x, y]
            px[x, y] = (r, g, b, int(round(a * 255)))
    return img


def _moon_sky(px, n):
    """The shared dream's sky: a big pale moon up on the left with a soft halo, and a scatter of stars."""
    mx, my, mr = n * 0.30, n * 0.27, 6.5
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - mx, y - my)
            r, g, b, a = px[x, y]
            if d <= mr:
                shade = 0.08 * max(0.0, (x - mx + y - my) / mr)   # a little shadow on the lower right
                col = mix((0.98, 0.97, 0.88), (0.80, 0.82, 0.92), shade + (0.12 if (x * 7 + y * 3) % 11 == 0 and d < mr - 2 else 0))
                px[x, y] = tuple(int(round(v * 255)) for v in col) + (255,)
            elif d <= mr * 2.6:
                k = (1.0 - (d - mr) / (mr * 1.6)) * 0.35
                px[x, y] = (int(r + (250 - r) * k), int(g + (246 - g) * k), int(b + (220 - b) * k), a)
    rng = random.Random("moon-hollow-stars")
    for _ in range(16):
        x, y = rng.randrange(4, n - 4), rng.randrange(4, int(n * 0.58))
        if math.hypot(x - mx, y - my) > mr * 2.4:
            px[x, y] = (255, 250, 214, 255) if rng.random() < 0.5 else (214, 220, 255, 255)


def _moon_glade(img, px, n, ground_y):
    """The shared dream's place: the Moon-Hollow's dip in the moss, filled with moonlight, its seven stones glowing,
    and two small companions curled up asleep in it, side by side."""
    hollow = _sprite("dz_moon_hollow")
    hx, hy = (n - hollow.width) // 2, ground_y + 1 - hollow.height // 2
    img.alpha_composite(hollow, (hx, hy))
    cx, cy = n / 2, hy + hollow.height / 2 + 1
    # moonlight pooled in the dip
    for y in range(n):
        for x in range(n):
            e = ((x - cx) / 21.0) ** 2 + ((y - cy) / 7.0) ** 2
            if e <= 1.0:
                r, g, b, a = px[x, y]
                k = 0.55 * (1.0 - e)
                px[x, y] = (int(r + (226 - r) * k), int(g + (234 - g) * k), int(b + (255 - b) * k), a)
    # the stones, lit
    for k in range(7):
        ang = k / 7 * math.tau + 0.45
        sx, sy = int(round(cx + math.cos(ang) * 23.0)), int(round(cy - 1 + math.sin(ang) * 8.2))
        if 0 <= sx < n and 0 <= sy < n:
            px[sx, sy] = (250, 252, 255, 255)
    # two sleepers, curled: soft lilac and soft fawn, noses tucked in
    for (ox, col) in ((-6, (0.80, 0.74, 0.94)), (6, (0.94, 0.82, 0.70))):
        bx, by = cx + ox, cy - 1
        for y in range(n):
            for x in range(n):
                e = ((x - bx) / 4.6) ** 2 + ((y - by) / 2.8) ** 2
                if e <= 1.0:
                    shade = 0.78 if (y - by) > 0.8 else (1.0 if (x - bx) < 0 else 0.9)
                    px[x, y] = tuple(int(round(v * 255 * shade)) for v in col) + (255,)
        # the head tucked at one end, an ear
        hx2 = bx - 3.5 if ox < 0 else bx + 3.5
        for y in range(n):
            for x in range(n):
                if ((x - hx2) / 2.2) ** 2 + ((y - (by - 1.2)) / 1.9) ** 2 <= 1.0:
                    px[x, y] = tuple(int(round(v * 255 * 1.02 if v < 0.98 else 250)) for v in col) + (255,)
        for dx_ in (-1, 0):
            px[int(round(hx2 + dx_ * (1 if ox < 0 else -1))), int(round(by - 1.0))] = tuple(int(round(v * 150)) for v in col) + (255,)
        ex = int(round(hx2 + (-1 if ox < 0 else 1)))
        if 0 <= ex < n:
            px[ex, int(round(by - 3.2))] = tuple(int(round(v * 200)) for v in col) + (255,)
    # one small "z" over them
    zx, zy = int(cx) - 1, int(cy) - 11
    for x, y in [(0, 0), (1, 0), (2, 0), (1, 1), (0, 2), (1, 2), (2, 2)]:
        px[zx + x, zy + y] = (244, 246, 255, 255)


# ------------------------------------------------------------------ preview
def preview(path, scale=3):
    """A contact sheet: every tree, understory, prop, the pond tile, the litter and the dream pictures."""
    bg = (60, 78, 74, 255)
    items = []
    for spec in list(GROVE.values()) + list(GREAT.values()) + list(UNDERSTORY.values()):
        t, cnp = tree_parts(spec)
        im = cnp.copy() if t is None else t.copy()
        if t is not None:
            im.alpha_composite(cnp)
        items.append(im)
    for name in PROP_BUILDERS:
        items.append(make_prop(name)[0])
    atlas, _ = detail_atlas()
    items.append(atlas)
    items.append(pond_tile())
    for lm in DREAM_LANDMARKS:
        items.append(dream_picture(lm))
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
    print("wrote", path)
