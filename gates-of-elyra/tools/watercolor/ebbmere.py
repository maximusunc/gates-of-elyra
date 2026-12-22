"""EBBMERE in watercolour: wet sand, a rising sea, weathered things. Baked by tools/gen_ebbmere_wash.py."""
from paint import *                                               # noqa: F401,F403
from paint import Paint, spline, smooth, noise, np, ndi, K


def line(a, b, n=6):
    return [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for t in np.linspace(0, 1, n)]


# ---------------------------------------------------------------- trees (trunk sheet, crown sheet)
def trunk(w, h, seed, top, lean, wide, forks=()):
    s = Paint(w, h, seed)
    cx, foot = w / 2, h - 3.
    c = spline([(cx, foot), (cx + lean * .25 + s.r.normal(0, .8), foot - (foot - top) * .45), (cx + lean, top)], 26)
    t = np.linspace(0, 1, 26)
    hw = wide * .5 * (1.1 - .6 * t + .9 * np.exp(-t * 13))
    m = s.poly(np.concatenate([c + np.stack([hw, 0 * hw], 1), (c - np.stack([hw, 0 * hw], 1))[::-1]]))
    for fx, fy, k in forks:
        a = c[int(k * 25)]
        q = spline([a, ((a[0] + fx) / 2, (a[1] + fy) / 2 + 1.6), (fx, fy)], 12)
        ww = np.linspace(wide * .36, .5, 12)
        m = np.maximum(m, s.poly(np.concatenate([q + np.stack([ww, 0 * ww], 1), (q - np.stack([ww, 0 * ww], 1))[::-1]])))
    s.wet(m, [SIENNA, VIOLET, UMBER], .85, .8, .22, run=4, lit=.75, light=-(s.x - np.interp(s.y, c[::-1, 1], c[::-1, 0])) / (wide * .5), bloom=.2)
    s.brush(c[2:22:4] + [wide * .24, 0], wide * .34, UMBER, .55, .6, (.8, 1, .2))
    s.pencil(c[1:24:5] - [hw.mean() * 1.05, 0], .4, .5)
    for i in range(7):
        x = cx + s.r.uniform(-7, 7)
        s.brush([(x, foot + 1.2), (x + s.r.normal(.6, .7), foot - s.r.uniform(1.5, 4))], .8, OLIVE, .6, .2, (1, .7, .1))
    return s


def crown(w, h, seed, blobs, cols, shade, leaf=(1.7, 1.2), leaves=170, sweep=0., flecks=None):
    """Clumps of foliage, each its own wet shape laid when the last had dried, then leaves flicked round the edges."""
    s = Paint(w, h, seed)
    r = s.r
    for i, (x, y, rx, ry) in enumerate(blobs):
        t = np.linspace(0, 2 * np.pi, 46, endpoint=False)
        k = 1 + .10 * np.sin(t * 5 + r.uniform(0, 6)) + .07 * np.sin(t * 9 + r.uniform(0, 6)) + r.normal(0, .025, 46)
        px, py = x + np.cos(t) * rx * k + sweep * np.clip(-np.sin(t), 0, 1), y + np.sin(t) * ry * k
        m = s.poly(np.stack([px, py], 1))
        if i:                                                      # what's under it stays only as a ghost
            hid = ndi.gaussian_filter(s.rough(m, .35), .2 * K)[..., None]
            s.ab *= 1 - .62 * hid
        light = -((s.x - x) / rx * .55 + (s.y - y) / ry * .85)
        s.wet(m, cols, .85, .55, .45, run=5, lit=.80, light=light, bloom=.7)
        low = s.rough(s.poly(np.stack([px, y + np.abs(py - y) * np.where(np.sin(t) > 0, 1, -.05) + .8], 1)), .8) * m
        s.wet(low, shade, .62, .5, .3, run=4, bloom=.3, body=False, soft=.5)
    for i in range(leaves):
        x, y, rx, ry = blobs[r.integers(len(blobs))]
        a = r.uniform(0, 2 * np.pi)
        d = r.choice([1.05, 1.0, .85, .5]) * r.uniform(.9, 1.08)
        qx, qy = x + np.cos(a) * rx * d + sweep * max(0., -np.sin(a)) * d, y + np.sin(a) * ry * d
        low = np.clip(np.sin(a) * d * .5 + .5, 0, 1)
        c = np.array(cols[r.integers(len(cols))]) * (1 - .35 * low)
        s.dab(qx, qy, leaf[0] * r.uniform(.7, 1.5), leaf[1] * r.uniform(.7, 1.2), r.uniform(-.8, .5), c, .5 + .45 * low)
    if flecks:
        for i in range(26):
            x, y, rx, ry = blobs[r.integers(len(blobs))]
            a = r.uniform(0, 6.28); d = r.uniform(.2, .95)
            s.dab(x + np.cos(a) * d * rx, y + np.sin(a) * d * ry, 1.5, 1.3, r.uniform(0, 3), flecks[r.integers(len(flecks))], .8)
    for x, y, rx, ry in blobs[-3:]:                                 # the drawing showing through
        t = np.linspace(np.pi * 1.02, np.pi * 1.75, 7) + r.uniform(-.3, .3)
        s.pencil(np.stack([x + np.cos(t) * rx * 1.05 + sweep * .6, y + np.sin(t) * ry * 1.05], 1), .38, .5)
    return s


def thorn(seed, w=56, h=60):
    """Wind-bent: everything it has is swept to the right."""
    r = np.random.default_rng(seed)
    bl = [(33, 15, 11, 7.5), (21, 21, 11, 8), (40, 23, 11, 7.5), (30, 28, 13, 8), (15, 30, 8.5, 6), (44, 31, 8, 5.5)]
    bl = [(x * w / 56 + r.normal(0, 1.4), y + r.normal(0, 1.2), a * r.uniform(.92, 1.1), b * r.uniform(.92, 1.1)) for x, y, a, b in bl]
    t = trunk(w, h, seed, 30, 5 + r.normal(0, 1.5), 5.2, [(bl[1][0], bl[1][1] + 6, .5), (bl[5][0] - 2, bl[5][1], .62), (bl[4][0] + 2, bl[4][1] + 2, .42)])
    return t, crown(w, h, seed + 50, bl, [SAGE, LIME, OLIVE, SAGE], [PINE, SLATE], sweep=3.5)


# ---------------------------------------------------------------- the lighthouse
def lighthouse():
    w, h = 52, 152
    t = Paint(w, h, 900)
    r = t.r
    cx, y0, y1 = 26.5, 49., 143.

    def half(y):
        return 9.3 + (np.asarray(y, float) - y0) / (y1 - y0) * 4.2

    def band(a, b, k=1.):
        q = np.linspace(-1, 1, 14)
        ha, hb = half(a) * k, half(b) * k
        return np.concatenate([np.stack([cx + q * ha, a + 1.5 * (1 - q * q)], 1), np.stack([cx + q[::-1] * hb, b + 1.5 * (1 - q * q)], 1)])
    foot = t.poly([(12, 150), (11.5, 143), (18, 141), (35, 141), (41.8, 143), (41.5, 150), (34, 151.3), (19, 151.3)])
    t.wet(foot, [SLATE, VIOLET, SIENNA], .8, .9, .3, run=5, lit=.7)
    tower = t.poly(band(y0 - 2, y1))
    t.body(tower)
    round_ = (t.x - cx) / half(t.y)                                 # -1 at the lit side, 1 in shade
    # white is the paper: only the turn of the wall is painted, blue and violet, with the sand's warmth coming back up in it
    t.wet(tower, [VIOLET, BLUE, VIOLET, OCHRE], .60, .35, .12, run=9, bloom=.6, fade=smooth(.02, .75, round_ + .22 * (t.field(6) - .5)) + .05)
    t.wet(t.poly(band(y0 - 2, y0 + 5)), [SLATE, VIOLET], .55, .1, .2, body=False, bloom=0, fade=1 - smooth(y0 + 1, y0 + 6, t.y))
    for a, b in ((70, 83), (106, 119.5)):
        t.wet(t.poly(band(a, b, 1.01)), [DEEP, BLUE, (.24, .52, .66)], 1.05, .7, .25, run=6, lit=.62, light=-round_, bloom=.8)
    for y in (62, 96, 131):
        if y < 130:
            t.wet(t.poly([(cx - 1.6, y + 3.4), (cx - 1.6, y + .6), (cx, y - .6), (cx + 1.5, y + .6), (cx + 1.5, y + 3.4)]), [DEEP, SLATE], 1.2, .8, .1, bloom=0)
            t.pencil([(cx - 2.6, y + 4.6), (cx + 2.4, y + 4.7)], .4)
    door = [(cx - 3.4, 143.5), (cx - 3.3, 134), (cx - 1.8, 131.6), (cx + 1.6, 131.6), (cx + 3.2, 134), (cx + 3.3, 143.5)]
    t.wet(t.poly(door), [CORAL, (.78, .34, .30), SIENNA], 1.15, .9, .15, run=3, lit=.35)
    t.dab(cx + 1.9, 138.5, 1., .9, 0, UMBER, 1.)
    for i in range(16):                                             # a few courses of stone, only where the wall turns
        y = r.uniform(y0 + 6, y1 - 6)
        x = cx + half(y) * r.uniform(-.2, .7)
        t.pencil([(x, y), (x + r.uniform(2, 4), y + .1)], .34, .34, 0)
    for sx in (-1, 1):
        t.pencil([(cx + sx * half(y) * 1.02, y) for y in (52, 80, 112, 142)], .42, .55 if sx < 0 else .35, 2)
    for x0, n in ((12.5, 7), (21, 3), (38, 8)):                     # grass in clumps at the foot
        for i in range(n):
            x = x0 + r.normal(0, 1.5)
            t.brush([(x, 151.6), (x + (x - x0) * .3, 148.5), (x + (x - x0) * .9 + .6, 147.5 - r.uniform(0, 3.5))], .8, [OLIVE, SAGE, PINE][i % 3], .75, .15, (1, .7, .1))

    c = Paint(w, h, 940)
    lamp = c.poly([(19, 43), (19.5, 29), (34, 29), (34.4, 43)])
    c.wet(lamp, [(1., .84, .34), (1., .66, .28), (1., .93, .62)], .95, .5, .1, run=4, bloom=1., lit=.5)
    for x in (19.3, 24, 29.2, 34.1):
        c.brush(line((x, 29), (x + .1, 43)), .9, DEEP, .85, .15, (1, 1, 1))
    c.brush(line((19, 35.6), (34.4, 35.7)), .5, SLATE, .6, .3, (1, 1, 1))
    roof = c.poly([(15.5, 29.5), (18.5, 25), (22.5, 19.5), (25, 15), (28.4, 15), (31, 19.5), (35, 25), (38.2, 29.5), (27, 31)])
    c.wet(roof, [CORAL, (.80, .30, .26), (.70, .40, .50)], 1.1, .8, .2, run=5, lit=.72, bloom=.6)
    c.wet(c.oval(26.6, 13.6, 2.3, 2.2), [SLATE, DEEP], .9, .8, .1, lit=.6, bloom=0)
    c.brush(line((26.6, 12), (26.8, 2.5)), .8, DEEP, .85, .2, (1, 1, .7))
    c.wet(c.poly([(27, 3), (33.5, 5), (27, 7.6)]), [CORAL, ROSE], .95, .7, .2, bloom=0)
    deck = c.poly([(10.5, 44), (42.6, 44), (42, 47.4), (38, 51.5), (15.5, 51.5), (11.4, 47.4)])
    c.wet(deck, [SLATE, DEEP, VIOLET], .95, .8, .2, run=5, lit=.70, bloom=.4)
    for i in range(9):
        x = 11.2 + i * 3.8
        c.brush(line((x, 38.6), (x, 44.2)), .55, DEEP, .75, .25, (1, 1, 1))
    c.brush([(10.4, 38.6), (26, 38.2), (42.8, 38.7)], .8, DEEP, .85, .3, (1, 1, .8))
    c.pencil([(15, 29.2), (20, 22), (25, 14.2)], .4, .5)
    c.pencil([(10, 44), (26, 43.4), (43, 44)], .4, .5)
    return t, c


# ---------------------------------------------------------------- what lies about
def curve(pts, n=60):
    """A closed smooth outline through `pts`."""
    P = np.array(pts, float); P = np.vstack([P[-2:], P, P[:3]])
    q = spline(P, n * 2); k = len(q)
    return q[int(k * 2 / (len(P) - 1)):int(k * (len(P) - 3) / (len(P) - 1)) + 1]


def rock(seed, w, h, stones):
    """Sea-worn stones: bare paper on top, the colour running down and gathering under each, weed round the foot."""
    s = Paint(w, h, seed)
    r = s.r
    for pts in stones:
        P = curve(pts)
        m = s.poly(P)
        x0, x1, y0, y1 = P[:, 0].min(), P[:, 0].max(), P[:, 1].min(), P[:, 1].max()
        s.ab *= 1 - .92 * ndi.gaussian_filter(m, .15 * K)[..., None]
        u, v = (s.x - (x0 + x1) / 2) / (x1 - x0) * 2, (s.y - (y0 + y1) / 2) / (y1 - y0) * 2
        light = -(u * .55 + v * .75)
        s.wet(m, [SLATE, VIOLET, SIENNA, BLUE], .72, .75, .25, run=(x1 - x0) * .22, lit=.90, light=light, bloom=.8)
        turn = smooth(-.10, .02, -light - .12 + .5 * (s.field((x1 - x0) * .25) - .5))       # one broad stroke for the side in shade
        s.wet(m * turn, [SLATE, DEEP, VIOLET, SIENNA], .72, .9, .2, run=(x1 - x0) * .2, bloom=.6, body=False)
        weed = m * smooth(y1 - 4.2, y1 - 2.2, s.y + 2.4 * (s.field(2.) - .5) * 2)
        s.wet(weed, [OLIVE, PINE], .85, .5, .3, run=3, body=False)
        for i in range(int((x1 - x0) * .35)):                       # barnacles: little rings
            x, y = r.uniform(x0 + 2, x1 - 2), r.uniform(y1 - 7, y1 - 3)
            s.wet(s.oval(x, y, .75, .65), [VIOLET], .7, 1.2, 0, lit=.9, bloom=0, body=False)
        k = int(len(P) * .52)
        s.pencil(P[k:k + len(P) // 3:4] + [-.2, -.35], .4, .5)
        cx, cy = (x0 + x1) / 2 + r.uniform(-2, 2), y0 + (y1 - y0) * .3
        s.pencil([(cx, cy), (cx + 1.6, cy + 2.4), (cx + 1.2, cy + 4.8), (cx + 2.8, cy + 7)], .36, .5, 0)
    return s


def rock_small():
    return rock(700, 23, 19, [[(3, 17), (1.8, 12), (5, 6), (10, 3), (15, 4.5), (18, 9), (18.6, 15), (17, 17.4), (10, 18)],
                              [(13.5, 17.6), (13.6, 14.4), (17, 12.6), (20.6, 14), (21.3, 17), (17.5, 18.2)]])


def rock_big():
    return rock(712, 37, 28, [[(10, 24), (8.5, 14), (13, 6), (20, 2.6), (27, 5), (31, 12), (31.5, 21), (28, 25), (19, 26)],
                              [(2, 25), (1.6, 20), (5, 15.5), (10, 15), (14.6, 19), (15, 25), (8, 26.6)],
                              [(25, 25.6), (25.6, 21), (29.6, 18.6), (34, 21), (35, 25.4), (30, 26.8)]])


def shellheap():
    s = Paint(26, 17, 720)
    r = s.r
    s.wet(s.oval(12.7, 12.8, 11, 3.0), [OCHRE, VIOLET, SIENNA], .45, .5, .6, lit=.3)
    at = [(6, 10.6), (19.6, 10.8), (10, 8.6), (15.6, 8.4), (12.8, 6.4), (3.6, 13.2), (22, 13.4), (8.2, 12.6), (17.6, 12.8), (12.8, 11.4), (13.2, 14.8)]
    for i, (x, y) in enumerate(at):
        a = r.uniform(-.6, .6); q = r.uniform(2.5, 3.2)
        t = np.linspace(np.pi * .98, 2.02 * np.pi, 13)
        k = 1 + .05 * np.cos(t * 12)
        px, py = np.concatenate([np.cos(t) * q * k, [.5, -.5]]), np.concatenate([np.sin(t) * q * .92 * k, [q * .45, q * .45]])
        m = s.poly(np.stack([x + px * np.cos(a) - py * np.sin(a), y + px * np.sin(a) + py * np.cos(a)], 1))
        s.ab *= 1 - ndi.gaussian_filter(m, .12 * K)[..., None]
        c = [[ROSE, OCHRE], [OCHRE, STRAW], [CORAL, ROSE], [VIOLET, ROSE]][(i * 3 + 1) % 4]
        s.wet(m, c, .62, 1.3, .1, run=2, lit=.75, bloom=0)
        for g in (-.75, -.25, .25, .75):
            s.brush([(x, y + q * .3), (x + np.sin(a + g) * q * .8, y - np.cos(a + g) * q * .74)], .22, SIENNA, .5, .1, (1, 1, .4), solid=False)
    return s


def wrack():
    s = Paint(26, 17, 730)
    r = s.r
    s.wet(s.oval(12.5, 13, 10.5, 2.4), [OLIVE, UMBER], .6, .5, .7, lit=.3)
    for i in range(20):
        x = 12.5 + r.uniform(-9, 9); y = 13.5 + r.uniform(-1.2, 1.2)
        d = np.sign(x - 12.5) * r.uniform(.5, 4) + r.normal(0, 1); u = r.uniform(3, 9) * (1 - abs(x - 12.5) / 16)
        s.brush([(x, y), (x + d * .3, y - u * .7), (x + d, y - u)], r.uniform(1., 1.9), [OLIVE, SIENNA, PINE, OLIVE][r.integers(4)], .85, .2, (.7, 1, .4))
        if i % 2:
            s.wet(s.oval(x + d * .8, y - u * .8, .85, .75), [OCHRE, OLIVE], .9, 1., 0, lit=.6, bloom=0)
    return s


def buoy():
    s = Paint(18, 24, 740)
    s.wet(s.oval(8.6, 15.5, 6.2, 6.6), [CORAL, (.84, .28, .24), ROSE], 1., .8, .2, run=3, lit=.75)
    b = s.poly([(2.5, 13), (8.6, 14.6), (14.7, 13), (14.6, 16.2), (8.6, 17.8), (2.6, 16.2)])
    s.ab *= 1 - ndi.gaussian_filter(b, .15 * K)[..., None]
    s.wet(b, [VIOLET], .35, .5, .1, lit=.9, bloom=0)
    s.brush(line((8.8, 9), (9.2, 3)), 1., UMBER, .8, .2, (1, 1, 1))
    s.pencil([(2.4, 15), (4, 11), (8, 8.8)], .4)
    return s


def cairn():
    s = Paint(20, 27, 750)
    for x, y, a, b, c in [(9.8, 22, 8, 3.6, SLATE), (10.4, 16.6, 6.2, 3.1, SIENNA), (9.4, 12, 4.6, 2.6, VIOLET), (10.2, 8.2, 3, 2, SLATE)]:
        m = s.oval(x, y, a, b, s.r.normal(0, .08))
        s.ab *= 1 - .9 * ndi.gaussian_filter(m, .15 * K)[..., None]
        s.wet(m, [c, SLATE, VIOLET], .8, .95, .35, run=3, lit=.85, bloom=.5)
        t = np.linspace(np.pi * 1.05, np.pi * 1.7, 6)
        s.pencil(np.stack([x + np.cos(t) * a * 1.03, y + np.sin(t) * b * 1.05], 1), .38)
    return s


def bench():
    s = Paint(42, 20, 760)
    for x in (7.5, 33.5):
        s.wet(s.poly([(x - 1.8, 9), (x + 2, 9), (x + 1.7, 18.4), (x - 1.6, 18.4)]), [UMBER, VIOLET], .95, .7, .2, run=3, lit=.4)
    s.wet(s.poly([(1.6, 8.6), (39.8, 8.3), (39.6, 11), (1.9, 11.4)]), [SIENNA, UMBER, VIOLET], .95, .7, .25, run=5, bloom=.3)
    s.wet(s.poly([(1.4, 5), (40, 4.6), (39.9, 8.6), (1.6, 8.9)]), [OCHRE, SIENNA, ROSE], .62, .8, .25, run=6, lit=.6, bloom=.8)
    for i in range(6):
        x = s.r.uniform(3, 32)
        s.brush([(x, 6 + s.r.uniform(-.4, 1.6)), (x + s.r.uniform(3, 7), 6.2 + s.r.uniform(-.4, 1.6))], .4, UMBER, .5, .4, solid=False)
    s.pencil([(1, 4.9), (20, 4.4), (40.4, 4.5)], .42)
    return s


# ---------------------------------------------------------------- tiles
def sheet(n=1024):
    """The painted floor's one tile. R: washes, dried one over another, each with its darker edge. G: a second set, for the
    other colour. B: the paper's tooth. A: blooms, and pigment flicked from the brush."""
    def washes(seed, sizes):
        d = np.zeros((n, n))
        for i, (size, cut, dens) in enumerate(sizes):
            f = noise((n, n), size, seed + i, True) + .10 * (noise((n, n), size * .16, seed + i + 40, True) - .5) + .035 * (noise((n, n), 7, seed + i + 60, True) - .5)
            k = (f - np.percentile(f, cut)) * (size / 26.)          # about how far inside, in texels / 10
            d += dens * (smooth(-.05, .10, k) * (.72 + .5 * noise((n, n), size * .5, seed + i + 80, True)) + .55 * smooth(-.05, .05, k) * np.exp(-np.clip(k, 0, 9) * 7))
        return d
    a = washes(11, [(190, 42, .42), (120, 58, .34), (80, 74, .30)])
    b = washes(31, [(210, 52, .50), (110, 70, .40)])
    tooth = noise((n, n), 3.2, 51, True) * .6 + noise((n, n), 1.4, 52, True) * .4
    f = noise((n, n), 90, 61, True) + .30 * (noise((n, n), 20, 62, True) - .5) + .1 * (noise((n, n), 7, 63, True) - .5)
    k = (f - np.percentile(f, 82)) * 9
    bloom = .36 - .22 * smooth(0, .9, k) + .20 * np.exp(-(k * 4.2) ** 2)
    r = np.random.default_rng(71)
    from PIL import Image, ImageDraw
    im = Image.new("L", (n * 2, n * 2), 0); dr = ImageDraw.Draw(im)
    for _ in range(70):
        cx, cy = r.uniform(0, 2 * n, 2)
        for _ in range(r.integers(2, 9)):
            x, y = (cx + r.normal(0, 60)), (cy + r.normal(0, 40)); q = r.choice([1.6, 2.2, 3., 4.6], p=[.4, .3, .2, .1])
            for ox in (-2 * n, 0, 2 * n):
                for oy in (-2 * n, 0, 2 * n):
                    dr.ellipse((x + ox - q, y + oy - q, x + ox + q, y + oy + q), fill=int(r.uniform(90, 220)))
    fleck = np.asarray(im.resize((n, n), Image.BOX)) / 255.
    out = np.dstack([a / 1.7, b / 1.5, tooth, np.maximum(bloom, .60 * (fleck > .05) + fleck * .4)])
    return Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8), "RGBA")


def soft(n=512):
    """Smooth noise, no edges in it: what the waterline and the drying rings wander by. R broad, G finer, B finest."""
    return __import__("PIL.Image", fromlist=["Image"]).fromarray((np.dstack([noise((n, n), k, 90 + i, True) for i, k in enumerate((90, 34, 13))]) * 255 + .5).astype(np.uint8), "RGB")
