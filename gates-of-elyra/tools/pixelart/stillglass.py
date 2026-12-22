"""
Stillglass -- pixel art: only its items' pictures for the bag and the hotbar. The world itself is a glass painting now
(tools/glassart/stillglass.py). Baked by tools/gen_stillglass.py.
"""

from nocthollow import Canvas, lit

STONE = ((0.34, 0.37, 0.42), (0.55, 0.59, 0.65), (0.80, 0.84, 0.90))
STONE_PALE = ((0.50, 0.54, 0.60), (0.70, 0.74, 0.80), (0.92, 0.95, 0.98))


def item_icon(key):
    """A world item's small picture (16 x 16), drawn by ItemIcon in the bag, on the hotbar and on the ground."""
    c = Canvas(16, 16)
    if key == "sg_skip_stone":
        c.ellipse(8, 9, 6.2, 3.4, lambda x, y, dx, dy: c.put(x, y, lit(STONE_PALE, dx, dy * 1.6, 6)))
        c.ellipse(8, 11, 5.4, 1.4, lambda x, y, dx, dy: c.put(x, y, STONE[1]) if dy > 0 else None)
        c.put(5, 8, (0.98, 1.0, 1.0), solid=False)
    elif key == "sg_mirror_pebble":
        MIR = ((0.52, 0.60, 0.72), (0.78, 0.86, 0.94), (0.96, 0.99, 1.0))
        c.ellipse(8, 9, 5.4, 4.4, lambda x, y, dx, dy: c.put(x, y, lit(MIR, dx, dy, 5)))
        for k in range(3):             # a sky-bright streak across it, the way a mirror holds the light
            c.put(5 + k, 7 + k, (1.0, 1.0, 1.0), solid=False)
        c.put(10, 11, MIR[0])
    else:   # sg_lily
        PET = ((0.78, 0.78, 0.86), (0.94, 0.94, 0.98), (1.0, 1.0, 1.0))
        c.ellipse(8, 11, 6.4, 2.4, lambda x, y, dx, dy: c.put(x, y, lit(((0.42, 0.52, 0.46), (0.58, 0.68, 0.60), (0.76, 0.84, 0.76)), dx, dy, 5)))
        for (x, y, r) in ((5, 8, 2.0), (11, 8, 2.0), (8, 6, 2.4), (6, 5, 1.6), (10, 5, 1.6), (8, 9, 1.8)):
            c.disc(x, y, r, lambda xx, yy, dx, dy: c.put(xx, yy, lit(PET, dx, dy, r)))
        c.put(8, 7, (1.0, 0.90, 0.56), solid=False)
    c.outline()
    return c.img


ITEM_KEYS = ["sg_skip_stone", "sg_mirror_pebble", "sg_lily"]
