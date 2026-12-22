"""STILLGLASS as a glass painting: enamel on the back of a pane, and the lake left as silver leaf. Baked by
tools/gen_stillglass_glass.py. Jade and teal for what grows, amber and rose where it is warm, silver and gold for light."""
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from pane import Pane, K, S, LINE, GOLD, SILVER, LIGHT, noise, smooth, spline, ramp

JADE = [(.030, .205, .240), (.075, .365, .365), (.200, .560, .465), (.520, .775, .540), (.860, .925, .660)]
WILLOW = [(.040, .235, .275), (.110, .420, .415), (.330, .640, .500), (.660, .835, .560), (.945, .960, .710)]
OAK = [(.030, .165, .235), (.050, .290, .340), (.120, .455, .430), (.370, .665, .500), (.780, .880, .590)]
AMBER = [(.330, .165, .110), (.640, .330, .110), (.905, .580, .170), (.985, .790, .330), (1., .945, .680)]
ROSE = [(.330, .110, .235), (.600, .225, .335), (.860, .440, .480), (.975, .690, .650), (1., .905, .840)]
BARK = [(.155, .125, .165), (.300, .220, .235), (.480, .350, .310), (.720, .570, .440)]
BIRCH = [(.440, .500, .560), (.700, .755, .780), (.905, .915, .885), (1., .985, .940)]
STONE = [(.170, .270, .350), (.345, .465, .540), (.600, .705, .745), (.870, .915, .900)]
GHOST = [(.215, .260, .460), (.390, .460, .660), (.620, .690, .830), (.860, .890, .930), (1., .960, .830)]
WARM = (1., .965, .800)


def trunk(s, cx, foot, top, w, cols, seed, flare=1.6, lean=0.):
    P = spline([(cx, foot), (cx + lean * .4 + s.r.normal(0, .3), (foot + top) / 2), (cx + lean, top)], 20)
    t = np.linspace(0, 1, 20)
    hw = w * .5 * (1 + (flare - 1) * (1 - t) ** 4) * (1 - .22 * t)
    shape = list(zip(P[:, 0] - hw, P[:, 1])) + list(zip(P[:, 0] + hw, P[:, 1]))[::-1]
    m = s.poly(shape)
    s.enamel(m, cols, .56 - .42 * (s.x - np.interp(s.y, P[::-1, 1], P[::-1, 0])) / (w * .5), edge=.7, deep=.15)
    return m, P


def bark_lines(s, P, w, col, n=5):
    for i in range(n):
        q = s.r.integers(2, 12)
        dx = s.r.uniform(-.34, .34) * w
        s.touch([(P[q, 0] + dx, P[q, 1]), (P[q + 2, 0] + dx * .9, P[q + 2, 1]), (P[q + 5, 0] + dx, P[q + 5, 1])], .34, col, k=.7)


def lobe(s, x, y, rx, ry, cols, lift=0., leaves=1., size=1., wob=.10):
    """One rounded mass of leaves: enamel, a line, then the leaves as wet touches, brighter where they face the light."""
    m = s.poly(s.oval(x, y, rx, ry, 0, wob))
    bump = noise(s.shape, (1.1 * K, 1.5 * K), s.seed + int(x * 7 + y * 3)) - .5
    soft = ndi.gaussian_filter(m, 1.0 * K)
    m = (soft + bump * 1.05 * smooth(.04, .3, soft) > .5).astype(float) if rx > 4 else m
    f = .56 + lift + .46 * ((s.x - x) / rx * LIGHT[0] + (s.y - y) / ry * LIGHT[1])
    s.enamel(m, cols, f, edge=1.3, deep=.16)
    s.outline(m, .34, col=tuple(np.array(LINE) * .45 + np.array(cols[0]) * .55))
    n = int(rx * ry * .95 * leaves / size)
    for i in range(n):
        a, q = s.r.uniform(0, 6.283), np.sqrt(s.r.uniform(0, 1)) * .93
        px, py = x + np.cos(a) * rx * q, y + np.sin(a) * ry * q
        lit = .60 + lift + .50 * (np.cos(a) * q * LIGHT[0] + np.sin(a) * q * LIGHT[1])
        c = ramp(cols, np.array(np.clip(lit + s.r.uniform(-.02, .30), 0, 1)))
        an = a * .5 + s.r.normal(0, .5) + (.4 if np.cos(a) > 0 else 2.7)
        L = s.r.uniform(1.1, 2.0) * size
        s.touch([(px, py), (px + np.cos(an) * L * .5, py + np.sin(an) * L * .5 - .12), (px + np.cos(an) * L, py + np.sin(an) * L + .1)], .78 * size, c, taper=(.4, 1, .15))
    for i in range(max(2, int(rx * .7))):            # a few lights, on the glass itself
        a = np.arctan2(LIGHT[1], LIGHT[0]) + s.r.normal(0, .55)
        q = s.r.uniform(.55, .84)
        px, py = x + np.cos(a) * rx * q, y + np.sin(a) * ry * q
        s.touch([(px - .8 * size, py + .5), (px, py - .1), (px + .9 * size, py - .15)], .55 * size, tuple(np.array(cols[-1]) * .6 + np.array(WARM) * .4))
    return m


def leafy(seed, w, h, cols, lobes, tw, top, bark=BARK, birch=False, blossom=None):
    t, s = Pane(w, h, seed), Pane(w, h, seed + 50)
    cx, foot = w / 2, h - 6
    m, P = trunk(t, cx, foot, top, tw, BIRCH if birch else bark, seed, lean=s.r.normal(0, .8))
    if birch:
        for i in range(8):
            y = foot - 1.5 - i * (foot - top) / 8.6 + t.r.normal(0, .4)
            x = np.interp(y, P[::-1, 1], P[::-1, 0])
            left = t.r.random() < .5
            u = tw * .5
            t.touch([(x - u, y), (x - u + t.r.uniform(.8, 1.7), y - .1)] if left else [(x + u, y), (x + u - t.r.uniform(.8, 1.7), y + .1)], .62, LINE, taper=(1, .8, .2))
    else:
        bark_lines(t, P, tw, bark[0])
    t.outline(m, .45)
    if not birch:
        for q in (-1, 1):                            # two limbs into the crown
            t.touch([(cx, top + 6), (cx + q * 3, top + 1), (cx + q * 7, top - 4)], tw * .5, bark[1], taper=(1, .8, .4))
    for i, (x, y, rx, ry, lift) in enumerate(lobes):
        lobe(s, cx + x, y, rx, ry, cols, lift)
    whole = (s.a > .5).astype(float)
    s.outline(whole, .5)
    if blossom is not None:
        for i in range(34):
            x, y, rx, ry, lift = lobes[s.r.integers(0, len(lobes))]
            a, q = s.r.uniform(0, 6.283), np.sqrt(s.r.uniform(0, .8))
            px, py = cx + x + np.cos(a) * rx * q, y + np.sin(a) * ry * q
            s.dot(px, py, .95, blossom[0])
            s.dot(px - .2, py - .25, .55, blossom[1])
    return t, s


def round_tree(seed, cols, blossom=None):
    r = np.random.default_rng(seed)
    j = lambda q=.8: r.normal(0, q)
    L = [(-12 + j(), 25 + j(), 9.5, 8.5, -.10), (12 + j(), 26 + j(), 9.5, 8, -.18), (0 + j(), 30, 10, 7, -.20),
         (-7 + j(), 15 + j(), 10, 8.5, .04), (8 + j(), 16 + j(), 9.5, 8.5, -.04), (0 + j(), 21 + j(), 9.5, 7.5, .02), (-1 + j(), 9.5, 8.5, 6.5, .12)]
    return leafy(seed, 52, 60, cols, L, 5., 28, blossom=blossom)


def oak(seed):
    r = np.random.default_rng(seed)
    j = lambda q=1.: r.normal(0, q)
    L = [(-20 + j(), 29 + j(), 10.5, 8, -.10), (20 + j(), 29 + j(), 10.5, 8, -.20), (-8, 33 + j(), 11, 7, -.18), (9, 34 + j(), 11, 6.5, -.24),
         (-14 + j(), 18 + j(), 12, 9, .02), (14 + j(), 18 + j(), 12, 9, -.08), (0 + j(), 24 + j(), 12, 8.5, .0), (-2 + j(), 11, 12, 8, .10)]
    return leafy(seed, 68, 64, OAK, L, 7.5, 32)


def birch(seed):
    r = np.random.default_rng(seed)
    j = lambda q=.8: r.normal(0, q)
    L = [(-6 + j(), 34 + j(), 7, 6, -.12), (6.5 + j(), 32 + j(), 7, 6, -.20), (-5 + j(), 24 + j(), 8, 7, .0), (6 + j(), 22 + j(), 7.5, 7, -.08),
         (0 + j(), 28, 7, 5.5, -.04), (-2 + j(), 15 + j(), 7.5, 6.5, .06), (1 + j(), 8, 5.5, 5, .14)]
    return leafy(seed, 40, 68, AMBER, L, 3.4, 20, birch=True)


def willow(seed, w=66, h=64, big=1., cols=WILLOW, bark=BARK):
    """A dome that falls: long hanging strands, each a single stroke, gold where the light catches the top."""
    t, s = Pane(w, h, seed), Pane(w, h, seed + 50)
    r = s.r
    cx, foot = w / 2, h - 6
    top = h * .40
    m, P = trunk(t, cx, foot, top, 7. * big, bark, seed, 1.7, lean=r.normal(0, 1.2))
    bark_lines(t, P, 7. * big, bark[0], 7)
    t.outline(m, .5)
    R, H = w * .5 - 4, h * .30
    y0 = h * .36
    dome = s.poly(s.oval(cx, y0, R * .86, H, 0, .05))
    f = .40 + .5 * ((s.x - cx) / R * LIGHT[0] + (s.y - y0) / H * LIGHT[1])
    s.enamel(dome * (s.y < y0 + H * .5), cols, f, edge=2.5, deep=.15)
    s.outline(dome * (s.y < y0 + H * .5), .4)
    rows = 5
    for row in range(rows):                          # back to front: the front ones start lower and hang shorter
        k = row / (rows - 1)
        n = int((20 - row * 1.5) * big ** .8)
        for i in range(n):
            u = -1 + 2 * (i + .5 + r.normal(0, .25)) / n
            u *= .98 - .20 * k
            yt = y0 - H * np.sqrt(max(0., 1 - (u * .92) ** 2)) * (.98 - .62 * k)
            x = cx + u * R * .84
            L = (h * (.58 - .10 * k) - (yt - (y0 - H)) * .55) * r.uniform(.72, 1.05) * (1 - .22 * (1 - abs(u)) * (k > .4))
            L = min(L, foot - 5 - yt)
            sw = u * R * .20 + r.normal(0, .8)
            pts = np.array([(x - u * 2, yt), (x + sw * .55, yt + L * .28), (x + sw, yt + L * .62), (x + sw * .95 + r.normal(0, .6), yt + L)])
            lit = .36 + .30 * k + .24 * -u * .7 + r.uniform(-.10, .10)
            c = ramp(cols, np.array(lit))
            s.touch(pts + (.35, .3), 2.1 * big ** .5, tuple(np.array(cols[0]) * .8), taper=(.7, 1, .12), k=.8)
            s.touch(pts, 1.75 * big ** .5, c, taper=(.7, 1, .12))
            q = spline(pts, 24)
            for j in range(2, 21, 2):                # its leaves, in pairs
                b = ramp(cols, np.array(np.clip(lit + .30 * (1 - j / 24.) + r.uniform(-.05, .16), 0, 1)))
                g = 1 if (j // 2) % 2 else -1
                s.touch([q[j], q[j] + (g * .75, .8), q[j] + (g * 1.0, 1.9)], .62, b, taper=(.6, 1, .1))
    return t, s


def pine(seed, w=44, h=58, cols=GHOST):
    """Only ever in the water: silver and moonlight, with gold laid along the boughs."""
    t, s = Pane(w, h, seed), Pane(w, h, seed + 50)
    r = s.r
    cx, foot = w / 2, h - 6
    m, P = trunk(t, cx, foot, foot - 18, 3.6, [cols[0], cols[1], cols[2]], seed)
    t.outline(m, .45, col=(.14, .18, .36))
    n = 7
    for i in range(n - 1, -1, -1):
        k = (i + .7) / n
        y = 3 + (foot - 14) * (i / n)
        yb = 3 + (foot - 12) * ((i + 1) / n) + 2
        half = 3 + (w * .5 - 5) * k
        low = []
        q = int(6 + half * .8)
        for j in range(q + 1):
            u = -1 + 2 * j / q
            low.append((cx + half * u, yb - 1.8 + 2.4 * abs(u) ** 1.5 + (1.4 if j % 2 else -.6)))
        shape = [(cx, y)] + [(cx + half * .5, (y + yb) / 2)] + low[::-1] + [(cx - half * .5, (y + yb) / 2)]
        m = s.poly(shape)
        f = .78 - .34 * (s.x - cx) / half - .38 * (s.y - y) / (yb - y)
        s.enamel(m, cols[:4], f, edge=1.2, deep=.2)
        s.outline(m, .4, col=(.14, .18, .36))
        for q in np.linspace(-.8, .55, 6 + i):       # gold along each bough
            s.touch([(cx + half * q * .35, y + 1.5), (cx + half * q * .7, (y + yb) / 2 + .5), (cx + half * q, yb - 1.6)], .42,
                    GOLD if q < 0 else cols[3], k=.85 if q < 0 else .6)
    return t, s


# ---------------------------------------------------------------- small things
def stone(seed, w, h, rx, ry, flat=False, moss=False, foot=3):
    s = Pane(w, h, seed)
    cx, y = w / 2, h - foot - ry
    m = s.poly(s.oval(cx, y, rx, ry, 0, .07 if flat else .14))
    s.enamel(m, STONE, edge=1.0, deep=.22)
    if moss:
        mm = m * (s.y < y - ry * .1 + 1.4 * np.sin(s.x * 1.1 + seed)) * (s.x < cx + rx * .5)
        s.enamel(mm, JADE[1:], edge=.8, deep=.15)
    if flat:                                         # the top face, bright and wet
        tm = s.poly(s.oval(cx - .2, y - ry * .32, rx * .84, ry * .52, 0, .06))
        s.lay(ndi.gaussian_filter(tm, .3 * K) * m, ramp(STONE, np.clip(.80 - .3 * (s.x - cx) / rx, 0, 1)))
    s.outline(m, .45)
    s.touch([(cx - rx * .62, y - ry * .30), (cx - rx * .25, y - ry * .62), (cx + rx * .12, y - ry * .66)], .75, (1, 1, .97), k=.95)
    s.dot(cx + rx * .34, y - ry * .55, .32, (1, 1, .97))
    return s


def post(seed=5):
    s = Pane(14, 18, seed)
    m = s.poly([(4.2, 3.4), (7, 2.2), (9.8, 3.4), (10, 15), (4, 15)])
    s.enamel(m, BARK, .62 - .34 * (s.x - 7) / 3, edge=.7, deep=.2)
    for x in (5.4, 7.2, 8.6):
        s.touch([(x, 5), (x + .2, 9), (x, 14)], .3, BARK[0], k=.7)
    rope = s.poly([(3.8, 6.4), (10.2, 6.9), (10.2, 8.9), (3.8, 8.4)])
    s.enamel(rope, [(.55, .38, .20), (.86, .68, .38), (.99, .90, .64)], edge=.5)
    s.outline(rope, .3)
    s.outline(m, .45)
    s.touch([(4.9, 4), (4.9, 6)], .5, WARM)
    return s


def reeds(seed, w=22, h=22, n=9, heads=True, foot=3):
    s = Pane(w, h, seed)
    for i in range(n):
        x = w / 2 + (i - (n - 1) / 2) * (w * .5 / n) + s.r.normal(0, .4)
        L = s.r.uniform(.55, .95) * (h - foot - 2)
        b = (x - w / 2) * .45 + s.r.normal(0, .8)
        y = h - foot
        p = [(x, y), (x + b * .25, y - L * .5), (x + b, y - L)]
        s.touch(p, 1.5, LINE, taper=(.8, .9, .3))
        s.touch(p, .95, ramp(WILLOW, np.array(s.r.uniform(.35, .85))), taper=(.9, 1, .2))
        if heads and i % 2 == 0:
            q = np.array(p[2])
            s.touch([q + (-.1, 2.6), q + (0, 1.2), q + (.1, -.6)], 1.7, LINE, taper=(.6, 1, .6))
            s.touch([q + (-.1, 2.3), q + (0, 1.2), q + (.1, -.3)], 1.1, AMBER[2], taper=(.6, 1, .6))
            s.touch([q + (-.3, 1.7), q + (-.2, .5)], .35, WARM)
    return s


def bush(seed, cols):
    s = Pane(28, 17, seed)
    for x, y, rx, ry, l in [(8, 10, 6, 4.6, -.1), (20, 10.4, 6, 4.4, -.2), (14, 8, 7.5, 5.4, .05), (13, 11.4, 7, 3.6, -.02)]:
        lobe(s, x, y, rx, ry, cols, l)
    return s


def stump(seed=9):
    s = Pane(16, 12, seed)
    m = s.poly([(4, 5), (12, 5), (12.6, 10), (3.4, 10)])
    s.enamel(m, BARK, .6 - .3 * (s.x - 8) / 4, edge=.7)
    s.outline(m, .45)
    tm = s.poly(s.oval(8, 5, 4.2, 1.9))
    s.enamel(tm, [(.60, .42, .28), (.86, .68, .44), (.98, .88, .66)], edge=.6)
    s.outline(tm, .4)
    s.touch([(6.4, 5.1), (8, 4.3), (9.7, 5.1), (8.2, 5.7)], .28, BARK[1])
    return s


def boat(w=36, h=20, seed=3):
    """The boat that is only in the water: a lantern at the stern, nobody aboard."""
    s = Pane(w, h, seed)
    y = h - 4.
    hull = s.poly(list(spline([(2.5, y - 6.5), (8, y - 4.4), (18, y - 3.8), (28, y - 4.6), (w - 2.5, y - 7.4)], 24)) +
                  list(spline([(w - 2.5, y - 7.4), (w - 7, y - .6), (18, y + 1), (7.5, y - .4), (2.5, y - 6.5)], 24)))
    s.enamel(hull, [(.20, .14, .24), (.46, .25, .26), (.76, .44, .32), (.96, .72, .48)], .95 - .75 * (s.y - (y - 6)) / 7, edge=.8)
    for k in (.35, .68):
        s.touch([(5 + 2 * k, y - 5 + 4.4 * k), (18, y - 3.6 + 4. * k), (w - 5 - 1.5 * k, y - 5.6 + 4.6 * k)], .32, (.20, .13, .22), k=.8)
    s.touch([(3, y - 6.2), (9, y - 4.2), (18, y - 3.6), (28, y - 4.4), (w - 3, y - 7)], .9, GOLD, taper=(.6, 1, .6))
    s.outline(hull, .5)
    s.touch([(w - 6, y - 5.6), (w - 5.6, y - 11), (w - 8, y - 12.6)], .8, LINE, taper=(1, 1, .8))
    lm = s.poly(s.oval(w - 8.4, y - 9.9, 1.9, 2.3))
    s.enamel(lm, [(.95, .55, .20), (1., .80, .36), (1., .97, .78)], edge=.7)
    s.outline(lm, .4)
    return s


# ---------------------------------------------------------------- the ground's sheets
def meadow(n=512, seed=11):
    """What grows on the turf, one seamless tile of n game px: tufts, clover, small flowers. Alpha: where."""
    s = Pane(n, n, seed) if False else None
    k = 3
    W = n * k
    pad = 24
    canvas = Image.new("RGBA", ((n + pad * 2) * k,) * 2, (0, 0, 0, 0))
    r = np.random.default_rng(seed)
    kinds = [tuft(i) for i in range(6)] + [flower(i) for i in range(6)]
    im = [q.image() for q in kinds]
    pts = []
    cl = [(r.uniform(0, n), r.uniform(0, n), r.uniform(16, 42)) for _ in range(34)]
    for c in cl:
        for _ in range(int(c[2] * .42)):
            pts.append((c[0] + r.normal(0, c[2] * .55), c[1] + r.normal(0, c[2] * .34), r.random() < .30))
    for _ in range(90):
        pts.append((r.uniform(0, n), r.uniform(0, n), r.random() < .15))
    pts = sorted([(x % n, y % n, f) for x, y, f in pts], key=lambda p: p[1])
    out = np.zeros((W, W, 4))
    for x, y, f in pts:
        q = im[int(r.integers(6, 12)) if f else int(r.integers(0, 6))]
        a = np.asarray(q) / 255.
        x0, y0 = int(x * k) - q.size[0] // 2, int(y * k) - q.size[1]
        yy, xx = (np.arange(q.size[1]) + y0) % W, (np.arange(q.size[0]) + x0) % W
        d = out[np.ix_(yy, xx)]
        al = a[..., 3:]
        na = al + d[..., 3:] * (1 - al)
        d[..., :3] = np.where(na > 0, (a[..., :3] * al + d[..., :3] * d[..., 3:] * (1 - al)) / np.maximum(na, 1e-6), 0)
        d[..., 3:] = na
        out[np.ix_(yy, xx)] = d
    # see-through texels keep the nearest colour, so nothing dark bleeds in when it's scaled
    idx = ndi.distance_transform_edt(out[..., 3] < .02, return_distances=False, return_indices=True)
    out[..., :3] = out[idx[0], idx[1], :3]
    return Image.fromarray((out * 255 + .5).astype(np.uint8), "RGBA")


def tuft(i):
    s = Pane(11, 9, 300 + i)
    n = 4 + i % 3
    for j in range(n):
        u = (j - (n - 1) / 2) / n
        L = s.r.uniform(3.4, 6.4)
        x = 5.5 + u * 3.6
        s.touch([(x, 8.4), (x + u * 1.6, 8.4 - L * .55), (x + u * 5.4, 8.4 - L)], .95, ramp(WILLOW, np.array(s.r.uniform(.18, .95))), taper=(.8, 1, .1))
    return s


def flower(i):
    s = Pane(8, 9, 330 + i)
    c = [(.99, .97, .90), (.99, .80, .40), (.97, .66, .64), (.78, .72, .95), (.99, .97, .90), (.98, .72, .52)][i]
    s.touch([(4, 8.4), (4.2, 6), (4 + s.r.normal(0, .4), 4)], .5, WILLOW[1])
    s.touch([(4, 7.4), (5.2, 6.6), (6, 6.7)], .8, WILLOW[2])
    y = 3.4
    for a in np.linspace(0, 6.283, 5, endpoint=False) + i:
        s.dot(4 + np.cos(a) * 1.05, y + np.sin(a) * .85, .80, tuple(np.array(c) * .82))
    for a in np.linspace(0, 6.283, 5, endpoint=False) + i:
        s.dot(4 + np.cos(a) * .95 - .12, y + np.sin(a) * .75 - .15, .58, c)
    s.dot(4, y, .5, AMBER[2])
    return s


def sheet(n=1024, seed=21):
    """Four slow things the ground and the lake read, one seamless tile: R a broad noise, G a finer one, B the silver
    leaf's creases, A how each square of leaf took the light."""
    broad = noise((n, n), (150, 210), seed, True)
    fine = noise((n, n), (26, 60), seed + 1, True)
    r = np.random.default_rng(seed + 2)
    a, b = noise((n, n), (34, 48), seed + 3, True), noise((n, n), (15, 22), seed + 4, True)
    ridge = np.maximum(np.exp(-np.abs(a - .5) / .006), .7 * np.exp(-np.abs(b - .5) / .010)) * smooth(.46, .62, noise((n, n), (80, 80), seed + 5, True))
    leaf = np.zeros((n, n))
    q = 12                                           # squares of leaf, laid by hand: a little crooked, overlapping
    st = n // q
    seam = np.zeros((n, n))
    y, x = np.mgrid[0:n, 0:n]
    wob = (noise((n, n), (120, 120), seed + 6, True) - .5) * 26
    wob2 = (noise((n, n), (120, 120), seed + 7, True) - .5) * 26
    gx, gy = (x + wob) / st, (y + wob2 + (np.floor((x + wob) / st) % 2) * st * .5) / st
    ids = (np.floor(gx).astype(int) % q) * q + np.floor(gy).astype(int) % q
    leaf = r.uniform(.25, .75, q * q)[ids] + (gx % 1 - .5) * .16
    ex, ey = np.minimum(gx % 1, 1 - gx % 1) * st, np.minimum(gy % 1, 1 - gy % 1) * st
    seam = np.exp(-np.minimum(ex, ey) / .8) * .5
    crease = np.clip(np.maximum(ridge * .55, seam), 0, 1)
    return Image.fromarray((np.clip(np.dstack([broad, fine, crease, np.clip(leaf, .05, 1)]), 0, 1) * 255 + .5).astype(np.uint8), "RGBA")
