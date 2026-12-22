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
    u = np.linspace(1, -1, 9)[1:-1]                  # the foot is rounded, not sawn off
    shape = list(zip(P[:, 0] - hw, P[:, 1])) + list(zip(P[:, 0] + hw, P[:, 1]))[::-1] + [(P[0, 0] + hw[0] * q, foot + w * .16 * (1 - q * q)) for q in u]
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


def leafy(seed, w, h, cols, lobes, tw, top, bark=BARK, birch=False, blossom=None, size=1.):
    t, s = Pane(w, h, seed), Pane(w, h, seed + 50)
    cx, foot = w / 2, h - 6
    m, P = trunk(t, cx, foot, top, tw, BIRCH if birch and bark is BARK else bark, seed, lean=s.r.normal(0, .8))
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
            t.touch([(cx, top + 6), (cx + q * 3 * size, top + 1), (cx + q * 7 * size, top - 4 * size)], tw * .5, bark[1], taper=(1, .8, .4))
    for i, (x, y, rx, ry, lift) in enumerate(lobes):
        lobe(s, cx + x, y, rx, ry, cols, lift, size=size)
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


def great_oak(seed, cols=OAK, bark=BARK, w=138, h=128):
    """The old one: a wide crown in tiers, the light coming down through it."""
    r = np.random.default_rng(seed)
    j = lambda q=1.6: r.normal(0, q)
    L = [(-46 + j(), 58 + j(), 17, 12, -.14), (46 + j(), 58 + j(), 17, 12, -.24), (-25 + j(), 68 + j(), 19, 11, -.20), (26 + j(), 69 + j(), 19, 10.5, -.28),
         (0 + j(), 66 + j(), 19, 11, -.20), (-38 + j(), 41 + j(), 20, 14, .0), (39 + j(), 42 + j(), 19, 14, -.12), (-14 + j(), 48 + j(), 20, 14, .0),
         (15 + j(), 49 + j(), 20, 14, -.08), (-24 + j(), 26 + j(), 20, 14, .08), (24 + j(), 27 + j(), 19, 14, -.02), (0 + j(), 32 + j(), 19, 13, .06), (-3 + j(), 16, 20, 12, .14)]
    return leafy(seed, w, h, cols, L, 16., 66, bark=bark, size=1.35)


def birch(seed, cols=AMBER, bark=BARK):
    r = np.random.default_rng(seed)
    j = lambda q=.8: r.normal(0, q)
    L = [(-6 + j(), 34 + j(), 7, 6, -.12), (6.5 + j(), 32 + j(), 7, 6, -.20), (-5 + j(), 24 + j(), 8, 7, .0), (6 + j(), 22 + j(), 7.5, 7, -.08),
         (0 + j(), 28, 7, 5.5, -.04), (-2 + j(), 15 + j(), 7.5, 6.5, .06), (1 + j(), 8, 5.5, 5, .14)]
    return leafy(seed, 40, 68, cols, L, 3.4, 20, birch=True, bark=bark)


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
        mm = ndi.gaussian_filter(s.poly(s.oval(cx - rx * .34, y - ry * .62, rx * .74, ry * .62, -.18, .22)), .35 * K) * m
        mm = (mm > .5).astype(float)
        s.enamel(mm, JADE[1:], edge=.8, deep=.15)
        for i in range(9):
            u = s.r.uniform(-.9, .3)
            s.dot(cx + rx * u, y - ry * s.r.uniform(.15, .8), .42, JADE[3], k=.8)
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
        s.touch(p, 1.5, LINE, taper=(.5, .9, .3))
        s.touch(p, .95, ramp(WILLOW, np.array(s.r.uniform(.35, .85))), taper=(.9, 1, .2))
        if heads and i % 2 == 0:
            q = np.array(p[2])
            s.touch([q + (-.1, 2.6), q + (0, 1.2), q + (.1, -.6)], 1.7, LINE, taper=(.6, 1, .6))
            s.touch([q + (-.1, 2.3), q + (0, 1.2), q + (.1, -.3)], 1.1, AMBER[2], taper=(.6, 1, .6))
            s.touch([q + (-.3, 1.7), q + (-.2, .5)], .35, WARM)
    for i in range(int(w * .6)):                     # short grass at their feet, so nothing ends in a cut
        x = w / 2 + s.r.uniform(-.30, .30) * w
        u = (x - w / 2) / w
        y = h - foot + 1.3 - 5 * u * u + s.r.uniform(-.3, .3)
        s.touch([(x, y), (x + u * 2, y - 1.6), (x + u * 6, y - s.r.uniform(2.4, 4.6))], .9, ramp(WILLOW, np.array(s.r.uniform(.15, .75))), taper=(.6, 1, .1))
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


def cairn(seed=80):
    s = Pane(16, 24, seed)
    for x, y, rx, ry in ((8, 19.6, 6.2, 3.3), (7.5, 14., 4.8, 2.9), (8.4, 9.2, 3.7, 2.4), (7.9, 5.4, 2.3, 1.7)):
        m = s.poly(s.oval(x, y, rx, ry, s.r.normal(0, .08), .08))
        s.enamel(m, STONE, edge=.9, deep=.22)
        s.outline(m, .45)
        s.touch([(x - rx * .6, y - ry * .3), (x - rx * .2, y - ry * .62), (x + rx * .15, y - ry * .64)], .6, (1, 1, .97), k=.95)
    s.touch([(5.6, 12.4), (6.6, 11.7), (7.4, 11.9)], .8, JADE[3], k=.8)
    return s


def driftlog(seed=81):
    s = Pane(30, 12, seed)
    pale = [(.420, .400, .450), (.660, .630, .620), (.865, .835, .770), (1., .975, .900)]
    limb = s.poly(list(spline([(17, 5), (20, 3), (22.6, 1.4)], 8)) + list(spline([(23.6, 2.0), (21.6, 4), (20, 6)], 8)))
    s.enamel(limb, pale, .6, edge=.6)
    s.outline(limb, .4)
    m = s.poly(list(spline([(2.6, 6.2), (9, 4.4), (19, 4.6), (27.4, 5.6)], 20)) + list(spline([(27.6, 8.4), (19, 9.6), (9, 10), (2.8, 9.8)], 20)))
    s.enamel(m, pale, .92 - .62 * (s.y - 4.6) / 5.2, edge=.7, deep=.2)
    for y0, k in ((6.2, .8), (7.4, .6), (8.6, .8)):
        s.touch([(5.5, y0 + .3), (13, y0 - .4), (20, y0 - .2), (26, y0 + .2)], .3, pale[0], k=k)
    s.outline(m, .45)
    e = s.poly(s.oval(3.4, 8, 1.7, 2.1))
    s.enamel(e, [(.62, .50, .42), (.90, .76, .58), (1., .93, .76)], edge=.5)
    s.outline(e, .35)
    s.touch([(6, 5.5), (12, 4.9), (17, 5.1)], .7, (1, 1, .96), k=.9)
    return s


def sign_stone(seed=82):
    s = Pane(15, 26, seed)
    m = s.poly(spline([(2.4, 23.8), (2.0, 14), (3.2, 5), (7, 2), (11, 3.4), (12.8, 9), (12.8, 17), (13, 23.8), (7.5, 24.6), (2.4, 23.8)], 60))
    s.enamel(m, STONE, .74 - .34 * (s.x - 7.5) / 5.5 - .16 * (s.y - 12) / 11, edge=1.1, deep=.24)
    for i, y in enumerate((8.2, 11., 13.8, 16.6)):   # the writing, laid in gold
        x, end = 4.7, 10.6 - (i % 2) * 1.3
        while x < end:
            u = s.r.uniform(.7, 1.6)
            s.touch([(x, y + .4), (x + u * .5, y - .5), (x + u, y + .3)], .52, LINE, k=.9)
            s.touch([(x, y + .15), (x + u * .5, y - .7), (x + u, y + .05)], .34, GOLD)
            x += u + .55
    s.touch([(3.2, 9), (3.7, 5.6), (6, 3.3)], .8, (1, 1, .97), k=.95)
    s.outline(m, .5)
    for x in (2.6, 4.2, 10.6, 12.6, 13.2):
        s.touch([(x, 24.8), (x + .2, 23), (x + s.r.normal(0, 1), 21.2)], .8, ramp(WILLOW, np.array(s.r.uniform(.3, .8))), taper=(.6, 1, .1))
    return s


def looking_stone(seed=83):
    """Night-blue, with a few stars in it: it remembers something the others don't."""
    s = Pane(18, 15, seed)
    m = s.poly(s.oval(9, 8.8, 7.6, 4.9, 0, .06))
    s.enamel(m, [(.070, .110, .260), (.150, .230, .430), (.330, .470, .660), (.720, .840, .920)], edge=1., deep=.2)
    t = s.poly(s.oval(8.8, 6.6, 6.3, 2.6, 0, .05))
    s.lay(ndi.gaussian_filter(t, .3 * K) * m, ramp([(.250, .370, .600), (.560, .700, .850), (.900, .960, .980)], .62 - .4 * (s.x - 9) / 7))
    s.outline(m, .5)
    for x, y, r in ((6.2, 10.6, .34), (9.6, 11.6, .26), (12.4, 10.2, .36), (11, 12.4, .2), (7.8, 12.4, .22)):
        s.dot(x, y, r, (1., .97, .84))
    s.touch([(3.8, 6.8), (6, 5.2), (9.6, 4.8)], .75, (1, 1, .98), k=.95)
    return s


def lily():
    s = Pane(14, 9, 84)
    pad = s.poly(s.oval(7, 6.3, 5.8, 2.1))
    s.enamel(pad, JADE[1:4], edge=.6)
    s.outline(pad, .4)
    pet = [(.640, .620, .760), (.900, .880, .940), (1., .990, .960)]
    for a in (2.75, .40, 2.25, .90, 1.95, 1.2, 1.57):
        tip = (7 + np.cos(a) * 4.5, 5.6 - np.sin(a) * 4.3)
        n = np.array((np.sin(a), np.cos(a))) * 1.15
        mid = (7 + np.cos(a) * 2.2, 5.6 - np.sin(a) * 2.2)
        m = s.poly(spline([(7, 5.9), (mid[0] - n[0], mid[1] - n[1]), tip, (mid[0] + n[0], mid[1] + n[1]), (7, 5.9)], 24))
        s.enamel(m, pet, .55 + .10 * (5.6 - s.y), edge=.5, deep=.2)
        s.outline(m, .3)
    s.dot(7, 4.9, .85, AMBER[2])
    s.dot(6.8, 4.6, .4, WARM)
    return s


def skip_stones(seed=85):
    """Flat stones for the taking, lying one on another."""
    s = Pane(16, 10, seed)
    for x, y, rx, ry in ((10.4, 7.0, 4.2, 1.8), (5.4, 7.2, 3.9, 1.7), (8., 4.8, 4.3, 1.8)):
        m = s.poly(s.oval(x, y, rx, ry, s.r.normal(0, .06), .05))
        s.enamel(m, STONE, .80 - .5 * (s.y - y) / ry - .2 * (s.x - x) / rx, edge=.6, deep=.2)
        s.outline(m, .42)
        s.touch([(x - rx * .6, y - ry * .3), (x - rx * .1, y - ry * .62), (x + rx * .3, y - ry * .55)], .5, (1, 1, .97), k=.95)
    return s


def mirror_stone(seed=86):
    """The stone out of the lake: silver leaf still in it, a gold seam where it was joined to its reflection."""
    s = Pane(20, 25, seed)
    m = s.poly(spline([(10, 23.6), (4.2, 21), (3., 14.4), (5.4, 6.6), (10, 3.4), (14.6, 6.6), (17, 14.4), (15.8, 21), (10, 23.6)], 60))
    s.enamel(m, [(.205, .330, .460), (.470, .620, .725), (.790, .890, .920), (1., 1., .985)], edge=1.3, deep=.28)
    s.touch([(3.4, 15.6), (7, 16.6), (12, 15.4), (16.7, 16.2)], .62, GOLD, taper=(1, 1, 1))
    s.outline(m, .5)
    s.touch([(5.4, 11.6), (6.6, 8), (9.2, 5.6)], 1.2, (1, 1, .98), k=.95)
    s.dot(5.2, 13.6, .5, (1, 1, .98))
    s.touch([(14.6, 18.2), (13.6, 20.4), (11.8, 21.7)], .6, (.88, .97, 1.), k=.75)
    return s


def mote():
    n = 12
    y, x = np.mgrid[0:n, 0:n] + .5
    d = np.hypot(x - n / 2, y - n / 2) / (n / 2)
    a = np.clip(1 - d, 0, 1) ** 1.4
    return Image.fromarray((np.dstack([np.ones((n, n))] * 3 + [a]) * 255).astype(np.uint8), "RGBA")


# ---------------------------------------------------------------- the way home
PW, PH, PANCHOR, PFRAMES = 60, 80, 71, 8


def portal():
    """(a ring of glass stones set in gold, PFRAMES of the turning light in white, broken gold-leaf lines round it in white)"""
    cx, cy = PW / 2, PANCHOR - 8 - 18.
    f = Pane(PW, PH, 120)
    r = f.r
    tints = [STONE, [(.075, .250, .310), (.160, .450, .480), (.400, .690, .640), (.840, .940, .800)], [(.220, .240, .420), (.420, .460, .660), (.700, .740, .870), (.950, .960, .980)]]
    for i in range(15):
        a = np.pi * .70 + i / 14 * np.pi * 1.60
        x, y = cx + 16.4 * np.cos(a), cy + 24. * np.sin(a) + 3.4
        m = f.poly(f.oval(x, y, r.uniform(4.2, 5.), r.uniform(4., 4.9), a, .06)) * (f.y < PANCHOR + .4)
        g = np.hypot((f.x - cx) / 12.8, (f.y - cy) / 20.)
        f.enamel(m, tints[(i * 2) % 3], edge=1., deep=.24)
        f.outline(m, .55)
        f.touch([(x - 2.6, y - 1.0), (x - 1.3, y - 2.6), (x + .7, y - 3.)], .85, (1, 1, .97), k=.95)
    t = np.linspace(np.pi * .66, np.pi * 2.34, 90)
    f.touch(np.stack([cx + 12.7 * np.cos(t), cy + 19.9 * np.sin(t)], 1), 1.5, LINE, taper=(1, 1, 1), n=120)
    f.touch(np.stack([cx + 12.7 * np.cos(t), cy + 19.9 * np.sin(t)], 1), .85, GOLD, taper=(1, 1, 1), n=120)
    for x0 in (cx - 15, cx + 15):                    # grass against its feet
        for _ in range(16):
            x = x0 + r.uniform(-7, 7)
            u = (x - x0) / 7
            f.touch([(x, PANCHOR + 1.4 - u * u), (x + u, PANCHOR - 1), (x + u * 2.4, PANCHOR - r.uniform(2, 5))], .95, ramp(WILLOW, np.array(r.uniform(.15, .85))), taper=(.6, 1, .1))
    N = (PH * S, PW * S)
    y, x = np.mgrid[0:N[0], 0:N[1]] / S
    q = np.hypot((x - cx) / 12.8, (y - cy) / 20.)
    a = np.arctan2((y - cy) / 20., (x - cx) / 12.8)
    inside = 1 - smooth(.965, .995, q)
    out = Image.new("RGBA", (N[1] * PFRAMES, N[0]))
    for k in range(PFRAMES):                         # poured glass, turning
        w = np.sin(2 * a + q * 5.6 - k / PFRAMES * 2 * np.pi)
        v = 1.02 - .22 * (.5 - .5 * w) - .34 * smooth(.35, 1., q) + .22 * np.exp(-((w - .55) / .14) ** 2) * (1 - q)
        out.paste(Image.fromarray((np.dstack([v, v, v, inside]).clip(0, 1) * 255).astype(np.uint8), "RGBA"), (k * N[1], 0))
    d = np.hypot((x - cx) / 25., (y - cy - 1) / 33.)
    aa = np.arctan2((y - cy - 1) / 33., (x - cx) / 25.)
    ray = sum((np.abs(d - r0) < .013) * (np.sin(aa * n + ph) > .1) for r0, n, ph in ((1.0, 9, .2), (1.09, 7, 1.7)))
    ray = ndi.gaussian_filter(ray.astype(float), .7) * (1 - smooth(PANCHOR - 16, PANCHOR - 8, y))
    ring = Image.fromarray((np.dstack([np.ones(N)] * 3 + [ray.clip(0, 1) * .7]) * 255).astype(np.uint8), "RGBA")
    return f, out, ring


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
