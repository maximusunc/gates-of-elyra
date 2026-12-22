"""Hollowsong's item pictures (the bag, the hotbar): the only things of the canyon still drawn in pixels, like every other
item. The world itself is pastel on sandpaper (tools/gritart/). Baked by tools/gen_hollowsong.py."""
import math

from nocthollow import Canvas, lit

RED = ((0.34, 0.14, 0.11), (0.58, 0.27, 0.18), (0.82, 0.46, 0.30))
CREAM = ((0.52, 0.38, 0.28), (0.76, 0.60, 0.44), (0.94, 0.82, 0.64))
FEATHER = ((0.30, 0.22, 0.18), (0.56, 0.42, 0.32), (0.86, 0.76, 0.62))
SAGEP = ((0.34, 0.44, 0.38), (0.54, 0.66, 0.58), (0.78, 0.88, 0.80))


def item_icon(key):
    """A world item's small picture (16 x 16), drawn by ItemIcon in the bag, on the hotbar and on the ground."""
    c = Canvas(16, 16)
    if key == "hs_flat_stone":
        c.ellipse(8, 10, 6.4, 3.4, lambda x, y, dx, dy: c.put(x, y, lit(RED, dx, dy * 1.4, 6)))
        c.line((3, 10), (13, 10), lambda x, y, dx, dy: c.put(x, y, CREAM[2]) if x % 2 else None)
        c.put(5, 8, RED[2])
    elif key == "hs_wren_feather":
        c.line((4, 14), (11, 2), lambda x, y, dx, dy: c.put(x, y, FEATHER[0]))
        for i in range(2, 11):
            t = i / 11.0
            x0, y0 = 4 + 7 * t, 14 - 12 * t
            w = 2.6 * math.sin(t * math.pi)
            c.line((x0, y0), (x0 - w, y0 - w * 0.4), lambda x, y, dx, dy: c.put(x, y, FEATHER[2] if i % 3 == 0 else FEATHER[1]))
            c.line((x0, y0), (x0 + w, y0 + w * 0.3), lambda x, y, dx, dy: c.put(x, y, FEATHER[1] if i % 2 else FEATHER[0]))
    elif key == "hs_sage":
        c.line((8, 14), (8, 4), lambda x, y, dx, dy: c.put(x, y, SAGEP[0]))
        for y0, side in [(5, -1), (7, 1), (9, -1), (11, 1), (4, 1)]:
            c.ellipse(8 + side * 2.2, y0, 2.0, 1.1, lambda x, y, dx, dy: c.put(x, y, lit(SAGEP, dx, dy, 2)))
    else:   # hs_song_pebble: a pale pebble with a wind-worn hole, a glint
        c.ellipse(8, 9, 5.6, 4.6, lambda x, y, dx, dy: c.put(x, y, lit(CREAM, dx, dy, 5)))
        c.disc(9, 9, 1.4, lambda x, y, dx, dy: c.put(x, y, RED[0]))
        c.glow(5, 6, (1.0, 0.98, 0.92))
    c.outline()
    return c.img


ITEM_KEYS = ["hs_flat_stone", "hs_wren_feather", "hs_sage", "hs_song_pebble"]
