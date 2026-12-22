"""UNDERROOT in scratchboard: every piece of the cave, drawn with tools/scratchart/scratch.py. Baked by
tools/gen_underroot.py. (The bag and hotbar pictures of its items stay pixel art, tools/pixelart/underroot.py: they
belong to the HUD, not the world.)

Sizes are game px. A piece says where its foot is: `foot` px of its picture lie below the ground point.
"""
import numpy as np

from scratch import INK, S, SS, Board, C, cut_tile, grey

BARK = C(226, 176, 132)
TREE = C(232, 184, 142)
STONE = C(190, 196, 226)
SLATE = C(172, 184, 214)
PORTAL_STONE = C(196, 214, 196)
MOSS = C(120, 214, 160)
GRASS = C(140, 226, 176)
GLOW = C(120, 255, 206)
WHITE = C(255, 255, 255)
VIOLET = C(196, 168, 255)
AMBER = C(255, 206, 130)
WOOD = C(236, 178, 118)
CREAM = C(248, 240, 210)
IRON = C(176, 184, 206)


# ------------------------------------------------------------------ the great columns, pillars, mounds, fungus
def _column(b, cx, gy, top, half, strands, rad, col, flare=1.65, fade_h=40, lean=0.):
    """A trunk going up into the dark: strands side by side, flaring at the foot, their cuts dissolving at the top."""
    R = b.r
    H = gy - top
    fade = lambda x, y: np.clip((y - top - 2) / fade_h, 0, 1)
    # the column's own body, black, so nothing shows between strands
    ys = np.linspace(top, gy - 2, 14)
    hw = [half * (1 + (flare - 1) * max(0, (y - top) / H - .55) ** 2 / .2) + 1 for y in ys]
    b.poly([(cx - w + lean * (y - gy), y) for w, y in zip(hw, ys)] + [(cx + w + lean * (y - gy), y) for w, y in list(zip(hw, ys))[::-1]])
    order = np.argsort(-np.abs(np.linspace(-1, 1, strands)))
    for i in order:
        u = np.linspace(-1, 1, strands)[i]
        pts = []
        for t in np.linspace(0, 1, 6):
            spread = half * (1 + (flare - 1) * max(0, t - .55) ** 2 / .2)
            y = top + H * t - (abs(u) ** 2) * 3 * t
            pts.append((cx + u * (spread - rad * .6) + lean * (y - gy) + R.normal(0, .8), y))
        b.tube(pts, rad, col * np.array([1, R.uniform(.93, 1.03), R.uniform(.86, 1.05)]) * (1.04 - .2 * (u * .5 + .5)), fade=fade, halo=.4)


def _runner(b, pts, rad, col, taper=.8):
    b.tube(pts, rad, col, taper=taper)


def _hang(b, x, y, l, col, n=1):
    """A hanging rootlet, thin as a thread."""
    R = b.r
    p = [(x + np.sin(t * 3 + x) * 1.2 * t, y + l * t) for t in np.linspace(0, 1, 7)]
    b.curve(p, .95, C(*INK))
    b.curve(p, .42, col * R.uniform(.55, .95))


def pillar(kind):
    seed = {"a": 11, "b": 12, "c": 13}[kind]
    W, H, foot = 72, 96, 12
    b = Board(W, H, seed)
    cx, gy = W / 2, H - foot
    col = BARK * {"a": 1, "b": .93, "c": 1.03}[kind]
    half, n = {"a": (9, 6), "b": (7.5, 5), "c": (10, 6)}[kind]
    for side, l, dy in {"a": [(-1, 24, 5), (1, 21, 3)], "b": [(-1, 19, 6), (1, 26, 4)], "c": [(-1, 26, 3), (1, 24, 6)]}[kind]:
        _runner(b, [(cx + side * half * .6, gy - 9), (cx + side * l * .55, gy - 3.5), (cx + side * l, gy + dy)], 3.6, col)
    _column(b, cx, gy + 1, 4, half, n, 3.6, col, lean={"a": .02, "b": -.05, "c": .04}[kind], fade_h=34)
    _runner(b, [(cx - 1, gy - 8), (cx + 1, gy - 1), (cx - 2, gy + 8)], 3., col)
    trunk = b.done()
    c = Board(W, H, seed + 40)      # what sways: threads hanging from the dark above
    for i in range(11):
        x = cx + c.r.uniform(-27, 27)
        _hang(c, x, c.r.uniform(0, 14), c.r.uniform(18, 44), col * .8)
    return trunk, c.done(), foot


def rootlet(kind="a"):
    W, H, foot = 44, 88, 12
    b = Board(W, H, 31)
    cx, gy = W / 2, H - foot
    _runner(b, [(cx, gy - 8), (cx - 7, gy - 2), (cx - 14, gy + 4)], 2.2, BARK)
    _runner(b, [(cx, gy - 8), (cx + 7, gy - 3), (cx + 13, gy + 2)], 2.2, BARK)
    _column(b, cx, gy, 4, 3.8, 3, 2.6, BARK, fade_h=30)
    c = Board(W, H, 32)
    for i in range(6):
        _hang(c, cx + c.r.uniform(-15, 15), c.r.uniform(0, 12), c.r.uniform(16, 36), BARK * .75)
    return b.done(), c.done(), foot


def mound(kind):
    W, H, foot = 58, 55, 12
    b = Board(W, H, 21 if kind == "a" else 22)
    cx, gy = W / 2, H - foot
    lumps = [(-12, 1, 12, 9), (13, 2, 11, 8), (0, -1, 17, 14)] if kind == "a" else [(12, 0, 12, 11), (-10, 1, 14, 10), (3, 3, 13, 8)]
    for x, y, rx, ry in lumps:
        b.stone(cx + x, gy + y, rx, ry, MOSS * .9, .95)
        b.moss(cx + x - rx * .15, gy + y - ry * 1.45, rx * .6, MOSS * 1.1, .3, .45)
    c = Board(W, H, 23)
    for x, y, rx, ry in lumps:
        for i in range(3):
            q = c.r.uniform(-.7, .5)
            c.tuft(cx + x + rx * q, gy + y - ry * (.9 + .85 * np.sqrt(1 - q * q)) + 1.5, c.r.uniform(4, 7), GRASS, 5)
    return b.done(), c.done(), foot


def fungus(kind):
    W, H, foot = 66, 74, 12
    b = Board(W, H, 24 if kind == "a" else 25)
    cx, gy = W / 2, H - foot
    caps = [(13, -4, 24, .74), (-16, 0, 17, .7), (-1, 0, 44, .5)] if kind == "a" else [(-14, -3, 27, .66), (16, 0, 15, .72), (3, 1, 37, .54)]
    for x, y, h, wide in caps:
        b.cap(cx + x, gy + y, h, VIOLET, VIOLET * .7, 31 if h > 30 else 21, wide)
        r = h * wide
        for i in range(int(r * 1.2)):      # a few pale spots
            a, q = b.r.uniform(np.pi * 1.15, np.pi * 1.85), b.r.uniform(.35, .85)
            b.oval(cx + x + r * q * np.cos(a), gy + y - h + r * .75 * q * np.sin(a), .55, .5, C(240, 230, 255))
    for x in (-24, -7, 9, 22):
        b.tuft(cx + x, gy + b.r.uniform(1, 4), 5, GRASS * .9, 5)
    return b.done(), None, foot


def great(kind):
    """A landmark: the foot of the great tree itself, roots running out across the floor."""
    W, H, foot = 190, 190, 48
    b = Board(W, H, 5 if kind == "root" else 6)
    cx, gy = W / 2, H - foot
    m = 1 if kind == "root" else -1
    P = lambda *pts: [(cx + m * x, gy + y) for x, y in pts]
    for pts, r in [(P((-12, -20), (-46, -19), (-72, -12)), 4.4), (P((14, -18), (40, -17), (64, -19)), 4.2),
                   (P((-14, -13), (-34, 1), (-58, 7), (-84, 18), (-88, 34)), 6.4), (P((14, -13), (34, 2), (58, 9), (82, 28)), 6.2)]:
        _runner(b, pts, r, TREE)
    _column(b, cx, gy + 1, 3, 19, 9, 5.2, TREE, flare=1.9, fade_h=62)
    _runner(b, P((-4, -10), (-7, 8), (-2, 22), (-10, 40)), 5., TREE)
    if kind == "moss":
        for x, y, r in [(-13, -4, 9), (12, -9, 8), (-50, 3, 9), (48, 6, 9), (-3, 14, 5)]:
            b.moss(cx + m * x, gy + y, r, MOSS, .4, .8)
            for q in range(3):
                b.tuft(cx + m * x + b.r.uniform(-r, r) * .7, gy + y, b.r.uniform(4, 7), GRASS, 5)
    c = Board(W, H, 7)
    for i in range(20):
        x = cx + c.r.choice([-1, 1]) * c.r.uniform(20, 58)
        _hang(c, x, c.r.uniform(0, 24), c.r.uniform(24, 62), TREE * .75 if kind == "root" or i % 2 else GRASS * .8)
    return b.done(), c.done(), foot


TREES = {
    "pillar_a": lambda: pillar("a"), "pillar_b": lambda: pillar("b"), "pillar_c": lambda: pillar("c"),
    "mound_a": lambda: mound("a"), "mound_b": lambda: mound("b"),
    "fungus_a": lambda: fungus("a"), "fungus_b": lambda: fungus("b"), "rootlet_a": lambda: rootlet(),
    "great_root": lambda: great("root"), "great_moss": lambda: great("moss"),
}


# ------------------------------------------------------------------ understory: feet 5 px above the picture's bottom
def understory(name):
    if name == "stump":
        b = Board(26, 20, 41)
        b.tube([(5, 17), (9, 13), (12, 11)], 1.9, BARK)
        b.tube([(22, 17), (17, 13), (13, 11)], 1.9, BARK)
        b.tube([(13, 5), (13, 10), (13, 15)], 5.2, BARK)
        b.ink(13, 5.2, 5.6, 2.6)
        for q in (1, .62, .26):
            th = np.linspace(0, 6.28, 26)
            b.curve(np.stack([13 + 5 * q * np.cos(th), 5.2 + 2.1 * q * np.sin(th)], 1), .42, BARK * 1.1)
        return b.done()
    if name == "tufts":
        b = Board(26, 16, 42)
        for x, y, h in [(6, 10, 6), (18, 9, 5), (13, 11, 8), (22, 11, 4)]:
            b.tuft(x, y, h, GRASS, 7)
        return b.done()
    b = Board(34, 22, 43 if name == "fern_a" else 44)
    col = GRASS if name == "fern_a" else BARK * .95
    for a in np.linspace(-1.15, 1.15, 7):     # arching fronds, each with its leaflets
        l = 15 * (1 - .22 * abs(a))
        p = np.array([(17 + np.sin(a) * l * t, 17 - np.cos(a * .8) * l * t + 5.5 * abs(a) * t * t) for t in np.linspace(0, 1, 9)])
        b.curve(p, .95, C(*INK))
        b.curve(p, .4, col)
        for k in range(1, 9):
            d = p[k] - p[k - 1]
            an = np.arctan2(d[1], d[0])
            for s in (-1, 1):
                q = 2.9 * (1 - k / 11)
                b.cut(p[k][0] + np.cos(an + s * 1.1) * q * .5, p[k][1] + np.sin(an + s * 1.1) * q * .5, an + s * 1.1, q, .42, col * b.r.uniform(.6, 1.))
    return b.done()


UNDERSTORY = ["fern_a", "fern_b", "stump", "tufts"]


# ------------------------------------------------------------------ the tunnel walls
WALL_L = 256            # a strip repeats after this many game px
WALL_H, WALL_W = 54, 42  # the across-the-screen strip's height, the up-and-down strip's width


def _braid(b, along, across, n, rad, loop, thick):
    """Roots weaving along a wall, each a wave with a whole number of turns in the strip, so it tiles."""
    R = b.r
    for i in range(n):
        off = (i + .5) / n * 2 - 1
        ph, f, f2 = R.random() * 6.28, int(R.integers(2, 5)), int(R.integers(4, 8))
        r = rad * R.uniform(.7, 1.25)
        pts = []
        for u in np.linspace(-.05, 1.05, 34):
            v = across + off * (thick - r) * .74 + (np.sin(u * 6.283 * f + ph) * .24 + np.sin(u * 6.283 * f2 + ph * 2) * .06) * thick
            v = np.clip(v, across - thick + r, across + thick - r)
            pts.append((along * u, v) if loop[0] else (v, along * u))
        b.tube(pts, r, BARK * np.array([1, R.uniform(.92, 1.03), R.uniform(.85, 1.05)]), loop=loop)


def wall_h():
    b = Board(WALL_L, WALL_H, 61)
    b.poly([(0, 14), (WALL_L, 14), (WALL_L, WALL_H - 16), (0, WALL_H - 16)])   # (the braid lays its own black round it)
    _braid(b, WALL_L, WALL_H / 2 + 7, 5, 4.2, (WALL_L, 0), 18)
    _braid(b, WALL_L, WALL_H / 2 - 5, 6, 4.8, (WALL_L, 0), 20)
    return b.done()


def wall_v():
    b = Board(WALL_W, WALL_L, 62)
    b.poly([(3, 0), (WALL_W - 3, 0), (WALL_W - 3, WALL_L), (3, WALL_L)])
    _braid(b, WALL_L, WALL_W / 2, 7, 4.6, (0, WALL_L), 18.5)
    return b.done()


KNOTS = 3
KNOT_W, KNOT_H = 58, 64


def knots():
    """Where walls meet or end: a boss of roots coiled over each other, KNOTS of them side by side. The wall's corner
    point sits KNOT_H - 23 px down each."""
    from PIL import Image
    out = Image.new("RGBA", (KNOT_W * KNOTS * S, KNOT_H * S), (0, 0, 0, 0))
    for v in range(KNOTS):
        b = Board(KNOT_W, KNOT_H, 70 + v)
        R = b.r
        cx, cy = KNOT_W / 2, KNOT_H - 30
        for s in (-1, 1):           # feet
            b.tube([(cx + s * 8, cy + 4), (cx + s * 15, cy + 13), (cx + s * R.uniform(22, 26), cy + 20)], 4., BARK, taper=.7)
        b.ink(cx, cy + 1, 19, 20)
        for i in (0, 2, 1):         # what they stand on: roots going down into the floor
            x = cx + (i - 1) * 8
            b.tube([(cx + (i - 1) * 3, cy - 8), (x + R.normal(0, 1), cy + 4), (x + (i - 1) * 3 + R.normal(0, 1.5), cy + 19)], 4.8, BARK * R.uniform(.8, .95), taper=.45)
        # roots thrown over one another: each comes up out of the floor on one side, over, and down the other, the
        # low outer ones first, the last few lying straight across the top like a tied knot
        for i in range(9):
            q = i / 8.
            s = -1 if (i + v) % 2 else 1
            wide = 20 - 7 * q + R.normal(0, 1)
            top = cy - 17 + 15 * q + R.normal(0, 1.2)
            low = cy + 15 + 3 * (1 - q)
            lean = s * R.uniform(3, 9)
            b.tube([(cx - s * wide, low - 13 * q), (cx - s * wide * .74 + lean * .4, (top + low) / 2 - 5), (cx + lean, top),
                    (cx + s * wide * .72 + lean * .3, (top + low) / 2 + 1), (cx + s * (wide - 1), low + 2 - 4 * q)],
                   R.uniform(4.2, 5.4), BARK * R.uniform(.86, 1.05), taper=.35)
        out.paste(b.done(), (v * KNOT_W * S, 0))
    return out


# ------------------------------------------------------------------ props: name -> (picture, tint or None, foot)
def _p(w, h, foot, seed):
    return Board(w, h, seed), w / 2, h - foot


def p_glowmoss():
    b, x, y = _p(84, 58, 27, 101)
    t = Board(84, 58, 102)
    t.rays(x, y, 11.5, WHITE, 3.3)
    t.moss(x, y, 11.5, C(214, 214, 214))
    b.sparks(x, y, 11.5, 20, C(236, 255, 232))
    return t, b, 27          # (the sparks go over the tinted moss: see make_prop)


def p_glowcap():
    b, x, y = _p(48, 40, 15, 103)
    t = Board(48, 40, 104)
    t.rays(x, y - 6, 8, WHITE, 2.8, .8, 70, .7)
    for dx, h in [(-6.5, 8.5), (7, 7.5), (0, 13.5)]:
        t.cap(x + dx, y + (1 if dx else 0), h, C(236, 236, 236), C(176, 176, 176))
    b.sparks(x, y, 9, 5, C(240, 236, 255))
    return t, b, 15


def p_sprout():
    b, x, y = _p(30, 34, 10, 105)
    b.moss(x, y, 5, MOSS, .3, .8)
    b.curve([(x, y), (x + .8, y - 5), (x, y - 10)], .7, C(190, 255, 190))
    for s in (-1, 1):
        for k in range(5):
            b.curve([(x, y - 6.5 + s), (x + s * 3, y - 8.6 + s + k * .55), (x + s * 6, y - 8 + s + k * .3)], .36, C(180, 246, 180) * (1 - .1 * k))
    t = Board(30, 34, 106)
    t.oval(x, y - 11.2, 1.3, 1.5, WHITE)
    t.rays(x, y - 11, 3, WHITE, 3.4, 1., 40, .8)
    return b, t, 10


def p_drip():
    b, x, y = _p(28, 40, 8, 107)
    for r in (11, 8):
        th = np.linspace(.2, 6.1, 30)
        b.curve(np.stack([x + r * np.cos(th), y + r * .3 * np.sin(th)], 1), .36, C(130, 190, 214) * (.6 + .03 * r))
    b.poly([(x - 7, y + 1), (x - 4, y - 12), (x - 1, y - 24), (x + 1, y - 27), (x + 3, y - 20), (x + 5, y - 10), (x + 8, y + 1), (x, y + 2.5)])
    for i in range(170):
        v = b.r.random() ** 1.3
        hw = 6.6 * (1 - v) ** .8 + .6
        u = b.r.uniform(-1, 1)
        if b.r.random() < .75 - .6 * u:
            b.cut(x + .5 + u * hw, y - v * 25, 1.57 + u * .25 * (1 - v), b.r.uniform(1.4, 3.6), .4, STONE * (.95 - .35 * u))
    t = Board(28, 40, 108)
    t.oval(x + 7, y - 16, .8, 1.3, C(210, 244, 255))
    t.curve([(x + 7, y - 25), (x + 7, y - 21), (x + 7, y - 18)], .3, C(170, 214, 235))
    return b, t, 8


def p_rootknot():
    b, x, y = _p(38, 32, 9, 109)
    b.tube([(x - 14, y + 3), (x - 12, y - 9), (x - 5, y - 19), (x + 2, y - 14), (x + 4, y + 1)], 3.4, BARK, taper=.2)
    b.tube([(x + 1, y + 4), (x + 3, y - 8), (x + 9, y - 17), (x + 14, y - 10), (x + 15, y + 3)], 2.9, BARK, taper=.2)
    b.moss(x - 5, y - 20, 4, MOSS, .3, .8)
    b.tuft(x - 3, y + 3, 5, GRASS)
    b.tuft(x + 9, y + 3, 4, GRASS)
    return b, None, 9


def p_stone():
    b, x, y = _p(32, 26, 7, 110)
    b.stone(x + 7, y + 2, 6, 4.4, STONE)
    b.stone(x - 2, y, 11.5, 8.6, STONE, 1.1)
    b.moss(x - 4, y - 14, 6, MOSS, .22, .7)
    b.tuft(x - 12, y + 2, 4.5, GRASS)
    return b, None, 7


def p_lantern():
    b, x, y = _p(22, 32, 7, 111)
    b.poly([(x - 6, y + 1), (x - 5, y - 16), (x - 2, y - 21), (x + 2, y - 21), (x + 5, y - 16), (x + 6, y + 1)])
    for q in range(6):       # a cold glass, a few cuts of nothing much in it
        b.cut(x - 2.4 + q * .9, y - 8 + b.r.normal(0, 2), 1.45, 3.4, .3, C(96, 120, 140))
    for s in (-1, 1):
        b.curve([(x + s * 4.4, y - 2), (x + s * 4.4, y - 9), (x + s * 4.2, y - 15)], .8, IRON * (.95 if s < 0 else .65))
    for yy, hw in ((0, 5.6), (-1.6, 5.2), (-15.4, 5.2), (-16.6, 4.2), (-18, 2.8)):
        b.cut(x, y + yy, 0, hw * 2, .8, IRON * .9)
    th = np.linspace(3.1, 6.3, 14)
    b.curve(np.stack([x + 2.8 * np.cos(th), y - 19.6 + 2.8 * np.sin(th)], 1), .55, IRON)
    return b, None, 7


def _roundel(b, x, y, rx, ry, col):
    """A round plank door."""
    b.ink(x, y, rx + .9, ry + .9)
    for u in np.linspace(-.86, .86, 8):
        h = ry * np.sqrt(1 - u * u)
        for k in range(3):
            c = -h + 2 * h * (k + .5) / 3
            b.cut(x + u * rx, y + c, 1.57 + b.r.normal(0, .03), h * .74, .55, col * b.r.uniform(.72, 1.05) * (1 - .22 * u))
    th = np.linspace(0, 6.283, 40)
    b.curve(np.stack([x + (rx + .2) * np.cos(th - 2.4), y + (ry + .2) * np.sin(th - 2.4)], 1), .6, col * 1.1)


def p_door():
    b, x, y = _p(34, 42, 8, 112)
    for i, u in enumerate((-1, 1, -.55, .55, 0)):
        b.tube([(x + u * 5, y - 30), (x + u * 9, y - 18), (x + u * 11, y - 7), (x + u * 13.5, y + 2)], 3.6, BARK)
    _roundel(b, x, y - 8, 5.6, 8, WOOD)
    b.oval(x + 3, y - 8, .8, .8, C(255, 226, 130))
    b.stone(x, y + 3, 7, 2.4, STONE)
    return b, None, 8


FOLK_WINDOW = (8.5, -13.5)       # the round window's centre from the door's ground point


def p_folk_door():
    b, x, y = _p(48, 44, 9, 113)
    for u, h in ((-1, 20), (1, 19), (-.6, 26), (.62, 25), (0, 28)):
        b.tube([(x + u * 8 - 1, y - h), (x + u * 14, y - h * .66), (x + u * 17, y - 7), (x + u * 20, y + 3)], 4.4, BARK)
    b.ink(x, y - 11, 14, 12)
    for i in range(80):          # the knuckle of root the door is set in
        a, q = b.r.uniform(0, 6.28), b.r.uniform(.75, 1)
        b.cut(x + 14 * q * np.cos(a), y - 11 + 12.5 * q * np.sin(a), a + 1.57, b.r.uniform(2, 4.4), .4, BARK * b.r.uniform(.4, .95))
    _roundel(b, x - 4.5, y - 7.6, 5.4, 8, WOOD)
    b.oval(x - 1.6, y - 7.6, .8, .8, C(255, 226, 130))
    wx, wy = x + FOLK_WINDOW[0], y + FOLK_WINDOW[1]
    b.ink(wx, wy, 4.4, 4.4)
    th = np.linspace(0, 6.283, 30)
    b.curve(np.stack([wx + 3.9 * np.cos(th - 2.4), wy + 3.9 * np.sin(th - 2.4)], 1), .8, WOOD * 1.05)
    b.cut(wx, wy, 1.57, 7, .5, WOOD * .7)
    b.cut(wx, wy, 0, 7, .5, WOOD * .7)
    b.stone(x - 4.5, y + 3.4, 7.6, 2.6, STONE)
    b.cut(x + 8, y - .6, 0, 5, .5, IRON)
    b.tuft(x + 17, y + 4, 5, GRASS)
    b.tuft(x - 18, y + 4, 4, GRASS)
    return b, None, 9


def _p_waymark(d):
    def fn():
        b, x, y = _p(28, 28, 8, 120 + "nsew".index(d))
        b.stone(x, y, 9, 8, SLATE, .8)
        b.ink(x, y - 7.4, 6.6, 5.6)
        t = Board(28, 28, 125)
        ux, uy = {"n": (0, -1), "s": (0, 1), "e": (1, 0), "w": (-1, 0)}[d]
        cx, cy = x, y - 7.4
        for k in (-.5, 0, .5):
            t.cut(cx - uy * k - ux * .4, cy + ux * k - uy * .4, np.arctan2(uy, ux), 9, .75, WHITE)
        for s in (-1, 1):
            tip = (cx + ux * 4.6, cy + uy * 4.4)
            back = (cx + ux * .8 - uy * s * 3.8, cy + uy * .8 + ux * s * 3.8)
            t.curve([tip, ((tip[0] + back[0]) / 2, (tip[1] + back[1]) / 2), back], 1.2, WHITE)
        t.rays(cx, cy, 7.4, WHITE, 1.9, .9, 26, .55)
        return b, t, 8
    return fn


def _p_blanket(col, seed):
    def fn():
        b, x, y = _p(30, 20, 7, seed)
        b.poly([(x - 11, y + 2), (x - 9.5, y - 7), (x + 9.5, y - 7), (x + 11, y + 2)])
        for k in range(3):       # three folds
            y0 = y - 6 + k * 2.9
            hw = 9 + k * .6
            for i in range(26):
                u = b.r.uniform(-1, 1)
                b.cut(x + u * hw, y0 + b.r.uniform(-.8, .9), b.r.normal(0, .08) + .1 * u, b.r.uniform(2, 4.4), .42, col * b.r.uniform(.6, 1.05) * (1 - .15 * u))
            b.curve([(x - hw, y0 - 1.1), (x, y0 - 1.4), (x + hw, y0 - 1.1)], .55, np.minimum(255, col * 1.25))
        for u in np.linspace(-1, 1, 12):
            b.cut(x + u * 10.4, y + 2.6, 1.57 + u * .15, 1.8, .4, CREAM * .85)
        return b, None, 7
    return fn


def p_flatstone():
    b, x, y = _p(28, 16, 6, 131)
    b.ink(x, y - .5, 10.6, 4)
    b.dome(x, y - .5, 10, 3.5, SLATE, 1.1)
    b.moss(x - 7, y + 1.5, 3, MOSS, .3, .7)
    return b, None, 6


def p_cairn():
    b, x, y = _p(22, 26, 7, 132)
    for rx, ry, dy in ((6.4, 2.8, 0), (4.9, 2.3, -4.6), (3.4, 1.9, -8.4), (2, 1.4, -11.6)):
        b.stone(x + (.6 if dy < -5 else 0), y + dy, rx, ry, STONE, 1.1, .5)
    return b, None, 7


def p_jar_table():
    b, x, y = _p(40, 50, 8, 133)
    for s in (-1, 1):
        b.tube([(x + s * 8, y - 9), (x + s * 8.6, y - 3), (x + s * 9.4, y + 4)], 1.5, WOOD)
    b.tube([(x, y - 8), (x, y - 1), (x, y + 5)], 1.5, WOOD * .85)
    b.ink(x, y - 10, 14.8, 6.2)
    for q in (.95, .72, .5, .28):
        for i in range(int(15 * q) + 3):
            a = b.r.uniform(0, 6.28)
            th = np.linspace(a, a + .5 / q, 5)
            b.curve(np.stack([x + 14 * q * np.cos(th), y - 10 + 5.4 * q * np.sin(th)], 1), .5, WOOD * b.r.uniform(.6, 1.05))
    b.poly([(x - 6.4, y - 11), (x - 6.4, y - 27), (x + 6.4, y - 27), (x + 6.4, y - 11), (x, y - 9.6)])
    glass = C(214, 238, 248)
    for s, w in ((-1, .75), (1, .5)):
        b.curve([(x + s * 6, y - 11.6), (x + s * 6.1, y - 19), (x + s * 5.6, y - 27)], w, glass * (1 if s < 0 else .75))
    b.curve([(x - 6, y - 11.4), (x, y - 9.8), (x + 6, y - 11.4)], .6, glass)
    b.curve([(x - 3.7, y - 14), (x - 3.9, y - 19), (x - 3.6, y - 24)], .9, WHITE)
    for yy in (-27, -28.6):
        b.curve([(x - 7, y + yy), (x, y + yy + .8), (x + 7, y + yy)], .75, glass)
    b.ink(x + 11, y - 11, 4, 2.4)
    b.dome(x + 11, y - 11, 3.4, 1.9, WOOD, 1.3)
    return b, None, 8


def p_root_heart():
    """The secret: a seed the size of an egg in a cradle of roots, glowing."""
    b, x, y = _p(76, 70, 26, 134)
    gold = C(255, 214, 120)
    b.rays(x, y - 9, 11, gold, 3.2, .85, 260, .85)
    for s in (-1, 1):
        b.tube([(x + s * 14, y + 5), (x + s * 14, y - 7), (x + s * 8, y - 19), (x + s * 2, y - 22)], 2.2, BARK * .8, taper=.6)
    b.ink(x, y - 9, 9, 10.6)
    for i in range(330):         # long cuts running from pole to pole, white at its heart
        u, v = b.r.uniform(-1, 1), b.r.uniform(-1, 1)
        if u * u + v * v > .95:
            continue
        q = np.hypot(u + .12, v + .15)
        b.cut(x + u * 8.2, y - 9 + v * 9.8, 1.57 - u * v * .9 * np.sign(1), b.r.uniform(1.8, 4), .5, gold * (1 - np.clip(1 - q * 1.5, 0, 1)) * (1.1 - .35 * q) + C(255, 250, 226) * np.clip(1 - q * 1.5, 0, 1))
    for s in (-1, 1):
        b.tube([(x + s * 21, y + 8), (x + s * 13, y + 2), (x + s * 7.6, y - 3), (x + s * 7.4, y - 11)], 2.6, BARK * 1.05, taper=.55)
    b.tube([(x - 9, y + 9), (x - 1, y + 2), (x + 8, y + 9)], 2.4, BARK, taper=.2)
    return b, None, 26


PROPS = {
    "ur_glowmoss": p_glowmoss, "ur_glowcap": p_glowcap, "ur_sprout": p_sprout, "ur_drip": p_drip, "ur_rootknot": p_rootknot,
    "ur_stone": p_stone, "ur_lantern": p_lantern, "ur_door": p_door, "ur_folk_door": p_folk_door,
    "ur_waymark_n": _p_waymark("n"), "ur_waymark_s": _p_waymark("s"), "ur_waymark_e": _p_waymark("e"), "ur_waymark_w": _p_waymark("w"),
    "ur_blanket": _p_blanket(C(236, 130, 104), 114), "ur_blanket_b": _p_blanket(C(128, 168, 232), 115),
    "ur_flatstone": p_flatstone, "ur_cairn": p_cairn, "firefly_jar_table": p_jar_table, "root_heart": p_root_heart,
}
GLOWING = ("ur_glowmoss", "ur_glowcap")      # their tint goes UNDER the fixed part (white sparks on coloured moss)


def make_prop(name):
    """(base, tint or None, gloss or None, foot). The client draws base, then tint in the prop's own colour, then gloss."""
    b, t, foot = PROPS[name]()
    if name in GLOWING:
        blank = Board(b.w, b.h, 0)
        return blank.done(), grey(b.done()), t.done(), foot
    return b.done(), None if t is None else grey(t.done()), None, foot


# ------------------------------------------------------------------ small sprites laid over or beside things
def window_lit():
    """A small folk's window with someone home: laid over the door's own, centred."""
    b = Board(26, 26, 141)
    b.rays(13, 13, 4.6, AMBER, 2.4, 1., 60, .8)
    b.oval(13, 13, 3.5, 3.5, C(255, 186, 88))
    for i in range(26):
        a, q = b.r.uniform(0, 6.28), b.r.uniform(0, .9)
        b.cut(13 + 3.4 * q * np.cos(a), 13 + 3.4 * q * np.sin(a), a, 1.8, .5, C(255, 240, 190))
    b.cut(13, 13, 1.57, 7, .7, C(92, 52, 24))
    b.cut(13, 13, 0, 7, .7, C(92, 52, 24))
    return b.done()


def seed_cake():
    """On a leaf on the step. Foot (11, 13)."""
    b = Board(22, 16, 142)
    b.ink(11, 11, 9.4, 3.6)
    for u in np.linspace(-1, 1, 15):
        b.cut(11 + u * 6, 11.2 + (1 - u * u) * 1.2, .9 * u, 4.6, .42, GRASS * b.r.uniform(.6, 1))
    b.ink(11, 7.6, 6.2, 4.6)
    b.dome(11, 7.6, 5.7, 4.1, C(255, 200, 122), 1.35)
    for x, y in ((8.4, 6), (11.6, 4.8), (13.6, 7), (10.4, 8), (7.2, 8.4)):
        b.oval(x, y, .6, .45, C(255, 248, 214))
    return b.done()


def tiny_lantern():
    """A thimble lantern on a twig. Foot (6, 24)."""
    b = Board(24, 26, 143)
    b.rays(14, 12, 4, AMBER, 2.6, 1., 60, .8)
    b.tube([(6, 24), (5.6, 14), (6.4, 5), (10, 2.4), (14, 3.4)], .85, WOOD, halo=.4)
    b.poly([(10.6, 7), (17.4, 7), (17.4, 17), (10.6, 17)])
    b.oval(14, 12, 2.9, 4, C(255, 196, 96))
    b.oval(14, 12.6, 1.4, 2.4, C(255, 250, 220))
    for yy in (7.2, 16.8):
        b.cut(14, yy, 0, 8, .9, C(255, 216, 140))
    for s in (-1, 1):
        b.cut(14 + s * 3.3, 12, 1.57, 10, .55, C(255, 216, 140))
    b.cut(14, 5.2, 1.57, 3, .4, IRON)
    return b.done()


SPRITES = {"ur_window_lit": window_lit, "ur_seed_cake": seed_cake, "ur_tiny_lantern": tiny_lantern}

CAIRN_FW, CAIRN_FH, CAIRN_FOOT = 26, 38, (13, 32)
CAIRN_KINDS = ["river", "slate", "leaning", "mossy", "tall"]
CAIRN_STAGES = ["sprout", "leafy", "bud", "open", "wilted"]


def cairns():
    """A row per kind of cairn, a column per stage (the client's garden atlas)."""
    from PIL import Image
    warm, cool, green = C(236, 196, 168), STONE, C(176, 224, 206)
    ramps = {"river": [cool, warm, cool, green, warm], "slate": [SLATE] * 5, "leaning": [warm, cool, green, cool, warm],
             "mossy": [green, green, cool, green, cool], "tall": [cool, cool, warm, cool, green]}
    lean = {"leaning": 1., "tall": -.5}
    out = Image.new("RGBA", (CAIRN_FW * 5 * S, CAIRN_FH * 5 * S), (0, 0, 0, 0))
    for r, kind in enumerate(CAIRN_KINDS):
        for c, stage in enumerate(CAIRN_STAGES):
            b = Board(CAIRN_FW, CAIRN_FH, 150 + r)      # one seed a kind: a stone stays the same stone as it grows
            n = [2, 3, 4, 5, 5][c]
            y, top = float(CAIRN_FOOT[1]), (13., 10.)
            for i in range(n):
                rx = (7 if kind == "slate" else 6.2) - i * (.6 if kind == "slate" else .8)
                ry = (1.7 if kind == "slate" else 2.6 if kind == "tall" else 2.3) - i * .13
                x = CAIRN_FOOT[0] + lean.get(kind, 0) * i
                col = ramps[kind][i] * (C(.62, .95, .74) if stage == "wilted" and i % 2 == 0 else 1)
                b.stone(x, y, rx, ry, col, 1.15, .5)
                if (kind == "mossy" or stage == "wilted") and i in (0, 2):
                    b.moss(x - 1, y - ry * 1.7, rx * .55, MOSS, .2, .7)
                y -= ry * 1.75
                top = (x, y)
            if stage == "open":
                b.rays(top[0], top[1], 2.4, C(170, 255, 214), 3.4, 1., 40, .85)
                b.oval(top[0], top[1], 1.5, 1.2, C(226, 255, 236))
            b.poly([(20.6, 32.6), (20.6, 28), (21.4, 28), (21.4, 32.6)], WOOD * .7)
            b.poly([(18.6, 28.6), (18.8, 25.8), (23.2, 25.4), (23.4, 28.2)], CREAM)
            b.cut(21, 27, -.08, 3, .4, C(90, 70, 50))
            out.paste(b.done(), (c * CAIRN_FW * S, r * CAIRN_FH * S))
    return out


# ------------------------------------------------------------------ the way home
PORTAL_W, PORTAL_H, PORTAL_ANCHOR = 88, 100, 84      # the row that stands on the ground plane (origin + 8)
PORTAL_FRAMES = 8


def portal():
    """(ring of stones, the turning light: PORTAL_FRAMES side by side in grey, the light round it in white)."""
    from PIL import Image
    cx, cy = PORTAL_W / 2, PORTAL_ANCHOR - 8 - 18
    f = Board(PORTAL_W, PORTAL_H, 161)
    for i in range(15):
        a = np.pi * .72 + i / 14 * np.pi * 1.56
        f.stone(cx + 16.4 * np.cos(a), cy + 24.4 * np.sin(a) + 4.4, 4.8, 4.7, PORTAL_STONE, 1.1, .5)
    for dx, dy, rx, ry in ((-14, 29, 6.7, 4), (14, 29, 6.7, 4), (0, 30, 8, 3.7)):
        f.stone(cx + dx, cy + dy, rx, ry, PORTAL_STONE, 1.1, .5)
    f.tuft(cx - 21, cy + 30, 6, GRASS)
    f.tuft(cx + 22, cy + 30, 5, GRASS)
    f.tuft(cx - 7, cy + 31, 4, GRASS)
    swirl = Image.new("RGBA", (PORTAL_W * PORTAL_FRAMES * S, PORTAL_H * S), (0, 0, 0, 0))
    for k in range(PORTAL_FRAMES):       # the same cuts every frame; the light runs round through them
        b = Board(PORTAL_W, PORTAL_H, 162)
        b.ink(cx, cy, 13, 20)
        for i in range(640):
            a, q = b.r.random() * 6.283, np.sqrt(b.r.random())
            rx, ry = 11.6 * q, 18.8 * q
            sw = a + 2.6 * (1 - q)
            l, w = b.r.uniform(1.7, 5), b.r.uniform(.3, .63)
            v = .35 + .75 * (.5 + .5 * np.sin(2 * a + q * 7 - k / PORTAL_FRAMES * 6.283))
            b.cut(cx + rx * np.cos(a), cy + ry * np.sin(a), np.arctan2(18.8 * np.cos(a), -11.6 * np.sin(a)) + .55, l, w, WHITE * v)
        swirl.paste(b.done(), (k * PORTAL_W * S, 0))
    r = Board(PORTAL_W, PORTAL_H, 163)
    for i in range(330):
        a, q = r.r.random() * 6.283, r.r.uniform(1.18, 1.9)
        c, s = np.cos(a), np.sin(a)
        if cy + 28.6 * q * s < PORTAL_H - 2:
            r.cut(cx + 19.4 * q * c, cy + 28.6 * q * s, np.arctan2(28.6 * s, 19.4 * c), r.r.uniform(2, 6), r.r.uniform(.23, .47), WHITE, 255 * (1.02 - .42 * q) * .9)
    return f.done(), swirl, r.done()


# ------------------------------------------------------------------ the floor and the pools
def ground_tile():
    return cut_tile(768, 9600)


def pebble():
    """A cave pebble lying about to be picked up. Foot (8, 9)."""
    b = Board(16, 12, 171)
    b.stone(8, 9, 4.6, 3.3, C(214, 220, 240), 1.2, .5)
    b.oval(6.6, 5, .7, .6, C(190, 255, 220))
    return b.done()
