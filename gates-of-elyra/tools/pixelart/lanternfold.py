"""
Lanternfold's items: the paper offcut, the playbill and the cut-outs on their sticks, as 16 x 16 icons, and the outlines
the cut-outs' giant shadows are drawn from. (The world itself is drawn by tools/paperart/.)

Deterministic, so re-running reproduces the PNGs byte for byte. Baked by tools/gen_lanternfold.py.
"""

from nocthollow import Canvas, lit

DARK = ((0.09, 0.045, 0.04), (0.17, 0.09, 0.07), (0.28, 0.16, 0.12))
SIENNA = ((0.30, 0.14, 0.09), (0.44, 0.22, 0.13), (0.60, 0.34, 0.20))
PAPER = ((0.76, 0.52, 0.30), (0.92, 0.70, 0.42), (0.99, 0.88, 0.62))
WARM_WINDOW = (1.0, 0.82, 0.40)
CLOTH = ((0.46, 0.14, 0.12), (0.70, 0.24, 0.18), (0.90, 0.44, 0.30))


# ------------------------------------------------------------------ the cut-outs (lantern slides) and items
# Each cut-out is one or more polygons in shape units (x and y in -1..1, y down, the middle at 0,0). The same outlines
# are written to data/lf_cutouts.json, where the world director draws them as the GIANT shadow a cut-out throws when
# it is held up to the great lantern, and they make the items' little icons here, so the paper in your bag and its
# shadow on the cliff are one shape.
CUTOUTS = {
    "lf_cut_moth": [[(0, -0.55), (0.12, -0.4), (0.35, -0.75), (0.85, -0.85), (1.0, -0.5), (0.7, -0.1), (0.95, 0.25),
                     (0.7, 0.6), (0.3, 0.45), (0.1, 0.15), (0.06, 0.7), (0, 0.78), (-0.06, 0.7), (-0.1, 0.15),
                     (-0.3, 0.45), (-0.7, 0.6), (-0.95, 0.25), (-0.7, -0.1), (-1.0, -0.5), (-0.85, -0.85),
                     (-0.35, -0.75), (-0.12, -0.4)],
                    [(-0.04, -0.5), (-0.3, -0.98), (-0.26, -1.0), (0.0, -0.56)],
                    [(0.04, -0.5), (0.3, -0.98), (0.26, -1.0), (0.0, -0.56)]],
    "lf_cut_whale": [[(-1.0, 0.05), (-0.85, -0.3), (-0.5, -0.42), (0.0, -0.4), (0.45, -0.3), (0.72, -0.12),
                      (0.88, -0.42), (1.0, -0.6), (0.96, -0.2), (1.0, 0.18), (0.88, 0.02), (0.72, 0.1), (0.4, 0.28),
                      (0.0, 0.34), (-0.18, 0.55), (-0.3, 0.33), (-0.6, 0.28), (-0.9, 0.22)]],
    "lf_cut_ship": [[(-0.95, 0.32), (0.95, 0.32), (0.72, 0.68), (-0.72, 0.68)],
                    [(-0.06, -0.95), (0.06, -0.95), (0.06, 0.34), (-0.06, 0.34)],
                    [(-0.1, -0.82), (-0.1, 0.24), (-0.74, 0.24)],
                    [(0.1, -0.66), (0.1, 0.24), (0.66, 0.24)],
                    [(0.06, -0.95), (0.36, -0.87), (0.06, -0.79)]],
    "lf_cut_heron": [[(-0.5, -0.05), (-0.2, -0.25), (0.25, -0.2), (0.45, 0.0), (0.2, 0.14), (-0.3, 0.1)],
                     [(0.18, -0.2), (0.28, -0.55), (0.4, -0.78), (0.52, -0.74), (0.38, -0.5), (0.32, -0.16)],
                     [(0.4, -0.82), (0.55, -0.86), (0.98, -0.76), (0.55, -0.7)],
                     [(-0.03, 0.1), (0.03, 0.1), (0.03, 0.98), (-0.03, 0.98)],
                     [(0.09, 0.1), (0.15, 0.1), (0.24, 0.98), (0.18, 0.98)],
                     [(-0.48, -0.05), (-0.8, 0.06), (-0.4, 0.09)]],
    "lf_cut_stag": [[(-0.58, -0.06), (0.35, -0.12), (0.52, 0.1), (-0.52, 0.16)],
                    [(0.3, -0.08), (0.45, -0.46), (0.62, -0.44), (0.74, -0.3), (0.56, -0.27), (0.47, 0.02)],
                    [(-0.47, 0.1), (-0.38, 0.1), (-0.38, 0.9), (-0.47, 0.9)],
                    [(-0.3, 0.1), (-0.21, 0.1), (-0.25, 0.9), (-0.34, 0.9)],
                    [(0.25, 0.06), (0.34, 0.06), (0.34, 0.9), (0.25, 0.9)],
                    [(0.39, 0.06), (0.48, 0.06), (0.45, 0.9), (0.36, 0.9)],
                    [(0.47, -0.43), (0.32, -0.92), (0.37, -0.94), (0.53, -0.47)],
                    [(0.56, -0.45), (0.8, -0.94), (0.85, -0.91), (0.61, -0.43)],
                    [(0.39, -0.68), (0.2, -0.82), (0.23, -0.86), (0.42, -0.74)],
                    [(0.69, -0.69), (0.92, -0.74), (0.93, -0.68), (0.68, -0.63)],
                    [(-0.56, -0.06), (-0.68, -0.15), (-0.6, 0.02)]],
}
CARD = ((0.46, 0.16, 0.12), (0.66, 0.26, 0.17), (0.84, 0.42, 0.26))


def _cutout_icon(c, key):
    """A cut-out on its stick, the way a shadow-player holds one up: red card, lit from the top left."""
    sx, sy, ox, oy = 6.4, 5.8, 8.0, 7.0
    c.line((8, 12), (8, 15), lambda x, y, dx, dy: c.put(x, y, DARK[1]))
    for poly in CUTOUTS[key]:
        pts = [(ox + px * sx, oy + py * sy) for px, py in poly]
        c.poly(pts, lambda x, y, dx, dy: c.put(x, y, lit(CARD, dx * 0.6, dy * 0.6, 6)))


def item_icon(key):
    """A world item's small picture (16 x 16), drawn by ItemIcon in the bag, on the hotbar and on the ground."""
    c = Canvas(16, 16)
    if key == "lf_offcut":
        # a curl of cream paper left over from somebody's cutting, one corner folded back
        c.poly([(2, 5), (12, 2), (14, 11), (4, 14)], lambda x, y, dx, dy: c.put(x, y, lit(PAPER, dx * 0.5, dy * 0.5, 8)))
        c.poly([(10, 2.5), (12, 2), (13.2, 7), (10.4, 5.6)], lambda x, y, dx, dy: c.put(x, y, PAPER[0]))
        for k in range(5):
            c.put(5 + k * 2, 11 - k // 2, SIENNA[1], solid=False)     # a cut line running off it
    elif key == "lf_playbill":
        # tonight's programme: a cream sheet with a red title band and the lines of the bill
        c.poly([(3, 1), (13, 1), (13, 15), (3, 15)], lambda x, y, dx, dy: c.put(x, y, lit(PAPER, dx * 0.3, dy * 0.3, 8)))
        for y in range(2, 5):
            for x in range(4, 13):
                c.put(x, y, CLOTH[1], solid=False)
        for yy in (7, 9, 11, 13):
            c.line((5, yy), (11 - (yy % 3), yy), lambda x, y, dx, dy: c.put(x, y, SIENNA[0], solid=False))
        c.put(8, 3, WARM_WINDOW, solid=False)
    else:
        _cutout_icon(c, key)
    c.outline()
    return c.img


ITEM_KEYS = ["lf_offcut", "lf_playbill"] + list(CUTOUTS.keys())
