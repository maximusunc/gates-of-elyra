"""HOLLOWSONG in pastel on sandpaper. Baked by tools/gen_hollowsong_grit.py. (The cliffs and the ground are
shaders: assets/grit_cliff.gdshader, grit_ground.gdshader.)"""
from pastel import *                                               # noqa: F401,F403
from pastel import Grit, K, S, np, noise, smooth, spline
from PIL import Image
from scipy import ndimage as ndi


def rank(q):
    return np.argsort(np.argsort(q.ravel())).reshape(q.shape) / (q.size - 1.)


def sheet(n=512):
    """The ground's slow tile: R a slow noise, B a quicker one."""
    r = noise((n, n), 74, 5, True) * .8 + noise((n, n), 30, 6, True) * .2
    b = noise((n, n), 16, 7, True)
    return Image.fromarray((np.dstack([rank(r), rank(b) * 0, rank(b)]) * 255 + .5).astype(np.uint8), "RGB")


def grit(n=512):
    """The sandpaper: R how high each grain stands, G the drag of the stick (streaks along x)."""
    t = noise((n, n), 2.0, 15, True) * .50 + noise((n, n), 3.6, 16, True) * .34 + noise((n, n), 9, 17, True) * .16
    g = noise((n, n), (4.5, 60), 18, True) * .6 + noise((n, n), (10, 130), 19, True) * .4
    return Image.fromarray((np.dstack([rank(t), rank(g), rank(t) * 0]) * 255 + .5).astype(np.uint8), "RGB")


def clump(s, x, y, rx, ry, cols, nick=.13):
    """One clump of leaves: a dark rub, then short dabs of the stick, lighter toward the upper left."""
    r = s.r
    t = np.linspace(0, 2 * np.pi, 30, endpoint=False)
    k = 1 + r.normal(0, .07, 30)
    s.flat(np.stack([x + np.cos(t) * rx * k, y + np.sin(t) * ry * k], 1), cols[0], press=.86)
    for col, n, mx, my, sp in ((cols[1], 15, -.12, -.12, .86), (cols[2], 8, -.34, -.42, .52)):
        for _ in range(int(n * max(1., rx * ry / 110.))):                 # (a big crown takes more strokes, not bigger ones)
            a, d = r.uniform(0, 6.283), np.sqrt(r.uniform(0, 1)) * sp
            px, py = x + rx * (mx + np.cos(a) * d), y + ry * (my + np.sin(a) * d)
            l, th = r.uniform(1.6, 3.2), r.uniform(-.75, -.1)
            dx, dy = np.cos(th) * l, np.sin(th) * l * .9
            s.taper([(px - dx, py - dy), (px + dx, py + dy)], r.uniform(1.6, 2.5), 1.0, col, False)


def trunk(w, h, seed, top, lean, wide, forks=(), cols=(BRICK, PLUM)):
    s = Grit(w, h, seed)
    cx, foot = w / 2, h - 3.
    c = spline([(cx, foot), (cx + lean * .1 - 1.4, foot - (foot - top) * .4), (cx + lean, top)], 20)
    t = np.linspace(0, 1, 20)
    hw = (wide * .5 * (1.05 - .55 * t + 1.1 * np.exp(-t * 12)))[:, None] * [1, 0]
    s.flat(np.concatenate([c + hw, (c - hw)[::-1]]), cols[0])
    for fx, fy, k in forks:
        a = c[int(k * 19)]
        s.taper([a, ((a[0] + fx) / 2, (a[1] + fy) / 2 + 1.5), (fx, fy)], wide * .62, .7, cols[0 if fx < cx else 1])
    s.flat(np.concatenate([c + hw, (c + hw * -.05)[::-1]]), cols[1])
    return s


def tree(w, h, seed, blobs, cols, top, lean, wide, forks=(), wood=(BRICK, PLUM), nick=.13):
    s = Grit(w, h, seed + 40)
    for b in blobs:
        clump(s, *b, cols, nick)
    return trunk(w, h, seed, top, lean, wide, forks, wood), s


def juniper(i):
    r = np.random.default_rng(30 + i)
    bl = [(33, 31, 9, 6), (12, 30, 8.5, 6), (22, 25, 12, 8), (31, 19, 8, 6), (15, 17, 8, 6), (23, 11, 8.5, 6.5)]
    if i % 2:
        bl = [(44 - x, y + 1, a, b) for x, y, a, b in bl]
    bl = [(x + r.normal(0, 1), y + r.normal(0, 1), a, b) for x, y, a, b in bl]
    return tree(44, 58, 60 + i, bl, (NIGHT, TEAL, SAGE), 26, 2 - 4 * (i % 2), 5.4, [(bl[0][0], bl[0][1] + 3, .40), (bl[1][0], bl[1][1] + 3, .5)])


def sagetree(i):
    r = np.random.default_rng(50 + i)
    bl = [(39, 27, 10, 7), (13, 27, 10, 7), (26, 30, 12, 7), (33, 17, 11, 8), (18, 16, 11, 8), (26, 11, 9, 7)]
    bl = [(x + r.normal(0, 1.2), y + r.normal(0, 1), a, b) for x, y, a, b in bl]
    return tree(52, 60, 80 + i, bl, (TEAL, SAGE, LEAF), 30, 1.5 - 3 * i, 5, [(36, 31, .5), (16, 31, .42)])


def facet(s, outline, lit, cap=None, cols=(CORAL, ORANGE, CREAM), shade=PLUM):
    m = s.flat(outline, shade)
    s.flat(lit, cols[0], m)
    if cap:
        s.flat(cap, cols[1], m)
    return m


def boulder():
    s = Grit(25, 18, 3)
    m = facet(s, [(1.5, 15.5), (2.2, 9), (6, 4), (12, 2), (18, 4), (22, 8.5), (23.5, 14), (21, 16.4), (5, 16.8)],
              [(0, 18), (0, 0), (13, 0), (15.5, 6.5), (13.6, 10), (15, 18)], [(0, 8.6), (6, 3), (12, 0), (17, 3.6), (15.4, 6.6), (8, 7.4), (3.4, 10.4)])
    s.flat([(4.6, 7), (7, 4.3), (11.6, 2.8), (13, 4), (8, 5.4)], CREAM, m)
    s.flat([(15.4, 6.6), (18, 4), (20.4, 7), (18, 8.8)], BRICK, m)
    return s


def agave():
    s = Grit(21, 16, 4)
    for a, l in ((-1.25, 8.6), (1.25, 8.6), (-.88, 10.2), (.90, 10.2), (-.48, 11.6), (.5, 11.4), (0, 12.4)):
        x, y = 10.5, 14.6
        tx, ty = x + np.sin(a) * l, y - np.cos(a) * l * .98
        nx, ny = np.cos(a) * 1.55, np.sin(a) * 1.55
        mx, my = x + np.sin(a) * l * .42, y - np.cos(a) * l * .42
        s.flat([(x, y), (mx - nx, my - ny), (tx, ty), (mx + nx, my + ny)], TEAL)
        s.flat([(x, y), (mx - nx, my - ny), (tx, ty), (mx, my)], SAGE if a > .2 else LEAF)
        s.flat([(tx, ty), (tx + (x - tx) * .14 - .35, ty + (y - ty) * .14), (tx + (x - tx) * .14 + .35, ty + (y - ty) * .14)], CORAL)
    return s


def hoodoo():
    s = Grit(19, 46, 5)
    x = 9.5
    for i, (y0, y1, a, b, c0, c1) in enumerate([(44, 34, 7.4, 5.0, BRICK, PLUM), (34, 27, 5.8, 5.2, CORAL, BRICK), (27, 19.5, 3.9, 4.6, ORANGE, BRICK),
                                                (19.5, 13, 4.9, 3.6, CORAL, PLUM), (13, 3, 7.6, 5.4, SAND, CORAL)]):
        o = [(x - a, y0), (x - a - .5, (y0 + y1) / 2), (x - b, y1), (x + b, y1), (x + a + .5, (y0 + y1) / 2), (x + a, y0)]
        m = s.flat(o, c1)
        s.flat([(0, y0), (0, y1 - 1), (x + 1.6, y1 - 1), (x - .4, (y0 + y1) / 2), (x + 1.4, y0)], c0, m)
    s.flat([(x - 5.4, 3), (x + 1.4, 3), (x + .4, 5.4), (x - 6.5, 6.2)], CREAM)
    return s


def harp():
    s = Grit(22, 38, 6)
    s.taper([(4.4, 36), (4.0, 20), (6.4, 5)], 2.6, 2.0, CORAL)
    s.taper([(5.3, 36), (4.9, 20), (7.2, 5)], .9, .8, PLUM)
    s.taper([(18.4, 36), (18.8, 22), (16.6, 9)], 2.6, 2.0, BRICK)
    s.taper([(19.3, 36), (19.6, 22), (17.4, 9)], .9, .8, PLUM)
    s.taper([(3, 6.4), (11, 3.2), (19.6, 8.6)], 2.6, 2.4, ORANGE)
    s.taper([(3.4, 7.4), (11, 4.4), (19.2, 9.6)], .9, .8, PLUM)
    s.taper([(4, 30), (11, 31), (19, 30)], 2.2, 2.2, BRICK)
    for i in range(5):
        x = 7.4 + i * 2.05
        s.taper([(x, 6.2 + i * .75), (x, 18), (x, 30)], .5, .5, CREAM)
    return s


def cairn():
    s = Grit(15, 20, 7)
    for y, a, b, c0, c1 in ((16.4, 6.3, 2.7, BRICK, PLUM), (12.4, 4.9, 2.3, SAND, CORAL), (9.0, 3.9, 1.9, CORAL, PLUM), (6.0, 2.8, 1.7, CREAM, ORANGE), (3.4, 1.8, 1.3, ORANGE, BRICK)):
        m = s.flat(s.oval(7.5, y, a, b, .04), c1)
        s.flat(s.oval(7.5 - a * .38, y - b * .3, a * .86, b * .96), c0, m)
    return s


def board():
    s = Grit(24, 26, 8)
    s.taper([(6, 25), (6, 8)], 2, 2, BRICK, False)
    s.taper([(18, 25), (18, 8)], 2, 2, PLUM, False)
    s.flat([(2, 4), (22, 3), (22.4, 14), (2.4, 15)], CORAL)
    s.flat([(3.4, 5.4), (20.8, 4.4), (21, 12.7), (3.7, 13.6)], CREAM)
    for i in range(3):
        s.taper([(5.4, 7.6 + i * 2.1), (18.6 - 3 * (i == 2), 7 + i * 2.1)], .7, .7, BRICK, False)
    return s


def shadow():
    """A tree's long shadow on the ground, lying away from the low sun: its foot at (5, 25), the crown far off east."""
    s = Grit(74, 40, 9)
    s.taper([(3, 25), (20, 27.5), (40, 29)], 4.6, 3.0, PLUM)
    for x, y, rx, ry in ((44, 28, 13, 6), (54, 25, 13, 6.5), (58, 32, 12, 5), (65, 28, 7, 4.6)):
        t = np.linspace(0, 2 * np.pi, 40, endpoint=False)
        k = 1 + .10 * np.where(np.arange(40) % 4 < 2, 1, -.4) * s.r.uniform(.4, 1.3, 40)
        s.flat(np.stack([x + np.cos(t) * rx * k, y + np.sin(t) * ry * k], 1), PLUM)
    s.a = s.a * .34
    return s


def litter():
    """What lies about, 16 x 12 px each: three tufts of dry grass, pebbles / red stone, a bloom, a sage sprig, wind ripples."""
    s = Grit(64, 24, 10)
    s.crumble, s.rim = .16, False
    r = s.r
    for i in range(3):
        cx = 8 + 16 * i
        for j in range(6 + i):
            a = (j - 2.5 - i / 2) * .27 + r.normal(0, .05)
            h = r.uniform(6, 10) * (1 - .25 * abs(a))
            s.taper([(cx + a * 2, 10.6), (cx + a * 4, 10.6 - h * .6), (cx + a * h * 1.25, 10.6 - h)], 1.5, .55, (SAND, CREAM, LEAF)[(j + i) % 3] if j % 2 else BRICK)
    for x, y, a, c0, c1 in ((53, 8, 2.4, CREAM, ORANGE), (58.4, 9.4, 1.7, CORAL, PLUM), (56, 5.6, 1.2, SAND, BRICK)):
        m = s.flat(s.oval(x, y, a, a * .62), c1)
        s.flat(s.oval(x - a * .4, y - a * .2, a * .84, a * .6), c0, m)
    m = s.flat([(3.4, 21), (4, 17.6), (7.6, 15.6), (11.4, 17), (12.6, 20.6), (10, 22)], PLUM)
    s.flat([(0, 24), (0, 14), (8.4, 14), (8.8, 18.4), (7.6, 24)], CORAL, m)
    s.flat([(4, 17.6), (7.6, 15.4), (9, 16.4), (8.4, 18), (5, 18.8)], SAND, m)
    for x, y in ((21, 19), (25, 17.4), (28, 19.8)):
        s.taper([(x, 23), (x + .2, y)], .7, .5, TEAL)
        for a in range(5):
            s.flat(s.oval(x + np.cos(a * 1.257) * 1.15, y + np.sin(a * 1.257) * 1.0, .8, .7), CORAL if x != 25 else CREAM)
        s.flat(s.oval(x, y, .55, .5), SAND)
    for a in (-1., -.5, 0, .45, .95):
        s.taper([(40, 22.6), (40 + a * 3, 19.4), (40 + a * 5.6, 17.4 - (1 - abs(a)) * 1.6)], 1.8, .3, TEAL if a > 0 else SAGE)
    for i in range(3):
        s.taper([(50 + i, 17 + i * 2.2), (55 + i, 16.2 + i * 2.2), (61 - i, 17.2 + i * 2.2)], .5, .9, BRICK if i % 2 else ORANGE)
    return s


# ---------------------------------------------------------------- the canyon's golden trees
GOLD, HONEY = (.985, .76, .27), (.90, .52, .16)
AUTUMN = ((.76, .39, .12), (.955, .66, .19), (1., .85, .42))
STRAW, OLIVE, MOSS = (.90, .80, .42), (.66, .58, .24), (.36, .31, .19)
VIOLET, DEEPV = (.66, .53, .96), (.33, .20, .52)


CROWNS = {"a": [(51, 33, 12, 9), (17, 34, 12, 9), (34, 35, 14, 9), (46, 20, 14, 10), (22, 20, 14, 10), (34, 11, 13, 8.5)],
          "b": [(48, 35, 13, 9), (17, 31, 12, 9), (32, 34, 14, 9), (48, 22, 13, 10), (25, 18, 15, 10), (39, 11, 13, 8)],
          "c": [(37, 34, 10.5, 8), (15, 34, 10.5, 8), (26, 27, 14, 10), (30, 15, 12, 9), (20, 13, 9, 7)]}


def cotton(k):
    r = np.random.default_rng(700 + ord(k))
    w, h = {"a": (68, 64), "b": (66, 64), "c": (52, 60)}[k]
    bl = [(x + r.normal(0, 1), y + r.normal(0, .8), a, b) for x, y, a, b in CROWNS[k]]
    cols = AUTUMN if k != "b" else ((.62, .22, .12), (.90, .48, .14), GOLD)
    t, s = tree(w, h, 720 + ord(k), bl, cols, 30, {"a": 2, "b": -2, "c": 1}[k], 6.4, [(bl[0][0] - 4, 36, .5), (bl[1][0] + 4, 36, .42)], (SAND, BRICK))
    for _ in range(9 if k != "c" else 6):                            # lit leaves on the west side of the crown
        b = bl[r.integers(2, len(bl))]
        x, y = b[0] - b[2] * r.uniform(.1, .7), b[1] - b[3] * r.uniform(.1, .7)
        s.taper([(x - 1.3, y + .8), (x + 1.3, y - .8)], 1.7, .9, CREAM, False)
    return t, s


def strands(s, bl, n, cols, lo, hi):
    """The dry willow's hanging hair: long strokes dragged down out of the crown."""
    r = s.r
    for i in range(n):
        x, y, a, b = bl[i % len(bl)]
        px = x + a * r.uniform(-.95, .95)
        py = y + b * r.uniform(-.1, .5)
        l = r.uniform(lo, hi)
        s.taper([(px, py), (px + r.normal(0, .6), py + l * .5), (px + r.normal(0, 1.2), py + l)], r.uniform(1.4, 2.1), .5, cols[i % len(cols)])


def dryw(i):
    r = np.random.default_rng(760 + i)
    bl = [(51, 27, 12, 8), (15, 27, 12, 8), (33, 25, 14, 9), (45, 16, 12, 8), (22, 16, 12, 8), (33, 10, 12, 7.5)]
    if i:
        bl = [(66 - x, y + 1, a, b) for x, y, a, b in bl]
    bl = [(x + r.normal(0, 1), y + r.normal(0, .8), a, b) for x, y, a, b in bl]
    t, s = trunk(66, 64, 770 + i, 26, 2 - 4 * i, 5.4, [(bl[0][0], 30, .5), (bl[1][0], 30, .42)], (SAND, BRICK)), Grit(66, 64, 780 + i)
    strands(s, bl[:3], 26, (MOSS, OLIVE), 13, 22)
    for b in bl:
        clump(s, *b, (MOSS, OLIVE, STRAW))
    strands(s, bl[:5], 30, (OLIVE, STRAW, OLIVE), 8, 18)
    return t, s


def great_cotton():
    bl = [(108, 78, 19, 13), (24, 80, 20, 13), (66, 74, 24, 14), (98, 56, 22, 15), (36, 56, 22, 15), (70, 52, 24, 16), (88, 34, 20, 14), (50, 32, 20, 14), (68, 17, 19, 12)]
    t, s = tree(132, 128, 800, bl, AUTUMN, 66, 3, 15, [(100, 78, .40), (32, 80, .34), (84, 60, .6), (50, 60, .55)], (SAND, BRICK))
    for x, y, rx, ry in bl[3:]:
        for _ in range(5):
            px, py = x - rx * s.r.uniform(.0, .7), y - ry * s.r.uniform(.1, .7)
            s.taper([(px - 1.6, py + 1), (px + 1.6, py - 1)], 2.1, 1.0, CREAM, False)
    bark(t, 66, 125, 60, 15)
    return t, s


def bark(t, cx, foot, top, wide):
    for i in range(7):
        x = cx + (i - 3) * wide * .11
        y0 = foot - t.r.uniform(2, 14)
        t.taper([(x, y0), (x + .8, y0 - 12), (x + 1.2, y0 - t.r.uniform(18, 34))], 1.1, .4, (PLUM, CREAM, PLUM)[i % 3] if i < 4 else PLUM)


def great_dryw():
    bl = [(104, 62, 19, 13), (24, 62, 19, 13), (64, 60, 24, 14), (90, 42, 21, 14), (38, 42, 21, 14), (64, 40, 24, 15), (76, 22, 19, 12), (54, 20, 18, 12)]
    t, s = trunk(128, 128, 810, 54, -3, 13, [(98, 66, .5), (30, 66, .44), (80, 50, .66)], (SAND, BRICK)), Grit(128, 128, 811)
    strands(s, bl[:3], 60, (MOSS, OLIVE), 22, 44)
    for b in bl:
        clump(s, *b, (MOSS, OLIVE, STRAW))
    strands(s, bl[:6], 60, (OLIVE, STRAW, OLIVE, MOSS), 14, 34)
    bark(t, 64, 125, 60, 13)
    return t, s


def bush(i):
    s = Grit(34, 20, 830 + i)
    cols = (TEAL, SAGE, LEAF) if i == 0 else (NIGHT, TEAL, SAGE)
    for b in [(10.5, 13, 6.4, 4.4), (23.5, 13, 6.4, 4.4), (17, 9.6, 8, 5.6)]:
        clump(s, *b, cols)
    if i:
        for x, y in ((12, 9), (18, 6.4), (23, 10.4)):
            s.flat(s.oval(x, y, .9, .8), CORAL)
    return s


def stump():
    s = Grit(18, 14, 840)
    m = s.flat([(3, 11.6), (4, 5), (14, 5), (15, 11.6), (9, 12.2)], BRICK)
    s.flat([(0, 14), (0, 0), (8, 0), (7.4, 14)], SAND, m)
    s.flat(s.oval(9, 4.8, 5.2, 2.0), SAND)
    s.flat(s.oval(9, 4.8, 3.9, 1.4), CREAM)
    s.flat(s.oval(9.2, 4.9, 2.4, .9), ORANGE)
    return s


# ---------------------------------------------------------------- the rest of its things
def log():
    s = Grit(30, 14, 850)
    m = s.flat([(2, 8), (4, 4.6), (24, 4.2), (27, 8), (25, 12), (4, 12.4)], PLUM)
    s.flat([(0, 0), (30, 0), (30, 7.6), (0, 8.4)], CORAL, m)
    s.taper([(4, 5.4), (14, 4.9), (23, 5)], 1.5, 1.0, SAND)
    for x in (8, 14, 19):
        s.taper([(x, 9), (x + 3.4, 9.2)], .7, .4, NIGHT, False)
    s.flat(s.oval(25.4, 8.1, 2.5, 3.7), CREAM)
    s.flat(s.oval(25.5, 8.2, 1.2, 1.9), ORANGE)
    s.taper([(11, 5), (12.6, 2.4), (14.6, .9)], 1.6, .6, BRICK)
    return s


def yucca():
    s = Grit(23, 34, 860)
    x, y = 11.5, 24.
    s.taper([(x, 33), (x + .3, 24)], 3.6, 3.0, PLUM)
    s.taper([(x - .8, 33), (x - .5, 24)], 1.4, 1.2, CORAL)
    s.taper([(x, 20), (x + .2, 10), (x - .2, 2)], 1.1, .7, SAGE)
    for i in range(9):
        k = i / 8
        for sd in (-1, 1):
            s.flat(s.oval(x + sd * (1.0 + 1.1 * k), 3.4 + k * 9 + .5 * (sd > 0), 1.25, 1.0), CREAM if sd < 0 else SAND)
    for a, l in ((-1.75, 9), (1.75, 9), (-1.35, 10.5), (1.35, 10.5), (-.95, 11), (.95, 11), (-.5, 10.5), (.5, 10.5), (0, 9.5)):
        tx, ty = x + np.sin(a) * l, y - np.cos(a) * l * .95
        nx, ny = np.cos(a) * 1.1, np.sin(a) * 1.1
        mx, my = x + np.sin(a) * l * .4, y - np.cos(a) * l * .4
        s.flat([(x, y), (mx - nx, my - ny), (tx, ty), (mx + nx, my + ny)], TEAL)
        s.flat([(x, y), (mx - nx, my - ny), (tx, ty), (mx, my)], SAGE if a > .2 else LEAF)
    return s


def ledge():
    s = Grit(24, 11, 870)
    m = s.flat([(1.4, 5), (4, 1.8), (19, 1.4), (22.6, 4.6), (22, 9), (3, 9.6)], BRICK)
    s.flat([(0, 5.6), (0, 0), (24, 0), (24, 5.2), (12, 6.2)], SAND, m)
    s.flat([(3.6, 3.8), (5.4, 2.2), (15, 2), (13, 3.7)], CREAM, m)
    s.taper([(5, 7.8), (19, 7.4)], .7, .5, PLUM)
    return s


def ring():
    s = Grit(25, 17, 880)
    s.flat(s.oval(12.5, 8, 8.4, 4.2), NIGHT)
    for x, y, a in ((10, 8, .3), (15, 8.4, -.3), (12.4, 7.4, 0.)):
        s.taper([(x - 3, y + a * 3), (x + 3, y - a * 3)], 1.5, 1.1, PLUM, False)
    for x, y, c in ((11.4, 8.4, CORAL), (13.6, 8, GOLD), (12.6, 9.2, CORAL), (14.8, 9, HONEY), (10.2, 7.4, HONEY)):
        s.flat(s.oval(x, y, 1.0, .7), c)
    for i in range(11):
        a = -np.pi / 2 + i * 2 * np.pi / 11 + .2
        x, y = 12.5 + np.cos(a) * 9.4, 8 + np.sin(a) * 4.9
        c0, c1 = ((SAND, CORAL), (CORAL, PLUM), (CREAM, ORANGE))[i % 3]
        m = s.flat(s.oval(x, y, 2.3, 1.75), c1)
        s.flat(s.oval(x - .7, y - .5, 1.9, 1.4), c0, m)
    return s


def slab():
    s = Grit(42, 16, 890)
    m = s.flat([(1.5, 11), (3.4, 3.6), (10, 2.8), (13, 4.4), (37, 4.6), (40.6, 11), (37, 14.4), (4, 14.6)], BRICK)
    s.flat([(0, 11), (0, 0), (42, 0), (42, 10.4), (22, 11.4)], SAND, m)
    s.flat([(3, 8), (4.2, 4.2), (9.8, 3.4), (12.4, 5.2), (9, 8.4)], CREAM, m)
    s.flat([(14, 6), (30, 5.8), (26, 7.6), (15, 8)], CREAM, m)
    s.taper([(5, 12.8), (20, 13.2), (36, 12.6)], .8, .6, PLUM)
    for x in (18, 27, 33):
        s.taper([(x, 9.6), (x + 3, 9.3)], .8, .4, ORANGE, False)
    return s


def echo_stone():
    """The answering stone: a smooth red bowl with something violet in it."""
    s = Grit(26, 20, 900)
    m = s.flat(s.oval(13, 11.6, 11, 6.8), PLUM)
    s.flat(s.oval(10.8, 10.2, 9.6, 6.2), CORAL, m)
    s.taper([(3.4, 9.4), (6.4, 5.9), (12, 4.7)], 1.2, 1.4, CREAM)
    s.flat(s.oval(13, 9.4, 7.4, 3.6), NIGHT)
    m = s.flat(s.oval(13, 10.2, 5.8, 2.5), DEEPV)
    s.flat(s.oval(12.6, 10.3, 4.2, 1.7), VIOLET, m)
    s.flat(s.oval(12.2, 10.1, 1.8, .8), (.93, .88, 1.), m)
    return s


# ---------------------------------------------------------------- things to pick up
def flat_stone():
    s = Grit(18, 11, 910)
    m = s.flat(s.oval(9, 6.4, 7.6, 3.6), PLUM)
    s.flat(s.oval(8.4, 5.5, 7.2, 3.1), CORAL, m)
    s.taper([(3.4, 6), (9, 5.6), (14.6, 6.2)], .8, .6, CREAM)
    s.taper([(4.4, 4.2), (9.4, 3.3)], 1.0, .6, SAND, False)
    return s


def wren_feather():
    s = Grit(18, 15, 920)
    q = [(2.4, 12.8), (8, 8), (15.6, 2.4)]
    s.flat([(4, 11.8), (5, 7.4), (10, 3.4), (16, 1.8), (14.4, 6.6), (9.4, 10.6)], BRICK)
    s.flat([(4, 11.8), (5, 7.4), (10, 3.4), (16, 1.8), (9.6, 7.4)], SAND)
    for i in range(4):
        x, y = 6.4 + i * 2.2, 9 - i * 1.7
        s.taper([(x, y), (x - 1.2, y - 2.6)], .9, .5, PLUM, False)
        s.taper([(x + .6, y + .2), (x + 2.6, y + 1.2)], .9, .5, CREAM, False)
    s.taper(q, .9, .6, CREAM)
    return s


def sage_sprig():
    s = Grit(20, 18, 930)
    for x1, y1 in ((10, 4.4), (5, 7), (15, 7)):
        s.taper([(10, 16.2), ((10 + x1) / 2, (16.2 + y1) / 2 + .8), (x1, y1)], 1.0, .6, TEAL)
        for k in (.35, .6, .85, 1.):
            x, y = 10 + (x1 - 10) * k, 16.2 + (y1 - 16.2) * k
            for sd in (-1, 1):
                s.taper([(x, y), (x + sd * 2.5, y - 1.5)], 1.7, .8, LEAF if sd < 0 else SAGE, False)
    return s


def kept_pebble():
    """Foot (8, 11)."""
    s = Grit(17, 14, 940)
    m = s.flat(s.oval(8, 7.4, 6, 4.3), ORANGE)
    s.flat(s.oval(7.2, 6.4, 5.3, 3.7), CREAM, m)
    s.flat(s.oval(9, 7.2, 1.7, 1.5), NIGHT)
    s.taper([(9.8, 8.5), (10.6, 7.4)], .6, .5, (1., .98, .9), False)
    return s


# ---------------------------------------------------------------- the way home (cells and anchor as the other mediums' portals)
def portal(PW=60, PH=80, PANCHOR=71, PFRAMES=8):
    """A wind-carved ring of banded red stone on two worn footings; the light in it is chalk, turning."""
    cx, cy = PW / 2, PANCHOR - 26.
    f = Grit(PW, PH, 950)
    r = f.r
    n = 17
    for i in range(n):
        a0 = np.pi * .66 + i / n * np.pi * 1.68
        a1 = a0 + np.pi * 1.68 / n * 1.04
        k = 1 + r.normal(0, .035)
        t = np.linspace(a0, a1, 5)
        o = [(cx + np.cos(u) * 19.6 * k, cy + np.sin(u) * 27.4 * k) for u in t] + [(cx + np.cos(u) * 12.8, cy + np.sin(u) * 20.) for u in t[::-1]]
        c0, c1 = ((CORAL, BRICK), (SAND, CORAL), (ORANGE, BRICK), (CORAL, PLUM), (CREAM, ORANGE))[i % 5]
        m = f.flat(o, c0)
        mid = [(cx + np.cos(u) * 16., cy + np.sin(u) * 23.4) for u in t]
        inner = mid + [(cx + np.cos(u) * 12., cy + np.sin(u) * 19.) for u in t[::-1]]
        f.flat(inner if np.cos((a0 + a1) / 2) < .3 else o[:5] + mid[::-1], c1, m)            # shade: inside on the west, outside on the east
        f.taper([o[0], o[-1]], .7, .5, PLUM, False)
    for x, sd in ((cx - 13.5, 1), (cx + 13.5, -1)):
        m = f.flat([(x - 7.6, PANCHOR + 1), (x - 6, PANCHOR - 8), (x + 5.4, PANCHOR - 9), (x + 7.4, PANCHOR + 1)], BRICK if sd > 0 else PLUM)
        f.flat([(x - 9, PANCHOR + 2), (x - 9, PANCHOR - 10), (x + 1.6, PANCHOR - 10), (x + .6, PANCHOR + 2)], CORAL, m)
        f.flat([(x - 6.4, PANCHOR - 5.4), (x - 5.6, PANCHOR - 8.4), (x + 5, PANCHOR - 9), (x + 3, PANCHOR - 6)], SAND, m)
    N = (PH * K, PW * K)
    y, x = np.mgrid[0:N[0], 0:N[1]] / float(K)
    q = np.hypot((x - cx) / 13.4, (y - cy) / 20.6)
    a = np.arctan2((y - cy) / 20.6, (x - cx) / 13.4)
    inside = 1 - smooth(.97, 1.03, q)
    inside *= y < PANCHOR
    out = Image.new("RGBA", (N[1] * PFRAMES, N[0]))
    drag = noise(N, (1.2 * K, 1.2 * K), 961)
    for k in range(PFRAMES):                                        # two arms of chalk winding inward; between them the dark paper
        w = np.sin(2 * a + q * 6. - k / PFRAMES * 2 * np.pi)
        press = .30 + .62 * smooth(-.5, .7, w) - .25 * smooth(.75, 1., q)
        on = smooth(-.10, .10, press + .25 * (drag - .5) - f.tooth)
        hot = smooth(-.08, .08, (.75 - q) * .9 + .25 * w - f.tooth2 * .9)
        v = .30 + .62 * on
        c = np.dstack([v + (1.08 - v) * hot * on * .8] * 3)
        out.paste(Image.fromarray((np.dstack([c, inside]).clip(0, 1) * 255).astype(np.uint8), "RGBA"), (k * N[1], 0))
    small = lambda im, n: im.resize((PW * S * n, PH * S), Image.LANCZOS)
    ray = np.exp(-((q - 1.02) / .07) ** 2) * .95 * inside + .55 * np.exp(-((np.hypot((x - cx) / 23.5, (y - cy) / 31.5) - 1) / .045) ** 2)
    ray *= 1 - smooth(PANCHOR - 12, PANCHOR - 6, y)
    ring = smooth(-.08, .08, ray - f.tooth * .9 - .12) * .85
    ring = Image.fromarray((np.dstack([np.ones(N)] * 3 + [ring]) * 255).astype(np.uint8), "RGBA")
    return f, small(out, PFRAMES), small(ring, 1)
