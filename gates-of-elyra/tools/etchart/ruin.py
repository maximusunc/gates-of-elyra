"""The Ruin, engraved (docs/world-mediums-design.md). Cut with tools/etchart/plate.py, baked by tools/gen_ruin_etch.py.

`atlas()` is the halls' ground, laid out as etch_ground.gdshader reads it (128 px tiles): row 0 the floors, row 1 the wall
tops, row 2 the wall faces (48 px deep), row 3 small things lying about. Light comes from the upper left throughout."""
import numpy as np
from PIL import Image

from plate import Plate, S, K, TINT, smooth, noise, spline, ellipse

T, FACE = 128, 48
FLOORS = ["flagstone", "worn", "mossy", "rubble", "grass", "forest", "path", "hall", "sanctum"]


# ---------------------------------------------------------------- floors
def _split(r, total, lo, hi):
    while True:
        out = [0]
        while total - out[-1] > hi:
            out.append(out[-1] + int(r.integers(lo, hi + 1)))
        if total - out[-1] >= lo * .7:
            return out


def _stones(p, rows, widths, tint, dark=(.02, .26), chips=.5, joint=.55, shadow=.5, ways=(0, 90, 35, -35, 12)):
    """Dressed stones in courses, each cut its own way, its lower right edge in shade."""
    r = p.r
    ys = _split(r, T, *rows)
    wx = (noise(p.shape, 60, p.seed + 20, True) - .5) * 1.3
    wy = (noise(p.shape, 60, p.seed + 21, True) - .5) * 1.3
    Y = (p.y + wy) % T
    for i, y0 in enumerate(ys):
        y1 = ys[i + 1] if i + 1 < len(ys) else T
        xs = _split(r, T, *widths)
        off = int(r.integers(0, 40))
        X = (p.x + wx + off) % T
        for j, x0 in enumerate(xs):
            x1 = xs[j + 1] if j + 1 < len(xs) else T
            m = (Y >= y0) & (Y < y1) & (X >= x0) & (X < x1)
            tone = r.uniform(*dark)
            right = np.minimum(x1 - X, y1 - Y)
            left = np.minimum(X - x0, Y - y0)
            d = tone + shadow * smooth(4.5, .6, right) + (p.bite - .5) * .10
            deg = float(r.choice(ways))
            k = r.uniform(.93, 1.04)
            p.shade(m, d, [p.way(deg), p.way(deg + 62)], np.clip(np.array(TINT[tint]) * k, 0, 1.03))
            j_ = joint * (.7 + .7 * p.bite)
            p.clear(m & (left > j_ * .5) & (left < 1.15))
            p.ink[m & ((right < j_) | (left < j_ * .35))] = 1
            if r.random() < chips:      # a crack, or a chipped corner
                a = np.array([x0 + r.uniform(.1, .9) * (x1 - x0) - off, y0 + .3])
                pts = [a]
                for _ in range(int(r.integers(2, 5))):
                    pts.append(pts[-1] + (r.uniform(-4, 4), r.uniform(1.5, 4.5)))
                pts = [q for q in pts if q[1] < y1 - 1]
                if len(pts) > 1:
                    p.stroke(pts, .38, .5)


def _moss(p, amount, seed, tint="moss"):
    """Moss: a green wash, with little curls of the burin in it, thick along its lower edge."""
    n = noise(p.shape, 80, seed, True) * .65 + noise(p.shape, 22, seed + 1, True) * .35
    cut = np.quantile(n, 1 - amount)
    m = n > cut
    p.wash(m, tint, .9)
    p.wash(n > cut + .05, tint, .5)
    r = np.random.default_rng(seed)
    for _ in range(int(2600 * amount)):
        x, y = r.uniform(0, T, 2)
        v = n[int(y * K), int(x * K)] - cut
        if v > 0:
            s = r.uniform(.5, 1.0)
            p.stroke([(x - s, y), (x - s * .5, y - s * .9), (x, y), (x + s * .6, y - s), (x + s * 1.1, y + .1)], .34, .4)


def _pebbles(p, n, lo=1., hi=3.2, tint="stone"):
    r = p.r
    for _ in range(n):
        x, y, s = r.uniform(0, T), r.uniform(0, T), lo + (hi - lo) * r.random() ** 2.2
        k = int(r.integers(5, 8))
        t = np.sort(r.uniform(0, 6.28, k))
        pts = np.stack([x + np.cos(t) * s, y + np.sin(t) * s * .72], 1)
        m = p.poly(pts)
        sh = p.poly(pts + (s * .45, s * .5)) & ~m
        p.shade(sh, .72, [p.way(20, 1.0)], None, keep=True)
        dx = ((p.x - x + T / 2) % T - T / 2) + ((p.y - y + T / 2) % T - T / 2) * 1.2
        p.shade(m, .05 + .5 * smooth(-.2 * s, 1.0 * s, dx), [p.way(35, .95)], tint)
        p.edge(m, .26, .12)


def _blades(p, n, lo, hi, tint="leaf", y0=0, y1=T):
    r = p.r
    for y in np.sort(r.uniform(y0, y1, n)):
        x, h = r.uniform(0, p.w), r.uniform(lo, hi)
        lean = r.uniform(-.5, .5) * h
        p.stroke([(x, y), (x + lean * .3, y - h * .6), (x + lean, y - h)], .42, .2)


def floor(name, seed):
    p = Plate(T, T, seed, "xy")
    if name == "flagstone":
        _stones(p, (18, 30), (24, 48), "buff")
        _moss(p, .05, seed + 5)
    elif name == "worn":
        _stones(p, (18, 30), (24, 48), "buff", dark=(.0, .34), chips=1., shadow=.6)
        _pebbles(p, 22, .7, 1.8)
    elif name == "mossy":
        _stones(p, (18, 30), (24, 48), "buff", dark=(.02, .24))
        _moss(p, .55, seed + 5)
    elif name == "rubble":
        n = noise(p.shape, 50, seed + 4, True)
        p.shade(np.ones(p.shape, bool), .10 + .42 * smooth(.45, .8, n), [p.way(8, 1.5), p.way(68, 1.5)], "earth")
        _pebbles(p, 190, .6, 4.4)
    elif name in ("grass", "forest"):
        n = noise(p.shape, 70, seed + 4, True)
        p.shade(np.ones(p.shape, bool), .30 * smooth(.45, .85, n), [p.way(8, 1.6)], "moss" if name == "grass" else "earth")
        if name == "forest":
            p.wash(noise(p.shape, 60, seed + 6, True) > .5, "moss", .8)
        _blades(p, 620 if name == "grass" else 330, 2, 5)
        if name == "forest":
            _pebbles(p, 24, .6, 1.8)
    elif name == "path":
        n = noise(p.shape, 60, seed + 4, True)
        p.shade(np.ones(p.shape, bool), .04 + .30 * smooth(.5, .85, n), [p.way(5, 1.7)], "earth")
        _pebbles(p, 60, .5, 2.2)
    elif name == "hall":
        _squares(p, 32, "slate")
    else:
        _stones(p, (30, 34), (36, 56), "pale", dark=(-.05, .12), chips=.3, shadow=.35)
    return p.print(True)


def _squares(p, s, tint):
    for j in range(T // s):
        for i in range(T // s):
            X, Y = p.x - i * s, p.y - j * s
            m = (X >= 0) & (X < s) & (Y >= 0) & (Y < s)
            e = np.minimum(np.minimum(X, s - X), np.minimum(Y, s - Y))
            inner = e > 5
            low = np.minimum(s - X, s - Y)
            deg = 0 if (i + j) % 2 else 90
            p.shade(m, .16 + .5 * smooth(3, .3, low) + p.r.uniform(-.05, .12), [p.way(deg), p.way(deg + 60)], tint)
            p.ink[m & ((np.abs(e - 5) < .22) | (e < .3))] = 1
            p.clear(m & inner & (np.minimum(X, Y) < 6.1) & (e > 5.25))


# ---------------------------------------------------------------- wall tops and faces
def cap(name, seed):
    p = Plate(T, T, seed, "xy")
    if name == "coping":
        _stones(p, (16, 24), (20, 36), "cool", dark=(-.05, .14), chips=.4, joint=.62, shadow=.5)
        _moss(p, .10, seed + 5)
    elif name == "deep":     # solid ground, as an architect fills it in a plan: ruled close, crossed, nearly black
        n = noise(p.shape, 60, seed + 4, True)
        p.shade(np.ones(p.shape, bool), .74 + .30 * n, [p.way(45, 1.45), p.way(-45, 1.6), p.way(0, 1.8)], "earth")
    else:
        p.shade(np.ones(p.shape, bool), .30 * smooth(.45, .85, noise(p.shape, 70, seed + 4, True)), [p.way(8, 1.6)], "leaf")
        _blades(p, 760, 2.5, 6)
    return p.print(True)


def face(name, seed):
    """48 px of wall, its top edge at the top."""
    p = Plate(T, FACE, seed, "x")
    r = p.r
    if name == "bank":
        n = noise(p.shape, 40, seed + 4, True)
        p.shade(np.ones(p.shape, bool), .35 + .35 * n + .2 * p.y / FACE, [p.way(0, 1.4), p.way(70, 1.5)], "earth")
        for _ in range(26):
            x = r.uniform(0, T)
            y = r.uniform(0, 20)
            p.stroke([(x, y), (x + r.uniform(-3, 3), y + 9), (x + r.uniform(-7, 7), y + r.uniform(16, 26))], .9, .15)
        _blades(p, 200, 3, 7, y0=5, y1=8)
        return p.print(True)
    rows = [0, 9, 22, 35, 48] if name == "masonry" else [0, 11, 24, 36, 48]
    wx = (noise(p.shape, 50, seed + 20, True) - .5) * 1.4
    wy = (noise(p.shape, 50, seed + 21, True) - .5) * 1.0
    for i in range(4):
        y0, y1 = rows[i], rows[i + 1]
        xs = _split(r, T, 16, 34)
        off = int(r.integers(0, 40))
        X, Y = (p.x + wx + off) % T, p.y + (wy if 0 < i else 0)
        for j, x0 in enumerate(xs):
            x1 = xs[j + 1] if j + 1 < len(xs) else T
            m = (Y >= (y0 if i else -9)) & (Y < (y1 if i < 3 else 99)) & (X >= x0) & (X < x1)
            right, left = np.minimum(x1 - X, y1 - Y), np.minimum(X - x0, Y - y0)
            d = r.uniform(.22, .40) + .08 * i + .38 * smooth(3.4, .5, right)
            p.shade(m, d, [p.way(0, 1.25), p.way(62, 1.4)], np.array(TINT["cool"]) * r.uniform(.94, 1.05))
            p.clear(m & (left > .3) & (left < 1.15))
            p.ink[m & ((right < .6 * (.7 + .7 * p.bite)) | (left < .2))] = 1
            if r.random() < .35:
                a = np.array([x0 + r.uniform(.2, .8) * (x1 - x0) - off, y0 + .4])
                p.stroke([a, a + (r.uniform(-3, 3), 4), a + (r.uniform(-4, 4), 8)], .4, .5)
    # ivy hanging from the top
    if name == "masonry":
        for x in (13, 47, 58, 101):
            for _ in range(int(r.integers(2, 5))):
                xx, L = x + r.uniform(-5, 5), r.uniform(12, 38)
                sway = r.uniform(-3, 3)
                vine = spline([(xx, -1), (xx + sway, L * .5), (xx + sway * .4, L)], 30)
                p.stroke(vine[::4], .45, .5)
                for q in vine[::3]:
                    s = r.uniform(1.0, 1.9)
                    side = r.choice([-1, 1])
                    c = q + (side * s * .9, r.uniform(-.4, .6))
                    m = p.poly(np.array([c + (-s, -.3 * s), c + (-.3 * s, -.9 * s), c + (s * .9, -.4 * s), c + (.3 * s, .3 * s), c + (.1 * s, 1.2 * s), c + (-.6 * s, .5 * s)]))
                    p.shade(m, r.uniform(.05, .5), [p.way(55, .9)], "leaf")
                    p.edge(m, .24, .10)
    return p.print(True)


# ---------------------------------------------------------------- small things on the floor
def decal(k, seed):
    p = Plate(32, 32, seed)
    r = p.r
    if k in (0, 3):                                    # a scatter of chips
        for _ in range(5 if k == 0 else 3):
            _chip(p, r.uniform(7, 25), r.uniform(9, 24), r.uniform(1.2, 2.6 if k == 0 else 4.2))
    elif k in (1, 6):                                  # fallen leaves
        for _ in range(4):
            _leaf(p, r.uniform(7, 25), r.uniform(8, 24), r.uniform(2.6, 3.8), r.uniform(0, 6.28), "rust")
    elif k in (2, 7):                                  # a tuft
        for _ in range(9 if k == 2 else 6):
            p.foliage(16 + r.uniform(-3, 3), 20 + r.uniform(-1, 1), r.uniform(5, 10), r.uniform(-6, 6), 1.3, "leaf")
    elif k == 4:                                       # a shallow puddle: ruled level, with the light left out
        o = spline(np.concatenate([ellipse(16, 17, 10, 4.6, 9) + r.uniform(-1, 1, (9, 2))] * 1 + [[(26, 17)]]), 60)
        m = p.poly(o)
        p.shade(m, .22 + .5 * smooth(17, 12.5, p.y), [p.way(0, 1.1)], "water")
        p.edge(m, .4, -.15)
    elif k == 5:                                       # a twig
        p.stroke([(7, 19), (13, 16), (19, 17), (25, 13)], .9, .4, body=True)
        p.stroke([(15, 16.4), (18, 12.5)], .55, .4, body=True)
    else:                                              # moss
        for _ in range(34):
            a, d = r.uniform(0, 6.28), 8 * r.random() ** .6
            _leaf(p, 16 + np.cos(a) * d, 16 + np.sin(a) * d * .55, r.uniform(1., 1.7), r.uniform(0, 6.28), "leaf")
    return p.print()


def _chip(p, x, y, s, tint="cool"):
    r = p.r
    t = np.sort(r.uniform(0, 6.28, 6)) + np.arange(6) * .01
    top = np.stack([x + np.cos(t) * s, y + np.sin(t) * s * .6], 1)
    body = p.poly(np.concatenate([top, top + (0, s * .45)])) | p.poly(top + (0, s * .45))
    hull = p.poly(top)
    p.cast(body | hull, s * .5, s * .35)
    p.shade(body, .62, [p.way(80, .9)], tint)
    p.shade(hull, .08, [p.way(10)], tint)
    p.edge(body | hull, .3, .15)


def _leaf(p, x, y, s, a, tint):
    u, v = np.array([np.cos(a), np.sin(a) * .7]), np.array([-np.sin(a), np.cos(a) * .7])
    q = np.array([x, y])
    pts = np.concatenate([spline([q - u * s, q - u * .1 * s + v * s * .5, q + u * s], 10), spline([q + u * s, q - u * .1 * s - v * s * .5, q - u * s], 10)])
    m = p.poly(pts)
    half = p.poly(pts[:10])
    p.shade(m, .08 + .4 * half, [p.way(np.degrees(a) + 50, .8)], tint)
    p.edge(m, .24, .08)
    p.stroke([q - u * s * 1.3, q + u * s * .8], .25)


def _job(j):
    kind, name, seed = j
    return {"floor": floor, "cap": cap, "face": face, "decal": decal}[kind](name, seed)


def atlas_jobs():
    j = [("floor", n, 100 + i * 11, i * T, 0) for i, n in enumerate(FLOORS)]
    j += [("cap", n, 300 + i * 11, i * T, T) for i, n in enumerate(["coping", "deep", "hilltop"])]
    j += [("face", n, 400 + i * 11, i * T, 2 * T) for i, n in enumerate(["masonry", "blocks", "bank"])]
    return j + [("decal", k, 500 + k, k * 32, 3 * T) for k in range(9)]


def atlas(pool):
    im = Image.new("RGBA", (T * 9 * S, (3 * T + 32) * S), (0, 0, 0, 0))
    jobs = atlas_jobs()
    for j, t in zip(jobs, pool.map(_job, [q[:3] for q in jobs])):
        im.paste(t, (j[3] * S, j[4] * S))
    return im


# ---------------------------------------------------------------- standing things
def _box(p, x, y, w, d, h, r, tint="cool", skew=None, tone=0.):
    """A squared block: its front face's foot from (x, y), w wide, h high, its top going d back."""
    k = r.uniform(-.25, .35) * d if skew is None else skew
    j = lambda: r.uniform(-.5, .5)
    A, B = np.array([x + j(), y]), np.array([x + w + j(), y + j()])
    a, b = A - (0, h + j()), B - (0, h + j())
    c, e = b + (k, -d), a + (k, -d)
    front, top = p.poly([A, B, b, a]), p.poly([a, b, c, e])
    side = None
    if k > .8:
        side = p.poly([B, b, c, c + (0, h * .7)])
    elif k < -.8:
        side = p.poly([A, a, e, e + (0, h * .7)])
    t = np.array(TINT[tint]) * r.uniform(.94, 1.05)
    if side is not None:
        p.shade(side, (.86 if k > 0 else .42) + tone, [p.way(80, 1.15), p.way(25, 1.3)], t)
        p.edge(side, .3, .1)
    fy = (y - p.y) / max(h, 1)
    p.shade(front, .50 + tone + .30 * smooth(.45, 0, fy) + .22 * smooth(x + w * .6, x + w, p.x), [p.way(0, 1.2), p.way(62, 1.35)], t * .86)
    p.shade(top, .03 + tone * .7 + .22 * smooth(x + w * .5, x + w * 1.1, p.x + (p.y - y) * .5), [p.way(np.degrees(np.arctan2(-d, k)) if abs(k) > .3 else 90, 1.4)], np.minimum(t * 1.13, 1.06))
    p.edge(front, .44, .20)
    p.edge(top, .44, .08)
    lip = p.poly([a + (.4, .3), b + (-.4, .3), b + (-.4, 1.1), a + (.4, 1.1)])
    p.clear(lip)
    if r.random() < .5:
        q = a + (b - a) * r.uniform(.2, .8)
        p.stroke([q, q + (r.uniform(-2, 2), h * .4), q + (r.uniform(-3, 3), h * .75)], .42, .5)
    return front | top | (side if side is not None else False)


def _sprig(p, x, y, r, n=5, s=1.5, tint="leaf"):
    for _ in range(n):
        _leaf(p, x + r.uniform(-3, 3), y + r.uniform(-1.6, 1.6), r.uniform(.7, 1.15) * s, r.uniform(0, 6.28), tint)


def heap(seed, w=156, h=100, n=38):
    """A great heap of squared blocks from the vault, biggest at the bottom, a mound of them against each other."""
    p = Plate(w, h, seed)
    r = p.r
    foot = h - 14
    blocks = []
    for i in range(n):
        f = r.random()
        cx = w / 2 + (r.random() - .5) * (w - 34)
        reach = np.sqrt(max(0, 1 - ((cx - w / 2) / (w / 2 - 10)) ** 2))
        lift = f * (h - 46) * reach
        blocks.append((foot - 24 * f * reach - r.uniform(0, 2), cx, lift, f))
    blocks.sort()
    all_ = np.zeros(p.shape, bool)
    for y, cx, lift, f in blocks:
        bw = r.uniform(13, 27) * (1.05 - .3 * f)
        all_ |= _box(p, cx - bw / 2, y - lift * .62, bw, r.uniform(5, 9), r.uniform(7, 13) + lift * .10, r, tone=r.uniform(-.06, .08))
    for _ in range(9):
        x, y = r.uniform(14, w - 14), foot - r.uniform(-3, 3)
        all_ |= _box(p, x, y + 1, r.uniform(5, 10), r.uniform(2, 4), r.uniform(3, 5), r)
    ys, xs = np.nonzero(all_[::9, ::9])
    for _ in range(9):
        i = int(r.integers(len(ys)))
        _sprig(p, xs[i], ys[i], r, 6)
    p.cast(all_, 5, 4, .7)
    return p.print()


def block(seed, w=72, h=62):
    p = Plate(w, h, seed)
    r = p.r
    m = _box(p, 12, h - 10, 42, 16, 23, r, skew=5)
    p.stroke([(18, h - 27), (48, h - 27)], .35)
    p.stroke([(18, h - 16), (48, h - 16)], .35)
    m |= _box(p, 50, h - 7, 11, 4, 6, r) | _box(p, 5, h - 7, 8, 3, 4, r)
    _sprig(p, 24, h - 33, r, 8)
    _sprig(p, 46, h - 11, r, 6)
    p.cast(m, 5, 4, .7)
    return p.print()


def rubble(seed, w=40, h=28, n=7):
    p = Plate(w, h, seed)
    r = p.r
    m = np.zeros(p.shape, bool)
    for y in np.sort(r.uniform(h * .5, h - 6, n)):
        bw = r.uniform(5, 13)
        m |= _box(p, r.uniform(3, w - bw - 5), y, bw, r.uniform(2.5, 5), r.uniform(3, 7), r)
    p.cast(m, 3, 3, .66)
    return p.print()


def _drum(p, cx, y0, y1, rx, flutes=0, tint="cool", tone=0.):
    """A column's length: lines round it, bending as it turns away."""
    u = (p.x - cx) / rx
    m = (np.abs(u) < 1) & (p.y >= y0 + 2.0 * np.sqrt(np.clip(1 - u ** 2, 0, 1)) * .8) & (p.y < y1 + 2.2 * np.sqrt(np.clip(1 - u ** 2, 0, 1)))
    d = .10 + tone + .72 * smooth(-.05, 1.0, u) + .24 * smooth(-.72, -1., u)
    if flutes:
        th = np.arcsin(np.clip(u, -1, 1)) / np.pi * flutes
        d = d + .26 * (np.abs(th % 1 - .5) < .17)
    bend = np.sqrt(np.clip(1 - u ** 2, 0, 1)) * 2.2
    round_ = (p.y - bend) / 1.25
    p.shade(m, d, [round_, p.way(82, 1.3)], tint)
    if flutes:
        for i in range(-flutes, flutes + 1):
            a = i / flutes * np.pi
            if abs(a) < 1.4:
                x = cx + np.sin(a) * rx
                p.stroke([(x, y0 + 2), (x, y1 + 1.6)], .30, .7)
    p.edge(m, .42, .18)
    return m


def pillar(seed, w=26, h=82, broken=False):
    p = Plate(w, h, seed)
    r = p.r
    cx = w / 2
    m = _box(p, 1.5, h - 4, 23, 3, 7, r, skew=0)
    m |= _box(p, 3.5, h - 11, 19, 2, 3, r, skew=0)
    top = 14 if not broken else 40
    m |= _drum(p, cx, top, h - 14, 8.2, 5)
    y = h - 34
    p.stroke([(cx - 8, y), (cx, y + 2.2), (cx + 8, y)], .45, .8)
    if not broken:
        m |= _box(p, 3.2, 14.5, 19.6, 2, 3.5, r, skew=0) | _box(p, .8, 10.5, 24.4, 5, 5, r, skew=0)
    else:
        jag = p.poly([(cx - 9, 34), (cx + 9, 34), (cx + 9, 44), (cx + 5, 40), (cx + 2, 45), (cx - 2, 41), (cx - 5, 46), (cx - 9, 42)])
        for f in (p.ink, p.a):
            f[jag] = 0
        m &= ~jag
        p.edge(m, .4, .1)
    _sprig(p, 6, h - 12, r, 7, 1.4)
    _sprig(p, 19, h - 6, r, 6, 1.3)
    p.cast(m, 2, 1, .6)
    return p.print()


# ---------------------------------------------------------------- the wards and the story in stone
def door(look, seed, w=64, h=96, open_=False):
    p = Plate(w, h, seed)
    if open_:
        full = np.ones(p.shape, bool)
        e = np.minimum(np.minimum(p.x, w - p.x), np.minimum(p.y, h - p.y))
        p.shade(full, .45 + .4 * smooth(5, 0, e), [p.way(0, 1.3), p.way(60, 1.4)], "slate")
        p.ink[e < .6] = 1
        return p.print()
    t = {"threshold": "cool", "cistern": "slate", "hall": "plum"}[look]
    X, Y = np.minimum(p.x, w - p.x), np.minimum(p.y, h - p.y)
    e = np.minimum(X, Y)
    p.shade(e > .2, .10 + .30 * smooth(w * .4, w, p.x * .6 + p.y * .4), [p.way(90, 1.4), p.way(30, 1.5)], t)
    fr = (e > .2) & (e < 7)
    p.shade(fr, np.where(X < Y, .12, .22) + .45 * smooth(6, 0, np.minimum(w - p.x, h - p.y)), [p.way(0, 1.3), p.way(60, 1.4)], t)
    p.edge(e > .2, .6, .2)
    p.ink[np.abs(e - 7) < .28] = 1
    p.clear((e > 7.3) & (np.minimum(p.x, p.y) < 8.2))
    p.ink[np.abs(e - 9.6) < .13] = 1
    c = np.array([w / 2, h / 2])
    for rr, ww in ((12, .5), (9.4, .3), (3.2, .5)):
        p.stroke(np.concatenate([ellipse(*c, rr, rr, 40), ellipse(*c, rr, rr, 40)[:1]]), ww, 1., curve=False)
    for i in range(16):
        a = i / 16 * 2 * np.pi
        v = np.array([np.cos(a), np.sin(a)])
        p.stroke([c + v * 4, c + v * 9], .5, .2)
    ring = (np.hypot(p.x - c[0], p.y - c[1]) < 3)
    p.shade(ring, .8, [p.way(45, 1.1), p.way(-45, 1.1)], t)
    for y in (20, h - 20):
        m = p.poly(ellipse(w / 2, y, 4, 4))
        p.shade(m, .1 + .7 * smooth(-3, 3, (p.x - w / 2) + (p.y - y)), [p.way(-45, 1.)], "bronze")
        p.edge(m, .45, .2)
    p.stroke([(w - 13, 11), (w - 17, 22), (w - 12, 31), (w - 18, 40)], .5, .5)
    return p.print()


def _person(p, x, y, s=1., tint="buff"):
    """A robed walker, cut plain: a head and one long fold."""
    b = p.poly(spline([(x - 2.4 * s, y), (x - 2 * s, y - 6 * s), (x - .8 * s, y - 9.4 * s), (x + 1. * s, y - 9.2 * s), (x + 2.0 * s, y - 5 * s), (x + 2.8 * s, y)], 30))
    hd = p.poly(ellipse(x + .2 * s, y - 11.2 * s, 1.75 * s, 2. * s))
    p.shade(b, .06 + .5 * (p.x > x + .6 * s), [p.way(85, .95)], tint)
    p.edge(b, .34, .1)
    p.shade(hd, .05 + .4 * (p.x > x + .8 * s), [p.way(20, .9)], tint)
    p.edge(hd, .34, .1)


def _beast(p, x, y, s=1., tint="buff"):
    b = p.poly(spline([(x - 4.4 * s, y - 5.4 * s), (x - 3 * s, y - 4 * s), (x + 1.6 * s, y - 4.4 * s), (x + 3 * s, y - 6.6 * s), (x + 3.4 * s, y - 7.9 * s), (x + 4.2 * s, y - 6.6 * s),
                       (x + 5.4 * s, y - 5.2 * s), (x + 3.4 * s, y - 4 * s), (x + 2.6 * s, y), (x + 1.6 * s, y), (x + 1.2 * s, y - 2.2 * s), (x - 1.8 * s, y - 2.2 * s), (x - 2.2 * s, y), (x - 3.2 * s, y), (x - 3.2 * s, y - 3 * s)], 90))
    p.shade(b, .06 + .5 * (p.y > y - 3.4 * s), [p.way(10, .9)], tint)
    p.edge(b, .34, .1)


def relief(kind, seed):
    w, h = dict(procession=(76, 30), companions=(56, 30)).get(kind, (40, 34))
    p = Plate(w, h, seed)
    e = np.minimum(np.minimum(p.x, w - p.x), np.minimum(p.y, h - p.y))
    p.shade(e > .2, .10 + .4 * smooth(2.6, .4, np.minimum(w - p.x, h - p.y)), [p.way(0, 1.2)], "buff")
    p.shade(e > 3, .62 - .22 * p.y / h, [p.way(0, 1.05), p.way(60, 1.3)], "stone")
    p.edge(e > .2, .5, .15)
    p.ink[np.abs(e - 3) < .22] = 1
    y = h - 4
    if kind == "procession":
        for i in range(4):
            x = 9 + i * 17.4
            _person(p, x, y, 1.5)
            _beast(p, x + 8.4, y, 1.15)
    elif kind == "companions":
        for i in range(3):
            _beast(p, 11.5 + i * 16.2, y, 2.1 if i % 2 else 2.35)
    else:
        _person(p, w * .35, y, 1.8)
        _beast(p, w * .68, y, 1.3)
    return p.print()


def torch(seed, w=14, h=28):
    """The bracket and its bound head (the flame is drawn by RuinArt)."""
    p = Plate(w, h, seed)
    c = w / 2
    cup = p.poly([(c - 3.2, 8), (c + 3.2, 8), (c + 2, 16), (c - 2, 16)])
    p.shade(cup, .35 + .5 * smooth(c - 1, c + 3, p.x), [p.way(12, 1.1), p.way(70, 1.2)], "bronze")
    p.edge(cup, .45, .15)
    for y in (10.5, 13):
        p.stroke([(c - 3, y), (c, y + .8), (c + 3, y)], .5, .8)
    st = p.poly([(c - 1.7, 16), (c + 1.7, 16), (c + 1.2, h - 4), (c - 1.2, h - 4)])
    p.shade(st, .45 + .4 * (p.x > c), [p.way(85, .9)], "iron")
    p.edge(st, .4, .1)
    return p.print()


def sconce(seed):
    """Three across: cold, burning low, burning (16 x 24 each)."""
    im = Image.new("RGBA", (48 * S, 24 * S), (0, 0, 0, 0))
    for i in range(3):
        p = Plate(16, 24, seed + i)
        bowl = p.poly(spline([(3, 10), (4, 14), (8, 16), (12, 14), (13, 10)], 24))
        p.shade(bowl, .4 + .5 * smooth(6, 12, p.x), [p.way(0, 1.1), p.way(65, 1.2)], "iron")
        p.edge(bowl, .5, .15)
        st = p.poly([(6.9, 15.5), (9.1, 15.5), (9.6, 22), (6.4, 22)])
        p.shade(st, .6, [p.way(85, .9)], "iron")
        p.edge(st, .4, .1)
        rim = p.poly(ellipse(8, 10, 5.2, 1.5))
        p.shade(rim, .85 if i == 0 else .1, [p.way(0, 1.)], "iron" if i == 0 else "flame")
        p.edge(rim, .4, .1)
        if i:
            H = 9 if i == 2 else 5
            f = p.poly(spline([(5.4, 10), (5.2, 10 - H * .45), (8.6, 10 - H), (10.6, 10 - H * .4), (10.4, 10)], 30))
            p.shade(f, .0, [p.way(0)], "flame" if i == 2 else "red")
            p.edge(f, .3, .05)
            p.stroke([(7.2, 9.6), (7.4, 10 - H * .3), (8.4, 10 - H * .6)], .3)
        im.paste(p.print(), (i * 16 * S, 0))
    return im


def proc_stone(seed=30, w=30, h=22):
    p = Plate(w, h, seed)
    e = np.minimum(np.minimum(p.x, w - p.x), np.minimum(p.y, h - p.y))
    low = np.minimum(w - p.x, h - p.y)
    p.shade(e > .2, .06 + .6 * smooth(2.6, .3, low), [p.way(0, 1.2), p.way(60, 1.3)], "pale")
    p.shade(e > 3, .16 + .4 * smooth(4.8, 3, np.minimum(p.x, p.y)), [p.way(90, 1.4)], "pale")
    p.edge(e > .2, .5, .15)
    p.ink[np.abs(e - 3) < .2] = 1
    for x, y, s in ((10, 12, 1.), (19.5, 9.8, 1.)):       # a pad and its toes: whose way this was
        for dx, dy, rr in ((0, .9, 1.5), (-1.9, -1., .7), (-.7, -1.9, .7), (.8, -1.9, .7), (2., -1., .7)):
            m = p.poly(ellipse(x + dx, y + dy, rr, rr * .85))
            p.shade(m, .75, [p.way(30, .9), p.way(-40, .9)], "pale")
            p.edge(m, .25, .05)
    return p.print()


def fern(seed, w=28, h=20, n=9):
    p = Plate(w, h, seed)
    r = p.r
    c = np.array([w / 2, h - 3.])
    for a in sorted(np.linspace(-1.25, 1.25, n), key=lambda t: -abs(t)):
        L = r.uniform(.78, 1.) * (h - 5) * (1.05 - .12 * abs(a))
        tip = c + (np.sin(a) * L * 1.05, -np.cos(a) * L * .85 + abs(a) * 1.5)
        mid = c + (np.sin(a) * L * .45, -np.cos(a) * L * .72)
        rib = spline([c, mid, tip], 15)
        for i in range(2, len(rib)):
            t = i / len(rib)
            d = rib[i] - rib[i - 1]
            d /= np.linalg.norm(d) + 1e-9
            nn = np.array([-d[1], d[0]])
            s = 2.6 * np.sin(np.pi * min(1, .18 + t * .86)) + .3
            for sd in (-1, 1):
                q = rib[i]
                e = q + nn * sd * s + d * s * .5
                m = p.poly(np.array([q - d * .5, q + nn * sd * s * .5 - d * .1, e, q + nn * sd * s * .4 + d * .8, q + d * .5]))
                p.shade(m, .02 + (.45 if sd > 0 else 0), [p.way(np.degrees(np.arctan2(nn[1], nn[0])), .8)], "leaf")
                p.edge(m, .2, .05)
        p.stroke(rib[::2], .4, .5)
    p.cast(p.a > .5, 1.5, 1.2, .6)
    return p.print()


def tuft(seed, w=24, h=16, n=13):
    p = Plate(w, h, seed)
    r = p.r
    for x in r.permutation(np.linspace(-4, 4, n)):
        p.foliage(w / 2 + x, h - 3 + r.uniform(-.8, .8), r.uniform(6, h - 4), x * r.uniform(.6, 1.4) + r.uniform(-1, 1), 1.4)
    p.cast(p.a > .5, 1.5, 1.2, .55)
    return p.print()


def charcoal(seed, w=16, h=12):
    p = Plate(w, h, seed)
    m = p.poly([(3, 9), (12, 2.4), (13.4, 4), (4.6, 10.4)])
    p.shade(m, .9, [p.way(-35, 1.), p.way(40, 1.)], "iron")
    p.edge(m, .5, .1)
    p.cast(m, 1, 1.2, .6)
    return p.print()


PIECES = {"door_threshold": (door, "threshold", 1), "door_threshold_open": (door, "threshold", 2, 64, 96, True), "relief_procession": (relief, "procession", 3), "relief_companions": (relief, "companions", 5), "torch": (torch, 4)}


def make(job):
    return job[0](*job[1:])


def pieces(pool):
    """The wards' sheet: (picture, where each one is, in game px)."""
    ims = dict(zip(PIECES, pool.map(make, PIECES.values())))
    index, x, y, row = {}, 0, 0, 0
    for n, im in ims.items():
        w, h = im.width // S, im.height // S
        if x + w > 256:
            x, y, row = 0, y + row + 1, 0
        index[n] = [x, y, w, h]
        x, row = x + w + 1, max(row, h)
    out = Image.new("RGBA", (256 * S, (y + row) * S), (0, 0, 0, 0))
    for n, im in ims.items():
        out.paste(im, (index[n][0] * S, index[n][1] * S))
    return out, index


THINGS = {
    "ru_pillar": (pillar, 1), "ru_pillar_broken": (pillar, 2, 26, 82, True), "ru_heap_a": (heap, 33), "ru_heap_b": (heap, 34), "ru_block_a": (block, 31), "ru_block_b": (block, 32),
    "ru_rubble_a": (rubble, 5), "ru_rubble_b": (rubble, 6, 34, 24, 5), "ru_rubble_c": (rubble, 7, 46, 30, 9), "ru_sconce": (sconce, 8), "ru_proc_stone": (proc_stone,),
    "fern_a": (fern, 11), "fern_b": (fern, 12, 32, 22, 11), "fern_c": (fern, 13, 24, 17, 7), "grass_a": (tuft, 14), "grass_b": (tuft, 15, 20, 14, 10), "grass_c": (tuft, 16, 28, 18, 16),
    "charcoal": (charcoal, 17),
}
