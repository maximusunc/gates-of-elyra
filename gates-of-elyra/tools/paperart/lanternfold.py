"""Lanternfold's things, cut from paper: the trees in their three depths, the lanterns, what stands about, the screen."""
import numpy as np
from scipy import ndimage as ndi
from .sheets import *

PI = np.pi
# Each depth of tree is a different paper. near: dark, deep colours and card; mid: rich; far: pale and thin.
TREES = {
    "near_pine_a": ("pine", 62, 92, ["teal", "sea", "indigo"], 1.25, 11), "near_pine_b": ("pine", 54, 104, ["indigo", "teal", "dusk"], 1.2, 12),
    "near_pine_c": ("pine", 70, 84, ["plum", "indigo", "dusk"], 1.15, 13), "near_round_a": ("round", 82, 90, ["crimson", "plum", "plum"], 1.0, 14),
    "near_oak_a": ("oak", 104, 98, ["plum", "crimson", "plum"], 1.0, 15),
    "mid_pine_a": ("pine", 58, 88, ["sea", "teal", "teal"], 1.0, 21), "mid_round_a": ("round", 76, 84, ["coral", "crimson", "crimson"], .95, 22),
    "mid_oak_a": ("oak", 96, 92, ["amber", "coral", "crimson"], 1.0, 23), "mid_willow_a": ("willow", 88, 92, ["sage", "teal", "teal"], 1.0, 24),
    "far_pine_a": ("pine", 50, 80, ["sky", "sea", "teal"], .75, 31), "far_round_a": ("round", 70, 78, ["straw", "amber", "coral"], .85, 32),
    "far_oak_a": ("oak", 86, 84, ["rose", "rose", "plum"], .85, 33),
    # the three you find your way by: twice the others, with cut stars hung in them
    "great_a": ("oak", 176, 172, ["plum", "coral", "rose"], .95, 41), "great_b": ("round", 150, 166, ["crimson", "coral", "amber"], .92, 42),
}
FOOT = 6         # px of picture below the line it stands on (TreeView)


def _branches(s, x, y, top, spread, n, w):
    """The boughs, forking, as strips."""
    out = []
    for i in range(n):
        f = (i + .5) / n * 2 - 1
        x1, y1 = x + f * spread, top + abs(f) * (y - top) * .55 + s.r.uniform(-2, 2)
        main = bend(x + f * 1.5, y - s.r.uniform(0, 5), x1, y1, -f * .16)
        out.append(s.stroke(main, w * (1 - .35 * abs(f)), .5))
        for t, side in ((5, 1), (7, -1), (9, 1), (11, -1)):
            p = main[t]
            q = main[min(13, t + 1)] - p
            a = np.arctan2(q[1], q[0]) + side * s.r.uniform(.45, .85)
            ln = (14 - t) * s.r.uniform(.9, 1.5) + 3
            out.append(s.stroke(bend(p[0], p[1], p[0] + np.cos(a) * ln, p[1] + np.sin(a) * ln, side * .12), w * .34, .3))
    return out


def _fringe(cx, cy, r, n, seed, lo=.8, squash=.92, spin=0.):
    """A clump of foliage: overlapping leaves standing out all round a disc, as one cut piece."""
    g = np.random.default_rng(seed)
    out = [scallops(cx, cy, r * .86, r * .86 * squash, max(6, n // 2), .06)]
    for i in range(n):
        a = spin + 2 * PI * i / n + g.uniform(-.06, .06)
        ln = r * g.uniform(.34, .48)
        out.append(leaf(cx + np.cos(a) * r * .74, cy + np.sin(a) * r * .74 * squash, a + g.uniform(-.3, .3), ln, ln * .62))
    return out


def _slits(g, cx, cy, r, n):
    """Leaves cut OUT of a clump: a spray of them, along its own veins."""
    out = []
    a0 = g.uniform(-2.2, -.9)
    ln = r * 1.25
    x0, y0 = cx - np.cos(a0) * ln * .5, cy - np.sin(a0) * ln * .5
    for i in range(n):
        t = (i + .6) / n
        x, y = x0 + np.cos(a0) * ln * t, y0 + np.sin(a0) * ln * t
        size = r * .40 * (1 - .55 * t)
        for sd in (-1, 1):
            out.append(leaf(x + np.cos(a0 + sd * PI / 2) * .5, y + np.sin(a0 + sd * PI / 2) * .5, a0 + sd * .85, size, size * .36))
    return out


def _trunk(w, h, cx, top, wide, seed, roots=True):
    s = Stack(w, h, seed)
    y1 = h - FOOT + 2
    n = 16
    t = np.linspace(0, 1, n)
    half = wide * (.42 + .30 * t ** 3 + .10 * (1 - t) ** 2)
    lean = np.sin(t * 2.6 + seed) * wide * .10
    L = np.stack([cx + lean - half, top + (y1 - top) * t], -1)
    R = np.stack([cx + lean + half, top + (y1 - top) * t], -1)
    cut = [np.concatenate([L, R[::-1]])]
    if roots:
        for sd in (-1, 1):
            cut.append([(cx + sd * wide * .3, y1 - 6), (cx + sd * wide * 1.25, y1 + 1.2), (cx + sd * wide * .3, y1 + .4)])
    holes = [leaf(cx + lean[6] - wide * .12, top + (y1 - top) * .30, PI / 2 + .1, (y1 - top) * .22, wide * .17),
             leaf(cx + lean[9] + wide * .16, top + (y1 - top) * .52, PI / 2 - .1, (y1 - top) * .25, wide * .15)]
    s.card(s.mask(*cut))
    s.lay(s.mask(*holes), "crimson", 0, .8)
    return s


def _hung(s, g, cx, y, half):
    """Stars and moons cut from white paper, hung in a great tree on threads."""
    for i in range(7):
        f = (i + .5) / 7 * 2 - 1
        x, y1 = cx + f * half, y + 13 + g.uniform(-4, 8) + 9 * (1 - f * f)
        s.card(s.mask(s.stroke([(x, y1 - 11), (x, y1)], .5, .5)), edge=.1)
        cut = [scallops(x, y1 + 4, 5.2, 5.2, 5, .55, -PI / 2, 1.)] if i % 3 else [scallops(x, y1 + 4, 5, 5, 20, 0)]
        s.lay(s.mask(*cut, holes=[] if i % 3 else [scallops(x + 2.4, y1 + 3, 4.2, 4.2, 20, 0)]), "cream", 0, .4)


def tree(name):
    kind, w, h, c, k, seed = TREES[name]
    many = 1.6 if name.startswith("great") else 1.          # (its leaves are no bigger than the others')
    s = Stack(w, h, seed)
    g = np.random.default_rng(seed)
    cx = w / 2
    base = h - FOOT
    if kind == "pine":
        n = 6
        wide = w * .47
        tr = _trunk(w, h, cx, base - 15, 5.6, seed)
        spine = s.stroke([(cx, 6), (cx, base - 9)], .8, 3.4)
        s.card(s.mask(spine, *[s.stroke(bend(cx, base - 12 - i * (h - 34) / n, cx + sd * wide * (.86 - i * .13), base - 7 - i * (h - 34) / n, sd * -.10), 1.2, .3)
                               for i in range(n) for sd in (-1, 1)]))
        for i in range(n):                        # from the bottom skirt up, each over the last
            f = i / (n - 1)
            y1 = base - 7 - i * (h - 30) / n
            y0 = y1 - (h - 20) / n * 1.9
            half = wide * (1 - .80 * f ** .92)
            teeth = max(3, int(round(half / 3.4)))
            pts = [(cx, max(2, y0))]
            for j in range(9):
                t = j / 8
                pts.append((cx + half * t ** 1.25, y0 + (y1 - y0) * t))
            under, step = [], 2 * half / teeth
            for j in range(teeth):
                x = cx + half - step * (j + .5)
                sag = (1 - ((x - cx) / half) ** 2) * 3.4
                under += [(x + step * .5, y1 + sag * .8 - .6), (x + step * .18, y1 + sag + 2.0), (x, y1 + sag + 3.6), (x - step * .18, y1 + sag + 2.0)]
            pts += under
            for j in range(8, 0, -1):
                t = j / 8
                pts.append((cx - half * t ** 1.25, y0 + (y1 - y0) * t))
            holes = []
            if half > 7:
                m = max(2, int(half / 4.6))
                for j in range(m):
                    u = (j + .5) / m * 2 - 1
                    x = cx + u * half * .74
                    y = y1 - 1.6 + (1 - u * u) * 2.8
                    holes.append(leaf(x, y, -PI / 2 + u * -.55, 4.6 + 1.8 * (1 - abs(u)), 1.5))
            m = s.mask(pts, holes=holes)
            s.lay(m, c[min(2, i % 3)], 2.2, k * (.92 + .10 * (i % 2)), deeper=smooth(y1 - 3, y0, s.y) * .5)
        return tr, s
    if kind == "round":
        r = w * .40
        cy = r + 6
        tr = _trunk(w, h, cx, cy + r * .55, 6.2 * max(1., w / 100), seed)
        s.lay(s.mask(*_fringe(cx, cy, r * 1.04, int(30 * many), seed)), c[0], 0, k * .8)
        s.card(s.mask(*_branches(s, cx, cy + r * .95, cy - r * .62, r * .78, 5, 3.4)))
        for i, (dx, dy, q) in enumerate(((-.40, .30, .56), (.42, .26, .54), (.02, -.34, .60), (-.02, .42, .46))):
            x, y, rr = cx + dx * r, cy + dy * r, q * r
            s.lay(s.mask(*_fringe(x, y, rr, int(18 * many), seed + i, spin=i), holes=_slits(g, x, y, rr, 4)), c[1 if i < 3 else 2], 2.6, k * .85)
        if name.startswith("great"):
            _hung(s, g, cx, cy + r * .5, r * .8)
        return tr, s
    if kind == "oak":
        ry = h * .36
        cy = ry + 6
        tr = _trunk(w, h, cx, cy + ry * .55, 8.4 * max(1., w / 118), seed)
        big = [(-.60, .16, .60), (.60, .12, .60), (-.24, -.30, .66), (.28, -.34, .62), (0, .22, .66)]
        s.lay(s.mask(*[p for i, (dx, dy, q) in enumerate(big) for p in _fringe(cx + dx * w * .46, cy + dy * ry, q * ry, int(20 * many), seed + i)]), c[0], 0, k * .8)
        s.card(s.mask(*_branches(s, cx, cy + ry * .98, cy - ry * .55, w * .36, 7, 4.2)))
        for i, (dx, dy, q) in enumerate(((-.66, .26, .42), (.66, .22, .42), (-.34, -.30, .46), (.36, -.34, .44), (0, .02, .48), (-.30, .46, .36), (.34, .46, .36))):
            x, y, rr = cx + dx * w * .44, cy + dy * ry, q * ry
            s.lay(s.mask(*_fringe(x, y, rr, int(16 * many), seed + 20 + i, spin=i), holes=_slits(g, x, y, rr, 3)), c[1 if i < 5 else 2], 2.6, k * .85)
        if name.startswith("great"):
            _hung(s, g, cx, cy + ry * .55, w * .36)
        return tr, s
    # willow: long cut strips hanging from an arched crown
    r = w * .30
    cy = r + 5
    tr = _trunk(w, h, cx, cy + r * .4, 7.0, seed)
    s.lay(s.mask(*_fringe(cx, cy, r * 1.15, 26, seed, squash=.8)), c[0], 0, k * .8)
    s.card(s.mask(*_branches(s, cx, cy + r * 1.1, cy - r * .3, r * 1.15, 6, 3.6)))
    for lay_ in range(2):
        cut, slit = [], []
        n = 17 - lay_ * 4
        for i in range(n):
            f = (i + .5) / n * 2 - 1
            x0, y0 = cx + f * r * 1.22, cy - (1 - f * f) * r * .45 + lay_ * 3
            ln = (h - y0 - 16) * g.uniform(.70, .98) * (.72 + .28 * abs(f)) - lay_ * 8
            line = bend(x0, y0, x0 + f * 9 + g.uniform(-2, 2), y0 + ln, -f * .05)
            cut.append(s.stroke(line, 1.0, .5))
            for t in np.arange(.06, 1.0, .085):
                p = line[min(13, int(t * 13.9))]
                for sd in (-1, 1):
                    cut.append(leaf(p[0], p[1], PI / 2 - sd * .55, 6.0 * (1.05 - .4 * t), 2.3))
        s.lay(s.mask(*cut), c[1 + lay_], 2.2, k * .85)
    s.lay(s.mask(*_fringe(cx, cy - 2, r * .72, 20, seed + 5, squash=.72), holes=_slits(g, cx, cy - 2, r * .6, 5)), c[1], 2.4, k)
    return tr, s


def great_lantern():
    """The lantern everything is lit by: a tall drum of oiled paper in a cut-card frame, with stars and birds cut round it."""
    z = 1.12
    w, h = 76, 120 + 8 / z
    s = Stack(w, h, 77, z)
    cx, foot = w / 2, 120
    top, bot, r = 24, 84, 25
    x = (s.x - cx) / r
    drum = s.mask([(cx - r * .80, top), (cx + r * .80, top), (cx + r, top + 18), (cx + r, bot - 18), (cx + r * .74, bot), (cx - r * .74, bot), (cx - r, bot - 18), (cx - r, top + 18)])
    s.lay(drum, (1., .93, .70), 0)
    hot = np.exp(-(x ** 2 * 1.5 + ((s.y - 58) / 25) ** 2))
    s.glow(drum * hot, (.10, .22, .34), 1.)
    s.t *= (1 - drum * (1 - hot) * .16)[..., None] ** np.array([.6, 1.3, 2.6])
    for i in range(1, 6):                                           # the paper's folds round it
        s.t *= (1 - drum * .13 * np.exp(-((s.y - (top + (bot - top) * i / 6)) / .8) ** 2))[..., None]
    ribs = [s.stroke([(cx + r * q * .80, top), (cx + r * q, top + 18), (cx + r * q, bot - 18), (cx + r * q * .74, bot)], 1.5, 1.5) for q in (-1, -.55, 0, .55, 1)]
    birds = []
    for bx, by, k, f in ((-.28, 44, 1., 1), (.30, 60, .9, -1), (-.76, 62, .6, 1), (.78, 42, .6, -1)):
        X = cx + bx * r
        birds += [[(X - 6 * k * f, by + 1 * k), (X, by - 1.2 * k), (X + 5 * k * f, by - 1.4 * k), (X + 7.6 * k * f, by - .4 * k), (X + 5 * k * f, by + .8 * k), (X, by + 2 * k)],
                  [(X - 1.5 * k * f, by), (X - 4 * k * f, by - 7 * k), (X + 2.6 * k * f, by - .6 * k)], [(X - 5 * k * f, by + .6 * k), (X - 9 * k * f, by - 1 * k), (X - 8 * k * f, by + 2.4 * k)]]
    s.card(s.mask(*ribs, *birds), (.30, .115, .06), .5)
    # its cap, its collar and its stand
    cap = [[(cx - r * .95, top + 1), (cx - r * .62, top - 7), (cx - r * .24, top - 10), (cx - 3, top - 16), (cx + 3, top - 16), (cx + r * .24, top - 10), (cx + r * .62, top - 7), (cx + r * .95, top + 1)]]
    cap += [scallops(cx, top - 18.5, 3.4, 3.4, 8, .12)]
    drops = [leaf(cx + (i - 4.5) * r * .20, top, PI / 2, 6, 3.4) for i in range(10)]
    low = [[(cx - r * .82, bot - 1), (cx + r * .82, bot - 1), (cx + r * .6, bot + 5), (cx - r * .6, bot + 5)]]
    stand = [[(cx - 3, bot + 4), (cx + 3, bot + 4), (cx + 4, foot - 6), (cx - 4, foot - 6)], scallops(cx, bot + 15, 6, 4.4, 10, .12),
             [(cx - 5, foot - 7), (cx + 5, foot - 7), (cx + 17, foot - 1), (cx + 17, foot + 2), (cx - 17, foot + 2), (cx - 17, foot - 1)]]
    for sd in (-1, 1):
        stand.append(s.stroke(bend(cx + sd * 2, bot + 24, cx + sd * 13, bot + 7, sd * .35), 1.6, 1.4))
    holes = [leaf(cx + (i - 2) * 6.4, foot - .4, -PI / 2, 4.2, 2.2) for i in range(5)] + [leaf(cx + (i - 1.5) * r * .36, top - 1.6, -PI / 2, 4.6, 2.2) for i in range(4)]
    s.card(s.mask(*cap, *drops, *low, *stand, holes=holes), CARD, .5)
    s.lay(s.mask(*holes), "amber", 0)
    return s


def lantern_post():
    w, h = 22, 46
    s = Stack(w, h, 78)
    cx, foot = w / 2, h - 8
    s.card(s.mask([(cx - 1.2, 22), (cx + 1.2, 22), (cx + 1.6, foot), (cx - 1.6, foot)], [(cx - 5.5, foot + 1.6), (cx, foot - 3), (cx + 5.5, foot + 1.6)]))
    b = s.mask(scallops(cx, 15, 7.6, 9., 12, .05))
    s.lay(b, "cream", 0, 1.2)                 # (never lit: nothing shines here but the great lantern)
    s.card(s.mask(*[s.stroke(bend(cx + q * 2, 6.4, cx + q * 2, 23.6, -q * .33), .7, .7) for q in (-1, 0, 1)], [(cx - 4, 7.4), (cx - 1.6, 4), (cx + 1.6, 4), (cx + 4, 7.4)],
                  [(cx - 4, 22.6), (cx + 4, 22.6), (cx + 2.4, 25), (cx - 2.4, 25)]), (.26, .10, .07), .4)
    return s


def rock(seed=1):
    w, h = 34, 24
    s = Stack(w, h, 80 + seed)
    foot = h - 8
    for i, (x, hw, hh, c, k) in enumerate(((13, 11, 13, "dusk", 1.1), (22, 10, 10, "rose", 1.0), (16, 8, 6.5, "cream", 1.))):
        pts = [(x - hw, foot + 1), (x - hw * .86, foot - hh * .55), (x - hw * .35, foot - hh), (x + hw * .30, foot - hh * .92), (x + hw * .82, foot - hh * .48), (x + hw, foot + 1)]
        s.lay(s.mask(pts), c, 1.6, k)
        s.lay(s.mask(s.stroke([(x - hw * .3, foot - hh * .8), (x - hw * .05, foot - hh * .3), (x - hw * .3, foot - 1)], .5, .3)), "crimson", 0, .5, edge=0)
    return s


def signboard():
    w, h = 44, 50
    s = Stack(w, h, 90)
    cx, foot = w / 2, h - 8
    s.card(s.mask([(cx - 13, 12), (cx - 10.6, 12), (cx - 10.6, foot + 1), (cx - 13, foot + 1)], [(cx + 13, 12), (cx + 10.6, 12), (cx + 10.6, foot + 1), (cx + 13, foot + 1)]))
    s.card(s.mask([(cx - 17, 9), (cx + 17, 9), (cx + 17, 30), (cx - 17, 30)], scallops(cx, 8, 10, 5, 9, .12), holes=[[(cx - 14.4, 11.4), (cx + 14.4, 11.4), (cx + 14.4, 27.6), (cx - 14.4, 27.6)]]))
    s.lay(s.mask([(cx - 14.4, 11.4), (cx + 14.4, 11.4), (cx + 14.4, 27.6), (cx - 14.4, 27.6)]), "cream", 0)
    s.card(s.mask(scallops(cx - 7.4, 17.6, 3.8, 3.8, 12, .10), *[[(cx - 1, 14 + i * 3.4), (cx + 11 - (i % 2) * 3, 14 + i * 3.4), (cx + 11 - (i % 2) * 3, 15.2 + i * 3.4), (cx - 1, 15.2 + i * 3.4)] for i in range(4)],
                  holes=[scallops(cx - 5.6, 16.6, 3.4, 3.4, 12, 0)]), (.42, .13, .13), .1)
    return s


def fence():
    w, h = 52, 34
    s = Stack(w, h, 91)
    foot = h - 8
    pales = [[(4 + i * 6.4, foot + 1), (4 + i * 6.4, foot - 16 - (i % 2) * 2), (6.2 + i * 6.4, foot - 20 - (i % 2) * 2), (8.4 + i * 6.4, foot - 16 - (i % 2) * 2), (8.4 + i * 6.4, foot + 1)] for i in range(7)]
    rails = [[(1, foot - y), (w - 2, foot - y), (w - 2, foot - y + 2), (1, foot - y + 2)] for y in (12, 5)]
    s.card(s.mask(*pales, *rails, holes=[leaf(6.2 + i * 6.4, foot - 13.4, -PI / 2, 4, 1.8) for i in range(7)]), (.22, .09, .16))
    return s


def reed():
    w, h = 28, 42
    s = Stack(w, h, 92)
    g = np.random.default_rng(92)
    foot = h - 8
    for c, n, k in (("sage", 5, .9), ("teal", 6, 1.3)):
        s.lay(s.mask(*[leaf(14 + g.uniform(-3, 3), foot + 1, -PI / 2 + g.uniform(-.42, .42), g.uniform(20, 31), 2.6) for _ in range(n)]), c, 1.4, k)
    s.card(s.mask(*[p for x, y, a in ((9, 9, -.16), (18, 5, .14)) for p in (s.stroke([(14, foot), (x, y)], .8, .6), leaf(x - a * 5, y + 8, -PI / 2 + a, 9, 3.4))]), (.32, .12, .10))
    return s


def tower():
    w, h = 54, 112
    s = Stack(w, h, 93)
    cx, foot = w / 2, h - 8
    s.lay(s.mask([(cx - 14, foot + 1), (cx - 12, 40), (cx + 12, 40), (cx + 14, foot + 1)]), "plum", 0, 1.5)
    s.lay(s.mask([(cx - 19, 42), (cx, 6), (cx + 19, 42)]), "crimson", 1.4, 1.2)
    s.card(s.mask(*[leaf(cx + (i - 3) * 5.6, 41, PI / 2, 5, 4.4) for i in range(7)], [(cx - 19.5, 40), (cx + 19.5, 40), (cx + 19.5, 42.4), (cx - 19.5, 42.4)], [(cx - .6, 1), (cx + .6, 1), (cx + .6, 10), (cx - .6, 10)], [(cx + .6, 1), (cx + 9, 3.6), (cx + .6, 6)]))
    wins = [[(cx - 4 + dx, y + 8), (cx - 4 + dx, y + 2), (cx - 2 + dx, y), (cx + 1 + dx, y), (cx + 3 + dx, y + 2), (cx + 3 + dx, y + 8)] for dx, y in ((.5, 50), (-5, 66), (6, 74))]
    s.light(s.mask(*wins, scallops(cx, 30, 3.6, 3.6, 8, .2)))
    s.card(s.mask([(cx - 5, foot + 1), (cx - 5, foot - 10), (cx, foot - 14), (cx + 5, foot - 10), (cx + 5, foot + 1)]))
    return s


def house():
    w, h = 72, 70
    s = Stack(w, h, 94)
    cx, foot = w / 2, h - 8
    s.lay(s.mask([(cx - 26, foot + 1), (cx - 26, 32), (cx + 26, 32), (cx + 26, foot + 1)]), "plum", 0, 1.4)
    s.card(s.mask([(cx + 13, 6), (cx + 19, 6), (cx + 19, 22), (cx + 13, 22)]))
    s.lay(s.mask([(cx - 33, 35), (cx - 18, 9), (cx + 18, 9), (cx + 33, 35)], holes=[leaf(cx - 24 + i * 8, 31, -PI / 2, 5, 2.6) for i in range(7)] + [leaf(cx - 15 + i * 7.5, 21, -PI / 2, 5, 2.4) for i in range(5)]), "crimson", 1.2, 1.2)
    s.card(s.mask(*[leaf(cx + (i - 5) * 6, 34, PI / 2, 5, 4.8) for i in range(11)], [(cx - 33.5, 33), (cx + 33.5, 33), (cx + 33.5, 35.4), (cx - 33.5, 35.4)]))
    for x in (cx - 16, cx + 16):
        s.light(s.mask([(x - 5, 42), (x + 5, 42), (x + 5, 53), (x - 5, 53)]))
        s.card(s.mask([(x - .5, 42), (x + .5, 42), (x + .5, 53), (x - .5, 53)], [(x - 5, 47), (x + 5, 47), (x + 5, 48), (x - 5, 48)]))
    s.card(s.mask([(cx - 5.5, foot + 1), (cx - 5.5, foot - 13), (cx, foot - 18), (cx + 5.5, foot - 13), (cx + 5.5, foot + 1)]))
    return s


def _outline(g, x0, x1, top, n, rough):
    """The broken top edge of a cliff, left to right."""
    out = []
    x = x0
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        f = abs(i / n * 2 - 1)
        y = top + 34 * f ** 3 + g.uniform(-rough, rough)
        out += [(x + g.uniform(-2, 2), y), (x + (x1 - x0) / n * g.uniform(.45, .8), y + g.uniform(-2, 2.5))]
    return out[:-1]


def _pines(g, line, n, size):
    """Tiny pines standing along an outline."""
    out = []
    for _ in range(n):
        i = g.integers(1, len(line) - 2)
        t = g.uniform(0, 1)
        x = line[i][0] * (1 - t) + line[i + 1][0] * t
        y = line[i][1] * (1 - t) + line[i + 1][1] * t + 2
        k = size * g.uniform(.7, 1.25)
        for j in range(3):
            out.append([(x - k * (.36 - .08 * j), y - k * .26 * j), (x, y - k * (.52 + .26 * j)), (x + k * (.36 - .08 * j), y - k * .26 * j)])
    return out


SCREEN = (520, 236, 260, 224)          # its size, and where its foot's middle is in it


def screen(door=(120, 28, 44)):
    """The cliff's face, a stage inside a frame of torn rock: each frame out from the picture is a darker paper and stands
    nearer you. The hills and the moon are pale so that the shadows thrown on them are the darkest thing there."""
    w, h, ox, oy = SCREEN
    s = Stack(w, h, 60)
    g = np.random.default_rng(60)
    hw, hh = 190, 112
    X, Y = s.x - ox, oy - s.y                    # across, and up from the foot
    face = s.mask([(ox - hw - 6, oy + 2), (ox - hw - 6, oy - hh - 6), (ox + hw + 6, oy - hh - 6), (ox + hw + 6, oy + 2)])
    # the sky: one sheet, brightest where the lantern strikes it, with the sun-ray cuts of an old theatre cloth
    s.lay(face, "cream", 0, .55, edge=0)
    r = np.hypot(X / 1.35, Y - 26)
    a = np.arctan2(X, Y - 8)
    s.t *= (1 - face * .30 * smooth(60, 190, r))[..., None] ** np.array([.5, 1.2, 1.9])
    rays = smooth(-.10, .10, np.sin(a * 30)) * smooth(30, 90, r)
    s.t *= (1 - face * .075 * rays)[..., None] ** np.array([.4, 1., 1.6])
    # the moon, with its bite
    mx, my = ox - hw * .72, oy - hh * .74
    halo = np.exp(-(np.hypot(s.x - mx, s.y - my) / 30) ** 2)
    s.glow(face * halo, (.03, .06, .10))
    s.lay(s.mask(scallops(mx, my, 19, 19, 24, .05), holes=[scallops(mx + 8, my - 3, 15.6, 15.6, 24, .0)]), "straw", 0, 1.3, edge=.5)
    s.lay(s.mask(scallops(mx - .6, my + .3, 14.6, 14.6, 16, .0), holes=[scallops(mx + 7, my - 3, 14.6, 14.6, 24, .0)]), "amber", .6, .5)
    # clouds: rolls of scalloped paper, two sheets deep
    for cx, cy, n, q in ((-26, .86, 5, 7), (hw * .36, .73, 4, 6.2), (-hw * .5, .55, 3, 5.4), (hw * .80, .90, 3, 5.6)):
        for dep, c, k, dy in ((1.25, "rose", .42, -1.6), (1., "coral", .62, 0)):
            cut = [scallops(ox + cx + i * q * 1.5, oy - cy * hh - q * .25 * (i % 2) + dy, q * dep * (1 + .25 * np.sin(i * 1.9)), q * dep * .9 * (1 + .25 * np.sin(i * 1.9)), 12, .03) for i in range(n)]
            x0, x1 = ox + cx - q * dep, ox + cx + (n - 1) * q * 1.5 + q * dep
            m = s.mask(*cut) * (s.y < oy - cy * hh + 2.4)
            s.drop(m, 0, 1.4, 1.6, .16)
            s.lay(m, c, .8, k)
            m = s.mask([(x0 - 4, oy - cy * hh + .6), (x1 + 4, oy - cy * hh + .6), (x1 - 2, oy - cy * hh + 3), (x0 + 2, oy - cy * hh + 3)])
            s.lay(m, c, 0, k)
    stars = np.random.default_rng(313)
    for i in range(16):
        x, y, q = stars.uniform(-hw + 12, hw - 12), stars.uniform(hh * .45, hh - 8), stars.uniform(1.6, 3.0)
        s.lay(s.mask(scallops(ox + x, oy - y, q, q, 4, .72, PI / 4, 1.)), "amber", 0, .9, edge=0)
    # the hills, three sheets deep, and the village on them; a clear notch where the door is
    dx, dw, dh = door
    def hills(f, holes=(), extra=()):
        xs = np.arange(-hw - 6, hw + 7, 2.)
        up = f(xs)
        return s.mask([(ox - hw - 6, oy + 2)] + [(ox + x, oy - u) for x, u in zip(xs, up)] + [(ox + hw + 6, oy + 2)], *extra, holes=holes)
    for f, c, k in ((lambda x: 33 + 9 * np.sin(x * .021 + 2.2) + 5 * np.sin(x * .057), "rose", .34),
                    (lambda x: 23 + 9 * np.sin(x * .026 + .9) + 5 * np.sin(x * .071 + 1.), "coral", .50)):
        m = hills(f)
        s.drop(m, 0, -1.6, 1.6, .12)
        s.lay(m, c, 1.2, k)
    near = lambda x: 13 + 7 * np.sin(x * .031 + .5) + 5 * np.sin(x * .093 + 1.7)
    town, lit = [], []
    for bx, what in ((-hw * .84, 0), (-hw * .64, 1), (-hw * .36, 2), (hw * .30, 1), (hw * .84, 2), (-hw * .5, 1), (-hw * .1, 0), (-hw * .22, 1), (hw * .06, 1), (hw * .42, 1)):
        x, y = ox + bx, oy - near(np.array(bx)) + 1
        if what == 0:
            town += [[(x - 8, y + 1), (x - 8, y - 11), (x + 8, y - 11), (x + 8, y + 1)], [(x - 10.5, y - 10.4), (x, y - 21), (x + 10.5, y - 10.4)], [(x + 4, y - 13), (x + 4, y - 21), (x + 6.6, y - 21), (x + 6.6, y - 12)]]
            lit += [[(x - 4.4, y - 8), (x - 1, y - 8), (x - 1, y - 4), (x - 4.4, y - 4)], [(x + 1, y - 8), (x + 4.4, y - 8), (x + 4.4, y - 4), (x + 1, y - 4)]]
        elif what == 1:
            for j in range(3):
                town.append([(x - 8.4 + 2.2 * j, y + 1 - j * 6.6), (x, y - 11 - j * 6.6), (x + 8.4 - 2.2 * j, y + 1 - j * 6.6)])
            lit += [leaf(x + d, y - 1.4 - j * 6.6, -PI / 2, 3.4, 1.2) for j in range(2) for d in ((-3.4, 0, 3.4) if j == 0 else (-1.8, 1.8))]
        else:
            town += [[(x - 5, y + 1), (x - 5, y - 26), (x + 5, y - 26), (x + 5, y + 1)], [(x - 7.6, y - 25.6), (x, y - 37), (x + 7.6, y - 25.6)]]
            lit += [[(x - 1.6, y - 17), (x - 1.6, y - 20), (x, y - 22), (x + 1.6, y - 20), (x + 1.6, y - 17)], [(x - 1.6, y - 8), (x - 1.6, y - 11), (x, y - 13), (x + 1.6, y - 11), (x + 1.6, y - 8)]]
    arch = [(ox + dx - dw / 2 - 3, oy + 3), (ox + dx - dw / 2 - 3, oy - dh + dw / 2)] + [(ox + dx + np.cos(q) * (dw / 2 + 3), oy - dh + dw / 2 + np.sin(q) * (dw / 2 + 3)) for q in np.linspace(PI, 2 * PI, 12)] + [(ox + dx + dw / 2 + 3, oy + 3)]
    m = hills(near, extra=town, holes=lit + [arch])
    s.drop(m, 0, -1.6, 1.8, .16)
    s.lay(m, "crimson", 1.2, .62)
    s.lay(s.mask(*lit), "straw", 0, .5)
    seam = np.clip(ndi.gaussian_filter(s.mask(arch), K * .22) * 2 - .2, 0, 1) * (1 - ndi.binary_erosion(s.mask(arch) > .5, iterations=int(K * .8)))
    s.t *= (1 - np.clip(seam, 0, 1) * .34)[..., None] ** np.array([.6, 1., 1.3])
    # the frame: torn sheets of rock, each wider than the last, each darker, each nearer
    for i, (c, k, out_, top, open_) in enumerate((("amber", .85, 14, 126, 0), ("coral", 1.0, 24, 142, 5), ("crimson", .95, 36, 158, 11), ("plum", 1.05, 48, 172, 18), (CARD, 0, 60, 150, 30))):
        x0, x1 = ox - hw - out_, ox + hw + out_
        line = _outline(g, x0 + 5, x1 - 5, oy - top - (40 if i == 4 else 0), 16 + i * 2, 3.5)
        line = [(x, min(y, oy - hh - open_ - 13 + 2 * np.sin(x * .3))) for x, y in line]
        hole = [(ox - hw - open_, oy + 4)]
        q = 9
        for j in range(q + 1):
            hole.append((ox - hw - open_ + g.uniform(-1.6, 1.6) * (i > 0), oy - (hh + open_ * .9) * j / q))
        for j in range(1, 24):
            f = j / 24
            hole.append((ox - hw - open_ + (hw + open_) * 2 * f, oy - hh - open_ * (.9 + .5 * np.sin(PI * f)) + g.uniform(-1.4, 1.4) * (i > 0)))
        for j in range(q, -1, -1):
            hole.append((ox + hw + open_ + g.uniform(-1.6, 1.6) * (i > 0), oy - (hh + open_ * .9) * j / q))
        hole.append((ox + hw + open_, oy + 4))
        body = [(x0, oy + 1)] + [(x0 + g.uniform(-2, 3), oy - top * t) for t in (.25, .5)] + line + [(x1 + g.uniform(-3, 2), oy - top * t) for t in (.5, .25)] + [(x1, oy + 1)]
        trees = _pines(g, line, 5 + i * 2, 13 + i * 1.5) if i in (1, 3) else []
        if i == 4:                    # the last is only the two shoulders of rock, in front, with a drape of leaves between them
            body = None
            cut = []
            for sd in (-1, 1):
                xa = ox + sd * (hw + 22)
                cut.append([(xa, oy + 2), (xa + sd * 4, oy - 38), (xa - sd * 1, oy - 74), (xa + sd * 5, oy - 108), (xa + sd * 2, oy - 128), (xa + sd * 13, oy - 146), (xa + sd * 24, oy - 128), (xa + sd * 33, oy - 92), (xa + sd * 36, oy - 40), (xa + sd * 40, oy + 2)])
                for j in range(16):
                    cut.append(leaf(xa + sd * 2, oy - 126 + j * 7.4, PI / 2 + sd * (1.15 - (j % 2) * .35), 9 - j * .2, 4))
            m = s.mask(*cut)
            s.drop(m, 0, 1.5, 3, .3)
            s.card(m, (.20, .095, .18), .4)
            break
        m = s.mask(body, *trees, holes=[hole])
        s.drop(m, 0, 2.2, 3.4, .34)
        s.lay(m, c, 1.0, k * 1.0, deeper=smooth(oy - 20, oy - top - 30, s.y) * .35)
        for _ in range(26):                                        # the rock's beds, scored into the sheet
            yy = g.uniform(6, top - 4)
            for sd in (-1, 1):
                if g.random() < .6:
                    xa = ox + sd * (hw + open_ + g.uniform(1, 5))
                    q = s.stroke([(xa, oy - yy), (xa + sd * g.uniform(5, 11), oy - yy + g.uniform(-1.4, 1.4))], .7, .2)
                    s.t *= (1 - s.mask(q) * m * .30)[..., None]
    lip = s.mask([(ox - hw - 58, oy - 1.6)] + [(ox + x, oy - 2.4 - 1.4 * np.sin(x * .11)) for x in range(-hw - 56, hw + 57, 6)] + [(ox + hw + 58, oy - 1.6), (ox + hw + 58, oy + 3), (ox - hw - 58, oy + 3)])
    s.card(lip, (.20, .095, .18), .5)
    return s


def cart():
    """The puppeteer's: a little stage on two wheels, curtain drawn back, set for a play about a moon and a bird."""
    w, h = 72, 74
    s = Stack(w, h, 95)
    cx, foot = w / 2, h - 8
    s.card(s.mask([(cx + 20, foot - 14), (cx + 34, foot - 5), (cx + 34, foot - 2.6), (cx + 18, foot - 11)], [(cx - 23, foot - 12), (cx - 20.6, foot - 12), (cx - 20.6, foot + 1), (cx - 23, foot + 1)]))
    s.lay(s.mask([(cx - 24, 18), (cx + 24, 18), (cx + 24, foot - 11), (cx - 24, foot - 11)]), "crimson", 0, 1.1)
    # the stage: a lit cloth, a moon, hills, and room for a bird
    s.light(s.mask([(cx - 16, 22), (cx + 16, 22), (cx + 16, 44), (cx - 16, 44)]), (.99, .86, .56))
    s.lay(s.mask(scallops(cx + 7, 29, 4.2, 4.2, 20, 0), holes=[scallops(cx + 9, 28, 3.5, 3.5, 20, 0)]), "coral", 0, .8, edge=.1)
    s.lay(s.mask([(cx - 16, 44.5)] + [(cx + x, 40 - 2.4 * np.sin(x * .3 + 1)) for x in range(-16, 17, 2)] + [(cx + 16, 44.5)]), "plum", .6, .9)
    for sd in (-1, 1):                                                   # the curtain, caught back at each side
        for j in range(3):
            x = cx + sd * (17.5 - j * 2.6)
            s.lay(s.mask([(x + sd * 1.6, 20), (x - sd * 3.4, 20), (x - sd * 1.6, 31 + j), (x + sd * .6, 37 - j), (x + sd * .4, 45), (x + sd * 2.6, 45)]), "coral", .5, .9)
    s.card(s.mask([(cx - 26, 17), (cx + 26, 17), (cx + 26, 20), (cx - 26, 20)], [(cx - 26, 44), (cx + 26, 44), (cx + 26, 47), (cx - 26, 47)], [(cx - 26, 18), (cx - 23.4, 18), (cx - 23.4, foot - 10), (cx - 26, foot - 10)], [(cx + 26, 18), (cx + 23.4, 18), (cx + 23.4, foot - 10), (cx + 26, foot - 10)]), (.24, .10, .13))
    s.lay(s.mask(*[leaf(cx + i * 7.4, 51.6, a, 5, 3) for i in range(-2, 3) for a in (0, PI / 2, PI, -PI / 2)]), "straw", 0, .6)
    # its awning, and a pennant
    s.lay(s.mask([(cx - 21, 7), (cx + 21, 7), (cx + 29, 18), (cx - 29, 18)], *[scallops(cx - 25.4 + i * 7.25, 18, 3.6, 4.4, 14, 0) for i in range(8)]), "crimson", 1.4, .8)
    s.lay(s.mask(*[[(cx - 21 + i * 10.5, 7), (cx - 15.75 + i * 10.5, 7), (cx - 21.75 + i * 14.5, 18), (cx - 29 + i * 14.5, 18)] for i in range(4)], *[scallops(cx - 25.4 + i * 14.5, 18, 3.6, 4.4, 14, 0) for i in range(4)]), "cream", .4, .9)
    s.card(s.mask([(cx - .5, 0.6), (cx + .5, .6), (cx + .5, 8), (cx - .5, 8)], [(cx + .5, .8), (cx + 8, 3), (cx + .5, 5.4)]))
    for x in (cx - 12, cx + 13):
        r = 9.6
        y = foot + 1 - r
        s.card(s.mask(scallops(x, y, r, r, 16, .05), holes=[[(x + np.cos(a - .30) * r * .30, y + np.sin(a - .30) * r * .30), (x + np.cos(a - .30) * r * .76, y + np.sin(a - .30) * r * .76), (x + np.cos(a + .30) * r * .76, y + np.sin(a + .30) * r * .76), (x + np.cos(a + .30) * r * .30, y + np.sin(a + .30) * r * .30)] for a in np.arange(6) * PI / 3]), (.22, .09, .13))
    return s


def moon():
    w, h = 44, 76
    s = Stack(w, h, 96)
    cx, foot = w / 2, h - 8
    s.card(s.mask([(cx - 1, 6), (cx + 1, 6), (cx + 1.5, foot), (cx - 1.5, foot)], [(cx - 8, foot + 1.6), (cx, foot - 4), (cx + 8, foot + 1.6)], s.stroke(bend(cx, 8, cx + 14, 9, -.22), 1.4, 1.)))
    s.card(s.mask([(cx + 13.4, 8), (cx + 14, 8), (cx + 14, 22), (cx + 13.4, 22)]), edge=.1)
    x, y = cx + 4, 31
    s.lay(s.mask(scallops(x, y, 15, 15, 26, .04), holes=[scallops(x - 6.6, y - 2.4, 12.4, 12.4, 26, 0)]), "straw", 0, .6)
    s.lay(s.mask(scallops(x + .6, y + .6, 11.8, 11.8, 26, .0), holes=[scallops(x - 5.0, y - 1.6, 11.6, 11.6, 26, 0), leaf(x + 7.4, y - 1, 1.9, 3.4, 1.5)]), "cream", .8, .7)
    for dx, y1 in ((-9, 26), (-13, 38)):
        s.card(s.mask([(cx + dx - .25, 9), (cx + dx + .25, 9), (cx + dx + .25, y1), (cx + dx - .25, y1)]), edge=.1)
        s.lay(s.mask(scallops(cx + dx, y1 + 2, 4.4, 4.4, 5, .55, -PI / 2, 1.)), "straw", 0, .7)
    s.card(s.mask(s.stroke(bend(cx, 9, cx - 14, 9.4, .10), 1.3, .9)))
    return s


def puppet():
    """A jointed puppet on its stick, one arm up."""
    w, h = 36, 62
    s = Stack(w, h, 97)
    cx, foot = w / 2, h - 8
    s.card(s.mask([(cx - .9, 26), (cx + .9, 26), (cx + 1.2, foot), (cx - 1.2, foot)], [(cx - 5.5, foot + 1.4), (cx, foot - 3), (cx + 5.5, foot + 1.4)]))
    for sd, a, b in ((-1, 2.05, 1.75), (1, -.62, -1.25)):                 # arms: two pieces each, pinned
        x0, y0 = cx + sd * 5, 20.6
        x1, y1 = x0 + np.cos(a) * 7.4, y0 + np.sin(a) * 7.4
        s.lay(s.mask(leaf(x0 - np.cos(a) * 1.4, y0 - np.sin(a) * 1.4, a, 10, 4.2)), "crimson", .6, .9)
        s.lay(s.mask(leaf(x1 - np.cos(b) * 1.4, y1 - np.sin(b) * 1.4, b, 9, 3.4)), "coral", .5, .9)
        s.card(s.mask(scallops(x1, y1, .8, .8, 8, 0)), edge=.6)
    for sd in (-1, 1):                                                 # legs
        s.lay(s.mask(leaf(cx + sd * 2.6, 34, PI / 2 - sd * .16, 13, 4.2)), "plum", .5, .9)
        s.card(s.mask([(cx + sd * 4.2 - 2, 46), (cx + sd * 4.2 + 2, 46), (cx + sd * 6.2 + 1.6, 48.6), (cx + sd * 4.2 - 2, 48.6)]))
    s.lay(s.mask([(cx - 5.4, 18), (cx + 5.4, 18), (cx + 8, 37)] + [(cx + 8 - i * 4, 37 + (i % 2) * 2.4) for i in range(5)], holes=[leaf(cx, 23 + i * 5, -PI / 2, 3, 2.2) for i in range(3)]), "crimson", .8, .8)
    s.lay(s.mask(scallops(cx, 18, 6.4, 2.8, 9, .25)), "cream", .5, .8)
    s.lay(s.mask(scallops(cx, 11.4, 5.6, 6., 24, 0), [(cx + 4.4, 10.6), (cx + 7.6, 12.4), (cx + 4.6, 13.4)], holes=[scallops(cx + 2.2, 10.8, .9, 1.1, 10, 0)]), "cream", .6, .8)
    s.card(s.mask([(cx - 6.4, 9.4), (cx - 1.6, -.4 + 1), (cx + 6.6, 8), (cx + 7.4, 9.4), (cx - 7.2, 10.4)], scallops(cx - 1.8, 1.8, 1.7, 1.7, 10, .2)), (.30, .11, .13))
    return s


def stump():
    s = Stack(28, 24, 98)
    f = 18
    s.card(s.mask([(8.6, 8), (19.4, 8), (20, f - 3), (24, f + 1.2), (4, f + 1.2), (8, f - 3)]), (.24, .11, .13))
    s.lay(s.mask(scallops(14, 8, 6, 3., 14, .05)), "cream", 0, .8)
    s.lay(s.mask(scallops(14, 8, 3.6, 1.8, 14, .05), holes=[scallops(14, 8, 2.6, 1.2, 14, 0)]), "coral", 0, .7, edge=0)
    return s


def offcut():
    """What's left when somebody has cut something out: a curl or two of paper, and the hole a bird went out by."""
    s = Stack(24, 18, 99)
    f = 14
    s.lay(s.mask([(4, f), (3, 6), (12, 4), (13.4, f - 1.6)], holes=[[(6, 9), (8.4, 9.4), (10.8, 6.8), (10.2, 10), (8, 11.4)]]), "cream", 0, .5)
    s.lay(s.mask(s.stroke([(11, f), (13, 8), (17, 6.4), (19.4, 9), (17.6, 11), (16, 9.6)], 3., 2.2)), "coral", 1., .7)
    s.lay(s.mask(leaf(9, f + 1, -.12, 11, 3.6)), "straw", .8, .6)
    return s


def bird():
    """The one the mural was missing: dark card, wings up, slit so the light comes through, on a stick."""
    z = .76                       # (its wing tips have to clear the cliff's foot)
    w, h = 40, 28 + 8 / z
    s = Stack(w, h, 101, z)
    cx, foot = w / 2, 28
    y = 17.
    s.card(s.mask([(cx - .6, y + 2), (cx + .6, y + 2), (cx + .8, foot + 3), (cx - .8, foot + 3)]), (.42, .20, .10))
    far = [(cx + 1, y), (cx + 1, y - 9), (cx + 6, y - 15), (cx + 11, y - 16.4), (cx + 9.6, y - 9), (cx + 6, y - 2)]
    s.card(s.mask(far, holes=[leaf(cx + 3.4 + i * 2.2, y - 4 - i * 1.6, -PI / 2 + .42, 7.4 - i, 1.5) for i in range(3)]), (.40, .12, .10), .8)
    body = [(cx - 15, y + 6.6), (cx - 9, y + 1.4), (cx - 2, y - 1.6), (cx + 5, y - 3.4), (cx + 8, y - 5.6), (cx + 11, y - 5), (cx + 12.4, y - 3.2), (cx + 15.6, y - 2.2), (cx + 12.2, y - 1.4), (cx + 9, y + 2.2), (cx + 3, y + 4.6), (cx - 4, y + 5), (cx - 9, y + 5), (cx - 14, y + 9.4), (cx - 12.6, y + 6.6)]
    s.card(s.mask(body, holes=[scallops(cx + 10, y - 3.4, .75, .75, 10, 0)]), (.22, .08, .09), .8)
    near = [(cx + 4, y - 1), (cx + 1, y - 10), (cx - 4, y - 15.4), (cx - 11, y - 16.6), (cx - 8.6, y - 11), (cx - 7.4, y - 5), (cx - 3, y + 1)]
    s.card(s.mask(near, holes=[leaf(cx + .6 - i * 2.3, y - 2.6 - i * 1.7, -PI / 2 - .42, 9 - i * 1.2, 1.7) for i in range(3)]), (.26, .09, .09), .9)
    return s


def mote():
    """A speck of dust in the light."""
    y, x = np.mgrid[0:9, 0:9] - 4.
    a = np.clip(1 - np.hypot(x, y) / 4.4, 0, 1) ** 1.3
    return Image.fromarray((np.dstack([np.ones((9, 9, 3)), a]) * 255 + .5).astype(np.uint8), "RGBA")


# ---- the way home
DOOR_ = (60, 80, 71)            # its picture, and the row it stands on (PortalView: anchor_y)


def _oval(k, n=0, depth=0., spin=0.):
    """The doorway, k times as big."""
    return scallops(30, 45, 11.5 * k, 18.5 * (1 + (k - 1) * .72), max(n, 40) if not n else n, depth, spin)


def portal_frame():
    w, h, foot = DOOR_
    s = Stack(w, h, 110)
    way = [_oval(1.)]
    # a wreath of leaves round it, three sheets deep, and the arch they hang on
    for ring, c, k, n, ln in ((1.62, "dusk", .9, 23, 12), (1.42, "rose", .8, 21, 11), (1.24, "cream", .8, 19, 9.5)):
        cut = [_oval(ring)]
        for i in range(n):
            a = 2 * PI * (i + .5 * (ring < 1.5)) / n
            if abs(np.sin(a)) > .82 and np.sin(a) > 0:
                continue
            x, y = 30 + np.cos(a) * 11.5 * ring, 45 + np.sin(a) * 18.5 * (1 + (ring - 1) * .72)
            cut.append(leaf(x - np.cos(a) * 3, y - np.sin(a) * 3, a - .34, ln, ln * .42))
        m = s.mask(*cut, holes=way) * (s.y < foot - 6)
        s.drop(m, 0, 1., 1.6, .25)
        s.lay(m, c, 1.2, k)
    holes = [leaf(30 + np.cos(a) * 11.5 * 1.10, 45 + np.sin(a) * 18.5 * 1.07, a, 3.4, 2.) for a in np.arange(18) * PI / 9 + .17 if np.sin(a) < .8]
    s.card(s.mask(_oval(1.36), holes=way + holes), (.26, .11, .16), .5)
    s.a *= 1 - s.mask(*holes)
    s.lay(s.mask(scallops(30, 13.6, 6.4, 6.4, 5, .52, -PI / 2, 1.)), "straw", 1., .5)
    for i, (hw, y, c) in enumerate(((19, foot - 7, "rose"), (24, foot - 3.6, "cream"))):
        m = s.mask([(30 - hw + 2, y), (30 + hw - 2, y), (30 + hw, y + 5), (30 - hw, y + 5)])
        s.drop(m, 0, -1, 1.4, .3)
        s.lay(m, c, .6, .8)
    return s


def portal_light():
    """What shines through the holes in its frame."""
    m = Stack(*DOOR_[:2], 111).mask(_oval(1.34), holes=[_oval(1.02)])
    m = ndi.gaussian_filter(m, K * .3)
    n = SS
    a = m.reshape(m.shape[0] // n, n, m.shape[1] // n, n).mean((1, 3))
    return Image.fromarray((np.dstack([np.ones(a.shape + (3,)), a]) * 255 + .5).astype(np.uint8), "RGBA")


def portal_swirl(frames=8):
    """Looking in: ring behind ring of scalloped paper, each turned a little on the last, going back to the light. Greys (tinted)."""
    w, h, _ = DOOR_
    out = Image.new("RGBA", (w * S * frames, h * S))
    for f in range(frames):
        s = Stack(w, h, 112)
        lit = s.mask(_oval(1.04))
        s.a = lit
        s.t = np.ones_like(s.t)
        n = 7
        for i in range(n - 1, -1, -1):                      # the deepest first
            k = 1.04 * (1 - i / n) ** 1.05 if i else 1.04
            hole = scallops(30, 45 + (n - i) * 0., 11.5 * k * (n - i - .55) / (n - i), 18.5 * k * (n - i - .55) / (n - i), 7, .20, (1 if i % 2 else -1) * 2 * PI * f / (7 * frames) + i * .4)
            m = lit * (1 - s.mask(hole))
            v = .74 + .26 * (i / (n - 1)) ** .8
            sh = ndi.gaussian_filter(m, K * 1.1)
            s.t *= (1 - sh * .34)[..., None]
            rim = np.clip((1 - ndi.gaussian_filter(m, K * .22)) * 2, 0, 1) * m * (hole is not None)
            s.t = s.t * (1 - m[..., None]) + (v * s.fibre + rim * .30)[..., None] * m[..., None]
        out.paste(s.image(), (f * w * S, 0))
    return out


# ---- the ground's own small things, and the maps the game lights it by
BITS = ("tuft_a", "tuft_b", "tuft_c", "flower_a", "flower_b", "flower_c", "scrap_a", "scrap_b", "stone_a", "fern_a")


def bit(name):
    s = Stack(26, 24, 100 + BITS.index(name))
    g = np.random.default_rng(100 + BITS.index(name))
    f = 19
    if name.startswith("tuft"):
        c = {"a": ("sage", "teal"), "b": ("amber", "crimson"), "c": ("teal", "indigo")}[name[-1]]
        for cc, n, k in ((c[0], 6, .9), (c[1], 5, 1.0)):
            s.lay(s.mask(*[leaf(13 + g.uniform(-4, 4), f + 1, -PI / 2 + g.uniform(-.7, .7), g.uniform(8, 15), 2.4) for _ in range(n)]), cc, 1, k)
    elif name.startswith("flower"):
        c = {"a": ("coral", "straw"), "b": ("dusk", "cream"), "c": ("cream", "amber")}[name[-1]]
        s.lay(s.mask(s.stroke(bend(13, f + 1, 13.6, 9, .1), 1., .7), leaf(13, f - 1, -.9, 7, 2.6), leaf(13, f - 2, -2.3, 6, 2.6)), "teal", 0, 1.1)
        s.lay(s.mask(*[leaf(13.6, 8, 2 * PI * i / 7 - PI / 2, 6.4, 3.6) for i in range(7)]), c[0], .4, .9)
        s.lay(s.mask(*[leaf(13.6, 8, 2 * PI * (i + .5) / 7 - PI / 2, 4.2, 2.4) for i in range(7)]), c[0], .4, .9)
        s.lay(s.mask(scallops(13.6, 8, 1.9, 1.9, 6, .1)), c[1], 0, .7)
    elif name.startswith("scrap"):
        for i in range(3):
            x, y, a = 7 + i * 5 + g.uniform(-1, 1), 15 + g.uniform(-2, 3), g.uniform(0, 6)
            s.lay(s.mask(leaf(x, y, a, 5.4, 2.8)), (("amber", "coral", "rose") if name[-1] == "a" else ("sky", "cream", "dusk"))[i], 0)
    elif name.startswith("stone"):
        for x, r, c in ((10, 5, "dusk"), (16, 3.6, "plum")):
            s.lay(s.mask([(x - r, f + 1), (x - r * .7, f - r * .7), (x + r * .2, f - r), (x + r, f - r * .2), (x + r, f + 1)]), c, 1)
    else:
        for a in (-.95, -.35, .25, .85):
            x1, y1 = 13 + np.sin(a) * 11, f + 1 - np.cos(a) * 14
            line = bend(13, f + 1, x1, y1, a * .25)
            cut = [s.stroke(line, .9, .4)]
            for j in range(3, 14, 2):
                for sd in (-1, 1):
                    cut.append(leaf(line[j][0], line[j][1], np.arctan2(y1 - f, x1 - 13) + sd * .95, 4.6 * (1.15 - j / 16), 1.7))
            s.lay(s.mask(*cut), "sea" if abs(a) > .6 else "teal", .8, 1.)
    return s


def scatter(spec, seed=1798):
    """Tufts and flowers, in drifts: [name, x, y], north to south."""
    r = np.random.default_rng(seed)
    x0, y0 = spec["bounds"]["min"]
    x1, y1 = spec["bounds"]["max"]
    step = 30
    n = ((y1 - y0) // step + 1, (x1 - x0) // step + 1)
    drift, kind = noise(n, (3.4, 3.4), 5), noise(n, (4.5, 4.5), 6)
    keep = [(p["position"], 22) for p in spec["props"]] + [(p["position"], 46) for p in spec["portals"]] + [(p["center"], p["radius"] + 10) for p in spec["ponds"]]
    b = spec["buildings"][0]["rect"]
    keep += [((b[0] + b[2] * i / 8, b[1] + b[3]), 48) for i in range(9)] + [(spec["buildings"][0]["lantern"], 70)]
    at, far = np.array([k[0] for k in keep], float), np.array([k[1] for k in keep], float)
    out = []
    for j in range(n[0]):
        for i in range(n[1]):
            x, y = x0 + (i + r.random()) * step, y0 + (j + r.random()) * step
            roll, pick, k = r.random(), r.random(), kind[j, i]
            if roll > .02 + .60 * smooth(.45, 1.7, drift[j, i]) or (np.hypot(at[:, 0] - x, at[:, 1] - y) < far).any():
                continue
            if pick < .10:
                name = "scrap_a" if pick < .05 else "scrap_b"
            elif pick > .72:
                name = "flower_a" if k > .4 else "flower_c" if k > -.4 else "flower_b"
            elif pick > .62:
                name = "fern_a"
            else:
                name = "tuft_a" if k > .2 else "tuft_c" if pick < .4 else "tuft_b"
            out.append([name, round(x, 1), round(y, 1)])
    return sorted(out, key=lambda b: b[2])


def ground_tile(n=1024):
    """The floor's paper, all of it tiling: crumpled once and smoothed out again. RG: which way each facet leans. B: fibres."""
    g = np.random.default_rng(7)
    H = np.zeros((n, n))
    y, x = np.mgrid[0:n, 0:n].astype(float)
    wx, wy = noise((n, n), (n * .05, n * .05), 11) * n * .005, noise((n, n), (n * .05, n * .05), 12) * n * .005
    nx, ny = np.zeros((n, n)), np.zeros((n, n))
    for count, k in ((26, .60), (90, .42), (300, .20)):            # facets, big to small
        pts = g.uniform(0, n, (count, 2))
        all_ = np.concatenate([pts + (a * n, b * n) for a in (-1, 0, 1) for b in (-1, 0, 1)])
        from scipy.spatial import cKDTree
        _, who = cKDTree(all_).query(np.stack([(x + wx) % n, (y + wy) % n], -1).reshape(-1, 2), workers=4)
        lean = g.normal(0, 1, (count, 2))
        nx += k * ndi.gaussian_filter(lean[who % count, 0].reshape(n, n), 1.3, mode="wrap")
        ny += k * ndi.gaussian_filter(lean[who % count, 1].reshape(n, n), 1.3, mode="wrap")
    F = .5 + .11 * noise((n, n), (1.6, 9), 1) + .11 * noise((n, n), (9, 1.6), 2) + .08 * noise((n, n), (1.2, 1.2), 3)
    return Image.fromarray((np.clip(np.dstack([.5 + nx * .2, .5 + ny * .2, F]), 0, 1) * 255 + .5).astype(np.uint8), "RGB")


def drum(n=512):
    """What is cut round the great lantern's drum, tiling both ways: birds, leaves, moons, stars and a fox. Up is away from the
    lantern. R: 1 where the light comes through, soft at the edge."""
    q = 2
    im = Image.new("L", (n * 3 * q, n * 3 * q), 0)
    d = ImageDraw.Draw(im)

    def put(polys, x, y, k, a=0., holes=()):
        c, s = np.cos(a), np.sin(a)
        for fill, group in ((255, polys), (0, holes)):
            for pts in group:
                P = np.array(pts, float) * k
                P = np.stack([P[:, 0] * c - P[:, 1] * s + x, P[:, 0] * s + P[:, 1] * c + y], -1)
                for ox in range(3):
                    for oy in range(3):
                        d.polygon([((u + ox * n) * q, (v + oy * n) * q) for u, v in P], fill=fill)
    def curve(*pts):
        """A closed smooth outline through pts."""
        P = np.array(pts, float)
        m = len(P)
        out = []
        for i in range(m):
            a, b, c, e = P[i - 1], P[i], P[(i + 1) % m], P[(i + 2) % m]
            for t in np.linspace(0, 1, 8, endpoint=False):
                out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t * t + (3 * b - a - 3 * c + e) * t ** 3))
        return out
    body = curve((-52, 2), (-30, -7), (0, -10), (26, -13), (40, -19), (52, -15), (66, -11), (52, -7), (40, 3), (12, 12), (-20, 9))
    tail = [(-44, 1), (-86, -14), (-74, 0), (-88, 12)]
    wing = curve((22, -8), (6, -40), (-24, -72), (-46, -80), (-36, -48), (-26, -20), (-14, -4))
    wing2 = curve((16, 4), (2, 34), (-22, 58), (-38, 62), (-30, 36), (-16, 10))
    slit = [leaf(-4 - i * 9, -26 - i * 10, 2.5, 26, 6) for i in range(3)]
    for x, y, k, a in ((110, 120, .92, -.12), (372, 372, .98, .10)):
        put([body, tail, wing, wing2], x, y, k, a, slit)
    put([scallops(0, 0, 52, 52, 40, 0)], 372, 112, 1., 0, [scallops(20, -10, 44, 44, 40, 0)])                    # a moon
    for x, y, k in ((252, 58, 1.), (478, 226, .8), (238, 226, .62), (36, 250, .8), (250, 462, .7), (500, 470, .9), (470, 30, .5)):
        put([scallops(0, 0, 24, 24, 5, .58, -PI / 2, 1.)], x, y, k)
    line = bend(0, 60, 14, -64, .10)                                                                             # a spray of leaves
    spray = [Stack.stroke(None, line, 5, 2)] + [leaf(line[j][0], line[j][1], -PI / 2 + sd * .9, 46 * (1.15 - j / 18), 17) for j in range(1, 14, 2) for sd in (-1, 1)]
    put(spray, 128, 366, 1.15, .5)
    put(spray, 300, 236, .8, -.9)
    a = np.asarray(im) / 255.
    a = ndi.gaussian_filter(a, 1.5 * q)[n * q:2 * n * q, n * q:2 * n * q].reshape(n, q, n, q).mean((1, 3))
    return Image.fromarray((a * 255 + .5).astype(np.uint8), "L")


# how the lantern's light goes, by how far it has come (px): gold beside it, ember, rose, then violet in the far wood; and what is
# left where it doesn't reach, which is only what the paper all about gives back
FALL = ((0, (.86, .80, .58)), (170, (.90, .78, .47)), (380, (.98, .74, .37)), (640, (1.00, .66, .33)), (950, (1.00, .58, .34)),
        (1350, (.96, .52, .37)), (1800, (.86, .47, .42)), (2300, (.72, .41, .46)), (3200, (.54, .35, .50)))
DARK = ((0, (.33, .20, .19)), (380, (.27, .155, .21)), (950, (.205, .125, .235)), (1800, (.160, .125, .275)), (3200, (.140, .130, .300)))
LIGHT_MAX, REACH = 1.6, 3200


def ramp(n=256):
    """Top row the light, bottom row the dark, by distance from the lantern (REACH px across); over LIGHT_MAX."""
    x = np.linspace(0, REACH, n)
    rows = [np.stack([ndi.gaussian_filter1d(np.interp(x, [f[0] for f in t], [f[1][i] for f in t]), 4, mode="nearest") for i in range(3)], -1) for t in (FALL, DARK)]
    return Image.fromarray((np.clip(np.stack(rows) / LIGHT_MAX, 0, 1) * 255 + .5).astype(np.uint8), "RGB")


PROPS = {"lf_great_lantern": great_lantern, "lf_lantern_post": lantern_post, "lf_rock": rock, "lf_signboard": signboard,
         "lf_fence": fence, "lf_reed": reed, "lf_cutout_tower": tower, "lf_cutout_house": house,
         "lf_cart": cart, "lf_moon": moon, "lf_puppet_stick": puppet}
MORE = {"stump": stump, "portal_frame": portal_frame, "prop_paper_bird_base": bird}
