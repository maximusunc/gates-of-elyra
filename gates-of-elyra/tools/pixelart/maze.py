"""
The Maze's small pictures for the HUD and the bag (docs/worlds/maze.md): the hedge clippings (an item), and the Use button's
twine and paw. The world itself is embroidered: tools/threadart/maze.py.

Re-running reproduces every pixel. Baked by gates-of-elyra/tools/gen_maze.py.
"""

import random

from PIL import Image

from hedge import make_hedge_tile, TILE

LEAF_TILE = make_hedge_tile()
OUTLINE = (24, 40, 22, 255)


def _leaf(x, y, shade=1.0):
    r, g, b, _ = LEAF_TILE.getpixel((x % TILE, y % TILE))
    return (min(255, round(r * shade)), min(255, round(g * shade)), min(255, round(b * shade)), 255)


# ── masks ────────────────────────────────────────────────────────────────────────────────────────────────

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
