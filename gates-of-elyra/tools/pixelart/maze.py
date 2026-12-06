"""
Pixel art for LIVING IN THE MAZE (docs/worlds/maze.md): the hedge maze's own things, in the same leafy greens as its
walls (hedge.py) so they read as cut from the same hedge.

  * topiary_atlas(): the dead ends' topiary. Columns: an overgrown block, then a cat, fox, rabbit, bird and wolf
    clipped out of hedge (the companion's own shapes, from the daemon side views in directions.py, so a topiary fox
    is the very fox your companion wears). Rows: crisp (just clipped), soft (a few hours on), shaggy (most of a day).
    Every frame stands on a low clipped box, its foot at FOOT.
  * props (the props.py convention, prop_<type>_base.png, feet at the bottom row less 8): the gardeners' board, the
    reel of twine on its post, the Mount (a grassy mound with a path winding up it) and a bench.
  * sprig_atlas(): what grows out of the hedge tops through the week: a shoot, a taller shoot, honeysuckle in bud, in
    flower, a pink dog-rose, a white one.
  * icons: the clippings (an item), the twine and a paw (the Use button's pictures).

No randomness that isn't seeded: re-running reproduces every pixel. Baked by gates-of-elyra/tools/gen_maze.py.
"""

import math
import random

from PIL import Image

from directions import SIDE_MAPS, BIRD_DIAG
from hedge import make_hedge_tile, TILE

LEAF_TILE = make_hedge_tile()
OUTLINE = (24, 40, 22, 255)

FRAME_W, FRAME_H = 48, 60
FOOT = (24, 56)                 # the frame's foot (where it stands on the ground)
SHAPES = ["block", "cat", "fox", "rabbit", "bird", "wolf"]
STAGES = ["crisp", "soft", "shaggy"]


def _rgb(c):
    return tuple(round(v * 255) for v in c)


def _leaf(x, y, shade=1.0):
    r, g, b, _ = LEAF_TILE.getpixel((x % TILE, y % TILE))
    return (min(255, round(r * shade)), min(255, round(g * shade)), min(255, round(b * shade)), 255)


# ── masks ────────────────────────────────────────────────────────────────────────────────────────────────

def _map_mask(rows):
    return {(x, y) for y, row in enumerate(rows) for x, ch in enumerate(row) if ch != "."}


def _scale(mask, k):
    """Nearest-neighbour scale of a pixel set by k (>= 1, may be fractional)."""
    if not mask:
        return set()
    w = max(x for x, _ in mask) + 1
    h = max(y for _, y in mask) + 1
    out = set()
    for y in range(int(h * k) + 1):
        for x in range(int(w * k) + 1):
            if (int(x / k), int(y / k)) in mask:
                out.add((x, y))
    return out


def _close(mask):
    """Fill one-pixel notches, so a clipped shape reads as a solid lump of leaves."""
    out = set(mask)
    xs = [x for x, _ in mask]
    ys = [y for _, y in mask]
    for y in range(min(ys) - 1, max(ys) + 2):
        for x in range(min(xs) - 1, max(xs) + 2):
            if (x, y) in mask:
                continue
            n = sum((x + dx, y + dy) in mask for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if n >= 3:
                out.add((x, y))
    return out


def _place(mask, foot_y, cx):
    """Move a mask so its bottom row sits on foot_y and it's centred on cx."""
    xs = [x for x, _ in mask]
    ys = [y for _, y in mask]
    dx = cx - (min(xs) + max(xs) + 1) // 2
    dy = foot_y - max(ys)
    return {(x + dx, y + dy) for x, y in mask}


def _shaggy(mask, amount, rng):
    """Grow leaves out of a clipped shape: `amount` 0 (crisp) .. 2 (shaggy). Sprigs stick out mostly upward and to
    the sides, the way a hedge grows toward the light."""
    out = set(mask)
    for step in range(amount):
        edge = []
        for (x, y) in out:
            for dx, dy in ((1, 0), (-1, 0), (0, -1), (0, 1), (1, -1), (-1, -1)):
                p = (x + dx, y + dy)
                if p not in out:
                    edge.append((p, dy))
        grow = set()
        for p, dy in edge:
            chance = 0.30 + 0.12 * step + (0.12 if dy < 0 else (-0.2 if dy > 0 else 0.0))
            if rng.random() < chance:
                grow.add(p)
        out |= grow
    if amount >= 2:
        # a few long sprigs poking up out of the top
        tops = sorted(out, key=lambda p: p[1])[: max(4, len(out) // 30)]
        for (x, y) in rng.sample(tops, min(len(tops), 6)):
            for k in range(1, rng.randint(2, 4)):
                out.add((x + (k // 2) * rng.choice((-1, 1)), y - k))
    return out


def _animal_mask(shape):
    if shape == "bird":
        m = _map_mask(BIRD_DIAG)
        return _close(_scale(m, 2.0))
    m = _map_mask(SIDE_MAPS[shape])
    k = {"cat": 1.5, "fox": 1.35, "rabbit": 1.5, "wolf": 1.25}[shape]
    return _close(_scale(m, k))


def _block_mask():
    m = set()
    for y in range(26):
        for x in range(28):
            # a big rounded cube of hedge
            cx, cy = x - 13.5, y - 12.5
            if (abs(cx) / 14.0) ** 4 + (abs(cy) / 13.0) ** 4 <= 1.0:
                m.add((x, y))
    return m


# ── painting ─────────────────────────────────────────────────────────────────────────────────────────────

def _paint(img, mask, ox, oy, dark=False):
    """Paint a leaf mask lit from above-left: sun-caught where open to the sky, shaded under, a dark outline."""
    px = img.load()
    for (x, y) in mask:
        shade = 1.0
        if (x, y - 1) not in mask:
            shade = 1.18
        elif (x, y + 1) not in mask or (x, y + 2) not in mask:
            shade = 0.70
        elif (x - 1, y) not in mask:
            shade = 1.06
        elif (x + 1, y) not in mask:
            shade = 0.84
        if dark:
            shade *= 0.80
        X, Y = x + ox, y + oy
        if 0 <= X < img.width and 0 <= Y < img.height:
            px[X, Y] = _leaf(X, Y, shade)
    for (x, y) in mask:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            p = (x + dx, y + dy)
            if p in mask:
                continue
            X, Y = p[0] + ox, p[1] + oy
            if 0 <= X < img.width and 0 <= Y < img.height and px[X, Y][3] == 0:
                px[X, Y] = OUTLINE


def _plinth(img, rng, shag):
    """The low clipped box every topiary grows out of, with a soft shadow on the ground under it."""
    px = img.load()
    fx, fy = FOOT
    for y in range(fy - 2, fy + 3):
        for x in range(fx - 17, fx + 18):
            d = ((x - fx) / 17.0) ** 2 + ((y - fy) / 2.6) ** 2
            if d <= 1.0 and 0 <= x < img.width and 0 <= y < img.height:
                px[x, y] = (20, 34, 18, 90)
    box = {(x, y) for x in range(-12, 12) for y in range(-9, 0)}
    box = _shaggy(box, shag, rng) if shag else box
    box = {(x, y) for (x, y) in box if y < 1}
    _paint(img, box, fx, fy - 1, dark=True)


def topiary_frame(shape, stage):
    rng = random.Random(SHAPES.index(shape) * 31 + stage * 7 + 5)
    img = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
    shag = stage  # 0 crisp, 1 soft, 2 shaggy
    _plinth(img, rng, min(shag, 1))
    if shape == "block":
        body = _shaggy(_block_mask(), 2, rng)
    else:
        body = _shaggy(_animal_mask(shape), shag, rng)
    body = _place(body, FOOT[1] - 10, FOOT[0])
    _paint(img, body, 0, 0)
    if shape != "block" and stage == 0:
        # freshly clipped: a few cut leaves still lying on the box
        px = img.load()
        for _ in range(5):
            x = FOOT[0] + rng.randint(-11, 10)
            y = FOOT[1] - rng.randint(9, 10)
            if px[x, y][3] > 0:
                px[x, y] = _rgb((0.56, 0.74, 0.40)) + (255,)
    return img


def topiary_atlas():
    atlas = Image.new("RGBA", (FRAME_W * len(SHAPES), FRAME_H * len(STAGES)), (0, 0, 0, 0))
    for r, _st in enumerate(STAGES):
        for c, sh in enumerate(SHAPES):
            atlas.alpha_composite(topiary_frame(sh, r), (c * FRAME_W, r * FRAME_H))
    return atlas


# ── props ────────────────────────────────────────────────────────────────────────────────────────────────

WOOD = ((0.36, 0.24, 0.16), (0.52, 0.36, 0.24), (0.66, 0.50, 0.34))
STONE = ((0.46, 0.46, 0.42), (0.62, 0.62, 0.56), (0.76, 0.76, 0.70))


def _rect(px, x0, y0, x1, y1, col):
    for y in range(y0, y1):
        for x in range(x0, x1):
            px[x, y] = col


def make_board():
    img = Image.new("RGBA", (22, 30), (0, 0, 0, 0))
    px = img.load()
    d, b, l = (_rgb(c) + (255,) for c in WOOD)
    _rect(px, 4, 12, 6, 30, d)
    _rect(px, 16, 12, 18, 30, d)
    _rect(px, 1, 3, 21, 16, OUTLINE)
    _rect(px, 2, 4, 20, 15, (52, 58, 50, 255))       # a slate, chalked
    for y, (a, z) in ((6, (4, 15)), (8, (4, 18)), (10, (4, 12)), (12, (4, 16))):
        for x in range(a, z):
            if (x * 7 + y * 3) % 5:
                px[x, y] = (214, 218, 200, 255)
    _rect(px, 1, 2, 21, 3, b)
    _rect(px, 1, 16, 21, 17, d)
    return img


def make_reel():
    img = Image.new("RGBA", (18, 32), (0, 0, 0, 0))
    px = img.load()
    d, b, l = (_rgb(c) + (255,) for c in WOOD)
    _rect(px, 7, 4, 11, 31, d)          # the post
    _rect(px, 8, 4, 10, 31, b)
    _rect(px, 6, 3, 12, 5, l)
    # the reel on its spindle, wound with jute twine
    twine = ((150, 118, 74, 255), (196, 162, 108, 255), (226, 200, 146, 255))
    for y in range(10, 22):
        for x in range(2, 16):
            dx, dy = (x - 8.5) / 6.5, (y - 15.5) / 6.0
            if dx * dx + dy * dy <= 1.0:
                ring = (y + (x // 3)) % 3
                px[x, y] = twine[0] if dy > 0.55 else twine[1 + (ring == 0)]
    for y in range(10, 22):
        for x in range(1, 17):
            if px[x, y][3] == 0 and any(0 <= x + a < 18 and px[x + a, y + c][3] and px[x + a, y + c] != d and px[x + a, y + c] != b
                                         for a, c in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = OUTLINE
    _rect(px, 7, 14, 11, 17, d)         # the spindle's cap
    # the loose end, hanging down
    for y in range(21, 28):
        px[14 if y < 25 else 15, y] = twine[1]
    return img


def make_bench():
    img = Image.new("RGBA", (26, 16), (0, 0, 0, 0))
    px = img.load()
    d, b, l = (_rgb(c) + (255,) for c in STONE)
    _rect(px, 3, 9, 7, 16, d)
    _rect(px, 19, 9, 23, 16, d)
    _rect(px, 0, 4, 26, 10, OUTLINE)
    _rect(px, 1, 5, 25, 9, b)
    _rect(px, 1, 5, 25, 6, l)
    for x in (6, 13, 19):
        px[x, 7] = d
    # a little moss on the seat
    for x, y in ((3, 6), (4, 6), (21, 7), (22, 6)):
        px[x, y] = (98, 140, 74, 255)
    return img


def make_mount():
    """The Mount: a grassy mound with a gravel path spiralling up to a little flat top. Seen from above at the game's
    slant, so it's a wide ellipse, lit on its upper-left."""
    W, H = 80, 58
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    cx, cy = W / 2.0, 30.0
    rx, ry = 38.0, 24.0
    grass = [(70, 112, 58), (88, 134, 70), (110, 158, 84), (134, 180, 98)]
    path = (176, 160, 124, 255)
    path_d = (140, 124, 94, 255)
    for y in range(H):
        for x in range(W):
            dx, dy = (x - cx) / rx, (y - cy) / ry
            r = math.sqrt(dx * dx + dy * dy)
            if r > 1.0:
                # its skirt: a soft shadow on the ground to the lower right
                sx, sy = (x - cx - 3) / (rx + 2), (y - cy - 5) / (ry + 2)
                if sx * sx + sy * sy <= 1.0:
                    px[x, y] = (24, 38, 22, 70)
                continue
            h = 1.0 - r                       # height on the mound
            light = 0.55 + 0.45 * h - 0.35 * (dx + dy) * 0.5
            k = 0 if light < 0.45 else (1 if light < 0.72 else (2 if light < 0.95 else 3))
            if (x * 3 + y * 5) % 7 == 0 and k > 0:
                k -= 1
            px[x, y] = grass[k] + (255,)
    # the spiral path: two turns from the foot (south-west) up to the top
    turns = 2.1
    n = 420
    for i in range(n):
        t = i / (n - 1)
        a = math.pi * 0.85 + t * turns * 2 * math.pi
        rr = 0.92 * (1.0 - t) + 0.16 * t
        x = cx + math.cos(a) * rx * rr
        y = cy + math.sin(a) * ry * rr
        for ox, oy in ((0, 0), (1, 0), (0, 1)):
            X, Y = int(x) + ox, int(y) + oy
            if 0 <= X < W and 0 <= Y < H and px[X, Y][3] == 255:
                px[X, Y] = path_d if oy == 1 else path
    # the flat top, a little gravel circle
    for y in range(H):
        for x in range(W):
            dx, dy = (x - cx) / 9.0, (y - cy) / 6.0
            if dx * dx + dy * dy <= 1.0:
                px[x, y] = path if (x + y) % 5 else path_d
    # the outline
    for y in range(H):
        for x in range(W):
            if px[x, y][3] == 255:
                continue
            dx, dy = (x - cx) / (rx + 1), (y - cy) / (ry + 1)
            if dx * dx + dy * dy <= 1.0:
                px[x, y] = (40, 66, 36, 255)
    return img


PROP_BUILDERS = {"mz_board": make_board, "mz_reel": make_reel, "mz_bench": make_bench, "mz_mount": make_mount}


def make_prop(name):
    return PROP_BUILDERS[name](), None


# ── the week's growth on the hedge tops ──────────────────────────────────────────────────────────────────

SPRIG = 10
SPRIGS = ["shoot", "shoot_tall", "honeysuckle_bud", "honeysuckle", "rose_pink", "rose_white"]


def _sprig(kind):
    img = Image.new("RGBA", (SPRIG, SPRIG), (0, 0, 0, 0))
    px = img.load()
    g1, g2 = (58, 104, 50, 255), (112, 164, 80, 255)
    if kind in ("shoot", "shoot_tall"):
        h = 4 if kind == "shoot" else 7
        for k in range(h):
            px[5 - (k // 3) % 2, 9 - k] = g2 if k > h // 2 else g1
        px[6, 9 - h + 1] = g2
        px[3, 9 - h // 2] = g2
        return img
    # a twist of leaves
    for x, y in ((3, 8), (4, 8), (5, 7), (6, 8), (6, 7), (4, 7)):
        px[x, y] = g1
    if kind == "honeysuckle_bud":
        for x, y in ((4, 5), (5, 4), (6, 5)):
            px[x, y] = (236, 210, 150, 255)
        px[5, 6] = g2
        return img
    if kind == "honeysuckle":
        cream, gold = (250, 238, 196, 255), (240, 196, 96, 255)
        for x, y in ((3, 4), (4, 3), (5, 2), (6, 3), (7, 4), (4, 5), (6, 5)):
            px[x, y] = cream
        for x, y in ((5, 4), (5, 5)):
            px[x, y] = gold
        px[2, 5] = cream
        return img
    petal = (240, 150, 170, 255) if kind == "rose_pink" else (250, 246, 236, 255)
    edge = (196, 96, 120, 255) if kind == "rose_pink" else (206, 200, 186, 255)
    for x, y in ((4, 3), (5, 3), (3, 4), (6, 4), (3, 5), (6, 5), (4, 6), (5, 6)):
        px[x, y] = petal
    for x, y in ((4, 2), (2, 5), (7, 5), (5, 7)):
        px[x, y] = edge
    px[4, 4] = px[5, 5] = (246, 214, 90, 255)
    px[5, 4] = px[4, 5] = (246, 214, 90, 255)
    return img


def sprig_atlas():
    atlas = Image.new("RGBA", (SPRIG * len(SPRIGS), SPRIG), (0, 0, 0, 0))
    for i, k in enumerate(SPRIGS):
        atlas.alpha_composite(_sprig(k), (i * SPRIG, 0))
    return atlas


# ── icons ────────────────────────────────────────────────────────────────────────────────────────────────

def make_clippings():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    rng = random.Random(0xC1)
    m = set()
    for _ in range(26):
        x, y = rng.randint(3, 12), rng.randint(5, 13)
        m |= {(x, y), (x + 1, y), (x, y - 1)}
    m = {(x, y) for x, y in m if 1 <= x < 15 and 2 <= y < 15}
    _paint(img, m, 0, 0)
    px = img.load()
    for x, y in ((7, 3), (8, 2), (11, 4)):   # a few loose leaves on top
        px[x, y] = (112, 164, 80, 255)
    return img


def make_twine_icon():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    tw = ((150, 118, 74, 255), (206, 172, 116, 255), (232, 208, 154, 255))
    for y in range(3, 13):
        for x in range(2, 13):
            dx, dy = (x - 7.0) / 5.2, (y - 7.5) / 4.8
            if dx * dx + dy * dy <= 1.0:
                px[x, y] = tw[1 + ((x + y) % 3 == 0)] if dy < 0.55 else tw[0]
    for x, y in ((12, 10), (13, 11), (13, 12), (14, 13), (14, 14)):
        px[x, y] = tw[1]
    return img


def make_paw_icon():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    c = (236, 226, 206, 255)
    for y in range(16):
        for x in range(16):
            if ((x - 7.5) / 3.6) ** 2 + ((y - 10.5) / 3.0) ** 2 <= 1.0:
                px[x, y] = c
    for tx, ty in ((3.5, 5.5), (6.5, 3.5), (9.5, 3.5), (12, 5.5)):
        for y in range(16):
            for x in range(16):
                if (x - tx) ** 2 + (y - ty) ** 2 <= 2.1:
                    px[x, y] = c
    return img


ITEMS = {"mz_clippings": make_clippings}
ICONS = {"mz_twine": make_twine_icon, "mz_paw": make_paw_icon}


def preview(path, scale=4):
    parts = [topiary_atlas(), sprig_atlas()] + [b() for b in PROP_BUILDERS.values()] + \
            [f() for f in list(ITEMS.values()) + list(ICONS.values())]
    w = sum(p.width for p in parts) + 8 * len(parts)
    h = max(p.height for p in parts)
    sheet = Image.new("RGBA", (w, h), (96, 132, 84, 255))
    x = 0
    for p in parts:
        sheet.alpha_composite(p, (x, 0))
        x += p.width + 8
    sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST).save(path)
