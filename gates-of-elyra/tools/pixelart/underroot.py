"""Underroot's ITEMS, in pixel art: the little pictures the bag and the hotbar show. (The world itself is drawn in
scratchboard, tools/scratchart/underroot.py; the HUD keeps one look everywhere.)

Deterministic; baked by tools/gen_underroot.py.
"""
from nocthollow import Canvas, lit

IRON = ((0.12, 0.12, 0.15), (0.22, 0.22, 0.27), (0.38, 0.38, 0.44))
BRASS = (0.78, 0.64, 0.30)
WINDOW_LIT = ((0.96, 0.66, 0.30), (1.0, 0.84, 0.50), (1.0, 0.96, 0.78))
CLAY_F = ((0.46, 0.30, 0.16), (0.70, 0.50, 0.28), (0.88, 0.70, 0.44))
GLOWWORM = (0.66, 1.0, 0.82)
PEBBLE = ((0.30, 0.30, 0.36), (0.50, 0.50, 0.56), (0.72, 0.72, 0.76))

ITEMS = ["ur_pebble", "ur_seed_cake", "ur_thimble_lantern"]


def make_item(key):
    """A world item's small picture (16 x 16): ItemIcon draws it in the bag, on the hotbar and on the ground."""
    c = Canvas(16, 16)
    if key == "ur_pebble":
        c.ellipse(8, 9, 5.4, 4.2, lambda x, y, dx, dy: c.put(x, y, lit(PEBBLE, dx, dy * 1.2, 5.4)))
        c.glow(6, 8, GLOWWORM)       # a fleck of glow in it
        c.put(10, 11, PEBBLE[0])
    elif key == "ur_seed_cake":
        c.ellipse(8, 9, 6.0, 4.0, lambda x, y, dx, dy: c.put(x, y, lit(CLAY_F, dx, dy, 6)))
        for x, y in [(5, 7), (8, 6), (11, 8), (7, 10), (10, 10)]:
            c.put(x, y, (0.96, 0.90, 0.66))
    else:   # the thimble lantern
        c.put(8, 1, IRON[2])
        c.put(8, 2, IRON[2])
        c.poly([(5, 3), (11, 3), (11, 12), (5, 12)], lambda x, y, dx, dy: c.glow(x, y, WINDOW_LIT[1] if 6 <= x <= 10 and 4 <= y <= 11 else BRASS))
        c.glow(8, 7, WINDOW_LIT[2])
        c.glow(8, 8, WINDOW_LIT[2])
        c.poly([(4, 13), (12, 13), (12, 14), (4, 14)], lambda x, y, dx, dy: c.put(x, y, BRASS))
    c.outline()
    return c.img
