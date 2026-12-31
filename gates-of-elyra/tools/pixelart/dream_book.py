"""The Dream-book's pictures (the journal's page, shown in every world): Dozewood's twelve moon-flowers and the Night Garden's flowers as
pressed keepsakes, with a faint outline of each for one not found yet. Small pixel art on nocthollow.py's Canvas, the same every time.
Baked by tools/gen_dream_book.py. (The wood itself is made of pillows: tools/softwood.)
"""

import math

from PIL import Image

from nocthollow import Canvas, lit, mix

MOSS = ((0.14, 0.26, 0.22), (0.27, 0.44, 0.32), (0.48, 0.66, 0.44))
MOSS_DEEP = ((0.10, 0.20, 0.19), (0.19, 0.34, 0.29), (0.34, 0.52, 0.40))
WOOD = ((0.20, 0.15, 0.17), (0.34, 0.26, 0.26), (0.54, 0.43, 0.38))
PAPER = ((0.80, 0.70, 0.54), (0.96, 0.88, 0.70), (1.00, 0.97, 0.86))
# The night-flowers (dark, base, light, glow): each opens pale, with a soft light at its heart.
GARDEN_KINDS = {
    "moonbell":   ((0.52, 0.60, 0.80), (0.80, 0.88, 1.00), (0.96, 0.98, 1.00), (0.92, 0.96, 1.00)),
    "starcup":    ((0.46, 0.34, 0.66), (0.72, 0.58, 0.94), (0.90, 0.82, 1.00), (0.98, 0.90, 1.00)),
    "lampflower": ((0.66, 0.42, 0.22), (0.98, 0.74, 0.40), (1.00, 0.92, 0.66), (1.00, 0.96, 0.74)),
    "hushrose":   ((0.60, 0.32, 0.44), (0.92, 0.62, 0.72), (1.00, 0.84, 0.88), (1.00, 0.92, 0.94)),
    "sleepwort":  ((0.34, 0.58, 0.50), (0.66, 0.92, 0.78), (0.88, 1.00, 0.92), (0.92, 1.00, 0.96)),
}
GARDEN_FW, GARDEN_FH = 16, 24        # one frame of the atlas
GARDEN_FOOT = 21                     # the plant's foot row in a frame (the sprite's offset puts it on the spot)
LEAF = ((0.16, 0.30, 0.22), (0.30, 0.52, 0.34), (0.52, 0.74, 0.46))
DRY = ((0.26, 0.22, 0.20), (0.44, 0.38, 0.30), (0.60, 0.54, 0.42))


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
