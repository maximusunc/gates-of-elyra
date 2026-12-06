"""
Drifthallow -- the snowfield at blue hour -- pixel art: snow-laden pines, frozen birches and oaks, a
handful of snow props, the powder the ground is made of, and the fine litter on it. The look is the
meadow worlds' own language (a lit blob under the upper-left light, the shared 1px outline), in a cold
palette: deep untouched snow in lilac-blue shade, the sky's last light on the highlights, dark teal in
the pines' hearts.

Most of it is built from the machinery the other worlds already have:
  * trees   -- trees.make_grove_parts with new cold foliage/bark ramps, so the shapes are the grove's;
  * ground  -- the seamless terrain atlas in ground.py's layout (R = shade role, G = accent), but with
               snow's fine grain instead of grass blades, plus a detail atlas of snow litter;
  * water   -- one new ramp for water.py: a frozen pond;
  * props   -- small procedural sprites on nocthollow.py's Canvas (ellipses/polygons), BASE + optional
               grayscale TINT, the props.py convention.

Everything is deterministic (seeded by name), so re-running reproduces the PNGs byte for byte.
Baked by tools/gen_drifthallow.py.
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
# trees.py reads FOLIAGE/BARK by name, so a cold look is just new ramps registered under new names.
trees.FOLIAGE.update({
    # snow piled on dark needles: shadow side keeps the pine's teal, the lit side is nearly white
    "snow_pine":  ((40, 76, 84), (132, 164, 180), (240, 246, 252)),
    "snow_pine2": ((34, 62, 76), (112, 146, 168), (226, 238, 248)),
    # frosted birch crowns: pale, blue-grey, sparse-looking
    "frost":      ((96, 116, 146), (156, 182, 206), (230, 241, 250)),
    # an old oak under snow
    "frost_dark": ((70, 88, 118), (122, 146, 174), (200, 216, 232)),
})
trees.BARK.update({
    "cold": ((50, 46, 56), (88, 84, 96), (136, 132, 146)),
})

# (design, seed, foliage ramp, bark ramp, dots) -- the grove catalog, trees.GROVE's shape.
GROVE = {
    "pine_a":  ("pine", 1, "snow_pine", "dark", None),
    "pine_b":  ("pine", 2, "snow_pine2", "dark", None),
    "pine_c":  ("pine", 3, "snow_pine", "dark", None),
    "pine_d":  ("pine", 4, "snow_pine2", "dark", None),
    "birch_a": ("birch", 1, "frost", "birch", None),
    "birch_b": ("birch", 2, "frost", "birch", None),
    "birch_c": ("birch", 3, "frost", "birch", None),
    "oak_a":   ("oak", 1, "frost_dark", "cold", None),
    "oak_b":   ("oak", 2, "frost_dark", "cold", None),
}
GREAT = {
    # (a "great_pine" doubles badly: trees._design only scales lobes, and a pine is tiers)
    "great_oak":  ("great_oak", 7, "frost_dark", "cold", None),
    "great_oak2": ("great_oak", 9, "frost", "cold", None),
}
# Understory: single-layer sprites (trees.make_grove_parts composites a stump/bush into the canopy layer).
UNDERSTORY = {
    "bush_a": ("bush", 1, "frost_dark", "cold", None),
    "bush_b": ("bush", 2, "frost", "cold", None),
    "stump":  ("stump", 1, "frost", "cold", None),
}


def tree_parts(spec):
    return trees.make_grove_parts(*spec)


# ------------------------------------------------------------------ the ground
TILE = ground.TILE
KINDS = ground.KINDS    # grass, lush, meadow, dirt, sand: re-grown as the snow's moods


def _terrain(kind):
    """(shade_grid, accent_grid) for one snow mood: base shade 2 with a fine grain of dimples (1) and
    glints (3). Like ground.make_terrain, only FINE detail is baked in; the broad light/dark swells are
    painted by the shader from world-space noise."""
    rng = random.Random("drifthallow-ground-" + kind)
    g = [[2] * TILE for _ in range(TILE)]
    acc = [[0] * TILE for _ in range(TILE)]
    # (dimples, glints, ripples): powder is soft and glittering; the deep drift is smooth; the
    # wind-scoured crust is rippled; the dirt kind is frozen earth showing through, speckled and dark.
    mix_by_kind = {
        "grass":  (90, 150, 26),     # open powder
        "lush":   (60, 70, 10),      # deep, smooth drift
        "meadow": (80, 110, 70),     # wind-scoured, rippled
        "dirt":   (260, 70, 6),      # frozen earth showing through
        "sand":   (50, 120, 30),     # ice-crusted shore
    }
    n_dim, n_glint, n_rip = mix_by_kind[kind]
    base = 1 if kind == "dirt" else 2
    for y in range(TILE):
        for x in range(TILE):
            g[y][x] = base
    for _ in range(n_dim):
        ground._stamp(g, [(0, 0, 1)], rng.randrange(TILE), rng.randrange(TILE))
    for _ in range(n_dim // 3):
        ground._stamp(g, [(0, 0, 1), (1, 0, 1)], rng.randrange(TILE), rng.randrange(TILE))
    for _ in range(n_glint):
        ground._stamp(g, [(0, 0, 3)], rng.randrange(TILE), rng.randrange(TILE))
    for _ in range(n_rip):
        # a wind ripple: a short pale line with its shadow just below (light from the upper left)
        x0, y0 = rng.randrange(TILE), rng.randrange(TILE)
        run = rng.randint(3, 7)
        for k in range(run):
            ground._stamp(g, [(k, 0, 3)], x0, y0)
            ground._stamp(g, [(k + 1, 1, 1)], x0, y0)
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


# Fine litter: ASCII maps in ground.py's format ('1' dark, '2' base, '3' light, '.' clear; letters from
# EXTRA below). (ramp, outlined, rows)
STRAW = ((112, 92, 64), (172, 150, 104), (222, 206, 164))
PALE_STONE = ((92, 98, 118), (140, 150, 172), (206, 216, 232))
ICE = ((120, 160, 200), (186, 220, 244), (246, 252, 255))
COLD_BARK = ((50, 46, 56), (88, 84, 96), (136, 132, 146))
SNOWCAP = ((176, 196, 222), (226, 236, 248), (255, 255, 255))
REEDF = ((100, 112, 118), (168, 182, 186), (232, 242, 244))
CONE = ((72, 48, 36), (112, 80, 56), (162, 124, 90))

DETAILS = {
    # dry grass poking up through the snow, frosted at the tips
    "snowtuft_a": (STRAW, False, [
        "..3...",
        ".32.3.",
        ".2.32.",
        "12.21.",
        "1211..",
    ]),
    "snowtuft_b": (STRAW, False, [
        ".3..3..",
        ".2.32..",
        "32.2.3.",
        "2.12.2.",
        "21121..",
    ]),
    # a pebble or two dusted with snow
    "snowpebbles": (PALE_STONE, False, [
        ".33..3",
        ".21.31",
        "......",
        "..32..",
        "..21..",
    ]),
    "snowstone": (PALE_STONE, True, [
        ".3332..",
        "332222.",
        "3222221",
        ".22111.",
    ]),
    # a tiny crystal of rime
    "rime": (ICE, False, [
        "..3..",
        ".323.",
        "32223",
        ".212.",
        "..1..",
    ]),
    "iceshard": (ICE, False, [
        "...3.",
        "..32.",
        ".322.",
        "3221.",
        ".21..",
    ]),
    # a fallen twig with snow along its top
    "snowtwig": (COLD_BARK, False, [
        "3.3....",
        ".23..3.",
        "..2232.",
        "....21.",
    ]),
    "pinecone": (CONE, False, [
        ".3.",
        "321",
        "121",
        ".1.",
    ]),
    # a pale frosted reed, for the shore of the frozen ponds
    "frostreed": (REEDF, False, [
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
    # a soft little windblown crest of snow, to break up the flat
    "snowcrest": (SNOWCAP, False, [
        "..333..",
        ".32222.",
        "3222211",
        ".11111.",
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
# A frozen pond: pale, calm, blue-white ice whose glints are the sky's last light.
water.RAMPS["ice"] = ((0.50, 0.62, 0.78), (0.67, 0.79, 0.90), (0.93, 0.97, 1.00))


def ice_tile():
    return water.make_water_tile("ice")


# ------------------------------------------------------------------ props
SNOW = ((0.62, 0.70, 0.86), (0.84, 0.90, 0.97), (1.00, 1.00, 1.00))
SNOW_SHADE = ((0.46, 0.54, 0.72), (0.62, 0.70, 0.86), (0.82, 0.88, 0.96))
ROCK = ((0.26, 0.28, 0.38), (0.42, 0.45, 0.57), (0.62, 0.66, 0.78))
BARK = ((0.20, 0.18, 0.24), (0.34, 0.32, 0.40), (0.52, 0.50, 0.60))
ICEC = ((0.45, 0.62, 0.82), (0.70, 0.86, 0.96), (0.96, 1.00, 1.00))
EARTH = ((0.10, 0.09, 0.14), (0.16, 0.14, 0.22), (0.24, 0.22, 0.32))


def _snow(c, x, y, dx, dy, r=8.0):
    c.put(x, y, lit(SNOW, dx, dy, r))


def _p_snow_drift(c):
    gy = c.h - 2
    c.ellipse(15, gy - 2, 14, 4.5, lambda x, y, dx, dy: _snow(c, x, y, dx, dy * 1.4, 9))
    c.ellipse(24, gy - 1, 8, 3.2, lambda x, y, dx, dy: _snow(c, x, y, dx, dy * 1.4, 7))


def _p_snow_rock(c):
    gy = c.h - 2
    pts = [(2, gy), (1, 9), (4, 4), (10, 2), (16, 4), (19, 9), (18, gy)]
    c.poly(pts, lambda x, y, dx, dy: c.put(x, y, lit(ROCK, dx, dy * 0.7, 9)))
    # the snow cap sits on the upper left, where the light is
    c.poly([(3, 8), (4, 4), (10, 2), (16, 4), (18, 7), (14, 6), (10, 8), (6, 7)],
           lambda x, y, dx, dy: c.put(x, y, lit(SNOW, dx, dy, 8)))
    c.ellipse(10, gy, 10, 2, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 6) if y >= gy else None)


def _p_frozen_stump(c):
    gy = c.h - 2
    c.poly([(2, gy), (3, 6), (5, 4), (11, 4), (13, 6), (14, gy)], lambda x, y, dx, dy: c.put(x, y, lit(BARK, dx, dy * 0.5, 7)))
    c.ellipse(8, 5, 5.5, 2.4, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 4))
    c.ellipse(8, gy, 8, 1.6, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 5) if y >= gy else None)


def _p_ice_spikes(c):
    gy = c.h - 2
    for cx, top, half in [(5, 6, 2.5), (10, 1, 3), (15, 8, 2.2), (8, 11, 2)]:
        c.poly([(cx - half, gy), (cx, top), (cx + half, gy)],
               lambda x, y, dx, dy: c.put(x, y, lit(ICEC, dx * 1.4, dy * 0.4, 5)))
    c.ellipse(10, gy, 9, 1.6, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 5))


def _p_snow_cairn(c):
    gy = c.h - 2
    for cx, cy, rx, ry in [(8, gy - 3, 7.2, 3.4), (8, gy - 8, 5.4, 2.8), (8, gy - 12, 3.4, 2.4)]:
        c.ellipse(cx, cy, rx, ry, lambda x, y, dx, dy: c.put(x, y, lit(ROCK, dx, dy, rx)))
        c.ellipse(cx - 0.5, cy - ry * 0.55, rx * 0.8, ry * 0.5, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 5))


def _p_hare_hollow(c):
    """The scent spot: a scoop in the snow, the shape of something small that lay very still, with a
    pale lip on the lit side. Deliberately modest: you walk past it unless you look."""
    cy = c.h // 2
    c.ellipse(11, cy + 1, 10, 4.4, lambda x, y, dx, dy: c.put(x, y, mix(SNOW_SHADE[1], SNOW_SHADE[0], 0.5 + 0.5 * (dy / 4.4)), solid=False))
    c.ellipse(11.5, cy + 2, 7.5, 2.8, lambda x, y, dx, dy: c.put(x, y, SNOW_SHADE[0], solid=False))
    c.ellipse(9, cy - 2, 6, 1.4, lambda x, y, dx, dy: c.put(x, y, SNOW[2], solid=False))


def _p_hare_den(c):
    """The den: a rounded drift with a low arched doorway at its foot (a dark half-oval, flat on the
    ground, so it reads as a burrow mouth and not an eye)."""
    gy = c.h - 2
    c.ellipse(15, gy - 1, 14, 13, lambda x, y, dx, dy: _snow(c, x, y, dx * 0.8, dy * 0.9, 12), top_only=True)
    c.ellipse(15, gy, 14, 2.6, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 11))
    c.ellipse(15, gy, 4.6, 6.4, lambda x, y, dx, dy: c.put(x, y, EARTH[1] if dy < -3 else EARTH[0]), top_only=True)
    # a frozen lip round the doorway, and a few bright crystals on the dome
    for x, y in [(10, gy - 4), (10, gy - 7), (12, gy - 9), (15, gy - 10), (18, gy - 9), (20, gy - 7), (20, gy - 4)]:
        c.put(x, y, SNOW[2])
    for x, y in [(8, gy - 9), (22, gy - 10), (13, gy - 12)]:
        c.put(x, y, ICEC[2])


def _p_dh_snow_bank(c):
    """The Lying Field's pillow: a long low bank of smooth snow to lie back against, lit along its top."""
    gy = c.h - 2
    c.ellipse(c.w / 2, gy - 3, c.w / 2 - 1, 5.5, lambda x, y, dx, dy: _snow(c, x, y, dx * 0.5, dy * 1.6, 9))
    for cx in (12, 30, 50):
        c.ellipse(cx, gy - 5, 9, 3.4, lambda x, y, dx, dy: _snow(c, x, y, dx, dy * 1.4, 7))
    c.ellipse(c.w / 2, gy, c.w / 2 - 2, 1.6, lambda x, y, dx, dy: c.put(x, y, SNOW_SHADE[1]) if y >= gy else None)


# ------------------------------------------------------------------ the owner's three yeses (2026-12-06)
WATER_D = ((0.03, 0.05, 0.12), (0.06, 0.10, 0.20), (0.14, 0.22, 0.36))
WOOD = ((0.30, 0.22, 0.18), (0.48, 0.36, 0.28), (0.66, 0.52, 0.40))
TWIG = ((0.30, 0.24, 0.22), (0.50, 0.44, 0.40), (0.86, 0.82, 0.78))


def _p_dh_ice_hole(c):
    """A round hole cut through the ice: black water with a thin bright rim of cut ice, and the shavings heaped
    beside it. The hole's middle is the sprite's middle (the prop's point)."""
    cx, cy = c.w / 2, c.h / 2
    c.ellipse(cx, cy + 0.5, 12, 5.6, lambda x, y, dx, dy: c.put(x, y, mix(ICEC[1], ICEC[2], 0.4 - 0.4 * dy / 5.6), solid=False))
    c.ellipse(cx, cy + 0.5, 10, 4.2, lambda x, y, dx, dy: c.put(x, y, WATER_D[1] if dy > -1.5 else WATER_D[0], solid=False))
    # a glint on the water, and the lit lip of the cut along the far edge
    for x in (cx - 3, cx - 2):
        c.put(x, cy, WATER_D[2], solid=False)
    for k in range(-7, 8):
        c.put(cx + k, cy - 4 + (abs(k) // 5), ICEC[2], solid=False)
    # the heap of shavings to the east
    c.ellipse(cx + 10, cy + 4, 3.6, 1.8, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 3))


def _p_dh_ice_stool(c):
    """A little three-legged wooden stool, its seat dusted with snow."""
    gy = c.h - 2
    for x0, x1 in [(2, 3), (9, 8), (6, 6)]:
        c.line((x0, gy), (x1, 4), lambda x, y, dx, dy: c.put(x, y, WOOD[0] if x0 == 6 else WOOD[1]), width=1.0)
    c.ellipse(6, 3.5, 5, 1.8, lambda x, y, dx, dy: c.put(x, y, lit(WOOD, dx, dy, 4)))
    c.ellipse(5.5, 3, 3.4, 1.0, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 3))


def _p_dh_rink_broom(c):
    """A birch broom stuck bristles-up in the snow at the edge of the swept ice."""
    gy = c.h - 2
    c.line((6, gy), (6, 10), lambda x, y, dx, dy: c.put(x, y, BARK[1] if x == 6 else BARK[2]), width=1.6)
    # a fan of loose birch twigs, bound at the bottom, splaying out and up
    for k, x in enumerate(range(0, 13, 2)):
        top = 1 + abs(x - 6) // 3 + (k % 2)
        c.line((6 + (x - 6) * 0.3, 11), (x, top), lambda px, py, dx, dy: c.put(px, py, TWIG[2] if k % 3 == 1 else TWIG[1]), width=0.8)
    c.line((4, 11), (8, 11), lambda x, y, dx, dy: c.put(x, y, SCARF[0]), width=1.0)
    c.ellipse(6, gy, 5, 1.4, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 4))


PROP_BUILDERS = {
    "snow_drift": ((30, 14), _p_snow_drift),
    "snow_rock": ((21, 17), _p_snow_rock),
    "frozen_stump": ((16, 14), _p_frozen_stump),
    "ice_spikes": ((20, 20), _p_ice_spikes),
    "snow_cairn": ((16, 24), _p_snow_cairn),
    "hare_hollow": ((22, 12), _p_hare_hollow),
    "hare_den": ((30, 22), _p_hare_den),
    "dh_snow_bank": ((64, 14), _p_dh_snow_bank),
    "dh_ice_hole": ((30, 16), _p_dh_ice_hole),
    "dh_ice_stool": ((12, 10), _p_dh_ice_stool),
    "dh_rink_broom": ((12, 28), _p_dh_rink_broom),
}


def make_prop(name):
    """(base, tint_or_None) for a Drifthallow prop. None of them has a tint layer: their colours are
    snow and stone, fixed."""
    (w, h), fn = PROP_BUILDERS[name]
    c = Canvas(w, h)
    fn(c)
    c.outline()
    return c.img, (c.tint if c.has_tint else None)


# ------------------------------------------------------------------ last night's tracks (docs/worlds/drifthallow.md)
# Flat things lying ON the snow (no outline): where a creature's line begins, and what it left where it ends.
FEATHER = ((0.42, 0.34, 0.28), (0.66, 0.56, 0.44), (0.88, 0.82, 0.70))
CONE_C = ((0.30, 0.20, 0.14), (0.46, 0.32, 0.22), (0.66, 0.50, 0.36))
FUR = ((0.74, 0.76, 0.82), (0.90, 0.92, 0.96), (1.00, 1.00, 1.00))
HIP = ((0.52, 0.10, 0.12), (0.80, 0.20, 0.18), (1.00, 0.52, 0.42))
BIRCH = ((0.56, 0.50, 0.46), (0.86, 0.82, 0.78), (0.98, 0.96, 0.92))
LEAF_G = ((0.18, 0.26, 0.24), (0.28, 0.38, 0.34), (0.40, 0.50, 0.46))


def _dent(c, cx, cy, rx, ry, deep=0):
    """A soft shadowed hollow in the snow with a pale lip on its lit (upper-left) side."""
    c.ellipse(cx, cy, rx, ry, lambda x, y, dx, dy: c.put(x, y, mix(SNOW_SHADE[1], SNOW_SHADE[0], 0.45 + 0.45 * (dy / ry)), solid=False))
    if deep:
        c.ellipse(cx + 0.5, cy + 0.6, rx * 0.6, ry * 0.55, lambda x, y, dx, dy: c.put(x, y, SNOW_SHADE[0], solid=False))
    c.ellipse(cx - rx * 0.25, cy - ry * 0.75, rx * 0.6, max(0.8, ry * 0.28), lambda x, y, dx, dy: c.put(x, y, SNOW[2], solid=False))


def _sign(c):
    """Where a night creature's line starts: a little scuffle, and its first prints going off."""
    _dent(c, 6, 6, 5, 2.6, deep=1)
    for i, (x, y) in enumerate([(12, 4), (15, 6), (18, 3), (21, 5)]):
        c.ellipse(x, y, 1.3, 0.9, lambda px, py, dx, dy: c.put(px, py, SNOW_SHADE[0], solid=False))
    for x, y in [(3, 9), (9, 2), (11, 8)]:
        c.put(x, y, SNOW[2], solid=False)


def _end_owl(c):
    """Where an owl came down to the snow and lifted off again: two fanned wing-prints, and a feather in them."""
    cx, cy = c.w // 2, c.h // 2 + 1
    for side in (-1, 1):
        for k in range(6):
            a = math.radians(200 + k * 14) if side < 0 else math.radians(-20 - k * 14)
            ex, ey = cx + math.cos(a) * 15, cy + math.sin(a) * 6 - 1
            c.line((cx + side * 2, cy), (ex, ey), lambda x, y, dx, dy: c.put(x, y, SNOW_SHADE[0 if k % 2 else 1], solid=False), width=1.4)
    _dent(c, cx, cy + 1, 4, 2.4, deep=1)
    c.line((cx - 3, cy + 4), (cx + 6, cy - 1), lambda x, y, dx, dy: c.put(x, y, FEATHER[1]), width=1.6)
    c.line((cx - 2, cy + 4), (cx + 5, cy), lambda x, y, dx, dy: c.put(x, y, FEATHER[2], solid=False), width=0.8)
    for x, y in [(cx - 1, cy + 3), (cx + 2, cy + 1), (cx + 4, cy)]:
        c.put(x, y, FEATHER[0])


def _end_squirrel(c):
    """A red squirrel's table: a stripped cone core, and its scales scattered on the snow round it."""
    _dent(c, 9, 6, 8, 3)
    c.ellipse(9, 5, 2.2, 4.0, lambda x, y, dx, dy: c.put(x, y, lit(CONE_C, dx, dy, 3)))
    for x, y in [(2, 7), (4, 3), (14, 8), (16, 4), (6, 9), (13, 2), (17, 7)]:
        c.put(x, y, CONE_C[1])
        c.put(x + 1, y, CONE_C[0])


def _end_hare(c):
    """A hare's form: the oval it lay in all night, pressed smooth, and a tuft of white fur caught at its rim."""
    _dent(c, 11, 6, 9.5, 3.6, deep=1)
    c.ellipse(17, 3.5, 2.6, 1.8, lambda x, y, dx, dy: c.put(x, y, lit(FUR, dx, dy, 2.5)))
    c.put(19, 2, FUR[2], solid=False)


def _end_deer(c):
    """Where a deer lay down for the night: a long bed melted into the snow, and a curl of birch bark it nibbled."""
    _dent(c, 15, 7, 13, 4.6, deep=1)
    c.ellipse(9, 5, 3.6, 1.6, lambda x, y, dx, dy: c.put(x, y, lit(BIRCH, dx, dy, 3)))
    for x in (7, 9, 11):
        c.put(x, 5, BIRCH[0])
    for x, y in [(23, 2), (25, 4), (4, 11), (27, 10)]:
        c.put(x, y, SNOW_SHADE[0], solid=False)


def _end_stoat(c):
    """A stoat's way in under the snow, a small dark hole, and the rosehips it kept by the door."""
    _dent(c, 9, 6, 7, 3.2)
    c.ellipse(9, 6, 2.6, 2.0, lambda x, y, dx, dy: c.put(x, y, EARTH[1] if dy < 0 else EARTH[0]))
    for x, y in [(14, 5), (16, 7), (15, 3)]:
        c.disc(x, y, 1.3, lambda px, py, dx, dy: c.put(px, py, lit(HIP, dx, dy, 1.3)))
    c.line((14, 4), (17, 1), lambda x, y, dx, dy: c.put(x, y, LEAF_G[1]), width=0.8)


TRACK_SPRITES = {
    "dh_track_sign": ((24, 12), _sign),
    "dh_end_owl": ((34, 14), _end_owl),
    "dh_end_squirrel": ((19, 12), _end_squirrel),
    "dh_end_hare": ((22, 11), _end_hare),
    "dh_end_deer": ((30, 13), _end_deer),
    "dh_end_stoat": ((19, 12), _end_stoat),
}


def make_flat(name):
    """One of the flat things lying on the snow (lightly outlined only where it is solid: the find)."""
    (w, h), fn = TRACK_SPRITES[name]
    c = Canvas(w, h)
    fn(c)
    c.outline()
    return c.img


def _i_feather(c):
    c.line((3, 13), (12, 2), lambda x, y, dx, dy: c.put(x, y, FEATHER[1]), width=2.6)
    c.line((4, 12), (11, 3), lambda x, y, dx, dy: c.put(x, y, FEATHER[2]), width=0.9)
    for x, y in [(6, 9), (8, 7), (10, 5)]:
        c.put(x + 1, y + 1, FEATHER[0])
    c.line((2, 14), (4, 12), lambda x, y, dx, dy: c.put(x, y, FEATHER[0]), width=0.8)


def _i_pinecone(c):
    c.ellipse(8, 8, 3.2, 5.6, lambda x, y, dx, dy: c.put(x, y, lit(CONE_C, dx, dy, 4)))
    for y in range(4, 13, 2):
        for x in range(6, 11, 2):
            c.put(x + (y // 2) % 2, y, CONE_C[0])
    c.line((8, 2), (8, 3), lambda x, y, dx, dy: c.put(x, y, CONE_C[0]))


def _i_hare_tuft(c):
    for cx, cy, r in [(6, 9, 3.2), (10, 8, 3.4), (8, 6, 3.0), (11, 11, 2.4)]:
        c.disc(cx, cy, r, lambda x, y, dx, dy: c.put(x, y, lit(FUR, dx, dy, r)))
    c.put(12, 4, FUR[2])
    c.put(4, 6, FUR[2])


def _i_birch_curl(c):
    c.ellipse(8, 8, 6, 3.6, lambda x, y, dx, dy: c.put(x, y, lit(BIRCH, dx, dy, 5)))
    c.ellipse(8, 8.5, 3.6, 1.6, lambda x, y, dx, dy: c.put(x, y, BIRCH[0]))
    for x in (4, 7, 10, 12):
        c.put(x, 6, (0.20, 0.18, 0.20))


def _i_rosehips(c):
    c.line((3, 3), (12, 12), lambda x, y, dx, dy: c.put(x, y, (0.30, 0.22, 0.18)), width=0.9)
    for cx, cy in [(5, 7), (9, 6), (10, 11), (6, 11)]:
        c.disc(cx, cy, 2.2, lambda x, y, dx, dy: c.put(x, y, lit(HIP, dx, dy, 2.2)))
    c.line((11, 3), (13, 1), lambda x, y, dx, dy: c.put(x, y, LEAF_G[1]))


def _i_snowball(c):
    """Not a thing you carry: the Use button's picture by a snowman's patch (a snowball with a little trail)."""
    c.ellipse(5, 12, 4, 1.4, lambda x, y, dx, dy: c.put(x, y, SNOW[0]))
    c.disc(9, 9, 5.0, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 5.0))


ITEM_ICONS = {
    "dh_owl_feather": _i_feather,
    "dh_pinecone": _i_pinecone,
    "dh_hare_tuft": _i_hare_tuft,
    "dh_birch_curl": _i_birch_curl,
    "dh_rosehips": _i_rosehips,
    "dh_snowball": _i_snowball,
}


def make_item(name):
    c = Canvas(16, 16)
    ITEM_ICONS[name](c)
    c.outline()
    return c.img


# ------------------------------------------------------------------ a snowman to build
# One row, six frames of SNOWMAN_FRAME: an untouched patch, a snowball, a big one, two stacked, three stacked, and the
# finished snowman (stone eyes and buttons, a pine-cone nose, birch-twig arms, a scarf). The feet are at SNOWMAN_FOOT.
SNOWMAN_FRAME = (32, 48)
SNOWMAN_FOOT = (16, 46)
SNOWMAN_HEAD_TOP = (16, 8)   # where a topper sits (its own TOPPER_AT)
SCARF = ((0.46, 0.12, 0.16), (0.70, 0.22, 0.24), (0.90, 0.42, 0.40))
STONE = ((0.12, 0.12, 0.16), (0.20, 0.20, 0.26), (0.34, 0.34, 0.42))


def _ball(c, cx, cy, r):
    c.disc(cx, cy, r, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, r))


def _snowman_frame(stage):
    c = Canvas(*SNOWMAN_FRAME)
    fx, fy = SNOWMAN_FOOT
    if stage == 0:
        # a smooth patch of untouched snow, a little raised, with a bright lip: the right snow for a snowman
        c.ellipse(fx, fy - 2, 13, 3.4, lambda x, y, dx, dy: c.put(x, y, mix(SNOW[1], SNOW[2], 0.5 - 0.5 * dy / 3.4), solid=False))
        c.ellipse(fx - 3, fy - 3.5, 7, 1.1, lambda x, y, dx, dy: c.put(x, y, SNOW[2], solid=False))
        return c.img   # no outline: it lies on the snow
    # the shadow it stands in
    c.ellipse(fx, fy - 0.5, 12, 2.2, lambda x, y, dx, dy: c.put(x, y, SNOW_SHADE[0], solid=False))
    if stage == 1:
        _ball(c, fx, fy - 5, 5)
    else:
        _ball(c, fx, fy - 10, 10)
    if stage >= 3:
        _ball(c, fx, fy - 23, 7.5)
    if stage >= 4:
        _ball(c, fx, fy - 33, 5.5)
    if stage >= 5:
        # birch-twig arms, out and up from the middle
        for side in (-1, 1):
            c.line((fx + side * 6, fy - 25), (fx + side * 13, fy - 31), lambda x, y, dx, dy: c.put(x, y, TWIG[1]), width=1.0)
            c.line((fx + side * 11, fy - 29), (fx + side * 13, fy - 27), lambda x, y, dx, dy: c.put(x, y, TWIG[0]), width=1.0)
        # a scarf at the neck, one end hanging
        c.ellipse(fx, fy - 27.5, 5.6, 1.5, lambda x, y, dx, dy: c.put(x, y, lit(SCARF, dx, dy, 4)))
        c.line((fx + 3, fy - 27), (fx + 4, fy - 22), lambda x, y, dx, dy: c.put(x, y, SCARF[1]), width=1.6)
        # stone eyes, a pine-cone nose, stone buttons
        for x in (fx - 2, fx + 1):
            c.put(x, fy - 34, STONE[0])
        c.put(fx, fy - 32, (0.86, 0.52, 0.26))
        c.put(fx + 1, fy - 32, (0.70, 0.38, 0.18))
        c.put(fx + 2, fy - 32, CONE_C[1])
        c.put(fx - 1, fy - 31, STONE[0])   # a small smile of pebbles
        c.put(fx, fy - 30, STONE[0])
        c.put(fx + 1, fy - 30, STONE[0])
        c.put(fx + 2, fy - 31, STONE[0])
        for y in (fy - 24, fy - 20, fy - 13):
            c.put(fx, y, STONE[1])
    c.outline()
    return c.img


def snowman_atlas():
    w, h = SNOWMAN_FRAME
    img = Image.new("RGBA", (w * 6, h), (0, 0, 0, 0))
    for s in range(6):
        img.alpha_composite(_snowman_frame(s), (w * s, 0))
    return img


# What a companion gives the snowman as it is finished, one frame each (TOPPER_FRAME), drawn with TOPPER_AT on the
# snowman's SNOWMAN_HEAD_TOP: snow ears shaped like its own (their insides its colour), a twig crest from a bird, a
# pine sprig for a hat otherwise. In this order: fox, rabbit, cat, wolf, bird, sprig.
TOPPER_FRAME = (20, 14)
TOPPER_AT = (10, 13)
TOPPERS = ["fox", "rabbit", "cat", "wolf", "bird", "sprig"]
INNER = {"fox": (0.86, 0.46, 0.24), "rabbit": (0.94, 0.66, 0.70), "cat": (0.56, 0.56, 0.62), "wolf": (0.46, 0.52, 0.64)}


def _ear(c, base_l, base_r, tip, inner):
    c.poly([base_l, tip, base_r], lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 3))
    mx, my = (base_l[0] + base_r[0]) / 2, (base_l[1] + base_r[1]) / 2
    c.poly([(mx - 1, my), ((mx + tip[0]) / 2 + (tip[0] - mx) * 0.2, (my + tip[1]) / 2), (mx + 1, my)],
           lambda x, y, dx, dy: c.put(x, y, inner))


def _topper(kind):
    c = Canvas(*TOPPER_FRAME)
    ax, ay = TOPPER_AT
    if kind in ("fox", "cat", "wolf"):
        h, w = {"fox": (7, 3), "cat": (5, 2.5), "wolf": (8, 3.4)}[kind]
        for side in (-1, 1):
            bx = ax + side * 3.5
            _ear(c, (bx - w, ay), (bx + w, ay), (bx + side * 1.2, ay - h), INNER[kind])
    elif kind == "rabbit":
        for side in (-1, 1):
            bx = ax + side * 2.5
            c.ellipse(bx + side * 0.8, ay - 6, 1.8, 6.4, lambda x, y, dx, dy: _snow(c, x, y, dx, dy, 3))
            c.ellipse(bx + side * 0.8, ay - 5.5, 0.7, 4.4, lambda x, y, dx, dy: c.put(x, y, INNER["rabbit"]))
    elif kind == "bird":
        for k, (dx_, top) in enumerate([(-3, 6), (0, 9), (3, 7)]):
            c.line((ax, ay), (ax + dx_, ay - top), lambda x, y, dx, dy: c.put(x, y, TWIG[1] if k != 1 else TWIG[2]), width=0.9)
    else:
        c.line((ax - 6, ay - 1), (ax + 5, ay - 3), lambda x, y, dx, dy: c.put(x, y, BARK[1]), width=1.0)
        for k in range(5):
            x0 = ax - 5 + k * 2.4
            c.line((x0, ay - 1.5 - k * 0.2), (x0 + 1.5, ay - 4.5 - k * 0.2), lambda x, y, dx, dy: c.put(x, y, LEAF_G[1 + (k % 2)]), width=1.0)
    c.outline()
    return c.img


def topper_atlas():
    w, h = TOPPER_FRAME
    img = Image.new("RGBA", (w * len(TOPPERS), h), (0, 0, 0, 0))
    for i, k in enumerate(TOPPERS):
        img.alpha_composite(_topper(k), (w * i, 0))
    return img


# ------------------------------------------------------------------ preview
def preview(path, scale=3):
    """A contact sheet: every tree, understory, prop, the ice tile and the litter on a snow backdrop."""
    bg = (150, 168, 204, 255)
    items = []
    for spec in list(GROVE.values()) + list(GREAT.values()) + list(UNDERSTORY.values()):
        t, cnp = tree_parts(spec)
        im = cnp.copy() if t is None else t.copy()
        if t is not None:
            im.alpha_composite(cnp)
        items.append(im)
    for name in PROP_BUILDERS:
        items.append(make_prop(name)[0])
    for name in TRACK_SPRITES:
        items.append(make_flat(name))
    for name in ITEM_ICONS:
        items.append(make_item(name))
    atlas, _ = detail_atlas()
    items.append(atlas)
    items.append(ice_tile())
    pad = 8
    w = sum(i.width + pad for i in items[:14]) + pad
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
