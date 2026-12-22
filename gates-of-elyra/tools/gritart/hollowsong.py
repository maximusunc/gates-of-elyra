"""HOLLOWSONG in pastel on sandpaper. Baked by tools/gen_hollowsong_grit.py. (The cliffs and the ground are
shaders: assets/grit_cliff.gdshader, grit_ground.gdshader.)"""
from pastel import *                                               # noqa: F401,F403
from pastel import Grit, np, noise, smooth, spline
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
        for _ in range(n):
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
