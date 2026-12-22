"""DRIFTHALLOW as a woodblock print: snow is the paper left uncut. Baked by tools/gen_drifthallow_wood.py.

Few inks: pale blue, middle blue, Prussian, a green-black for the pines, a brown for wood, the indigo key, and a touch of
vermilion. Every tree is dark wood with bare paper lying along it.
"""
import numpy as np
from block import Print, KEY, PAPER, PALE, MID, DEEP, OFF, K, S, noise, smooth, spline
from PIL import Image
from scipy import ndimage as ndi

PINE = (.145, .285, .315)
PINE2 = (.225, .400, .420)
BARK = (.415, .345, .345)
WOOD = (.640, .485, .385)
STONE = (.500, .560, .625)
STONE2 = (.340, .400, .480)
VERM = (.800, .285, .185)


def lit(s, m, k=2.2, at=.10):
    """The shaded part of a shape (its lower right), with a cut edge."""
    d = ndi.gaussian_filter(m, k * K)
    gy, gx = np.gradient(d)
    v = -(gx * -.55 + gy * -.83)
    return ((v * K * k < -at) & (m > .5)).astype(float)


def mound(s, cx, y, rx, ry, seed=0):
    """Snow heaped at a foot."""
    r = np.random.default_rng(seed + 90)
    t = np.linspace(0, np.pi, 20)
    top = [(cx - np.cos(q) * rx, y - np.sin(q) ** .8 * ry * (1 + r.normal(0, .06))) for q in t]
    m = s.poly(top + [(cx + rx, y + .2), (cx - rx, y + .2)])
    s.bare(m)
    s.block(m, PALE, .08, grade=smooth(cx - rx * .2, cx + rx * .5, s.x) * (1 - smooth(cx + rx * .6, cx + rx * .98, s.x)) * smooth(y - ry, y - ry * .5, s.y) * (1 - smooth(y - ry * .4, y, s.y)))
    s.cut(top[3:-3], .5, taper=(.2, .9, .3))


# ---------------------------------------------------------------- trees (trunk sheet, crown sheet)
def pine(seed, w=54, h=78):
    t, s = Print(w, h, seed), Print(w, h, seed + 50)
    r = s.r
    cx, foot = w / 2, h - 6
    m = t.poly([(cx - 1.7, foot - 24), (cx + 1.7, foot - 24), (cx + 2.7, foot), (cx - 2.7, foot)])
    t.block(m, BARK, .25)
    t.block(m * (t.x > cx + .5), (.27, .225, .26), .2)
    for i in range(4):
        x = cx + r.uniform(-1.8, 1.8)
        y = foot - r.uniform(3, 14)
        t.cut([(x, y - 3), (x + .15, y + 2)], .3)
    t.outline(m, .55)
    mound(t, cx, foot + .6, 7.5, 2.7, seed)
    tiers = 6
    y0, y1 = 3., h - 21.
    lean = r.normal(0, .5)
    for i in range(tiers - 1, -1, -1):
        k = (i + .6) / tiers
        yt = y0 + (y1 - y0) * (i / tiers) ** 1.02 - (0 if i == 0 else 2.)
        yb = y0 + (y1 - y0) * ((i + 1) / tiers) + 2.2
        half = 4.2 + (w * .5 - 6.) * k ** .9
        hl, hr = half * r.uniform(.92, 1.06), half * r.uniform(.92, 1.06)
        # the bough's lower edge: needles cut as points, hanging a little
        n = int(9 + half * .7)
        low = []
        for j in range(n * 2 + 1):
            u = -1 + j / n
            x = cx + (hl if u < 0 else hr) * u
            yy = yb - 1.6 + 2.6 * abs(u) ** 1.6
            low.append((x + r.normal(0, .12), yy + (1.9 if j % 2 else -.7) * r.uniform(.7, 1.2)))
        up = [(cx + lean * (1 - k) + hr * 1.02, yb + 1.2), (cx + hr * .52, yb - (yb - yt) * .48), (cx + lean, yt)]
        ul = [(cx + lean, yt), (cx - hl * .52, yb - (yb - yt) * .48), (cx - hl * 1.02, yb + 1.2)]
        shape = np.concatenate([spline(ul, 14), low, spline(up, 14)])
        g = s.poly(shape)
        s.block(g, PINE, .22)
        s.block(s.poly(shape, off=(-2.6, -.4)) * g * (s.y > yb - 5.5), PINE2, .3, grade=.8 * smooth(yb - 6, yb, s.y) * (1 - smooth(cx - hl * .5, cx + hr * .3, s.x)))
        s.outline(g, .5)
        # snow along the bough: paper, its lower edge in soft tongues
        drop = r.uniform(.50, .64)
        base = []
        nn = 5 + int(half * .24)
        for j in range(nn * 6 + 1):
            u = -1 + 2 * j / (nn * 6)
            x = cx + (hl if u < 0 else hr) * u * .94
            along = yt + (yb - yt) * (.50 * abs(u) + .50 * u * u)      # follows the slope of the bough
            tongue = abs(np.sin((j / 6. + .13 * seed) * np.pi)) ** .9
            base.append((x, along + (yb - yt) * drop * (1 - .72 * abs(u) ** 1.5) * (.74 + .36 * tongue)))
        snow = s.poly(np.concatenate([spline([(cx + lean, yt - .5), (cx - hl * .52, yb - (yb - yt) * .52), (cx - hl * .97, yb + .6)], 14)[::-1],
                                      spline([(cx + lean, yt - .5), (cx + hr * .52, yb - (yb - yt) * .52), (cx + hr * .97, yb + .6)], 14), base[::-1]]))
        s.bare(snow)
        s.block(snow * s.poly([(cx + 1.2, yt - 3), (w, yt - 3), (w, h), (cx + half * .22, h)]), PALE, .14, grade=.35 + .65 * smooth(cx, cx + hr, s.x))
        s.outline(snow, .40, heavy=.25)
    return t, s


def limbs(r, x, y, a, l, w, depth, out, spread=.62, up=.16):
    """A bare tree, limb by limb: [(points, width at the root)]."""
    n = 4
    pts = [(x, y)]
    for i in range(n):
        a += r.normal(0, .13)
        a += (-np.pi / 2 - a) * up * .5
        x, y = x + np.cos(a) * l / n, y + np.sin(a) * l / n
        pts.append((x, y))
    out.append((pts, w, depth))
    if depth <= 0:
        return
    k = 3 if depth > 2 and r.random() < .5 else 2
    for i in range(k):
        b = a + (i - (k - 1) / 2) * spread * 2 / max(1, k - 1) * r.uniform(.75, 1.2)
        limbs(r, x, y, b, l * r.uniform(.66, .86), w * .62, depth - 1, out, spread, up)
    if depth > 1:                                         # a side twig, partway up
        q = pts[2]
        limbs(r, q[0], q[1], a + r.choice([-1, 1]) * r.uniform(.6, 1.0), l * .55, w * .42, depth - 2, out, spread, up)


def bare(seed, w, h, top, l, width, depth, bark, lines, spread=.62, crown=PALE, up=.16, big=False):
    """A winter tree: limbs with snow along their tops, in a soft crown of frosted twigs."""
    t, s = Print(w, h, seed), Print(w, h, seed + 50)
    r = s.r
    cx, foot = w / 2, h - 6
    ls = []
    limbs(r, cx, top, -np.pi / 2 + r.normal(0, .08), l, width * .72, depth, ls, spread, up)
    ends = [p[0][-1] for p in ls if p[2] <= 1]
    # the frosted twigs: one pale block behind everything, its edge cut in little leaves
    g = np.zeros(s.shape)
    for (x, y) in ends:
        rr = r.uniform(3.6, 5.6) * (1.5 if big else 1.)
        g = np.maximum(g, s.poly(s.oval(x, y - .5, rr * 1.15, rr * .85, 0, .16)))
    g = ndi.gaussian_filter(g, .8 * K)
    edge = noise(s.shape, (1.3 * K, 1.6 * K), seed + 7) - .5
    g = ((g + edge * .9) > .5).astype(float)
    s.block(g, crown, .16, grade=.55 + .45 * smooth(top + 2, 6, s.y))
    sh = lit(s, g, 3., .16)
    s.block(sh, tuple(np.array(crown) * (.80, .87, .92)), .16)
    fine = noise(s.shape, (.9 * K, .5 * K), seed + 9)
    s.bare(((fine > .70) & (g > .5) & (sh < .5)).astype(float))
    s.outline(g, .20, col=tuple(np.array(MID) * .85))
    # the trunk
    P = spline([(cx, foot), (cx + r.normal(0, .5), (foot + top) / 2), (cx, top - .5)], 16)
    tt = np.linspace(0, 1, 16)
    hw = (width * .5 * (1.12 - .40 * tt + .55 * np.exp(-tt * 9)))[:, None]
    N = np.array([[1., 0]])
    trunk = np.concatenate([P + N * hw, (P - N * hw)[::-1]])
    m = t.poly(trunk)
    t.block(m, bark, .22)
    t.block(t.poly(trunk, off=(width * .55, 0)) * m, lines[0], .2)
    for i in range(lines[1]):
        k = r.integers(1, 14)
        y = P[k][1] + r.uniform(-2, 2)
        e = hw[k][0]
        if lines[2] == "birch":
            x = P[k][0] + r.choice([-1, 1]) * e * .55
            t.cut([(x - e * .42, y), (x + e * .42, y + r.normal(0, .2))], r.uniform(.5, 1.0), taper=(.7, 1, .5), n=6)
        else:
            x = P[k][0] + r.uniform(-.8, .8) * e
            t.cut([(x, y - 4), (x + r.normal(0, .3), y), (x + r.normal(0, .3), y + 4)], .42)
    t.outline(m, .62)
    mound(t, P[0][0], foot + .6, width * 1.6 + 3, 2.7, seed)
    # the limbs, thick to thin, then the paper lying on them
    dark = KEY if lines[2] != "birch" else (.23, .25, .34)
    for pts, ww, d in sorted(ls, key=lambda q: -q[1]):
        s.cut(pts, max(ww, .42), dark, taper=(1., .82, .6 if d else .3), wob=.05)
    else:                                                # an oak's limbs are its trunk's own wood until they are thin
        thick = [q for q in ls if q[1] > 2.2]
        for pts, ww, d in thick:
            s.cut([(pts[0][0] - (pts[1][0] - pts[0][0]) * .12, pts[0][1] - (pts[1][1] - pts[0][1]) * .12)] + pts[1:], ww * .86, bark, taper=(1.12, .84, .55), wob=.03)
        for pts, ww, d in thick:
            o = np.array([ww * .24, ww * .10])
            s.cut(np.array(pts) + o, ww * .36, lines[0], taper=(1.2, .8, .4), wob=.06)
        k = ls[0][1]
        for i in range(2 if big else 0):
            q = np.array(ls[0][0][:3]) + [(i - .7) * k * .22, 0]
            s.cut(q, .5, taper=(.3, 1, .2))
    if lines[2] == "birch":                              # (the trunk's own bark, a little further up)
        s.cut(ls[0][0], max(1., ls[0][1] * .62), (.90, .90, .885), taper=(1.1, .8, .3), wob=0)
    for pts, ww, d in ls:
        c = np.array(pts)
        run = np.diff(c, axis=0)
        for i in range(len(run)):
            flat = abs(run[i][0]) / (np.hypot(*run[i]) + 1e-6)
            if flat > .30 and ww > .45:
                o = np.array([0, -max(ww, .5) * .34 - .22])
                s.cut([c[i] + o, (c[i] + c[i + 1]) / 2 + o * 1.25, c[i + 1] + o], max(.6, ww * .62) * (.6 + .6 * flat), PAPER, taper=(.7, 1., .7), n=6)
    return t, s


def birch(seed, w=52, h=74):
    return bare(seed, w, h, h * .52, 9.5, 3.2, 3, (.935, .930, .905), (tuple(np.array(PALE) * .93), 9, "birch"), .50, up=.30)


def oak(seed, w=76, h=82):
    return bare(seed, w, h, h - 31., 11.5, 5.4, 4, BARK, ((.27, .235, .275), 7, "oak"), .72, crown=(.690, .775, .850), up=.10)


# ---------------------------------------------------------------- things on the snow (feet 8 px above the bottom edge)
def rock(seed, w=30, h=30):
    s = Print(w, h, seed)
    f = h - 8
    p = [(5, f), (5.6, f - 6), (9, f - 11.5), (15, f - 13.6), (21.5, f - 11), (25, f - 5.6), (25.4, f)]
    m = s.poly(p)
    s.block(m, STONE, .25)
    s.block(s.poly([(17.5, f - 14), (30, f - 14), (30, f), (14.5, f), (18.6, f - 6)]) * m, STONE2, .2)
    s.cut([(11, f - 1), (12.2, f - 4), (11.6, f - 6.4)], .45)
    s.cut([(20, f - .6), (19, f - 3), (19.6, f - 5)], .45)
    s.outline(m, .7)
    c = s.poly([(4.8, f - 5.2), (6.6, f - 9.8), (9.4, f - 13.2), (15, f - 15.4), (21.4, f - 12.8), (25.6, f - 6.4), (23.4, f - 7.0),
                (21.6, f - 5.0), (19.0, f - 8.6), (15.6, f - 6.6), (12.6, f - 9.2), (9.4, f - 6.0), (7.2, f - 7.0)])
    s.bare(c)
    s.block(c * (s.x > 17.5 + (f - 10 - s.y) * .3), PALE, .12)
    s.outline(c, .5)
    mound(s, 15.2, f + .8, 13.4, 2.3, seed)
    return s


def drift(seed, w=48, h=22, rx=20, ry=6.5):
    """A bank of snow: nothing but a carved crest and the shade wiped away below it."""
    s = Print(w, h, seed)
    f = h - 8
    cx = w / 2
    r = s.r
    t = np.linspace(0, np.pi, 26)
    top = [(cx - np.cos(q) * rx, f - np.sin(q) ** 1.15 * ry * (1 + .16 * np.sin(q * 3 + seed))) for q in t]
    low = [(cx + rx, f + .6), (cx + rx * .4, f + 1.8), (cx - rx * .5, f + 1.5), (cx - rx, f + .6)]
    m = s.poly(top + list(spline(low, 16)))
    s.bare(m)
    s.block(m * s.poly([(q[0] + 2.4, q[1] + 1.7) for q in top] + [(w, h), (0, h)]), PALE, .12, grade=smooth(cx - rx * .35, cx + rx * .5, s.x) * (1 - .85 * smooth(f - 1.5, f + 1.8, s.y)))
    s.cut(top[4:-1], .62, taper=(.1, 1., .35), n=60)
    s.cut([(cx - rx * .4, f - ry * .30), (cx - rx * .05, f - ry * .52), (cx + rx * .3, f - ry * .34)], .36, col=MID)
    return s


def stump(seed=31, w=26, h=26, cap=True, foot=8):
    s = Print(w, h, seed)
    f, cx = h - foot, w / 2
    m = s.poly([(cx - 5.4, f - 8), (cx + 5.4, f - 8), (cx + 6.8, f + .4), (cx - 6.8, f + .4)])
    s.block(m, BARK, .3)
    s.block(m * (s.x > cx + 2), (.27, .235, .275), .2)
    for x in (-3.6, -1.2, 1.4, 3.8):
        s.cut([(cx + x, f - 6), (cx + x * 1.1, f - 1.4)], .42)
    s.outline(m, .62)
    o = s.poly(s.oval(cx, f - 8, 5.6, 2.3))
    s.block(o, WOOD, .3)
    s.outline(o, .5)
    c = s.poly([(cx - 6, f - 7.4), (cx - 5.6, f - 10), (cx - 1, f - 12), (cx + 4.4, f - 10.8), (cx + 6.2, f - 7.6), (cx + 4, f - 6.6), (cx + 2.4, f - 5), (cx + .4, f - 7), (cx - 2.4, f - 5.6), (cx - 4, f - 6.6)])
    s.bare(c)
    s.block(c * (s.x > cx + 1.6), PALE, .12)
    s.outline(c, .5)
    mound(s, cx, f + 1., 10.5, 2.4, seed)
    return s


def cairn(seed=41, w=30, h=38):
    s = Print(w, h, seed)
    f, cx = h - 8, w / 2
    y = f
    for i, (rx, ry) in enumerate([(9, 4), (7, 3.5), (5.2, 3), (3.4, 2.3)]):
        x = cx + (-.6, .7, -.4, .3)[i]
        m = s.poly(s.oval(x, y - ry * .9, rx, ry, 0, .07))
        s.block(m, STONE if i % 2 == 0 else (.560, .610, .660), .25)
        s.block(m * (s.x > x + rx * .25), STONE2, .2)
        s.outline(m, .62)
        t = s.poly([(x - rx * .86, y - ry * 1.25), (x - rx * .5, y - ry * 1.95), (x + rx * .4, y - ry * 2.05), (x + rx * .88, y - ry * 1.3), (x + rx * .3, y - ry * 1.05), (x - rx * .2, y - ry * 1.3)])
        s.bare(t)
        s.outline(t, .4)
        y -= ry * 1.75
    mound(s, cx, f + 1., 12, 2.4, seed)
    return s


def ice_hole(seed=51, w=40, h=26):
    s = Print(w, h, seed)
    f, cx = h - 8, w / 2
    rim = s.poly(s.oval(cx, f - 3.4, 15, 6.2, 0, .06))
    s.bare(rim)
    s.block(rim * (s.y > f - 2.4), PALE, .12)
    s.outline(rim, .5)
    m = s.poly(s.oval(cx - .4, f - 3.8, 11, 4.1, 0, .05))
    s.block(m, DEEP, .2)
    s.block(m, KEY, .15, grade=1 - smooth(f - 7, f - 1.6, s.y))
    s.cut([(cx - 6, f - 2.4), (cx - 1, f - 1.8), (cx + 5, f - 2.6)], .5, col=(.62, .74, .83))
    s.outline(m, .55)
    return s


def stool(seed=52, w=20, h=22):
    s = Print(w, h, seed)
    f, cx = h - 8, w / 2
    for x in (-3.6, 3.8, .2):
        s.cut([(cx + x * .75, f - 5), (cx + x, f + .4)], 1.1, col=(.27, .235, .275), taper=(1, 1, .9))
    m = s.poly([(cx - 5.4, f - 7), (cx + 5.4, f - 7), (cx + 5.7, f - 4.2), (cx - 5.7, f - 4.2)])
    s.block(m, WOOD, .3)
    s.outline(m, .55)
    o = s.poly(s.oval(cx, f - 7, 5.5, 1.9))
    s.block(o, VERM, .25)
    s.outline(o, .5)
    return s


def broom(seed=53, w=22, h=38):
    s = Print(w, h, seed)
    f, cx = h - 8, w / 2
    s.cut([(cx - .4, f), (cx + .6, f - 17)], 1.3, col=WOOD, taper=(1, 1, 1))
    s.cut([(cx + .5, f), (cx + 1.4, f - 17)], .4)
    for i in range(9):
        u = -1 + i / 4.
        s.cut([(cx + .8 + u * .8, f - 16), (cx + .8 + u * 2.6, f - 21), (cx + .8 + u * 4.2, f - 26 + abs(u) * 1.6)], .8, col=BARK if i % 2 else KEY, taper=(1, .9, .3))
    s.cut([(cx - 1.2, f - 17), (cx + 2.8, f - 17.4)], 1.4, col=VERM, taper=(1, 1, 1))
    mound(s, cx, f + 1., 6.5, 2.4, seed)
    return s


def bush(seed, w=36, h=26):
    """A low thicket under the snow: a few dark twigs, and paper heaped over it."""
    s = Print(w, h, seed)
    f, cx = h - 5, w / 2
    r = s.r
    g = np.zeros(s.shape)
    for x, y, a in ((-6.5, -5, 7), (5.6, -5.6, 7.6), (-.4, -8, 7.6)):
        g = np.maximum(g, s.poly(s.oval(cx + x, f + y, a, a * .72, 0, .07)))
    g = g * (s.y < f + .4)
    s.block(g, PINE, .25)
    s.outline(g, .55)
    c = np.zeros(s.shape)
    for x, y, a in ((-6.7, -7.0, 6.6), (5.5, -7.6, 7.0), (-.5, -10, 7.2)):
        c = np.maximum(c, s.poly(s.oval(cx + x, f + y, a, a * .62, 0, .08)))
    s.bare(c)
    s.block(lit(s, c, 1.8, .16), PALE, .12)
    s.outline(c, .46)
    for i in range(5):
        x = cx + r.uniform(-11, 11)
        s.cut([(x, f - 1), (x + r.normal(0, 1.5), f - 5 - r.uniform(0, 3))], .5)
    mound(s, cx, f + .8, 15, 1.9, seed)
    return s


def drifts(n=1024, steps=13):
    """The snow's drifts, one seamless tile (a texel a world px): the level lines of a broad, slow height.
    R: how far below (over .5) or above a crest this is, 24 px end to end, so the shader can cut a clean edge at any size;
    G: the blue wiped away below it; B: where a line is carved along it."""
    def lie(size, seed):                                    # (not `noise`: its clipping would put a kink in every crest)
        q = ndi.gaussian_filter(np.random.default_rng(seed).standard_normal((n, n)), np.array(size) * .5, mode="wrap")
        return q / q.std()
    h = lie((170, 330), 25) * .74 + lie((75, 190), 26) * .26
    h = (h - h.min()) / (h.max() - h.min()) * steps
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    g = np.hypot(gx, gy) + 1e-5
    away = -(gx * .42 + gy * .91) / g                       # 1: falling straight away from the light
    side = ndi.gaussian_filter(smooth(.05, .62, away) * smooth(.004, .012, g), 5, mode="wrap")
    # where the snow is steep its crests would crowd together like a map's: every second one is left out, then every fourth
    gap = 1 / (ndi.gaussian_filter(g, 26, mode="wrap") + 1e-5)
    best = np.full((n, n), 1e9)
    d = np.full((n, n), 400.)
    ink = np.zeros((n, n))
    keep = np.zeros((n, n))
    up = np.floor(h).astype(int) + 1                        # the crest over this point, and the one under it
    for of in range(-3, 5):
        c = up + of
        k = np.where(c % 4 == 0, 1., np.where(c % 2 == 0, smooth(20, 30, gap), smooth(44, 62, gap)))
        away_px = (c - h) / g                               # over 0: below this crest
        ok = k > .02
        b = np.where(ok & (away_px >= 0), away_px, 1e9)
        ink = np.maximum(ink, np.exp(-np.minimum(b, 400) / 24.) * k * (b < 1e8))
        dist = np.where(away_px >= 0, away_px, np.where(away_px > -6 * k ** 2, -away_px, 1e9))      # (a fading crest cuts less)
        new = ok & (dist < best)
        best = np.where(new, dist, best)
        d = np.where(new, away_px, d)
        keep = np.where(new, k, keep)
    near = (d < 0) & (d > -3)                               # carry the crest's own value a little over it: the edge is cut in the shader
    wipe = np.where(near, keep, ink) * side
    side = side * keep
    press = smooth(.55, .72, noise((n, n), (150, 150), 27, True)) * side * (np.abs(d) < 3)     # (only at the crest itself)
    out = np.dstack([np.clip(.5 + d / 24., 0, 1), np.clip(wipe, 0, 1), np.clip(press, 0, 1)])
    return Image.fromarray((out * 255 + .5).astype(np.uint8), "RGB")


def flake():
    """A flake of snow: a round of bare paper."""
    s = Print(4, 4, 1)
    s.bare(s.poly(s.oval(2, 2, 1.35, 1.35, 0, .05)))
    return s


# ---------------------------------------------------------------- the ground's sheet: R height, G the plank, B cracks
def sheet(n=768):
    """One seamless tile. R: the lie of the snow (its level lines are the drifts); G: the plank's grain; B: cracks in ice."""
    h = noise((n, n), (150, 260), 5, True) * .62 + noise((n, n), (60, 130), 6, True) * .30 + noise((n, n), (22, 60), 7, True) * .08
    h = (h - h.min()) / (h.max() - h.min())
    # the grain: rings of a plank sawn along its length, bending round a knot or two
    yy, xx = np.mgrid[0:n, 0:n] / n
    bend = noise((n, n), (90, 420), 8, True) * 2.6 + noise((n, n), (30, 260), 9, True) * .5
    ring = (yy * 26 + bend * 5.) % 1.
    fibre = noise((n, n), (1.6, 70), 10, True)
    ring = ndi.gaussian_filter((1 - ring) ** 1.7, (1.1, 1.6), mode="wrap")
    g = np.clip(.55 * ring + .55 * fibre, 0, 1)
    # cracks: the edges between scattered cells, broken off here and there
    r = np.random.default_rng(12)
    q = r.uniform(0, n, (15, 2))
    P = np.concatenate([q + [a * n, b * n] for a in (-1, 0, 1) for b in (-1, 0, 1)])
    wx = (noise((n, n), (40, 40), 13, True) - .5) * 60
    wy = (noise((n, n), (40, 40), 14, True) - .5) * 60
    Y, X = yy * n + wy, xx * n + wx
    d = np.sort(np.stack([np.hypot(Y - p[0], X - p[1]) for p in P]).astype(np.float32), 0)[:2]
    c = np.clip(1 - (d[1] - d[0]) / 7., 0, 1) * smooth(.46, .60, noise((n, n), (120, 120), 15, True))
    return Image.fromarray((np.dstack([h, g, c]) * 255 + .5).astype(np.uint8), "RGB")


# ---------------------------------------------------------------- the great oaks (landmarks)
def great_oak(seed, w=148, h=142):
    return bare(seed, w, h, h * .60, 20.5, 15., 5, BARK, ((.27, .235, .275), 16, "oak"), .74, crown=(.690, .775, .850), up=.08, big=True)


# ---------------------------------------------------------------- the hare, and other things in the snow
def dent(s, cx, y, rx, ry, seed=0, deep=.0):
    """A hollow pressed in the snow: one blue block, darker under its near lip, with a carved line along the top."""
    o = s.oval(cx, y, rx, ry, 0, .06)
    m = s.poly(o)
    s.block(m, tuple(np.array(PALE) * (1 - deep * .5)), .14)
    s.block(m, MID, .14, grade=.8 * (1 - smooth(y - ry, y + ry * .35, s.y)))
    t = np.linspace(np.pi * 1.04, np.pi * 1.94, 14)
    s.cut(np.stack([cx + rx * np.cos(t), y + ry * np.sin(t)], 1), .6, taper=(.2, 1, .2))
    return m


def hare_hollow(seed=71, w=34, h=24):
    s = Print(w, h, seed)
    f, cx = h - 8, w / 2
    dent(s, cx, f - 3.4, 11, 4.4, seed)
    t = np.linspace(.12 * np.pi, .86 * np.pi, 12)
    s.cut(np.stack([cx + 12.6 * np.cos(t), f - 3 + 5.4 * np.sin(t)], 1), .4, col=MID, taper=(.1, 1, .1))
    return s


def hare_den(seed=72, w=54, h=40):
    s = Print(w, h, seed)
    f, cx = h - 8, w / 2
    t = np.linspace(0, np.pi, 30)
    top = [(cx - np.cos(q) * 21, f - np.sin(q) ** .72 * 20 * (1 + .05 * np.sin(q * 4 + 1))) for q in t]
    m = s.poly(top + [(cx + 21, f + 1), (cx - 21, f + 1)])
    s.bare(m)
    s.block(m * s.poly([(q[0] + 5, q[1] + 3.) for q in top] + [(w, h), (cx + 4, h)]), PALE, .14, grade=smooth(cx - 4, cx + 15, s.x) * (1 - .8 * smooth(f - 3, f + 1, s.y)))
    s.cut(top[1:-1], .8, taper=(.3, 1., .5), n=70)
    s.cut([(cx - 15, f - 9), (cx - 9, f - 15.4), (cx - 1, f - 17)], .42, col=MID)
    s.cut([(cx + 9, f - 13), (cx + 14, f - 8.6), (cx + 16, f - 3)], .42, col=MID)
    d = s.poly([(cx - 6.4, f + .6)] + [(cx - np.cos(q) * 6.4, f - 4.4 - np.sin(q) * 5.4) for q in np.linspace(0, np.pi, 16)] + [(cx + 6.4, f + .6)])
    lip = s.poly([(cx - 8.2, f + .8)] + [(cx - np.cos(q) * 8.2, f - 4.6 - np.sin(q) * 7.) for q in np.linspace(0, np.pi, 16)] + [(cx + 8.2, f + .8)])
    s.bare(lip)
    s.outline(lip * (s.y < f), .36, col=MID)
    s.block(d, KEY, .2)
    s.block(d * (s.y > f - 3.2), DEEP, .2, grade=smooth(f - 3.4, f + .6, s.y))
    mound(s, cx - 12.5, f + 1.2, 8, 2.2, seed)
    mound(s, cx + 13, f + 1.2, 8, 2.2, seed + 1)
    return s


def frost_flower(seed=73, w=24, h=30):
    """Six petals of paper round a blue heart: the only thing here with light of its own."""
    s = Print(w, h, seed)
    f, cx = h - 8, w / 2
    s.cut([(cx, f), (cx - .6, f - 4), (cx, f - 8)], .8, col=DEEP, taper=(1, .8, .8))
    s.cut([(cx - .2, f - 2.4), (cx - 3, f - 3.6), (cx - 4.6, f - 3.)], .7, col=DEEP, taper=(.8, 1, .2))
    y = f - 12.
    for i in range(6):
        a = np.pi / 6 + i * np.pi / 3
        d, n = np.array([np.cos(a), np.sin(a) * .92]), np.array([-np.sin(a), np.cos(a) * .92])
        p = [(cx, y) + d * u + n * v for u, v in ((.8, .5), (4., 2.1), (6., 1.5), (8., 0), (6., -1.5), (4., -2.1), (.8, -.5))]
        m = s.poly(p)
        s.bare(m)
        s.block(m, (.60, .80, .90), .1, grade=1 - smooth(1.5, 6.5, np.hypot(s.x - cx, s.y - y)))
        s.outline(m, .5)
        s.cut([(cx, y) + d * 2., (cx, y) + d * 6.4], .34, col=MID)
    m = s.poly(s.oval(cx, y, 1.9, 1.9))
    s.block(m, (.23, .56, .76), .1)
    s.outline(m, .45)
    mound(s, cx, f + 1., 6.5, 2.2, seed)
    return s


def ice_spikes(seed=74, w=30, h=34):
    s = Print(w, h, seed)
    f, cx = h - 8, w / 2
    for x, l, ww, ln in ((-6, 9, 2.4, -.6), (6.2, 11, 2.6, .8), (3.2, 7, 2.2, .5), (-2.6, 14, 2.9, -.4), (.8, 18, 3.2, .3)):
        b = cx + x
        p = [(b - ww, f + .4), (b - ww * .7, f - l * .45), (b + ln, f - l), (b + ww * .75, f - l * .4), (b + ww, f + .4)]
        m = s.poly(p)
        s.bare(m)
        s.block(m, (.62, .77, .86), .16, grade=smooth(f - l, f, s.y))
        s.block(s.poly([(b + ln, f - l), (b + ww * .75, f - l * .4), (b + ww, f + .4), (b + ww * .2, f + .4), (b + ww * .25, f - l * .4)]), MID, .16)
        s.outline(m, .55)
    mound(s, cx, f + 1.1, 11.5, 2.8, seed)
    return s


def snow_bank(seed=75, w=84, h=24):
    s = Print(w, h, seed)
    f, cx = h - 8, w / 2
    t = np.linspace(0, np.pi, 40)
    top = [(cx - np.cos(q) * 36, f - np.sin(q) ** .62 * 7.6 * (1 + .13 * np.sin(q * 5 + .6))) for q in t]
    m = s.poly(top + list(spline([(cx + 36, f + .6), (cx + 12, f + 2.4), (cx - 16, f + 2.), (cx - 36, f + .6)], 20)))
    s.bare(m)
    s.block(m * s.poly([(q[0] + 2, q[1] + 2.6) for q in top] + [(w, h), (0, h)]), PALE, .14, grade=(.35 + .65 * smooth(cx - 26, cx + 26, s.x)) * smooth(f - 6, f - 3, s.y) * (1 - .9 * smooth(f - 1.6, f + 2.2, s.y)))
    s.cut(top[2:-1], .7, taper=(.15, 1., .4), n=90)
    for a, b, e in ((-24, -11, 3.), (-6, 9, 4.2), (13, 26, 3.)):
        s.cut([(cx + a, f - e + 1.), (cx + (a + b) / 2, f - e - .6), (cx + b, f - e + .8)], .36, col=MID)
    return s


# what the night's creatures left: flat in the snow, on the same small canvases as before (the spec's `foot` still fits)
def track_sign(seed=81, w=24, h=12):
    s = Print(w, h, seed)
    for i, (x, y) in enumerate(((4, 7.4), (8.4, 5.), (12.8, 7.2), (17.2, 4.8), (21, 6.6))):
        dent(s, x, y, 1.7, 1.15, seed + i)
    return s


def end_hare(seed=82, w=22, h=12):
    s = Print(w, h, seed)
    dent(s, 10, 7, 8.4, 3.7, seed)
    for i, (x, y) in enumerate(((17, 3.6), (18.6, 4.6), (16, 5.2))):       # a tuft of white fur on the rim
        s.block(s.poly(s.oval(x, y, 1.8, 1.4, 0, .1)), PAPER, .02)
    t = np.linspace(np.pi * .9, np.pi * 2.3, 14)
    s.cut(np.stack([17.4 + 3. * np.cos(t), 4.6 + 2.6 * np.sin(t)], 1), .5, wob=.4)
    s.cut([(16.4, 5.6), (17.2, 3.8)], .34, col=MID)
    s.cut([(18.4, 5.6), (18.6, 4.)], .34, col=MID)
    return s


def end_squirrel(seed=83, w=20, h=13):
    s = Print(w, h, seed)
    dent(s, 9.6, 8.6, 7.6, 3.2, seed)
    c = s.poly([(9.6, 1.4), (12.6, 4), (12.8, 7.4), (9.8, 10.4), (6.8, 7.4), (7, 4)])
    s.block(c, (.55, .37, .28), .2)
    for i in range(3):
        s.cut([(6.9 + i * .3, 4. + i * 2), (9.7, 5.4 + i * 2), (12.6 - i * .3, 4. + i * 2)], .45)
    s.outline(c, .55)
    for x, y in ((3, 8.4), (16, 7), (14.6, 10.6), (4.8, 11)):
        s.block(s.poly(s.oval(x, y, 1.2, .6, r_(x))), (.55, .37, .28), .1)
    return s


def r_(x):
    return float(np.sin(x * 12.9898) * 1.2)


def end_owl(seed=84, w=34, h=15):
    """Two wings, printed once in the snow, and a feather."""
    s = Print(w, h, seed)
    for sg in (-1, 1):
        for i in range(6):
            a = -.10 - i * .27
            l = 14.5 - i * 1.5
            x0, y0 = 17 + sg * 1.6, 8.6
            e = (x0 + sg * np.cos(a) * l, y0 + np.sin(a) * l * .62 + 1.2)
            s.cut([(x0, y0), ((x0 + e[0]) / 2, (y0 + e[1]) / 2 - .5), e], 1.7, col=PALE if i % 2 else (.62, .73, .82), taper=(.4, 1, .5), wob=0)
            s.cut([((x0 * .6 + e[0] * .4), (y0 * .6 + e[1] * .4) - .7), (e[0], e[1] - .7)], .3, col=MID)
    dent(s, 17, 8.4, 2.8, 2.6, seed)
    f = s.poly(spline([(13.4, 13), (16, 10.6), (20.4, 8.8), (22.4, 8.8), (21, 11), (17.4, 12.8), (13.4, 13)], 30))
    s.block(f, (.78, .66, .52), .2)
    s.outline(f, .5)
    s.cut([(12.2, 13.8), (16.6, 11.8), (21.4, 9.4)], .42)
    return s


def end_deer(seed=85, w=30, h=14):
    s = Print(w, h, seed)
    dent(s, 15, 7.4, 12, 4.8, seed)
    c = s.poly(spline([(6.8, 8.4), (7.4, 5.8), (10.4, 5.), (13.4, 6.), (12.6, 8.8), (9.6, 9.6), (6.8, 8.4)], 30))
    s.block(c, (.93, .90, .84), .1)
    s.block(c * (s.y > 7.4), (.80, .66, .54), .2)
    s.outline(c, .5)
    s.cut([(8.4, 7.2), (10.2, 6.4), (11.6, 7.4), (10.2, 8.)], .4)
    s.cut([(8.6, 6.), (9.8, 5.9)], .4)
    return s


def end_stoat(seed=86, w=20, h=13):
    s = Print(w, h, seed)
    mound(s, 7.6, 10.4, 7, 5.6, seed)
    m = s.poly(s.oval(7.6, 9., 2.9, 2.4))
    s.block(m, KEY, .15)
    s.cut([(12.2, 11), (14.6, 7), (16.4, 2.4)], .7, col=BARK)
    for x, y in ((14.2, 4), (17., 5), (13.4, 7.4), (16.4, 8.2)):
        o = s.poly(s.oval(x, y, 1.45, 1.6))
        s.block(o, VERM, .1)
        s.outline(o, .42)
        s.bare(s.poly(s.oval(x - .4, y - 1.2, .8, .45)))
    return s


# ---------------------------------------------------------------- a snowman, in six steps (32 x 48, standing at 16, 46)
def ball(s, x, y, r, seed):
    m = s.poly(s.oval(x, y, r, r * .95, 0, .025))
    s.bare(m)
    cut_ = s.poly(s.oval(x - r * .34, y - r * .36, r * 1.02, r * .98, 0, .03))
    s.block(m * (1 - cut_), PALE, .16)
    s.block(m * (1 - s.poly(s.oval(x - r * .12, y - r * .16, r * 1.02, r * .98))), MID, .16, grade=.8)
    s.outline(m, .62)
    s.cut([(x - r * .55, y + r * .1), (x - r * .3, y - r * .38), (x + r * .1, y - r * .56)], .3, col=MID)


def snowman(stage):
    s = Print(32, 48, 90 + stage)
    f = 46.
    if stage == 0:                                            # good snow: a low heap, waiting
        s.bare(s.poly(s.oval(16, 44, 13, 2.8, 0, .05)))
        s.block(s.poly(s.oval(17.4, 44.7, 11, 1.8, 0, .05)), PALE, .12, grade=smooth(8, 24, s.x))
        s.cut([(4, 43.6), (10, 41.5), (18, 41.2), (27, 43.)], .5, taper=(.1, 1, .2))
        return s
    s.block(s.poly(s.oval(18.6, 44.9, 11.6, 1.5)), PALE, .12)
    if stage == 1:
        ball(s, 16, f - 5.4, 5.3, 1)
        return s
    ball(s, 16, f - 10.4, 10.2, 2)
    if stage >= 3:
        ball(s, 16, f - 24.4, 7.6, 3)
    if stage >= 4:
        ball(s, 16, f - 34.4, 5.6, 4)
    if stage >= 5:
        for sg in (-1, 1):                                    # arms
            s.cut([(16 + sg * 6.6, f - 25), (16 + sg * 10, f - 28), (16 + sg * 14, f - 30.6)], .95, col=(.27, .225, .26), taper=(1, .9, .4))
            s.cut([(16 + sg * 11, f - 28.6), (16 + sg * 12, f - 32)], .6, col=(.27, .225, .26))
        sc = s.poly(spline([(10.8, f - 30.6), (16, f - 29), (21.2, f - 30.6), (21.4, f - 28.2), (16, f - 26.4), (10.6, f - 28.2), (10.8, f - 30.6)], 40))
        tail = s.poly([(18, f - 28), (20.8, f - 28.4), (21.8, f - 21.4), (19, f - 20.8)])
        for m in (tail, sc):
            s.block(m, VERM, .2)
            s.outline(m, .5)
        s.cut([(19.2, f - 23), (21.4, f - 23.4)], .45, col=PAPER)
        for x in (13.9, 18.1):
            s.block(s.poly(s.oval(x, f - 35.6, .72, .85)), KEY, 0)
        n = s.poly([(15.6, f - 34.6), (20.2, f - 33), (15.8, f - 32.9)])
        s.block(n, (.86, .46, .20), .1)
        s.outline(n, .36)
        s.cut([(13.6, f - 32.4), (14.8, f - 31.6), (16.2, f - 31.5)], .4)
        for y in (24.6, 21.2, 13.):
            s.block(s.poly(s.oval(15.4, f - y, .75, .75)), KEY, 0)
    return s


def topper(k):
    """What a companion leaves on its head (20 x 14, sitting at 10, 13): fox, rabbit, cat, wolf, bird, sprig."""
    s = Print(20, 14, 110 + k)
    def ear(x, hh, ww, ln, inner=None, rnd=False):
        if rnd:
            m = s.poly(s.oval(x, 13 - hh / 2, ww, hh / 2 + .4, ln))
        else:
            m = s.poly([(x - ww, 13.4), (x + ln, 13.2 - hh), (x + ww, 13.4)])
        s.bare(m)
        s.block(m * (s.x > x + ww * .3), PALE, .1)
        s.outline(m, .5)
        if inner:
            i = s.poly(s.oval(x, 13 - hh * .46, ww * .45, hh * .32, ln)) if rnd else s.poly([(x - ww * .4, 13), (x + ln * .7, 13 - hh * .6), (x + ww * .4, 13)])
            s.block(i, inner, .1)
    if k == 0:
        ear(5.6, 8, 2.5, -.8, (.85, .48, .25)); ear(14.4, 8, 2.5, .8, (.85, .48, .25))
    elif k == 1:
        ear(7.2, 12, 1.9, -.06, (.90, .66, .62), True); ear(12.8, 12, 1.9, .06, (.90, .66, .62), True)
    elif k == 2:
        ear(6., 6, 2.5, -.5, (.90, .70, .66)); ear(14., 6, 2.5, .5, (.90, .70, .66))
    elif k == 3:
        ear(5.4, 9, 3., -.7, MID); ear(14.6, 9, 3., .7, MID)
    elif k == 4:                                              # a crest of twigs
        for a, l in ((-.75, 8), (-.35, 10), (0, 11.5), (.35, 10), (.75, 8)):
            s.cut([(10, 13.4), (10 + np.sin(a) * l * .5, 13 - np.cos(a) * l * .55), (10 + np.sin(a) * l, 13 - np.cos(a) * l)], .95, col=BARK if a else KEY, taper=(1, .8, .3))
    else:                                                     # a sprig of pine
        s.cut([(3.4, 12), (10, 11.4), (17, 9.4)], .8, col=BARK)
        for i in range(12):
            x = 4 + i * 1.1
            y = 12 - i * .2
            s.cut([(x, y), (x + 1.3, y - 3.4)], .7, col=PINE if i % 2 else PINE2)
            s.cut([(x, y), (x + 1.6, y + 1.7)], .7, col=PINE)
    return s


def strip(parts):
    ims = [p.image() for p in parts]
    out = Image.new("RGBA", (sum(i.width for i in ims), ims[0].height))
    x = 0
    for i in ims:
        out.paste(i, (x, 0))
        x += i.width
    return out


# ---------------------------------------------------------------- the way home
PW, PH, PANCHOR, PFRAMES = 60, 80, 71, 8


def portal():
    """(the ring of stones with snow lying on it, PFRAMES of the turning light in white, broken carved lines of light round it in white)"""
    cx, cy = PW / 2, PANCHOR - 8 - 18.
    f = Print(PW, PH, 120)
    r = f.r
    for i in range(14):
        a = np.pi * .70 + i / 13 * np.pi * 1.60
        x, y = cx + 16.4 * np.cos(a), cy + 24. * np.sin(a) + 3.4
        rx, ry = r.uniform(4.3, 5.2), r.uniform(4.1, 5.)
        m = f.poly(f.oval(x, y, rx, ry, a, .07)) * (f.y < PANCHOR + .4)
        f.block(m, STONE if i % 3 else (.560, .610, .660), .25)
        f.block(m * (1 - f.poly(f.oval(x - 1.7, y - 1.5, rx, ry, a, .07))), STONE2, .2)
        f.outline(m, .62)
        if np.sin(a) < .35:                                        # snow on every stone that has a top
            k = 1 - .35 * abs(np.cos(a))
            c = f.poly(spline([(x - rx * .95, y - ry * .35), (x - rx * .55, y - ry * 1.12), (x + rx * .1, y - ry * 1.38), (x + rx * .75, y - ry * 1.0), (x + rx * .98, y - ry * .3),
                               (x + rx * .45, y - ry * .28 * k), (x + rx * .05, y - ry * .62), (x - rx * .45, y - ry * .2 * k), (x - rx * .95, y - ry * .35)], 40))
            f.bare(c)
            f.block(c * (f.x > x + rx * .3), PALE, .12)
            f.outline(c, .46)
    for x, w_ in ((cx - 15, 9), (cx + 15, 9), (cx, 11)):
        mound(f, x, PANCHOR + .6, w_, 2.5, int(x))
    N = (PH * S, PW * S)
    y, x = np.mgrid[0:N[0], 0:N[1]] / S
    q = np.hypot((x - cx) / 12.8, (y - cy) / 20.)
    a = np.arctan2((y - cy) / 20., (x - cx) / 12.8)
    g = noise(N, (3, 50), 121)
    inside = 1 - smooth(.985, 1.015, q)
    out = Image.new("RGBA", (N[1] * PFRAMES, N[0]))
    for k in range(PFRAMES):                                       # flat turns of light with cut edges, wiped out to the rim
        w = np.sin(2 * a + q * 6.8 - k / PFRAMES * 2 * np.pi)
        v = .97 - .24 * smooth(-.05, .05, w) * (.75 + .5 * g) - .30 * smooth(.55, 1., q) * (.7 + .6 * g)
        v = np.where(np.abs(w - .02) < .10 * (1.1 - q), 1.12, v)
        out.paste(Image.fromarray((np.dstack([v, v, v, inside]).clip(0, 1) * 255).astype(np.uint8), "RGBA"), (k * N[1], 0))
    ray = np.zeros(N)
    d = np.hypot((x - cx) / 25., (y - cy - 1) / 33.)
    aa = np.arctan2((y - cy - 1) / 33., (x - cx) / 25.)
    for r0, n, ph in ((.99, 9, .2), (1.09, 7, 1.7), (1.19, 5, 3.1)):      # light going out in broken carved lines
        ray += (np.abs(d - r0) < .016) * (np.sin(aa * n + ph) > -.25)
    ray *= 1 - smooth(PANCHOR - 16, PANCHOR - 8, y)
    ray = ndi.gaussian_filter(ray.astype(float), .6)
    ring = Image.fromarray((np.dstack([np.ones(N)] * 3 + [ray.clip(0, 1) * .8]) * 255).astype(np.uint8), "RGBA")
    return f, out, ring
