"""THE HEDGE MAZE as an embroidered tapestry. Baked by tools/gen_maze_thread.py. (The cloth itself, and which hedge goes
where, are a shader: assets/thread_ground.gdshader.)"""
from stitch import Cloth, FLOSS, K, S, ellipse, ndi, noise, np, smooth, spline
from PIL import Image

F = FLOSS
mix = lambda a, b, t: tuple(np.array(F[a] if isinstance(a, str) else a) * (1 - t) + np.array(F[b] if isinstance(b, str) else b) * t)
rank = lambda q: np.argsort(np.argsort(q.ravel())).reshape(q.shape) / (q.size - 1.)


# ---- the cloth
def weave(n=512, pitch=4, rib=8):
    """One seamless tile of tapestry weave, 3 texels a game px. R: how the light falls on each pass of wool (over one warp, under
    the next); G: each pass's own dye; B: a slow noise the colours change along."""
    y, x = np.mgrid[0:n, 0:n] + .5
    row = (y // pitch).astype(int)
    v = (y % pitch) / pitch * 2 - 1
    bulge = .5 + .5 * np.cos((x / rib + (row % 2)) * np.pi)
    r = np.random.default_rng(3)
    wob = ndi.gaussian_filter1d(r.normal(0, 1, (n // pitch, n)), 7, axis=1, mode="wrap") * 1.5
    shade = np.sqrt(np.clip(1 - (v * .94) ** 2, 0, 1)) * (.62 + .38 * bulge) - v * .13 + wob[row, x.astype(int)] * .05
    dye = ndi.gaussian_filter1d(r.normal(0, 1, (n // pitch, n)), 34, axis=1, mode="wrap")
    slow = noise((n, n), 34, 5, True) * .75 + noise((n, n), 13, 6, True) * .25
    return Image.fromarray((np.dstack([np.clip(shade, 0, 1), rank(dye)[row, x.astype(int)], rank(slow)]) * 255 + .5).astype(np.uint8), "RGB")


def linen(n=256):
    """The bare canvas: a plain open weave. R light, G dye."""
    y, x = np.mgrid[0:n, 0:n] + .5
    p = 8
    a, b = (x // p).astype(int), (y // p).astype(int)
    u, v = (x % p) / p * 2 - 1, (y % p) / p * 2 - 1
    over = (a + b) % 2 == 0
    r = np.random.default_rng(8)
    c, e = r.normal(0, .06, n // p), r.normal(0, .06, n // p)
    w1 = np.sqrt(np.clip(1 - (v / .86) ** 2, 0, 1)) * (.70 + .30 * np.cos(u * 1.3)) + e[b] - v * .12
    w2 = np.sqrt(np.clip(1 - (u / .86) ** 2, 0, 1)) * (.62 + .30 * np.cos(v * 1.3)) + c[a] - u * .10
    s = np.where(over, np.maximum(w1, w2 * .55), np.maximum(w2, w1 * .55))
    return Image.fromarray((np.dstack([np.clip(s, 0, 1), rank(noise((n, n), 20, 9, True)), s * 0]) * 255 + .5).astype(np.uint8), "RGB")


HEDGE_L, HEDGE_W, HEDGE_PAD = 256, 36, 4


def hedge_top():
    """A length of hedge from above, lit from one side: rows of fishbone leaves lapping outward over padding."""
    c = Cloth(HEDGE_L, HEDGE_W, 11, "x")
    mid = HEDGE_W / 2
    c.satin([(-2, HEDGE_PAD + 1), (HEDGE_L + 2, HEDGE_PAD + 1), (HEDGE_L + 2, HEDGE_W - HEDGE_PAD - 1), (-2, HEDGE_W - HEDGE_PAD - 1)], np.pi / 2, "night", 1.5, 9)
    r = c.r
    for off, n, long, wide in ((10.4, 58, 7.0, 5.0), (7.2, 56, 7.2, 5.2), (3.9, 54, 7.2, 5.2), (.4, 50, 6.8, 5.0)):
        for side in ((-1, 1) if off > 1 else (-1, 1)):
            for i in range(n):
                x = (i + r.uniform(.2, .8)) * HEDGE_L / n
                y = mid + side * (off - 2.6 + r.normal(0, .55))
                turn = side * np.pi / 2 + r.normal(0, .42) + (.25 if i % 2 else -.25)
                hue = r.uniform()
                if side < 0:
                    cols = [("leaf", "moss"), ("moss", "lime"), ("leaf", "moss")][int(hue * 3)]
                else:
                    cols = [("pine", "leaf"), ("pine", "leaf"), ("leaf", "moss")][int(hue * 3)]
                if off < 1:
                    cols = [("leaf", "moss"), ("moss", "lime"), ("leaf", "sage")][int(hue * 3)]
                c.leaf(x, y, turn, long * r.uniform(.85, 1.1), wide * r.uniform(.85, 1.1), cols, .95)
    return c


def hedge_face():
    """Its front, in shade: leaves hanging down over dark padding, 18 px tall (it starts under the top's fringe)."""
    c = Cloth(HEDGE_L, 20, 12, "x")
    c.satin([(-2, 0), (HEDGE_L + 2, 0), (HEDGE_L + 2, 17.4), (-2, 17.4)], np.pi / 2, "night", 1.4, 8)
    r = c.r
    for y, n in ((11.2, 60), (6.8, 58), (2.0, 58)):
        for i in range(n):
            x = (i + r.uniform(.2, .8)) * HEDGE_L / n
            k = {11.2: .0, 6.8: .35, 2.0: .7}[y]
            a, b = mix("night", "pine", .55 + .4 * k), mix("pine", "leaf", .25 + .55 * k)
            c.leaf(x, y + r.normal(0, .5), np.pi / 2 + r.normal(0, .35), 6.8 * r.uniform(.85, 1.1), 4.8, (a, b), .95)
    return c


# ---- the little plants of a mille-fleurs ground: cells of one picture
PW, PH = 24, 26


def petals(c, x, y, r, n, cols, eye="gold", w=.8, turn=0., squash=.86):
    for i in range(n):
        a = turn + i * 2 * np.pi / n
        d = np.array([np.cos(a), np.sin(a) * squash])
        o = np.array([-d[1], d[0]])
        col = cols[i % len(cols)]
        k = max(3, int(r * 1.5 / w * 5. / n))
        for j in range(k):
            t = (j + .5) / k * 2 - 1
            tip = np.array([x, y]) + d * r * (1 - .30 * t * t) + o * t * r * 2.5 / n
            c.stitch(tip, np.array([x, y]) + d * r * .25 + o * t * .3, w, col)
    c.knot(x, y, r * .34, eye)


def sprig(kind):
    c = Cloth(PW, PH, 100 + kind)
    r = c.r
    fx, fy = PW / 2, PH - 3.
    stem = lambda pts, w=.8, col="leaf": c.rope(pts, w, col)
    if kind == 0:                                                       # daisies
        for x, y, s in ((7, 11, 4.2), (16.5, 7.5, 4.8), (18, 16.5, 3.4)):
            stem([(fx, fy), ((fx + x) / 2, (fy + y) / 2 + 2), (x, y)])
        for a, l in ((-2.6, 7), (-.5, 7), (-2.0, 6)):
            c.leaf(fx, fy - 1, a, l, 3.2, ("leaf", "moss"))
        for x, y, s in ((7, 11, 4.2), (16.5, 7.5, 4.8), (18, 16.5, 3.4)):
            petals(c, x, y, s, 9, ("cream", "cream", "blush"), turn=r.uniform(0, 1))
    elif kind == 1:                                                     # a pink (carnation)
        stem([(fx, fy), (fx - 1, 15), (fx + .5, 9)])
        stem([(fx, fy - 4), (fx + 5, 14), (fx + 6.5, 12)])
        for a, l in ((-2.7, 8), (-.4, 8), (-2.2, 7), (-.9, 6)):
            c.leaf(fx, fy - 1.5, a, l, 2.2, ("teal", "sage"))
        for x, y, s in ((fx + .5, 7.5, 5.4), (fx + 7, 11.5, 3.4)):
            for a in np.linspace(-2.9, -.25, int(s * 3.4)):
                k = s * (1 + .12 * (int(a * 7) % 2))
                c.stitch((x + np.cos(a) * k, y + np.sin(a) * k + 1), (x, y + 2.4), .85, "rose" if r.uniform() < .65 else "blush")
            c.satin([(x - 1.5, y + 1.6), (x + 1.5, y + 1.6), (x + .8, y + 4.4), (x - .8, y + 4.4)], np.pi / 2, "leaf", .8)
    elif kind == 2:                                                     # bluebells
        stem([(fx - 1, fy), (fx - 2, 14), (fx + 3, 5), (fx + 6, 6)])
        for a, l in ((-2.3, 11), (-.85, 10), (-1.9, 8)):
            c.leaf(fx - 1, fy, a, l, 2.0, ("pine", "leaf"))
        for x, y in ((fx + 6.5, 7.5), (fx + 2.5, 8), (fx - 3.5, 11.5), (fx + 2.5, 13), (fx - 4, 16)):
            for t in (-1, -.4, .3, .9):
                c.stitch((x + t * .8, y - 1.8), (x + t * 1.9, y + 2.4), .95, "lilac" if t < .5 else "sky")
    elif kind == 3:                                                     # heartsease
        for x, y in ((8, 13), (16, 10)):
            stem([(fx, fy), ((fx + x) / 2, (fy + y) / 2 + 2), (x, y)])
        for a, l in ((-2.8, 7), (-.3, 7), (-1.9, 6), (-1.1, 6)):
            c.leaf(fx, fy - 1, a, l, 3.6, ("pine", "moss"))
        for x, y in ((8, 11.5), (16, 8.5)):
            for a, col in ((-2.2, "plum"), (-.95, "plum"), (2.75, "lilac"), (.4, "lilac"), (1.57, "straw")):
                p = np.array([np.cos(a), np.sin(a)])
                o = np.array([-p[1], p[0]])
                for t in (-1, -.35, .35, 1):
                    c.stitch(np.array([x, y]) + p * 3.7 * (1 - .18 * t * t) + o * t * 1.7, np.array([x, y]) + p * .5, .95, col)
            c.knot(x, y, .9, "gold")
    elif kind == 4:                                                     # wild strawberry
        for x, y in ((6.5, 16), (18, 13), (13, 9.5)):
            stem([(fx, fy), ((fx + x) / 2, min(fy, y) - 1.5), (x, y)], .75)
        for a, l in ((-2.75, 8), (-.5, 8), (-1.9, 8), (-1.2, 7)):
            c.leaf(fx, fy - 1, a, l, 4.0, ("leaf", "lime"))
        for x, y in ((6.5, 17), (18.5, 14.5)):
            c.satin(ellipse(x, y, 2.4, 3.0), np.pi / 2, "madder", .85)
            for p in ((-.8, -.6), (.8, .2), (-.2, 1.4)):
                c.knot(x + p[0], y + p[1], .32, "straw")
            c.stitch((x - 1.7, y - 2.4), (x + 1.7, y - 2.4), .9, "moss")
        petals(c, 13, 8, 3.4, 5, ("cream",), turn=.3)
    elif kind == 5:                                                     # a tuft of grass
        for i, a in enumerate(np.linspace(-2.5, -.65, 7)):
            l = r.uniform(8, 14)
            e = (fx + np.cos(a) * l, fy + np.sin(a) * l)
            stem([(fx + (i - 3) * .7, fy), ((fx + e[0]) / 2 - .5, (fy + e[1]) / 2 - 2), e], .85, ("leaf", "moss", "teal", "sage")[i % 4])
    elif kind == 6:                                                     # fern
        for s, l in ((-1, 14), (1, 16), (0, 18)):
            e = (fx + s * 8, fy - l)
            p = spline([(fx, fy), (fx + s * 2.5, fy - l * .55), e], 16)
            for i in range(2, 16):
                k = (1 - i / 17) * 4.6
                for t in (-1, 1):
                    c.stitch(p[i], p[i] + (t * k * .9 - s * .4, -k * .35), .8, "moss" if t < 0 else "leaf")
            c.rope(p, .7, "sage", False)
    elif kind == 7:                                                     # marigold, one round head
        stem([(fx, fy), (fx + 1, 14), (fx, 9)], .95)
        for a, l in ((-2.5, 8), (-.6, 8)):
            c.leaf(fx, fy - 2, a, l, 3.4, ("pine", "leaf"))
        for q, n, col in ((5.4, 17, "gold"), (3.6, 12, "straw")):
            for i in range(n):
                a = i * 2 * np.pi / n
                c.stitch((fx + np.cos(a) * q, 8.5 + np.sin(a) * q * .85), (fx + np.cos(a) * q * .35, 8.5 + np.sin(a) * q * .3), 1.05, col)
        c.knot(fx, 8.5, 1.3, "madder")
    elif kind in (8, 9, 10, 11):                                        # small things: a leaf or two, a knot or three
        col = ("cream", "rose", "gold", "lilac")[kind - 8]
        for a, l in ((-2.5, 5), (-.6, 5.4), (-1.6, 4.4))[:2 + kind % 2]:
            c.leaf(fx, fy - 1, a, l, 2.6, ("pine", "leaf"))
        for i in range(3):
            x, y = fx + (i - 1) * 3.1 + r.normal(0, .4), fy - 7 - (i % 2) * 2.4
            c.rope([(fx, fy - 1), (x, y)], .6, "leaf")
            c.knot(x, y, 1.25, col)
    c.under(.6, .5)
    return c


def plants():
    ims = [sprig(k).image() for k in range(12)]
    w, h = ims[0].size
    out = Image.new("RGBA", (w * 4, h * 3))
    for i, im in enumerate(ims):
        out.paste(im, (i % 4 * w, i // 4 * h))
    return out


# ---- things that stand
def ring(*pts):
    """A closed smooth outline through `pts`; a point with a third value is a corner."""
    out, run = [], []
    start = next((i for i, q in enumerate(pts) if len(q) > 2), 0)
    pts = pts[start:] + pts[:start] + (pts[start],)
    if len(pts[0]) == 2:                                                        # no corners: round and round
        p = list(pts[:-1])
        q = spline([x[:2] for x in p[-2:] + p + p[:3]], 20 * len(p))
        m = 20 * len(p) // (len(p) + 4)
        return q[m * 2:m * (len(p) + 2)]
    for q in pts:
        run.append(q[:2])
        if len(q) > 2 and len(run) > 1:
            out.append(spline(run, 14 * len(run)))
            run = [q[:2]]
    return np.concatenate(out)


# The five animals, sat on their box looking right: each a few clipped lumps, the furthest first. (y 44 is the top of the box.)
ANIMALS = {
    "cat": [("tail", ring((17, 43), (9, 42), (5.5, 35), (7, 27), (11, 25), (12.5, 28), (10.5, 31), (11, 36), (15, 38.5), (19, 39))),
            ("body", ring((14, 45), (12.5, 37), (15.5, 28), (21, 22), (27, 21), (31, 26), (31.5, 35), (33.5, 45))),
            ("leg", ring((26, 30), (31, 29), (32, 38), (36.5, 43), (35.5, 45.5), (26, 45.5))),
            ("head", ring((21, 16), (20.5, 6, 1), (26, 10), (31, 10), (35.5, 5.5, 1), (36.5, 14), (36.5, 19), (33, 23.5), (26, 24), (21.5, 21)))],
    "fox": [("tail", ring((20, 45), (9, 45), (3, 38), (3.5, 28), (8, 20, 1), (12.5, 27), (14, 33), (18, 37))),
            ("body", ring((15, 45), (14.5, 36), (18, 27), (23, 21), (28.5, 21), (32, 27), (32, 36), (33, 45))),
            ("leg", ring((26.5, 29), (31.5, 28), (32.5, 38), (36.5, 43), (35.5, 45.5), (27, 45.5))),
            ("head", ring((21, 17), (18.5, 4, 1), (26, 9.5), (29.5, 9.5), (33.5, 3, 1), (35, 12), (38.5, 16), (45, 18.5, 1), (43, 21), (35, 23), (27, 24), (22, 22)))],
    "rabbit": [("tail", ellipse(10.5, 37.5, 4.6, 4.6)),
               ("body", ring((12, 45), (10.5, 36), (15, 27.5), (23, 25), (30, 27), (34, 34), (34.5, 45))),
               ("haunch", ellipse(18.5, 38, 7.4, 7.2)),
               ("far ear", ring((29.5, 17), (30.5, 9), (34.5, 2.5), (37.5, 4), (36.5, 11), (34, 18))),
               ("ear", ring((25, 17), (22, 9), (22, 2), (25.5, 1.5), (29, 8), (30.5, 16))),
               ("head", ring((24, 21), (26.5, 15.5), (33, 14), (39, 17.5), (41, 22), (37.5, 26.5), (30, 28), (25, 26))),
               ("leg", ring((29, 34), (34, 33), (35.5, 40), (38.5, 43), (37.5, 45.5), (29, 45.5)))],
    "bird": [("tail", ring((17, 34), (6, 41), (1.5, 45.5, 1), (4, 47, 1), (12, 45), (22, 41))),
             ("body", ring((13, 36), (16, 26), (24, 20), (32, 20), (36.5, 27), (35, 36), (29, 43.5), (21, 44))),
             ("feet", ring((23, 41), (31, 41), (31.5, 46), (22.5, 46))),
             ("head", ring((23.5, 18), (24.5, 10), (30, 6), (36, 8), (38.5, 12.5), (46, 15.5, 1), (38.5, 18.5), (34, 24), (27, 24))),
             ("wing", ring((28.5, 26), (29, 33), (22, 38.5), (8, 41, 1), (13, 34), (20, 26.5)))],
    "wolf": [("far legs", ring((12, 33), (18, 33), (17.5, 40), (18.5, 45.5), (13, 45.5), (13, 40))),           # stood square, head up
             ("far leg", ring((25, 33), (31, 33), (31, 45.5), (26.5, 45.5))),
             ("tail", ring((13, 24), (7, 25), (2.5, 32), (1.5, 41, 1), (7, 38), (10, 33), (14, 31))),
             ("body", ring((8.5, 29), (11, 23), (18, 21.5), (27, 20), (33, 24), (33.5, 32), (28, 36.5), (18, 35), (11, 36.5))),
             ("near legs", ring((8, 30), (14.5, 29), (14, 38), (12.5, 41), (14, 46), (8, 46), (8.5, 40))),
             ("leg", ring((28, 30), (34, 28), (35, 38), (36.5, 46), (30.5, 46), (30, 38))),
             ("ruff", ring((21, 20), (24, 12), (31, 11), (36.5, 17), (36, 26), (31.5, 32), (25, 28))),
             ("head", ring((25, 14), (23.5, 1, 1), (29, 6), (32, 6.2), (35.5, 0, 1), (37, 8), (40, 11.5), (46, 13.5), (46.5, 17), (40, 19.5), (33, 20.5), (27, 19.5)))],
}
EYES = {"cat": (31.5, 15.5), "fox": (32.5, 14.5), "rabbit": (34, 19.5), "bird": (33, 12.5), "wolf": (35, 11.5)}
SHAPES = ("block", "cat", "fox", "rabbit", "bird", "wolf")


def lump(c, m, stage, seed, lift=0., round_=9.):
    """One clipped lump of hedge: padded, worked in small leaves that follow its roundness, clear of whatever is behind it."""
    r = np.random.default_rng(seed)
    if stage:                                                                   # it has grown since
        n = noise(m.shape, .8 * K, seed + 7)
        g = ndi.gaussian_filter(m.astype(float), (.6, 1.0)[stage - 1] * K)
        m = (g > (.5, .34)[stage - 1] + (n - .5) * (.45, .7)[stage - 1]) & (g > .12)
    hood = ndi.gaussian_filter(m.astype(float), 1.1 * K)
    c.rgb *= 1 - (.72 * smooth(.05, .6, hood))[..., None]                       # its shadow on the lump behind
    c.satin(m, np.pi / 2, "night", 1.3, 7)
    depth = ndi.distance_transform_edt(m) / K
    dome = ndi.gaussian_filter(np.sqrt(np.clip(depth / round_, 0, 1)), (.9 if round_ < 10 else 3.) * K)
    gy, gx = np.gradient(dome)
    gx, gy = gx * K * round_, gy * K * round_
    grain = (2.5, 3.5, 4.6)[stage]
    ys = np.nonzero(m.any(1))[0]
    xs = np.nonzero(m.any(0))[0]
    pts, y = [], ys[0] / K
    while y < ys[-1] / K:
        x = xs[0] / K + r.uniform(0, grain * .7)
        while x < xs[-1] / K:
            p = (x + r.normal(0, .25), y + r.normal(0, .25))
            ix, iy = int(np.clip(p[0] * K, 0, m.shape[1] - 1)), int(np.clip(p[1] * K, 0, m.shape[0] - 1))
            if m[iy, ix] and depth[iy, ix] > .5:
                pts.append((p, depth[iy, ix]))
            x += grain * .66
        y += grain * .56
    pts.sort(key=lambda q: q[1] + r.uniform(0, 1.2))
    for (x, y), d in pts:
        ix, iy = int(np.clip(x * K, 0, m.shape[1] - 1)), int(np.clip(y * K, 0, m.shape[0] - 1))
        nx, ny = -gx[iy, ix], -gy[iy, ix]
        l = np.hypot(nx, ny)
        t = min(1., l * 1.2)
        turn = np.arctan2(ny / (l + 1e-6) * t + .35, nx / (l + 1e-6) * t) + r.normal(0, (.22, .45, .8)[stage])
        lit = np.clip(.56 + (nx * -.55 + ny * -.83) * .62 + lift + r.normal(0, (.05, .08, .11)[stage]), 0, 1)
        cols = [("pine", "pine"), ("pine", "leaf"), ("leaf", "moss"), ("moss", "lime"), ("lime", "lime")][int(np.clip(lit * 5, 0, 4))]
        size = grain * r.uniform(.95, 1.3)
        c.leaf(x - np.cos(turn) * size * .5, y - np.sin(turn) * size * .5, turn, size, size * .78, cols, (.62, .72, .8)[stage])
    return m


def topiary_cell(shape, stage):
    c = Cloth(48, 60, 300 + stage * 6 + SHAPES.index(shape))
    r = c.r
    k = 0
    def add(poly, lift=0., round_=9.):
        nonlocal k
        k += 1
        return lump(c, c.mask(np.array(poly) + (0, 2.)), stage, 500 + stage * 100 + SHAPES.index(shape) * 10 + k, lift, round_)
    if shape == "block":                                                        # nobody's yet: one great shaggy bush
        add(ring((9, 53), (6.5, 40), (6, 26), (10, 15), (19, 9.5), (30, 9.5), (39, 15), (42, 27), (41.5, 40), (39, 53)), 0., 19.)
        for i in range(16):
            a = r.uniform(-2.7, -.45)
            x, y = 24 + np.cos(a) * 17, 29 + np.sin(a) * 18
            c.leaf(x, y, a + r.normal(0, .3), r.uniform(4, 6), 3., ("leaf", "lime"), .8)
    else:
        add(ring((10, 54, 1), (9.5, 47, 1), (38.5, 47, 1), (38, 54, 1)), -.16)     # the box it sits on: its front, then its top
        add(ring((9, 48), (12, 43.6), (24, 42.6), (36, 43.6), (39, 48), (24, 49.6)), .12)
        for name, poly in ANIMALS[shape]:
            add(poly, .06 if name in ("head", "wing", "leg", "haunch", "ear") else (-.12 if name in ("tail", "far ear") else (-.26 if name[:3] == "far" else 0.)))
        if stage < 2:
            x, y = EYES[shape]
            c.knot(x, y + 2, 1.35, "night")
            c.stitch((x - .6, y + 1.5), (x + .1, y + 1.5), .6, "cream", .4, 0)
        else:
            for i in range(9):                                                   # stray shoots
                p = ANIMALS[shape][r.integers(1, len(ANIMALS[shape]))][1]
                q = p[np.argsort(p[:, 1])[r.integers(0, max(2, len(p) // 4))]]
                a = -np.pi / 2 + r.normal(0, .5)
                c.leaf(q[0], q[1] + 2, a, r.uniform(3.5, 5.5), 2.4, ("leaf", "lime"), .75)
    c.under(1.1, .8)
    return c.image()


def topiary_part(n):
    return topiary_cell(SHAPES[n % 6], n // 6)


def topiary(each=map):
    """The dead ends' hedges: 6 shapes x 3 stages of growing out. (`each`: a pool's map, for the baker.)"""
    out = Image.new("RGBA", (6 * 48 * S, 3 * 60 * S))
    for n, im in enumerate(each(topiary_part, range(18))):
        out.paste(im, (n % 6 * 48 * S, n // 6 * 60 * S))
    return out


def sprigs(W=14, H=14):
    """What grows out of the hedge tops through the week, foot at the bottom middle: a shoot, a tall one, honeysuckle in bud and in
    flower, a pink dog-rose and a white one."""
    out = Image.new("RGBA", (6 * W * S, H * S))
    for k in range(6):
        c = Cloth(W, H, 700 + k)
        x, y = W / 2, H - 1.
        if k < 2:
            h = (5.5, 9.)[k]
            c.rope([(x, y), (x - .6, y - h * .6), (x + .5, y - h)], .8, "moss")
            for i, t in enumerate((.35, .6, .82, 1.)[:3 + k]):
                c.leaf(x - .3, y - h * t, -np.pi / 2 + (.95 if i % 2 else -.95) * (1.15 - t * .7), 3.8, 2.2, ("moss", "lime"), .7)
        else:
            for a, l in ((-2.75, 5.4), (-.4, 5.4), (-2.0, 4.6), (-1.1, 4.6)):
                c.leaf(x, y - 1.2, a, l, 3., ("leaf", "moss"), .75)
        if k in (2, 3):
            n, r_ = ((5, 4.2), (9, 5.2))[k - 2]
            for i, a in enumerate(np.linspace(-2.9, -.24, n)):
                p = np.array([x + np.cos(a) * r_, 8. + np.sin(a) * r_ * .95])
                c.stitch((x + np.cos(a), 8.6 + np.sin(a) * .6), p, 1.05, ("straw", "cream")[(i + k) % 2])
                c.stitch(p, p + (np.cos(a) * .5 + .5, .8), .8, ("rose", "cream")[k - 2])
            c.knot(x, 8.2, 1.1, "gold")
        elif k > 3:
            petals(c, x, 6.2, 5.2, 5, (("rose", "rose") if k == 4 else ("cream", "cream")), w=.85, turn=-1.57, squash=.95)
            for i in range(6):
                a = i * 1.047
                c.knot(x + np.cos(a) * 1.7, 6.2 + np.sin(a) * 1.6, .42, "straw")
        c.under(.45, .5)
        out.paste(c.image(), (k * W * S, 0))
    return out


def butterfly(W=12, H=12):
    """Wings open, half and shut: three frames, uncoloured (the game dyes them) but for the body."""
    out = Image.new("RGBA", (3 * W * S, H * S))
    for k, f in enumerate((1., .62, .2)):
        c = Cloth(W, H, 720 + k)
        for sd in (-1, 1):
            for a, l, n in ((-.75, 5.2, 6), (.55, 3.9, 5)):
                for i in range(n):
                    t = a + (i / (n - 1) - .5) * .95
                    e = (6 + sd * np.cos(t) * l * f, 6 + np.sin(t) * l * (1.1 - .1 * f))
                    c.stitch((6 + sd * .5, 6 + (.6 if a > 0 else -.2)), e, .95, (.93,) * 3 if i % 3 else (.72,) * 3)
        c.rope([(6, 3.6), (6, 8.8)], 1.15, "ink", False)
        c.stitch((5.9, 3.8), (4.8, 2.), .4, "ink", 0, 0)
        c.stitch((6.1, 3.8), (7.2, 2.), .4, "ink", 0, 0)
        out.paste(c.image(), (k * W * S, 0))
    return out


def prop_mz_mount_base(W=80, H=58):
    """The Mount, seen from above at the game's slant: a padded mound worked in rings of grass, a sandy path wound up it to a round
    of paving. (Its middle is 28 px over its foot: tools/generate_maze.py stands you there.)"""
    c = Cloth(W, H, 420)
    r = c.r
    cx, cy, rx, ry = 40., 30., 35.5, 23.
    at = lambda a, q: np.array([cx + np.cos(a) * rx * q, cy + np.sin(a) * ry * q])
    c.satin(ellipse(cx, cy, rx - .5, ry - .5, 0, 80), np.pi / 2, "night", 1.4, 8)
    for q in np.linspace(.97, .22, 13):                                          # from the foot up, each ring lapping the last
        n = int(150 * q + 14)
        for i in range(n):
            a = (i + r.uniform(0, 1)) / n * 2 * np.pi
            p = at(a, q + r.normal(0, .012))
            lit = np.clip(.52 + (-.55 * np.cos(a) - .83 * np.sin(a)) * .46 * min(1, q * 1.4) + (1 - q) * .16 + r.normal(0, .05), 0, 1)
            cols = [("pine", "pine"), ("pine", "leaf"), ("leaf", "moss"), ("moss", "lime"), ("moss", "lime")][int(np.clip(lit * 5, 0, 4))]
            c.leaf(*p, np.arctan2(np.sin(a) * ry + 6, np.cos(a) * rx) + r.normal(0, .25), r.uniform(4.2, 5.6), 2.6, cols, .8)
    way = np.array([at(np.pi * .62 + t * 1.75 * 2 * np.pi, .93 * (1 - t) + .20 * t) for t in np.linspace(0, 1, 420)])
    seg = np.r_[0, np.cumsum(np.hypot(*np.diff(way, axis=0).T))]
    line = lambda s: np.array([np.interp(s, seg, way[:, j]) for j in (0, 1)])
    for wide, col, off in ((5.2, "night", .5), (3.9, None, 0.)):                 # worked across, over a dark edge
        for s in np.arange(0, seg[-1], .78):
            p, d = line(s), line(min(seg[-1], s + .5)) - line(max(0, s - .5))
            o = np.array([-d[1], d[0]]) / (np.hypot(*d) + 1e-6)
            w = wide * (.80 + .2 * abs(o[0])) * .5
            c.stitch(p + o * w + (off, off), p - o * w + (off, off), .95, col or mix("straw", "oak", r.uniform(.18, .5)), .5, .25)
    c.satin(ellipse(cx, cy, 11.4, 7.6, 0, 50), 0, "brown", 1., 5)
    c.satin(ellipse(cx, cy, 10.4, 6.7, 0, 50), .15, mix("stone", "straw", .4), .95, 4)
    c.rope(np.r_[ellipse(cx, cy, 10.8, 7.1, 0, 60), [[cx + 10.8, cy]]], 1.4, mix("stone", "brown", .25), False)
    for a, q, col in ((3.5, .62, "cream"), (4.3, .70, "rose"), (5.5, .66, "cream"), (.35, .74, "gold"), (1.25, .60, "cream"), (2.5, .80, "rose"), (5.0, .42, "gold"),
                      (1.9, .78, "lilac"), (.9, .84, "cream")):                      # flowers in its grass
        p = at(a, q)
        if np.hypot(*(way - p).T).min() > 3.4:
            petals(c, p[0], p[1], 2.3, 6, (col,), "gold" if col != "gold" else "madder", .7)
    c.under(.9, .5)
    return c


def prop_hedge_seed_base():
    """The secret: a curled seed of old gold thread on a cushion of moss."""
    c = Cloth(28, 28, 430)
    lump(c, c.mask(ring((4, 24), (5, 18), (10, 15), (18, 15), (23, 18), (24, 24), (14, 26))), 0, 431, .06)
    c.satin(ellipse(14, 12.6, 6.0, 5.8), .7, "oak", .9, 5, sheen=1.3)
    a = np.linspace(0, 1, 60)
    c.rope([(14.2 + np.cos(-.4 + t * 9.2) * 5.2 * (1 - t * .86), 12.6 + np.sin(-.4 + t * 9.2) * 5. * (1 - t * .86)) for t in a], 1.25,
           lambda t: mix("straw", "gold", t), False)
    c.rope([(18.4, 9.4), (20.2, 6.4), (19.6, 3.6)], .9, "moss")
    c.leaf(19.8, 5.2, -.5, 5., 3., ("moss", "lime"), .75)
    c.leaf(19.6, 4.4, -2.4, 4.4, 2.7, ("moss", "lime"), .75)
    for x, y in ((6.5, 21), (21, 21.5), (10, 24)):
        c.knot(x, y, .85, "cream")
    c.under()
    return c


def prop_mz_reel_base():
    c = Cloth(24, 40, 401)
    cx = 12
    c.satin([(cx - 1.5, 8), (cx + 1.5, 8), (cx + 1.7, 36), (cx - 1.7, 36)], np.pi / 2, "oak", .85, 6)
    c.leaf(cx - 1, 36.5, -2.6, 6, 3, ("pine", "leaf"))
    c.leaf(cx + 1, 36.5, -.5, 6, 3, ("leaf", "moss"))
    c.satin(ellipse(cx, 15, 9, 9.6), .35, "brown", .9, 7)
    for q, w in ((7.4, 1.15), (6.2, 1.15), (5.0, 1.15), (3.8, 1.1), (2.7, 1.0)):        # the twine, wound
        c.rope(np.r_[ellipse(cx, 15, q, q * 1.05, 0, 40), [[cx + q, 15]]], w, lambda t, q=q: "madder" if (t * 9 + q) % 1 < .82 else "rose", False)
    c.satin(ellipse(cx, 15, 1.9, 2.0), 1.2, "oak", .8)
    c.rope(np.r_[ellipse(cx, 15, 8.7, 9.3, 0, 44), [[cx + 8.7, 15]]], .9, "oak", False)
    c.rope([(cx + 7, 18), (cx + 8.5, 25), (cx + 5, 31), (cx + 8, 37)], .95, "madder")
    c.under()
    return c


def prop_mz_board_base():
    c = Cloth(30, 40, 402)
    for x in (6, 24):
        c.satin([(x - 1.3, 14), (x + 1.3, 14), (x + 1.5, 36), (x - 1.5, 36)], np.pi / 2, "oak", .8, 6)
    c.satin([(3, 6), (27, 6), (27, 24), (3, 24)], .12, "teal", .9, 6, sheen=.5)
    r = c.r
    for i, y in enumerate((9.6, 12.8, 16., 19.2)):
        x = 6.
        while x < (24 if i % 3 else 21):
            l = r.uniform(1.6, 3.2)
            c.stitch((x, y + r.normal(0, .15)), (x + l, y + r.normal(0, .25)), .62, "cream", .3, .2)
            x += l + .8
    for a, b in (((2, 5), (28, 5)), ((2, 25), (28, 25)), ((2, 4), (2, 26)), ((28, 4), (28, 26))):
        c.rope([a, b], 2.0, lambda t: mix("oak", "straw", .25))
    for x in (2, 28):
        for y in (5, 25):
            c.knot(x, y, 1.2, "gold")
    c.under()
    return c


def prop_mz_bench_base():
    c = Cloth(32, 22, 403)
    for x in (6, 26):
        c.satin([(x - 2, 10), (x + 2, 10), (x + 2.6, 19), (x - 2.6, 19)], np.pi / 2, mix("stone", "brown", .35), .85, 5)
    c.satin([(2, 4), (30, 4), (30, 10), (2, 10)], .0, "stone", .9, 7)
    c.rope([(1.6, 10.2), (30.4, 10.2)], 1.5, mix("stone", "brown", .3))
    c.under()
    return c


def rope():
    """A length of garden twine, uncoloured: it repeats along x every 8 px."""
    c = Cloth(8, 3, 9, "x")
    for i in range(8):
        c.stitch((i - .25, 2.25), (i + 1.25, .75), 1.0, (.86, .86, .86), .8, .5, 0)
    return c


def portal(PW=60, PH=80, ANCHOR=71, N=8):
    """A wreath: a thick padded ring of cord, ivy and small flowers worked round it; the light in it is chain stitch, winding in."""
    cx, cy = PW / 2, ANCHOR - 26.
    f = Cloth(PW, PH, 950)
    r = f.r
    at = lambda a, k: np.array([cx + np.cos(a) * (12.8 + 6.6 * k), cy + np.sin(a) * (20. + 7.2 * k)])
    for x, sd in ((cx - 13.5, -1), (cx + 13.5, 1)):                 # its feet: two mossy cushions
        f.satin(ellipse(x, ANCHOR - 2.6, 9, 5.4), np.pi / 2, mix("stone", "brown", .35), 1.0, 6)
        f.satin(ellipse(x - .8, ANCHOR - 4.6, 7.6, 3.4), np.pi / 2 + .2, "stone", .9, 5)
    n = 150
    for i in range(n):                                              # the ring: cord wound round a padded hoop
        a = np.pi * .5 + i / n * 2 * np.pi
        o = r.normal(0, .02)
        band = "stone" if (i // 6) % 5 else "gold"
        turned = .30 * (np.cos(a - .9) > .2)
        f.stitch(at(a, -.05 + o), at(a + .10, 1.02 + o), 1.15, mix(band, "brown", turned), 1.1)
    f.rope([at(a, -.1) for a in np.linspace(0, 2 * np.pi, 90)], 1.1, "brown", False)
    f.rope([at(a, 1.06) for a in np.linspace(0, 2 * np.pi, 90)], 1.2, mix("stone", "brown", .5), False)
    vine = [at(a, .5 + .42 * np.sin(a * 7)) for a in np.linspace(np.pi * .75, np.pi * 2.62, 130)]
    f.rope(vine, .9, "leaf", False)
    for i in range(3, 128, 5):
        d = vine[min(i + 1, 129)] - vine[i]
        t = np.arctan2(d[1], d[0]) + (1.05 if i % 2 else -1.05) + r.normal(0, .2)
        f.leaf(*vine[i], t, r.uniform(4.6, 6.4), 3.8, (("pine", "leaf"), ("leaf", "moss"), ("leaf", "lime"))[i % 3], .8)
    for a, col in ((3.9, "rose"), (4.75, "cream"), (5.6, "rose"), (2.9, "cream"), (.35, "rose")):
        p = at(a, .5)
        petals(f, p[0], p[1], 3.1, 6, (col,), w=.85, turn=a)
    f.under(.7, .45)
    big = Image.new("RGBA", (PW * S * N, PH * S))
    y, x = np.mgrid[0:PH * K, 0:PW * K] / float(K)
    q = np.hypot((x - cx) / 13.6, (y - cy) / 20.8)
    inside = 1 - smooth(.97, 1.03, q)
    for k in range(N):
        c = Cloth(PW, PH, 960)
        c.satin(ellipse(cx, cy, 14, 21.2), .5, (.36, .36, .36), 1.0, 5, sheen=.6)
        for arm in range(3):
            turns = []
            for t in np.linspace(0, 1, 60):
                a = arm * 2 * np.pi / 3 + t * 5.2 - k / N * 2 * np.pi / 3
                turns.append((cx + np.cos(a) * 13.4 * (1 - t) ** .85, cy + np.sin(a) * 20.4 * (1 - t) ** .85))
            c.rope(turns, 1.5, lambda t: (.62 + .38 * t,) * 3, False)
            c.rope([(u + .4, v + 1.9) for u, v in turns[:48]], .9, lambda t: (.50 + .3 * t,) * 3, False)
        c.knot(cx, cy, 2.4, (1., 1., 1.))
        c.a = np.maximum(c.a, inside) * inside
        big.paste(c.image(), (k * PW * S, 0))
    g = Cloth(PW, PH, 970)
    for i in range(26):
        a = i / 26 * 2 * np.pi
        g.knot(*at(a, -.28), .75, (1., 1., 1.))
    return f, big, g
