"""
Pixel art for KEEPING THE SANCTUARY (docs/worlds/the-ruin.md): the Ruin's own small things, in its worn greys and old
iron, warm only where a flame is.

  * sconce_atlas(): a wall sconce, an iron bracket holding a shallow bowl. Frames: cold (ash in the bowl), burning low
    (a small blue-rooted flame), burning (a tall flame). 16x24 each, the bracket's foot at the bottom.
  * lily_atlas(): a grove-lily. Frames: closed (a pale bud), half open, open (six white petals round a gold heart), and
    picked (just the stem and leaves). 12x16 each, its foot at the bottom.
  * the Wardens' tally stone (a long stone scored in pairs of marks), a stone bench, and a fallen stone to sit on.
  * icons: a stick of charcoal, a rubbing (a sheet with a grey impression), a grove-lily (items), and a mote of flame
    (the Use button's picture for sending the flame).

No randomness that isn't seeded: re-running reproduces every pixel. Baked by gates-of-elyra/tools/gen_the_ruin.py.
"""

import random

from PIL import Image

STONE = [(70, 70, 66, 255), (98, 98, 92, 255), (124, 124, 116, 255), (150, 148, 138, 255), (176, 172, 160, 255)]
IRON = [(30, 28, 30, 255), (52, 48, 50, 255), (78, 72, 70, 255), (104, 96, 90, 255)]
OUTLINE = (24, 22, 24, 255)
FLAME = [(140, 60, 30, 255), (220, 110, 40, 255), (250, 170, 60, 255), (255, 222, 120, 255), (255, 246, 210, 255)]
ASH = [(60, 58, 58, 255), (92, 88, 86, 255), (120, 116, 112, 255)]

SCONCE_W, SCONCE_H = 16, 24
LILY_W, LILY_H = 12, 16


def _blank(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def _outline(img):
    """A one-pixel dark outline round everything opaque (only on transparent pixels)."""
    px = img.load()
    w, h = img.size
    edge = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] != 0 and px[nx, ny] != OUTLINE:
                    edge.append((x, y))
                    break
    for x, y in edge:
        px[x, y] = OUTLINE
    return img


# ── the sconce ───────────────────────────────────────────────────────────────────────────────────────────

def _sconce(stage):
    img = _blank(SCONCE_W, SCONCE_H)
    px = img.load()
    # the wall plate and the bracket arm
    for y in range(13, 22):
        for x in range(6, 10):
            px[x, y] = IRON[1] if x in (6, 9) else IRON[2]
    px[7, 15] = px[8, 15] = IRON[3]
    px[7, 19] = px[8, 19] = IRON[0]
    for y in range(11, 14):
        px[7, y] = px[8, y] = IRON[2]
    # the bowl
    for x in range(3, 13):
        px[x, 10] = IRON[3] if x in (4, 5, 6) else IRON[2]
    for x in range(4, 12):
        px[x, 11] = IRON[1]
    for x in range(5, 11):
        px[x, 12] = IRON[0]
    if stage == "cold":
        for x in range(4, 12):
            px[x, 9] = ASH[(x * 3) % 3]
        px[6, 8] = px[9, 8] = ASH[1]
    else:
        tall = 9 if stage == "lit" else 5
        for x in range(4, 12):
            px[x, 9] = FLAME[1]
        for i in range(tall):
            y = 8 - i
            half = max(0, round(3.2 * (1.0 - i / tall) ** 0.8))
            for x in range(8 - half, 8 + half):
                t = abs(x - 7.5) / max(1.0, half)
                k = 4 if t < 0.35 and i < tall - 2 else (3 if t < 0.7 else 2)
                if i >= tall - 2:
                    k = 2
                px[x, y] = FLAME[k]
        if stage == "low":
            px[7, 8] = px[8, 8] = (120, 150, 230, 255)   # a blue root: it's burning down
    return _outline(img)


def sconce_atlas():
    atlas = _blank(SCONCE_W * 3, SCONCE_H)
    for i, st in enumerate(("cold", "low", "lit")):
        atlas.alpha_composite(_sconce(st), (i * SCONCE_W, 0))
    return atlas


# ── the grove-lily ───────────────────────────────────────────────────────────────────────────────────────

LEAF = [(54, 92, 60, 255), (78, 128, 80, 255), (112, 160, 104, 255)]
PETAL = [(196, 200, 190, 255), (232, 234, 224, 255), (252, 252, 244, 255)]
HEART = (238, 200, 92, 255)


def _lily(stage):
    img = _blank(LILY_W, LILY_H)
    px = img.load()
    for y in range(8, 16):
        px[6, y] = LEAF[1]
    for x, y in ((4, 13), (3, 12), (2, 12), (5, 14), (8, 12), (9, 11), (10, 11), (7, 13)):
        px[x, y] = LEAF[2] if y < 12 else LEAF[1]
    if stage == "closed":
        for y in range(4, 9):
            for x in range(5, 8):
                px[x, y] = PETAL[0] if x == 5 else PETAL[1]
        px[6, 3] = PETAL[1]
    elif stage == "half":
        for y in range(4, 9):
            for x in range(4, 9):
                if abs(x - 6) <= 1 + (y - 4) // 3:
                    px[x, y] = PETAL[1] if x != 4 else PETAL[0]
        px[3, 4] = px[9, 4] = PETAL[1]
        px[6, 6] = HEART
    elif stage == "open":
        for x, y in ((6, 2), (6, 3), (5, 3), (7, 3), (2, 5), (3, 5), (3, 6), (10, 5), (9, 5), (9, 6),
                     (3, 8), (4, 8), (4, 7), (9, 8), (8, 8), (8, 7), (5, 4), (7, 4), (4, 5), (8, 5), (4, 6), (8, 6),
                     (5, 7), (7, 7), (6, 8)):
            px[x, y] = PETAL[2] if y < 5 else PETAL[1]
        for x, y in ((5, 5), (6, 5), (7, 5), (5, 6), (7, 6), (6, 7)):
            px[x, y] = PETAL[2]
        px[6, 6] = HEART
        px[6, 5] = HEART
    return _outline(img)


def lily_atlas():
    atlas = _blank(LILY_W * 4, LILY_H)
    for i, st in enumerate(("closed", "half", "open", "picked")):
        atlas.alpha_composite(_lily(st), (i * LILY_W, 0))
    return atlas


# ── stones ───────────────────────────────────────────────────────────────────────────────────────────────

def _stone_block(w, h, top, seed):
    """A worn stone block: a lighter top face `top` px deep, the front face below, speckled."""
    img = _blank(w, h)
    px = img.load()
    rng = random.Random(seed)
    for y in range(h):
        for x in range(w):
            if (x in (0, w - 1)) and (y in (0, h - 1)):
                continue
            c = STONE[3] if y < top else STONE[1]
            if y == top:
                c = STONE[4]
            if rng.random() < 0.12:
                c = STONE[2] if y < top else STONE[0]
            px[x, y] = c
    return img


def make_tally():
    img = _blank(44, 34)
    body = _stone_block(40, 30, 6, 0x7A11)
    img.alpha_composite(body, (2, 2))
    px = img.load()
    # rows of marks scored in pairs, the oldest worn faint
    for row, y0 in enumerate((12, 19, 26)):
        x = 6
        while x < 38:
            c = STONE[0] if row < 2 else STONE[2]
            for dy in range(5):
                px[x, y0 + dy] = c
                px[x + 2, y0 + dy] = c
            x += 6
    return _outline(img)


def make_bench():
    img = _blank(40, 18)
    seat = _stone_block(36, 7, 3, 0xBE1C)
    img.alpha_composite(seat, (2, 2))
    px = img.load()
    for lx in (5, 30):
        for y in range(9, 16):
            for x in range(lx, lx + 5):
                px[x, y] = STONE[1] if x > lx else STONE[0]
    return _outline(img)


def make_seat_stone():
    img = _blank(30, 18)
    body = _stone_block(26, 14, 5, 0x5EA7)
    img.alpha_composite(body, (2, 2))
    px = img.load()
    for x, y in ((6, 9), (7, 10), (8, 10), (9, 11), (18, 4), (19, 5)):   # an old crack and a chip
        px[x, y] = STONE[0]
    for x, y in ((3, 13), (4, 14), (22, 3), (23, 3)):                     # a little moss
        px[x, y] = LEAF[1]
    return _outline(img)


PROPS = {"ru_tally": make_tally, "ru_bench": make_bench, "ru_seat_stone": make_seat_stone}


# ── icons ────────────────────────────────────────────────────────────────────────────────────────────────

def make_charcoal():
    img = _blank(16, 16)
    px = img.load()
    for i in range(10):
        x, y = 3 + i, 12 - i
        for d in (-1, 0, 1):
            if 0 <= y + d < 16:
                px[x, y + d] = (34, 32, 36, 255) if d != -1 else (70, 66, 72, 255)
    px[12, 2] = px[13, 2] = (110, 104, 110, 255)
    return _outline(img)


def make_rubbing():
    img = _blank(16, 16)
    px = img.load()
    for y in range(2, 15):
        for x in range(3, 13):
            px[x, y] = (232, 224, 204, 255) if (x + y) % 7 else (220, 212, 192, 255)
    for y in range(4, 13):
        for x in range(5, 11):
            if (x * 5 + y * 3) % 4 and abs(x - 7.5) + abs(y - 8) < 5:
                px[x, y] = (96, 94, 98, 255)
    return _outline(img)


def make_lily_icon():
    big = _lily("open").resize((LILY_W, LILY_H))
    img = _blank(16, 16)
    img.alpha_composite(big.crop((0, 0, 12, 16)), (2, 0))
    return img


def make_flame_icon():
    img = _blank(16, 16)
    px = img.load()
    for y in range(16):
        for x in range(16):
            dx, dy = (x - 7.5) / 4.2, (y - 9.5) / 5.5
            if dy < 0:
                dx = (x - 7.5) / (4.2 * (1.0 + dy * 0.9))
            r = dx * dx + dy * dy
            if r <= 1.0:
                px[x, y] = FLAME[4] if r < 0.18 else FLAME[3] if r < 0.5 else FLAME[2]
    return _outline(img)


ITEMS = {"ru_charcoal": make_charcoal, "ru_rubbing": make_rubbing, "ru_grove_lily": make_lily_icon}
ICONS = {"ru_flame": make_flame_icon}


def preview(path, scale=4):
    parts = [sconce_atlas(), lily_atlas()] + [b() for b in PROPS.values()] + \
            [f() for f in list(ITEMS.values()) + list(ICONS.values())]
    w = sum(p.width for p in parts) + 8 * len(parts)
    h = max(p.height for p in parts)
    sheet = Image.new("RGBA", (w, h), (40, 40, 44, 255))
    x = 0
    for p in parts:
        sheet.alpha_composite(p, (x, 0))
        x += p.width + 8
    sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST).save(path)
