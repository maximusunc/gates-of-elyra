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
def edge_of(m, step=1.7):
    """Short lengths along a mask's outline, in order round it, on the inside (game px)."""
    p = ndi.binary_erosion(m, iterations=int(.45 * K))
    ys, xs = np.nonzero(p & ~ndi.binary_erosion(p))
    todo = {(int(x), int(y)) for x, y in zip(xs, ys)}
    out = []
    while todo:
        here = min(todo, key=lambda q: (q[1], q[0]))
        line = [here]
        todo.discard(here)
        while True:
            near = [(here[0] + i, here[1] + j) for i in (-1, 0, 1) for j in (-1, 0, 1) if (here[0] + i, here[1] + j) in todo]
            if not near:
                break
            here = near[0]
            todo.discard(here)
            line.append(here)
        q = np.array(line, float) / K
        n = int(step * K)
        for i in range(0, len(q) - n, n):
            out.append((q[i], q[min(len(q) - 1, i + int(n * 1.35))]))
    return out


def topiary():
    """The dead ends' hedges: 6 shapes x 3 stages, on the outlines the maze has always had (tools/pixelart/maze.py), worked in small
    leaves; the longer since it was clipped, the bigger and wilder they are."""
    import os
    old = np.asarray(Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "sprites", "mz_topiary.png")).convert("RGBA")) / 255.
    out = Image.new("RGBA", (6 * 48 * S, 3 * 60 * S))
    for st in range(3):
        for sh in range(6):
            cell = old[st * 60:st * 60 + 60, sh * 48:sh * 48 + 48]
            c = Cloth(48, 60, 300 + st * 6 + sh)
            r = c.r
            big = ndi.zoom(ndi.gaussian_filter(cell[..., 3], .55), K, order=1)
            m = big > .5
            c.satin(m, np.pi / 2, "night", 1.3, 7)
            depth = ndi.distance_transform_edt(m) / K
            grain = (2.7, 3.7, 4.8)[st]
            pts = []
            y = 2.
            while y < 58:
                x = r.uniform(0, grain * .7)
                while x < 48:
                    p = (x + r.normal(0, .4), y + r.normal(0, .4))
                    ix, iy = int(np.clip(p[0], 0, 47.9) * K), int(np.clip(p[1], 0, 59.9) * K)
                    if m[iy, ix]:
                        pts.append((p, depth[iy, ix]))
                    x += grain * .72
                y += grain * .62
            pts.sort(key=lambda q: q[1] + r.uniform(0, 1.5))                    # the edge first, the middle over it
            gy, gx = np.gradient(ndi.gaussian_filter(np.minimum(depth, 6), 1.2 * K))
            for (x, y), d in pts:
                ix, iy = int(np.clip(x, 0, 47.9) * K), int(np.clip(y, 0, 59.9) * K)
                nx, ny = -gx[iy, ix], -gy[iy, ix]
                l = np.hypot(nx, ny) + 1e-6
                turn = np.arctan2(ny / l * min(1, l * 9) + .25, nx / l * min(1, l * 9)) + r.normal(0, (.3, .5, .8)[st])
                lit = np.clip(.52 - (nx * -.55 + ny * -.83) / l * -.46 * min(1, l * 9) - (y - 28) / 90 + r.normal(0, .08), 0, 1)
                cols = [("night", "pine"), ("pine", "leaf"), ("leaf", "moss"), ("moss", "lime")][int(np.clip(lit * 4.2, 0, 3))]
                size = grain * r.uniform(.95, 1.35)
                c.leaf(x - np.cos(turn) * size * .5, y - np.sin(turn) * size * .5, turn, size, size * .74, cols, .72)
            if st < 2 and sh:                                                   # its outline, still sharp: a cord of the palest green
                for a, b in edge_of(m):
                    c.stitch(a, b, 1.05, ("lime", "moss")[st], .8, .3)
            c.under(.7, .45)
            out.paste(c.image(), (sh * 48 * S, st * 60 * S))
    return out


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
