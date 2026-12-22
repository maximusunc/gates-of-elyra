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


def oak(seed, w=76, h=74):
    return bare(seed, w, h, h * .58, 11.5, 5.4, 4, BARK, ((.27, .235, .275), 7, "oak"), .72, crown=(.690, .775, .850), up=.10)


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
    h = noise((n, n), (170, 330), 25, True) * .74 + noise((n, n), (75, 190), 26, True) * .26
    h = (h - h.min()) / (h.max() - h.min()) * steps
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    g = np.hypot(gx, gy) + 1e-5
    f = h % 1.
    below, above = (1 - f) / g, f / g                       # px down to here from the crest over it; up to here from the next
    d = np.where((above < below) & (above < 6), -above, below)
    away = -(gx * .42 + gy * .91) / g                       # 1: falling straight away from the light
    side = ndi.gaussian_filter(smooth(.05, .62, away) * smooth(.004, .012, g), 5, mode="wrap")
    wipe = np.exp(-np.minimum(below, 400) / 24.) * side * smooth(1, 20, np.where(below < 3, 99, above))
    near = (d < 0) & (d > -3)                               # carry the crest's own value a little over it: the edge is cut in the shader
    wipe = np.where(near, side, wipe)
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
