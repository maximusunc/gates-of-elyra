"""STEAMHOLLOW in ink wash: the bathhouse village the mist keeps rubbing out. Baked by tools/gen_steamhollow_ink.py.

Bright, on purpose: the mist is bare paper, the ink is spare, and colour is kept for what is warm (lanterns, lit
screens, maples) and for the hot water. Feet dissolve into the paper, the way a painter lets a tree stand in mist.
"""
import numpy as np
from ink import Sheet, INK, PAPER, K, S, noise, smooth, spline
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

PINE = (.27, .38, .38)
MOSS = (.52, .62, .50)
VERM = (.86, .24, .14)
GOLD = (.95, .66, .20)
AMBER = (1., .74, .34)
WOOD = (.70, .59, .49)
INDIGO = (.22, .30, .48)


# ---------------------------------------------------------------- trees (trunk sheet, crown sheet)
def trunk(w, h, seed, top, lean=0., wide=3.4, forks=()):
    s = Sheet(w, h, seed)
    cx, foot = w / 2, h - 6
    r = s.r
    pts = [(cx, foot + 1), (cx + r.normal(0, .7) + lean * .3, foot - (foot - top) * .4), (cx + lean, top)]
    fade = 1 - smooth(foot - 3, foot + 3, s.y) * .75          # the foot stands in mist
    c = spline(pts, 24)
    t = np.linspace(0, 1, 24)
    hw = wide * .5 * (1.25 - .75 * t + .8 * np.exp(-t * 14))
    N = np.array([[1., 0]])
    shape = np.concatenate([c + N * hw[:, None], (c - N * hw[:, None])[::-1]])
    m = s.poly(shape)
    s.body(m, fade=fade)
    s.wash(m, (.50, .43, .38), .75, rim=.6, rough=.15, soft=.2, fade=fade)
    s.brush(c[::3] + [hw.mean() * .62, 0], wide * .55, INK, .75, .55, (1., .8, .3))
    s.brush(c[::3] - [hw.mean() * .85, 0], .8, INK, .8, .35, (.9, .8, .3))
    for i in range(int(h / 9)):
        k = r.integers(3, 18)
        s.brush([c[k] + [-hw[k] * .3, 0], c[k] + [hw[k] * .5, r.uniform(-1.4, .4)]], .5, INK, .5, .2, solid=False)
    for (fx, fy, k) in forks:
        a = c[int(k * 23)]
        s.brush([a, ((a[0] + fx) / 2 + r.normal(0, .8), (a[1] + fy) / 2 + 1.2), (fx, fy)], wide * .55, INK, .75, .3, (1., .7, .3))
    for i in range(6):                                          # a few tufts at the foot
        x = cx + r.uniform(-7, 7)
        s.brush([(x, foot + 2), (x + r.normal(0, 1), foot - r.uniform(1, 3.5))], .7, INK, .4, .2, (1, .7, .1))
    return s


def cedar(seed, w=48, h=70):
    """Tiers of needles, each laid with the side of a loaded brush: dark along the bough, running out below it."""
    t = trunk(w, h, seed, 8, wide=3.)
    s = Sheet(w, h, seed + 50)
    r = s.r
    cx, y0, y1 = w / 2, 5., h - 19.
    tiers = 7
    for i in range(tiers - 1, -1, -1):                          # from the bottom up: the upper boughs lie over the lower
        k = (i + .5) / tiers
        y = y0 + (y1 - y0) * k ** .95
        half = 3. + (w * .5 - 5.) * k ** .82
        for side in (-1, 1):
            hw = half * r.uniform(.78, 1.05)
            tip = (cx + side * hw, y + 4. + hw * .20)
            mid = (cx + side * hw * .55, y + 1.0 + hw * .02)
            low = 4.2 + 2.6 * k
            shape = np.concatenate([spline([(cx - side * 1.5, y - 2.6), mid, tip], 14),
                                    spline([tip, (cx + side * hw * .55, y + low + 1.2), (cx - side * 1.5, y + low)], 14)])
            m = s.rough(s.poly(shape), .55)
            down = 1 - smooth(y + 1., y + low + 3., s.y - np.abs(s.x - cx) * .22)
            s.body(m, .96, fade=.35 + .65 * down)
            s.wash(m, PINE, .58, rim=.2, rough=0, fade=.04 + .96 * down, soft=.7, blot=1.3)
            s.brush([(cx, y - 1.6), (mid[0], mid[1] - .5), tip], 3., (.16, .20, .22), .8, .55, (.8, 1., .2))
            for q in range(int(4 + hw * .5)):                    # needles: quick touches hanging off the bough
                u = r.uniform(.1, 1.)
                x = cx + side * hw * u
                yy = y + 1. + hw * u * u * .20 + r.uniform(0, 2.2)
                s.brush([(x, yy), (x + side * r.uniform(.4, 1.6), yy + r.uniform(1.6, 3.8))], .75, (.13, .19, .20), .62, .3, (1, .8, .1))
    s.brush([(cx, 9), (cx + .3, 1.5)], 1.6, INK, .8, .2, (1, .7, .1))
    return t, s


def blobs(r, w, h, n, y0, y1, rx=(7, 12)):
    out = []
    for i in range(n):
        a = 2 * np.pi * i / n + r.uniform(-.3, .3)
        d = r.uniform(.45, .95)
        rr = r.uniform(*rx)
        out.append((w / 2 + np.cos(a) * d * (w * .5 - rx[1]), (y0 + y1) / 2 + np.sin(a) * d * (y1 - y0) * .32, rr, rr * r.uniform(.62, .8)))
    return sorted(out, key=lambda b: b[1])


def leafy(seed, w, h, cols, dens=.6, dots=150, dot=(1.9, 1.25), wide=4., pale=1.):
    """A broadleaf: loose pools of colour run together while wet, and the leaves dotted over them with a small brush."""
    r = np.random.default_rng(seed)
    y0, y1 = 4., h * .66
    bl = blobs(r, w, h, 7, y0, y1)
    bl.append((w / 2, (y0 + y1) / 2, 11., 8.5))
    forks = [(b[0], b[1] + 3, .55 + .3 * r.random()) for b in bl[:5]]
    t = trunk(w, h, seed, h * .42, lean=r.normal(0, 1.5), wide=wide, forks=forks)
    s = Sheet(w, h, seed + 50)
    r = s.r
    all_ = np.zeros(s.shape)
    for b in bl:
        m = s.rough(s.oval(*b), .9)
        all_ = np.maximum(all_, m)
    s.body(all_, .92, soft=.5, fade=1 - .55 * smooth(y1 - 5, y1 + 6, s.y))
    for i, b in enumerate(bl):
        m = s.oval(*b)
        light = .55 + .75 * smooth(-1.1, .9, (s.x - b[0]) / b[2] * .6 + (s.y - b[1]) / b[3] * .8)
        s.wash(m, cols[i % len(cols)], dens * r.uniform(.7, 1.1), rim=.45, rough=.9, soft=.7, fade=light)
    for i in range(dots):
        b = bl[r.integers(len(bl))]
        a, d = r.uniform(0, 2 * np.pi), np.sqrt(r.random()) * 1.12
        x, y = b[0] + np.cos(a) * d * b[2], b[1] + np.sin(a) * d * b[3]
        low = np.clip((y - b[1]) / b[3] * .5 + .5, 0, 1)
        c = np.array(cols[r.integers(len(cols))]) * (.95 - .30 * low * pale)
        s.dab(x, y, dot[0] * r.uniform(.8, 1.5), dot[1] * r.uniform(.8, 1.3), r.uniform(-.4, 1.2), c, (.45 + .55 * low) * r.uniform(.7, 1.15))
    for i in range(int(dots * .10)):                              # and a few of nearly black, in the hollows
        b = bl[r.integers(len(bl))]
        x, y = b[0] + r.uniform(-.8, .8) * b[2], b[1] + r.uniform(.3, 1.) * b[3]
        s.dab(x, y, 2., 1.1, r.uniform(-.4, 1.2), INK, .55 * pale)
    return t, s


def willow(seed, w=70, h=70):
    r = np.random.default_rng(seed)
    bl = blobs(r, w, h, 5, 4, 30, (8, 12))
    t = trunk(w, h, seed, 20, lean=r.normal(0, 3), wide=4.4, forks=[(b[0], b[1] + 2, .75) for b in bl])
    s = Sheet(w, h, seed + 50)
    r = s.r
    m = np.zeros(s.shape)
    for b in bl:
        m = np.maximum(m, s.oval(*b))
    s.body(s.rough(m, .9), .75, soft=.8)
    s.wash(m, (.58, .68, .52), .42, rim=.4, rough=1., soft=.8)
    for i in range(74):                                          # the hanging boughs: long, thin, let go at the end
        u = r.uniform(-1, 1)
        x = w / 2 + u * (w * .5 - 7)
        y = 7 + 11 * u * u + r.uniform(-3, 6)
        l = r.uniform(14, 34) * (1 - .25 * abs(u))
        d = np.sign(u) * r.uniform(1, 5)
        col = (.34, .44, .34) if r.random() < .7 else (.22, .28, .26)
        path = [(x - d * .6, y - 3), (x + d * .4, y + l * .35), (x + d * .6 + r.normal(0, .8), y + l)]
        s.brush(path, .75, col, r.uniform(.35, .8), .35, (.6, 1., .2))
        for q in range(int(l / 4)):
            p = spline(path, 12)[r.integers(3, 12)]
            s.dab(p[0] + r.normal(0, .7), p[1], 2., .8, 1.57 + r.normal(0, .5), col, .55)
    return t, s


# ---------------------------------------------------------------- bathhouses
def bathhouse(spec, seed):
    """One picture of a whole bathhouse, its front's foot 12 px above the picture's bottom edge."""
    bw, wall_h = spec["rect"][2], spec["h"]
    roof_h = min(48., max(18., np.floor(spec["rect"][3] * .5 / 6) * 6)) + 8
    mx, my = 22, 12
    s = Sheet(bw + mx * 2, my + wall_h + roof_h + 16, seed)
    r = s.r
    L, R_, cx = mx, mx + bw, mx + bw / 2
    F = s.h - my                                                  # the ground line
    E = F - wall_h                                                # the eaves
    T = E - roof_h                                                # the ridge
    curtain = np.array(spec["curtain"])
    curtain = tuple(np.clip(curtain * 1.05, .08, 1))
    glow = AMBER

    # a stain of shade on the ground, then the wall: plaster is bare paper, timber a pale brown wash
    fade = 1 - smooth(F - 1, F + 7, s.y)
    s.wash(s.poly([(L - 5, F - 2), (R_ + 9, F - 2), (R_ + 5, F + 5), (L, F + 5)]), (.45, .47, .52), .5, rim=0, rough=.8, soft=1.4)
    s.a = np.maximum(s.a, np.clip(s.ab.mean(-1) * 1.6, 0, .8) * fade)
    wall = s.poly([(L, E - 2), (R_, E - 2), (R_, F), (L, F)])
    s.body(wall)
    s.wash(wall, (.80, .74, .66), .30, rim=.5, rough=.2, blot=1.9)
    s.wash(s.poly([(L, E - 2), (R_, E - 2), (R_, E + 9), (L, E + 9)]), (.38, .36, .42), .75, rim=0, rough=.3, soft=1.6, fade=1 - smooth(E + 2, E + 12, s.y))
    dado = s.poly([(L, F - 11), (R_, F - 11), (R_, F), (L, F)])    # boards along the foot
    s.wash(dado, (.55, .50, .47), .5, rim=.2, rough=.1, blot=1.6, fade=1 - .7 * smooth(F - 9, F + 1, s.y))
    for x in np.arange(L + 4, R_, 5.2):
        s.brush([(x + r.normal(0, .4), F - 11), (x + r.normal(0, .3), F - r.uniform(1, 5))], .5, INK, .42, .35, (.8, 1, .3))

    door = 15.
    def timber(a, b, w=1.8, d=.85):
        s.brush([a, ((a[0] + b[0]) / 2 + r.normal(0, .25), (a[1] + b[1]) / 2 + r.normal(0, .2)), b], w, (.24, .19, .18), d, .3, (1.1, .95, .8), wob=.08)

    # the lit screens: the warmest thing on the page
    def screen(x, y, w, h):
        m = s.poly([(x - w, y - h), (x + w, y - h), (x + w, y + h), (x - w, y + h)])
        s.ab *= (1 - ndi.gaussian_filter(m, .15 * K))[..., None]
        halo = ndi.gaussian_filter(m, 3.2 * K)
        s.wash(m, glow, .62, rim=.7, rough=.12, soft=.2, blot=1.5)
        s.wash(m, (1., .56, .26), .34, rim=0, rough=0, soft=.4, fade=smooth(y - h * .4, y + h * 1.2, s.y))
        s.lay(halo * .55 * (1 - m), (1., .70, .40))
        for q in (-.5, 0, .5):
            s.brush([(x + w * q, y - h), (x + w * q, y + h)], .55, (.24, .19, .18), .75, .2, (1, 1, 1))
        for q in (-.33, .33):
            s.brush([(x - w, y + h * q), (x + w, y + h * q)], .55, (.24, .19, .18), .7, .2, (1, 1, 1))
        for a, b in (((x - w, y - h), (x + w, y - h)), ((x - w, y + h), (x + w, y + h)), ((x - w, y - h), (x - w, y + h)), ((x + w, y - h), (x + w, y + h))):
            timber(a, b, 1.3)
        timber((x - w - 2, y + h + 1.6), (x + w + 2, y + h + 1.6), 1.6)

    flank = bw / 2 - door - 6
    n = max(1, int(flank / 27))
    for side in (-1, 1):
        for i in range(n):
            screen(cx + side * (door + 6 + flank * (i + .5) / n), F - 25, min(9., flank / n * .36), 9.5)
    if wall_h >= 62:
        for i in range(max(2, int(bw / 32))):
            k = max(2, int(bw / 32))
            screen(L + bw * (i + .5) / k, E + 14, 6.5, 4.6)
        timber((L, F - 40), (R_, F - 40.4), 1.6)
    for x in [L + 1, R_ - 1, cx - door, cx + door]:
        timber((x, E), (x, F + .5), 2.6)
    timber((L, F - 11.5), (cx - door, F - 11.5), 1.1, .7)
    timber((cx + door, F - 11.5), (R_, F - 11.5), 1.1, .7)
    timber((L - 1, F), (R_ + 1, F), 1.8, .75)

    # the doorway, warm and dark inside, and the noren
    hole = s.poly([(cx - door + 1, F - 36), (cx + door - 1, F - 36), (cx + door - 1, F), (cx - door + 1, F)])
    s.wash(hole, (.72, .44, .26), .9, rim=.2, rough=.05, soft=.2)
    s.wash(hole, INK, .55, rim=0, rough=.05, soft=.4, fade=1 - smooth(F - 30, F - 2, s.y))
    timber((cx - door - 3, F - 36), (cx + door + 3, F - 36.6), 2.6)
    pw = (door * 2 - 3) / 4
    for i in range(4):
        x = cx - door + 1.5 + pw * i
        drop = 19 + r.uniform(-.5, .8)
        m = s.poly([(x + .3, F - 35), (x + pw - .3, F - 35), (x + pw - .1, F - 35 + drop), (x + .2, F - 35 + drop + r.uniform(-.6, .6))])
        s.ab *= (1 - ndi.gaussian_filter(m, .12 * K))[..., None]
        s.wash(m, tuple(np.array(curtain) * .8 + .12), .85, rim=.7, rough=.12, soft=.18, blot=1.2)
        s.brush([(x + pw * .5, F - 32), (x + pw * .42, F - 35 + drop - 2)], .8, INK, .3, .5, solid=False)
    m = s.oval(cx, F - 26, 4.2, 4.2)
    s.ab *= (1 - .92 * ndi.gaussian_filter(m, .15 * K))[..., None]
    s.brush([(cx - 2.2, F - 25), (cx - .4, F - 28.4), (cx + 1.8, F - 27), (cx + 1.2, F - 24.4), (cx - .8, F - 24.6)], .9, VERM, .95, .15)
    s.wash(s.poly([(cx - door - 5, F - .5), (cx + door + 5, F - .5), (cx + door + 7, F + 3.4), (cx - door - 7, F + 3.4)]), (.60, .60, .62), .5, rim=.8, rough=.2)
    s.body(s.poly([(cx - door - 5, F - .5), (cx + door + 5, F - .5), (cx + door + 7, F + 3.4), (cx - door - 7, F + 3.4)]))

    # the roof: one big loaded brush, its eaves turned up at the ends, with the tiles in dry strokes
    out = 11.
    eave = spline([(L - out, E - 3.5), (L - out * .3, E + 2.2), (cx, E + 3.6), (R_ + out * .3, E + 2.2), (R_ + out, E - 3.5)], 40)
    ridge = spline([(R_ - 9, T - 2.6), (cx, T + 1.4), (L + 9, T - 2.6)], 24)
    roof = s.poly(np.concatenate([eave, spline([(R_ + out, E - 3.5), (R_ - 1, E - roof_h * .45), (R_ - 9, T - 2.6)], 14), ridge,
                                  spline([(L + 9, T - 2.6), (L + 1, E - roof_h * .45), (L - out, E - 3.5)], 14)]))
    s.body(roof)
    s.ab *= (1 - ndi.gaussian_filter(roof, .15 * K))[..., None]
    tint = np.clip(np.array(spec["roof"]) * 1.05, .1, 1)
    tint = tint * .55 + .24
    drift = (s.blot - .5) * 26
    s.wash(roof, tint, .74, rim=.3, rough=.3, blot=1.2, fade=.10 + 1.05 * smooth(T + 4, E, s.y + drift))
    s.wash(roof, INK, .42, rim=.1, rough=.3, blot=1.4, soft=.8, fade=smooth(E - roof_h * .5, E + 3, s.y + drift * .7))
    k = int(bw / 9.5)
    for i in range(k + 1):                                        # the runs of tile, ridge to eave
        u = (i + r.normal(0, .06)) / k
        a = np.array([L + 9 + (bw - 18) * u, T + 1.5 - 3. * abs(u * 2 - 1) ** 2])
        b = np.array([L - out + (bw + out * 2) * u, E + 2.6 - 5.5 * abs(u * 2 - 1) ** 4])
        mid = a * .48 + b * .52 + [(u - .5) * -5, 1.0]
        if r.random() < .22:
            a = a * .5 + mid * .5
        s.brush([a, mid, b], r.uniform(1.3, 2.4), INK, r.uniform(.30, .72), r.uniform(.6, 1.), (.4, .8, 1.2), solid=False)
    for i in range(int(bw / 12)):                                 # a few courses of tile, broken
        y = T + 4 + (E - T - 5) * r.random() ** .8
        x = L + r.uniform(0, bw)
        s.brush([(x - 3, y), (x, y + .8), (x + 3, y)], .6, INK, .4, .3, solid=False)
    s.brush(eave[::3], 4.4, (.16, .17, .21), .95, .35, (.6, 1.1, .5), wob=.10)
    s.brush(eave[::3] + [0, 2.6], 1.2, (.40, .30, .24), .7, .4, (.7, 1., .7), solid=False)
    s.brush(ridge[::3] + [0, -.6], 5., INK, 1., .45, (1.2, .9, .8), wob=.12)
    for sx, x in ((-1, L + 9), (1, R_ - 9)):                      # the ridge's horns
        s.brush([(x - sx * 3, T - 1.4), (x + sx * 1.5, T - 3.6), (x + sx * 3.8, T - 7.)], 3., INK, 1., .15, (1., .9, .2))
    if spec.get("chimney"):
        x = cx + bw * .275
        y = E - roof_h * .55
        m = s.poly([(x - 6, y - 14), (x + 6, y - 14), (x + 6.5, y + 3), (x - 6.5, y + 3)])
        s.body(m)
        s.ab *= (1 - ndi.gaussian_filter(m, .12 * K))[..., None]
        s.wash(m, (.50, .49, .52), .7, rim=.7, rough=.2, blot=1.4)
        s.brush([(x + 4, y - 13), (x + 4.5, y + 2)], 3., INK, .5, .6, (1, 1, 1), solid=False)
        s.brush([(x - 7.5, y - 14), (x + 7.5, y - 14.3)], 2.6, INK, .9, .2, (1, 1, 1))
    lantern(s, cx + door + 7.5, F - 27, 1.15)
    s.brush([(cx + door + 1, F - 38), (cx + door + 8.5, F - 38.4)], 1.4, INK, .85, .2, (1, 1, .8))
    s.brush([(cx + door + 7.5, F - 38), (cx + door + 7.5, F - 34)], .5, INK, .8, .1, (1, 1, 1))
    return s


def lantern(s, x, y, k=1., col=VERM):
    """A round paper lantern lit from inside: palest at its heart, ribbed, capped in black."""
    m = s.oval(x, y, 4.4 * k, 5.4 * k)
    s.body(m)
    s.ab *= (1 - ndi.gaussian_filter(m, .12 * K))[..., None]
    d = np.hypot((s.x - x) / (4.4 * k), (s.y - y - 1. * k) / (5.4 * k))
    s.wash(m, AMBER, .8, rim=.1, rough=.05, soft=.15, blot=.3)
    s.wash(m, col, 1.15, rim=.5, rough=.05, soft=.15, blot=.5, fade=.12 + .95 * smooth(.25, .95, d))
    for q in (-.55, -.1, .35):
        hw = 4.2 * k * np.sqrt(1 - q * q)
        s.brush([(x - hw, y + q * 5.4 * k - .4), (x, y + q * 5.4 * k + .5), (x + hw, y + q * 5.4 * k - .4)], .4, (.50, .14, .10), .7, .2, (1, .8, 1), solid=False)
    s.brush([(x - 2.5 * k, y - 5.4 * k), (x + 2.5 * k, y - 5.4 * k)], 1.6 * k, INK, 1., .1, (1, 1, 1))
    s.brush([(x - 2.2 * k, y + 5.4 * k), (x + 2.2 * k, y + 5.4 * k)], 1.4 * k, INK, 1., .1, (1, 1, 1))
    s.brush([(x, y + 6 * k), (x + .3, y + 8.6 * k)], .8, col, .8, .2, (1, .8, .3))


# ---------------------------------------------------------------- small things (feet 8 px above the bottom edge)
def _ground(s, x, y, rx, ry=2.):
    m = s.oval(x, y, rx, ry)
    before = s.ab.copy()
    s.wash(m, (.45, .47, .52), .55, rim=0, rough=.5, soft=1.)
    s.a = np.maximum(s.a, np.clip((s.ab - before).mean(-1) * 1.5, 0, .75))


def post_lantern():
    s = Sheet(30, 50, 301)
    f = 42.
    _ground(s, 13, f + .5, 6)
    s.brush([(11.5, f + 1), (11.2, f - 14), (11.6, f - 33)], 2.3, (.22, .18, .18), .95, .25, (1.2, .9, .9), wob=.06)
    s.brush([(8.5, f - 30.5), (14, f - 31.6), (22.5, f - 31)], 1.9, (.22, .18, .18), .95, .25, (.8, 1., .6))
    s.brush([(11.5, f - 24), (16.5, f - 30.6)], 1., (.22, .18, .18), .8, .3)
    s.brush([(18.5, f - 31), (18.5, f - 26)], .5, INK, .8, .1, (1, 1, 1))
    lantern(s, 18.5, f - 19.5, 1.12)
    for i in range(5):
        x = 11.5 + s.r.uniform(-4, 4)
        s.brush([(x, f + 1.5), (x + s.r.normal(0, 1), f - s.r.uniform(1.5, 4))], .7, (.25, .33, .28), .6, .2, (1, .7, .1))
    return s


def stone_lantern():
    s = Sheet(26, 42, 302)
    f = 34.
    _ground(s, 13, f + .5, 8)
    st = (.56, .57, .60)
    for pts in ([(8, f), (18, f), (17, f - 3), (9, f - 3)], [(11, f - 3), (15, f - 3), (14.6, f - 12), (11.4, f - 12)],
                [(8.5, f - 12), (17.5, f - 12), (16.5, f - 14.5), (9.5, f - 14.5)], [(9.8, f - 14.5), (16.2, f - 14.5), (16, f - 20.5), (10, f - 20.5)],
                [(5.5, f - 20), (20.5, f - 20), (16, f - 25), (13, f - 26), (10, f - 25)]):
        m = s.poly(pts)
        s.body(s.rough(m, .15))
        s.wash(m, st, .62, rim=.9, rough=.15, blot=1.3, soft=.2)
        P = np.array(pts + pts[:1], float)
        s.brush([P[1], P[2]], 1.2, INK, .75, .35, (1, 1, .8))
        s.brush([P[0], P[1]], .8, INK, .7, .3, (1, .8, .8))
    s.brush([(5.5, f - 20.4), (13, f - 19.6), (20.5, f - 20.4)], 1.8, INK, .85, .3, (.5, 1., .5))
    s.brush([(13, f - 25.5), (13, f - 29)], 2., INK, .75, .2, (1, 1, .3))
    m = s.poly([(11.4, f - 19.4), (14.6, f - 19.4), (14.6, f - 15.6), (11.4, f - 15.6)])
    s.wash(m, INK, .8, rim=.2, rough=.05, soft=.15)
    return s


def bench():
    s = Sheet(40, 24, 303)
    f = 16.
    _ground(s, 20, f + .5, 15)
    for x in (8, 32):
        s.brush([(x, f - 6), (x, f + .8)], 2.2, (.24, .19, .18), .9, .2, (1, 1, 1))
    m = s.poly([(4, f - 9.5), (36, f - 9.5), (37, f - 5.5), (3, f - 5.5)])
    s.body(m)
    s.wash(m, WOOD, .7, rim=.5, rough=.12)
    s.brush([(3, f - 5), (20, f - 4.6), (37, f - 5)], 1.8, (.24, .19, .18), .95, .25, (1, 1, .9))
    s.brush([(4, f - 9.6), (20, f - 9.9), (36, f - 9.6)], .7, INK, .7, .3, (1, .8, .8))
    s.brush([(6, f - 7.4), (34, f - 7.6)], .5, INK, .5, .5, solid=False)
    return s


def tub(seed, big=False):
    s = Sheet(22, 22, seed)
    f = 14.
    _ground(s, 11, f + .3, 7)
    m = s.poly([(5, f - 9), (17, f - 9), (16, f), (6, f)])
    s.body(m)
    s.wash(m, WOOD, .75, rim=.6, rough=.12)
    for x in (7.6, 10, 12.4, 14.6):
        s.brush([(x, f - 8.4), (11 + (x - 11) * .9, f - .6)], .45, INK, .55, .3, (1, 1, .7), solid=False)
    s.brush([(5.6, f - 3), (11, f - 2.2), (16.4, f - 3)], 1., INK, .8, .25, (1, 1, 1))
    top = s.oval(11, f - 9, 6.2, 2.1)
    s.body(top)
    s.ab *= (1 - ndi.gaussian_filter(top, .1 * K))[..., None]
    s.wash(top, (.62, .80, .80) if not big else WOOD, .7, rim=.5, rough=.05, soft=.15)
    t = np.linspace(0, 2 * np.pi, 16)
    s.brush(np.stack([11 + 6.2 * np.cos(t), f - 9 + 2.1 * np.sin(t)], 1), .9, INK, .85, .2, (1, 1, 1))
    return s


def board():
    s = Sheet(28, 38, 306)
    f = 30.
    _ground(s, 14, f + .5, 9)
    for x in (7.5, 20.5):
        s.brush([(x, f - 24), (x, f + 1)], 1.9, (.24, .19, .18), .95, .2, (1, 1, 1))
    m = s.poly([(5, f - 21), (23, f - 21), (23, f - 9), (5, f - 9)])
    s.body(m)
    s.ab *= (1 - ndi.gaussian_filter(m, .1 * K))[..., None]
    s.wash(m, (.90, .80, .62), .5, rim=.7, rough=.1)
    for i, x in enumerate((8.5, 12, 15.5, 19)):                    # a hand's worth of writing (no real words)
        for q in range(4 - i % 2):
            y = f - 19 + q * 2.5
            s.brush([(x - .8, y), (x + .9, y + s.r.uniform(-.6, 1.2)), (x + s.r.uniform(-.5, .5), y + 1.5)], .55, INK, .8, .1, solid=False)
    s.brush([(2, f - 22), (14, f - 26.5), (26, f - 22)], 2.6, INK, .95, .25, (.6, 1.1, .6))
    return s


def mossrock(seed=307):
    s = Sheet(32, 26, seed)
    f = 18.
    _ground(s, 16, f, 12, 2.4)
    P = [(5, f), (6, f - 6), (11, f - 11), (19, f - 10.4), (25, f - 6), (27, f)]
    m = s.poly(P)
    s.body(m)
    s.wash(m, (.55, .57, .61), .6, rim=.7, rough=.3, blot=1.6)
    s.wash(m, MOSS, .8, rim=0, rough=.3, soft=.8, fade=1 - smooth(f - 9, f - 4, s.y))
    s.brush([(5, f), (5.6, f - 6), (11, f - 11), (18, f - 10.8), (25, f - 6)], 1.4, INK, .85, .4, (.6, 1., .4))
    s.brush([(27, f - .5), (22, f + .4), (8, f + .2)], 2.2, INK, .7, .55, (1, .8, .2))
    for a in ([(12, f - 8), (14, f - 4), (13, f - 1)], [(19, f - 8), (20, f - 4)], [(9, f - 5), (10, f - 2)]):
        s.brush(a, 1.6, INK, .45, .8, solid=False)
    for i in range(9):
        s.dab(9 + s.r.uniform(0, 14), f - 9.5 + s.r.uniform(0, 3), 1.4, 1., .3, (.26, .36, .28), .7)
    return s


def bush(seed, red=False):
    s = Sheet(34, 24, seed)
    r = s.r
    f = 19.
    for i in range(34):
        x = 17 + r.normal(0, 5)
        a = (x - 17) * .11 + r.normal(0, .12)
        l = r.uniform(6, 15)
        col = (.24, .34, .30) if r.random() < .65 else (.40, .50, .38)
        s.brush([(17 + (x - 17) * .5, f), (x, f - l * .6), (x + np.sin(a) * l * .8, f - l * np.cos(a) + abs(a) * 3)], 1.1, col, r.uniform(.4, .9), .3, (.7, 1., .1))
    return s


# ---------------------------------------------------------------- the great trees (feet 6 px above the bottom edge)
def great_leafy(seed, cols, w=140, h=136):
    """The landmark maple: one old trunk that divides, and crowns of colour run together above it."""
    r = np.random.default_rng(seed)
    bl = [(w * .5, 26, 27, 19), (w * .27, 44, 24, 17), (w * .73, 42, 25, 17), (w * .16, 62, 17, 12), (w * .84, 62, 18, 12),
          (w * .42, 56, 23, 15), (w * .62, 58, 22, 14)]
    t = trunk(w, h, seed, h * .50, lean=3., wide=13., forks=[(b[0], b[1] + 5, .62 + .06 * i) for i, b in enumerate(bl)])
    return _crown(seed, w, h, bl, cols, 760, t)


def _crown(seed, w, h, bl, cols, dots, t):
    s = Sheet(w, h, seed + 50)
    r = s.r
    all_ = np.zeros(s.shape)
    for b in bl:
        all_ = np.maximum(all_, s.rough(s.oval(*b), 1.4))
    s.body(all_, .92, soft=.6, fade=1 - .5 * smooth(66, 80, s.y))
    for i, b in enumerate(bl):
        light = .5 + .8 * smooth(-1.1, .9, (s.x - b[0]) / b[2] * .6 + (s.y - b[1]) / b[3] * .8)
        s.wash(s.oval(*b), cols[i % len(cols)], .55 * r.uniform(.75, 1.1), rim=.4, rough=1.4, soft=1., fade=light)
    for i in range(dots):
        b = bl[r.integers(len(bl))]
        a, d = r.uniform(0, 2 * np.pi), np.sqrt(r.random()) * 1.1
        x, y = b[0] + np.cos(a) * d * b[2], b[1] + np.sin(a) * d * b[3]
        low = np.clip((y - b[1]) / b[3] * .5 + .5, 0, 1)
        dark = r.random() < .10 and low > .5
        c = INK if dark else np.array(cols[r.integers(len(cols))]) * (.95 - .32 * low)
        s.dab(x, y, 2.3 * r.uniform(.8, 1.6), 1.5 * r.uniform(.8, 1.3), r.uniform(-.4, 1.2), c, (.45 + .55 * low) * r.uniform(.7, 1.15) * (.6 if dark else 1))
    return t, s


def great_willow(seed, w=140, h=136):
    r = np.random.default_rng(seed)
    bl = [(w * .5, 24, 28, 17), (w * .26, 34, 22, 14), (w * .74, 34, 22, 14), (w * .40, 40, 22, 13), (w * .62, 40, 22, 13)]
    t = trunk(w, h, seed, h * .34, lean=-4., wide=12., forks=[(b[0], b[1] + 4, .66 + .06 * i) for i, b in enumerate(bl)])
    s = Sheet(w, h, seed + 50)
    r = s.r
    m = np.zeros(s.shape)
    for b in bl:
        m = np.maximum(m, s.oval(*b))
    s.body(s.rough(m, 1.4), .75, soft=1.2)
    s.wash(m, (.58, .68, .52), .42, rim=.4, rough=1.5, soft=1.2)
    for i in range(210):
        u = r.uniform(-1, 1)
        x = w / 2 + u * (w * .5 - 11)
        y = 12 + 22 * u * u + r.uniform(-6, 16)
        l = r.uniform(24, 62) * (1 - .3 * abs(u))
        d = np.sign(u) * r.uniform(1, 7)
        col = (.34, .44, .34) if r.random() < .7 else (.22, .28, .26)
        path = [(x - d * .6, y - 4), (x + d * .4, y + l * .35), (x + d * .6 + r.normal(0, 1.2), y + l)]
        s.brush(path, .85, col, r.uniform(.35, .8), .35, (.6, 1., .2))
        c = spline(path, 20)
        for q in range(int(l / 4)):
            p = c[r.integers(4, 20)]
            s.dab(p[0] + r.normal(0, .8), p[1], 2.2, .85, 1.57 + r.normal(0, .5), col, .55)
    return t, s


# ---------------------------------------------------------------- more small things
DARKWOOD = (.24, .19, .18)
BRONZE = (.80, .60, .32)


def jizo():
    s = Sheet(24, 32, 330)
    f = 24.
    _ground(s, 12, f + .3, 7)
    st = (.58, .59, .62)
    robe = s.poly(spline([(6.5, f), (7.4, f - 7), (12, f - 11), (16.6, f - 7), (17.5, f)], 24))
    head = s.oval(12, f - 14, 4.1, 4.3)
    for m in (robe, head):
        s.body(m)
        s.ab *= (1 - ndi.gaussian_filter(m, .1 * K))[..., None]
        s.wash(m, st, .5, rim=.8, rough=.12, blot=1.3)
    s.wash(robe, MOSS, .8, rim=0, rough=.2, soft=.8, fade=smooth(f - 5, f, s.y))
    s.brush([(6.5, f), (7.2, f - 7), (9.4, f - 10)], 1.2, INK, .8, .3, (1, .9, .4))
    s.brush([(17.5, f), (16.8, f - 7), (14.6, f - 10)], 1.6, INK, .85, .3, (1.1, .9, .4))
    t = np.linspace(-.6, 3.7, 14)
    s.brush(np.stack([12 + 4.2 * np.cos(t), f - 14 + 4.4 * np.sin(t)], 1), 1.1, INK, .8, .25, (.4, 1., .4))
    bib = s.poly([(8, f - 9.6), (16, f - 9.6), (15, f - 5), (12, f - 3.6), (9, f - 5)])
    s.ab *= (1 - ndi.gaussian_filter(bib, .12 * K))[..., None]
    s.wash(bib, VERM, 1., rim=.6, rough=.15)
    for x in (10.3, 13.7):                                        # eyes shut, smiling
        s.brush([(x - 1, f - 14.3), (x, f - 13.8), (x + 1, f - 14.3)], .5, INK, .85, .1, solid=False)
    s.brush([(11.2, f - 12), (12, f - 11.7), (12.8, f - 12)], .4, INK, .8, .1, solid=False)
    s.brush([(6, f + .3), (12, f + .8), (18, f + .3)], 1.5, INK, .7, .5, (.8, 1, .5))
    return s


def towel_rack():
    s = Sheet(42, 40, 331)
    f = 32.
    _ground(s, 21, f + .4, 17)
    for x in (6, 36):
        s.brush([(x, f - 25), (x + .3, f - 10), (x, f + 1)], 2.3, DARKWOOD, .95, .25, (1, 1, 1.1))
        s.brush([(x - 3.5, f + 1), (x + 3.5, f + .6)], 1.9, DARKWOOD, .9, .2)
    for x0, w, l, col in ((9.5, 6.8, 17, None), (17.4, 7.4, 14.5, INDIGO), (26, 7, 18, None)):
        m = s.poly(np.concatenate([[(x0, f - 23), (x0 + w, f - 23)], spline([(x0 + w - .2, f - 23 + l), (x0 + w * .5, f - 22.2 + l), (x0 + .4, f - 23.4 + l)], 8)]))
        s.body(m)
        s.ab *= (1 - ndi.gaussian_filter(m, .1 * K))[..., None]
        if col is None:
            s.wash(m, (.80, .80, .82), .4, rim=1.2, rough=.12, blot=1.5)
            s.brush([(x0 + .6, f - 26 + l), (x0 + w - .6, f - 26 + l)], 1.1, (.36, .46, .66), .7, .2, (1, 1, 1), solid=False)
        else:
            s.wash(m, col, .9, rim=.6, rough=.12, blot=1.3)
        for q in (.3, .65):
            s.brush([(x0 + w * q, f - 21), (x0 + w * q + .3, f - 26 + l)], .5, INK, .35, .5, solid=False)
        s.brush([(x0 + w, f - 22), (x0 + w - .1, f - 23.6 + l)], .6, INK, .6, .3, (1, .8, .6))
        s.brush([(x0, f - 22), (x0 + .4, f - 23.8 + l)], .5, INK, .5, .3, (1, .8, .6))
    s.brush([(2.5, f - 23.6), (21, f - 24.4), (39.5, f - 23.6)], 2.4, DARKWOOD, .95, .25, (.8, 1., .8), wob=.06)
    return s


def steam_vent():
    s = Sheet(28, 22, 332)
    f = 14.
    _ground(s, 14, f - 1, 10, 3)
    m = s.rough(s.oval(14, f - 2, 7, 2.7), .5)
    s.body(m)
    s.wash(m, INK, .95, rim=.2, rough=.1)
    for x, y, rx, ry in ((5.6, f - 2, 3.4, 2.7), (9, f + 1, 3.6, 2.6), (16, f + 1.6, 4, 2.5), (22, f - .6, 3.4, 3), (19, f - 5, 3, 2.2), (10, f - 5, 3.2, 2.1)):
        q = s.rough(s.oval(x, y, rx, ry), .2)
        s.body(q)
        s.ab *= (1 - ndi.gaussian_filter(q, .1 * K))[..., None]
        s.wash(q, (.60, .61, .64), .5, rim=.9, rough=.1, blot=1.4)
        s.brush([(x - rx, y + .4), (x, y + ry), (x + rx, y + .2)], 1.2, INK, .8, .35, (.5, 1, .5))
    return s


def bell_frame():
    """Two posts and a little roof, a beam to hang the bell from (at its middle, 27 px over the feet) and the log."""
    s = Sheet(56, 58, 333)
    f = 50.
    cx = 28.
    _ground(s, cx, f + .5, 21)
    for x in (cx - 15, cx + 15):
        m = s.poly([(x - 3.6, f - 2.6), (x + 3.6, f - 2.6), (x + 4.2, f + 1), (x - 4.2, f + 1)])
        s.body(m)
        s.wash(m, (.60, .61, .63), .6, rim=.8, rough=.1)
        s.brush([(x - 4, f + .9), (x + 4, f + .7)], 1.2, INK, .8, .3)
        s.brush([(x, f - 31), (x + .2, f - 14), (x, f - 2)], 3., DARKWOOD, .95, .3, (1, 1, 1), wob=.06)
    s.brush([(cx - 18, f - 28.6), (cx, f - 29), (cx + 18, f - 28.6)], 2.6, DARKWOOD, .95, .25, (1, 1, 1))
    for sx in (-1, 1):
        s.brush([(cx + sx * 15, f - 21), (cx + sx * 10, f - 28)], 1.3, DARKWOOD, .85, .2)
    for x in (cx + 5.5, cx + 11.5):                                # the log on its ropes, to the bell's right
        s.brush([(x, f - 28), (x, f - 15.5)], .55, (.50, .40, .30), .9, .1, (1, 1, 1))
    m = s.poly([(cx + 3.6, f - 17), (cx + 13.6, f - 17), (cx + 13.6, f - 13), (cx + 3.6, f - 13)])
    s.body(m)
    s.wash(m, WOOD, .8, rim=.7, rough=.1)
    s.brush([(cx + 3.6, f - 12.9), (cx + 13.6, f - 13)], 1.1, INK, .85, .3, (1, 1, 1))
    s.brush([(cx + 3.8, f - 17), (cx + 3.8, f - 13)], .8, INK, .8, .1, (1, 1, 1))
    e, t = f - 31., f - 42.
    eave = spline([(cx - 26, e - 3), (cx - 19, e + 1), (cx, e + 1.8), (cx + 19, e + 1), (cx + 26, e - 3)], 30)
    roof = s.poly(np.concatenate([eave, spline([(cx + 26, e - 3), (cx + 17, t + 5), (cx + 13, t)], 10), spline([(cx - 13, t), (cx - 17, t + 5), (cx - 26, e - 3)], 10)]))
    s.body(roof)
    s.ab *= (1 - ndi.gaussian_filter(roof, .15 * K))[..., None]
    s.wash(roof, (.46, .52, .56), .7, rim=.3, rough=.3, blot=1.2, fade=.15 + smooth(t, e, s.y))
    s.wash(roof, INK, .4, rim=0, rough=.3, soft=.8, fade=smooth(t + 4, e + 2, s.y))
    for i in range(8):
        u = i / 7.
        s.brush([(cx - 12 + 24 * u, t + 1), (cx - 21 + 42 * u, e)], 1.3, INK, s.r.uniform(.35, .7), .8, (.4, .8, 1.1), solid=False)
    s.brush(eave[::3], 2.8, (.16, .17, .21), .95, .3, (.6, 1.1, .6))
    s.brush([(cx - 15, t - 2), (cx, t + .4), (cx + 15, t - 2)], 3.2, INK, 1., .35, (.7, 1., .7))
    return s


def _bell_shape(s, x, y, k, col, dens=.9):
    """A temple bell hung from (x, y), 14 k px tall."""
    side = [(2.6, 2.4), (4.4, 4.4), (4.9, 9.), (6., 13.2)]
    c = spline(side, 16) * k
    m = s.poly(np.concatenate([np.array([x, y]) + c, (np.array([x, y]) + c * [-1, 1])[::-1]]))
    s.body(m)
    s.wash(m, col, dens, rim=.5, rough=.05, soft=.15, blot=.8, fade=.35 + .8 * smooth(-3 * k, 4 * k, s.x - x))
    s.brush(np.array([x, y]) + c[::3], 1.1 * k, INK, .85, .2, (.7, 1, 1))
    s.brush(np.array([x, y]) + c[::3] * [-1, 1], .7 * k, INK, .7, .3, (.6, .9, .9))
    for q in (4.8, 9.6):
        hw = np.interp(q, [4.4, 13], [4.4, 5.8]) * k
        s.brush([(x - hw, y + q * k), (x, y + (q + .7) * k), (x + hw, y + q * k)], .55 * k, INK, .6, .2, (1, .8, 1), solid=False)
    s.brush([(x - 6.2 * k, y + 13.2 * k), (x, y + 14 * k), (x + 6.2 * k, y + 13.2 * k)], 1.6 * k, INK, .9, .2, (1, 1, 1))
    t = np.linspace(np.pi, 2 * np.pi, 8)
    s.brush(np.stack([x + 1.8 * k * np.cos(t), y + 2.6 * k + 2.4 * k * np.sin(t)], 1), .9 * k, INK, .9, .1, (1, 1, 1))


def fog_bell():
    s = Sheet(18, 20, 334)
    _bell_shape(s, 9, .8, 1.2, (.66, .56, .34))
    return s


def bell_post():
    """The secret's leaning post, without its bell (WorldArt swings that from (10, -22))."""
    s = Sheet(36, 46, 335)
    f = 38.
    _ground(s, 17, f + .3, 7)
    s.brush([(18, f + 1), (17.2, f - 14), (16, f - 31.5)], 3., DARKWOOD, .95, .35, (1.2, .95, .9))
    s.brush([(12.5, f - 29.6), (20, f - 30.8), (30, f - 30.4)], 2.2, DARKWOOD, .95, .25, (.7, 1, .6))
    s.brush([(16.6, f - 22), (22.6, f - 29.6)], 1.2, DARKWOOD, .85, .25)
    for i in range(9):
        x = 17.5 + s.r.uniform(-6, 6)
        s.brush([(x, f + 1.5), (x + s.r.normal(0, 1.4), f - s.r.uniform(2, 6))], .8, (.25, .35, .28), .7, .2, (1, .7, .1))
    return s


def little_bell():
    s = Sheet(16, 17, 336)
    _bell_shape(s, 8, 1.2, 1., BRONZE, 1.05)
    return s


def jar_table():
    s = Sheet(40, 48, 337)
    f = 40.
    _ground(s, 20, f - 2, 13, 2.6)
    for x in (12.5, 27.5, 20):
        s.brush([(20 + (x - 20) * .9, f - 16), (x, f - 3 + (1.6 if x == 20 else 0))], 1.9, DARKWOOD, .95, .2, (1, 1, 1))
    m = s.oval(20, f - 18, 14, 5)
    s.body(m)
    s.wash(m, WOOD, .75, rim=.6, rough=.1)
    s.brush([(6, f - 17.6), (12, f - 13.6), (20, f - 12.6), (28, f - 13.6), (34, f - 17.6)], 1.6, DARKWOOD, .95, .3, (.5, 1.1, .5))
    s.brush([(6, f - 18), (12, f - 22.2), (20, f - 23.2), (28, f - 22.2), (34, f - 18)], .7, INK, .6, .4, (.5, 1, .5))
    g = s.poly(spline([(14.6, f - 34), (13.6, f - 30), (13.8, f - 20), (20, f - 18.2), (26.2, f - 20), (26.4, f - 30), (25.4, f - 34)], 24))
    s.ab *= (1 - .75 * ndi.gaussian_filter(g, .1 * K))[..., None]
    s.body(g, .8)
    s.wash(g, (.74, .86, .90), .35, rim=1.4, rough=.05, soft=.2)
    s.wash(g, AMBER, .5, rim=0, rough=.3, soft=2., fade=smooth(f - 32, f - 20, s.y))
    s.brush([(14.6, f - 34), (13.6, f - 30), (13.8, f - 20), (20, f - 18.2), (26.2, f - 20), (26.4, f - 30), (25.4, f - 34)], .9, INK, .8, .3, (.8, 1, .8))
    s.brush([(13.6, f - 34.4), (20, f - 33.6), (26.4, f - 34.4)], 1.6, INK, .85, .2, (1, 1, 1))
    s.brush([(29, f - 20), (33, f - 20.4)], 2., DARKWOOD, .9, .1, (1, 1, 1))
    return s


def stump():
    s = Sheet(26, 22, 338)
    f = 16.
    _ground(s, 13, f, 9)
    m = s.poly([(7, f - 8), (19, f - 8), (20.5, f), (5.5, f)])
    s.body(m)
    s.wash(m, (.50, .43, .38), .8, rim=.6, rough=.25)
    for x in (7.6, 11, 15, 18.6):
        s.brush([(x, f - 7), (x + (x - 13) * .14, f)], 1., INK, .7, .6, solid=False)
    top = s.oval(13, f - 8, 6.4, 2.5)
    s.body(top)
    s.ab *= (1 - ndi.gaussian_filter(top, .1 * K))[..., None]
    s.wash(top, (.86, .74, .56), .55, rim=.6, rough=.1)
    t = np.linspace(0, 6.2, 14)
    for k, w in ((1., 1.), (.62, .5), (.3, .45)):
        s.brush(np.stack([13 + 6.4 * k * np.cos(t), f - 8 + 2.5 * k * np.sin(t)], 1), w, INK, .7, .3, (1, .8, .8), solid=False)
    return s


def sandals():
    s = Sheet(18, 12, 339)
    for x, a in ((5.2, -.08), (12.4, .10)):
        m = s.oval(x, 6, 2.7, 4.6, a)
        s.body(m)
        s.wash(m, (.84, .70, .50), .8, rim=.7, rough=.08)
        t = np.linspace(0, 6.28, 14)
        s.brush(np.stack([x + 2.7 * np.cos(t), 6 + 4.6 * np.sin(t)], 1), .7, INK, .75, .3, (1, 1, 1))
        s.brush([(x - 2, 6.4), (x, 3.4), (x + 2, 6.4)], .95, VERM, .95, .1, (1, 1, 1))
    return s


def float_lantern():
    """A paper lantern on its little raft, its foot 2 px above the bottom edge."""
    s = Sheet(18, 18, 340)
    f = 16.
    m = s.poly([(5, f - 11), (13, f - 11), (12.6, f - 3), (5.4, f - 3)])
    s.body(m)
    s.wash(m, AMBER, .9, rim=.5, rough=.05, soft=.15)
    s.wash(m, (.96, .42, .20), .8, rim=.4, rough=.05, fade=smooth(f - 8.5, f - 2.5, s.y) + .5 * smooth(f - 9, f - 12, s.y))
    for x in (5, 9, 13):
        s.brush([(x, f - 11.4), (x + (9 - x) * .07, f - 3)], .7, DARKWOOD, .85, .2, (1, 1, 1))
    s.brush([(4.2, f - 11.4), (13.8, f - 11.5)], 1.3, INK, .9, .1, (1, 1, 1))
    s.brush([(2.4, f - 2.4), (9, f - 1.8), (15.6, f - 2.4)], 2.2, DARKWOOD, .95, .2, (.8, 1, .8))
    return s


def lost_bell():
    """The glass wind-bell in the moss. Foot (8, 12)."""
    s = Sheet(18, 16, 341)
    for i in range(16):
        x = s.r.uniform(2, 16)
        s.brush([(x, 13.5), (x + s.r.normal(0, 1), 13.5 - s.r.uniform(1.5, 4))], .8, (.30, .42, .32), .7, .2, (1, .7, .1))
    g = s.poly(spline([(4.6, 9), (5.4, 5), (9, 2.8), (12.6, 5), (13.4, 9)], 20))
    s.body(g)
    s.ab *= (1 - ndi.gaussian_filter(g, .1 * K))[..., None]
    s.wash(g, (.56, .82, .88), .6, rim=1.2, rough=.05)
    s.brush([(4.6, 9), (5.4, 5), (9, 2.8), (12.6, 5), (13.4, 9)], .9, INK, .85, .2, (.8, 1, 1))
    s.brush([(4.6, 9.2), (9, 10), (13.4, 9.2)], .8, INK, .8, .2, (1, 1, 1))
    s.brush([(6, 7.4), (9, 8.2), (12, 7.4)], .9, VERM, .9, .1, solid=False)
    s.brush([(9, 10), (10.6, 12.6)], .5, INK, .8, .1, (1, 1, 1))
    m = s.poly([(9.8, 11.6), (14.4, 11), (14.8, 13.4), (10.2, 14)])
    s.body(m)
    s.wash(m, (.92, .84, .62), .6, rim=.8, rough=.05)
    return s


# ---------------------------------------------------------------- the way home: a ring of stones round a drop of wet colour
PW, PH, PANCHOR, PFRAMES = 60, 80, 71, 8


def portal():
    """(the stones, PFRAMES of the turning wash in white, the loose stroke round it in white)"""
    cx, cy = PW / 2, PANCHOR - 8 - 18.
    f = Sheet(PW, PH, 350)
    for i in range(14):
        a = np.pi * .70 + i / 13 * np.pi * 1.60
        x, y = cx + 16.4 * np.cos(a), cy + 24. * np.sin(a) + 3.4
        rx, ry = f.r.uniform(4.2, 5.2), f.r.uniform(4., 5.)
        m = f.rough(f.oval(x, y, rx, ry, a), .3)
        f.body(m)
        f.ab *= (1 - ndi.gaussian_filter(m, .12 * K))[..., None]
        f.wash(m, (.60, .61, .63), .5, rim=.9, rough=.1, blot=1.6)
        if f.r.random() < .5:
            f.wash(m, MOSS, .8, rim=0, rough=.3, soft=.7, fade=1 - smooth(y - ry * .6, y + ry * .2, f.y))
        t = np.linspace(-.5, 3.6, 10)
        f.brush(np.stack([x + rx * np.cos(t), y + ry * np.sin(t)], 1), 1.4, INK, .85, .35, (.4, 1.1, .4))
    m = f.oval(cx, PANCHOR - 1, 19, 3)
    f.wash(m, (.45, .47, .52), .4, rim=0, rough=.6, soft=1.4)
    f.a = np.maximum(f.a, ndi.gaussian_filter(m, 1.4 * K) * .5)
    for i in range(18):
        x = cx + f.r.choice([-1, 1]) * f.r.uniform(9, 22)
        f.brush([(x, PANCHOR + .5), (x + f.r.normal(0, 1.4), PANCHOR - f.r.uniform(2, 7))], .8, (.25, .35, .28), .7, .2, (1, .7, .1))
    N = (PH * S, PW * S)
    y, x = np.mgrid[0:N[0], 0:N[1]] / S
    q = np.hypot((x - cx) / 12.6, (y - cy) / 19.8)
    a = np.arctan2((y - cy) / 19.8, (x - cx) / 12.6)
    g = noise(N, 5, 351) - .5
    inside = 1 - smooth(.94, 1.03, q + g * .10)
    out = Image.new("RGBA", (N[1] * PFRAMES, N[0]))
    for k in range(PFRAMES):                                       # tinted by the portal's colour: white is all of it
        w = .5 + .5 * np.sin(2 * a + q * 6.5 - k / PFRAMES * 2 * np.pi + g * 2.)
        v = 1. - .34 * smooth(.35, .95, w) - .20 * smooth(.7, 1., q)
        al = inside * np.clip(.66 + .34 * smooth(.2, .9, w) + g * .2, 0, 1)
        out.paste(Image.fromarray((np.dstack([v, v, v, al]).clip(0, 1) * 255).astype(np.uint8), "RGBA"), (k * N[1], 0))
    d = np.hypot((x - cx) / 25., (y - cy - 1) / 33.)
    halo = np.exp(-((d - .92) / .16) ** 2) * (.30 + .5 * noise(N, 30, 352)) * (1 - smooth(PANCHOR - 20, PANCHOR - 3, y))
    ring = Image.fromarray((np.dstack([np.ones(N)] * 3 + [halo.clip(0, 1) * .8]) * 255).astype(np.uint8), "RGBA")
    return f, out, ring


# ---------------------------------------------------------------- shapes in the steam: a few strokes of thin ink
def steam_shapes():
    """The pixel atlas's nine shapes (32 x 28 cells), as soft grey washes with a wet edge."""
    import importlib.util, os, sys
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pixelart")
    sys.path.append(here)
    spec = importlib.util.spec_from_file_location("sh_pixels", os.path.join(here, "steamhollow.py"))
    px = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(px)
    old = px.steam_shapes_atlas().convert("RGBA")
    w, h = old.width * S, old.height * S
    m = np.asarray(old.resize((w, h), Image.BICUBIC).split()[3]) / 255.
    m = smooth(.42, .72, ndi.gaussian_filter(m, 1.3))
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    wx, wy = noise((h, w), 16, 360) - .5, noise((h, w), 16, 361) - .5
    m = ndi.map_coordinates(m, [yy + wy * 3, xx + wx * 3], order=1)
    b = noise((h, w), 14, 362)
    rim = np.clip(ndi.gaussian_filter(m, 1.2) - ndi.gaussian_filter(m, 6), 0, 1)
    al = np.clip(m * (.62 + .30 * b) + rim * .9, 0, 1)            # white steam, with a wet edge of ink
    e = np.clip(rim * 2.6 + (.5 - b) * .25 * m, 0, 1)
    return Image.fromarray((np.dstack([.985 * (1 - e) + c * e for c in (.26, .39, .43)] + [al]) * 255).astype(np.uint8), "RGBA")


# ---------------------------------------------------------------- tiles
def boards(vertical, L=192, W=36):
    """A length of boardwalk, `W` px across and tiling along its run: planks laid across it, no two alike."""
    pad = 24
    s = Sheet(L + pad * 2, W, 311 + vertical)
    r = s.r
    def twice(fn, x):
        for dx in (-L, 0, L):
            if -8 < x + dx < L + pad * 2 + 8:
                fn(x + dx)
    s.grain[:] = np.roll(s.grain, 0)
    x = float(pad)
    planks = []
    while x < pad + L - 5:
        w = r.uniform(7., 10.5)
        if pad + L - (x + w) < 6:
            w = pad + L - x
        planks.append((x, w, r.uniform(1.2, 2.8), r.uniform(1.2, 2.8), r.uniform(.35, .75), r.random()))
        x += w
    for (x, w, a, b, d, hue) in planks:
        st = r.bit_generator.state
        def one(x0):
            r.bit_generator.state = st
            m = s.poly([(x0 + .3, a), (x0 + w - .3, a + .2), (x0 + w - .3, W - b), (x0 + .3, W - b - .2)])
            s.body(m, 1., soft=.12)
            s.wash(m, (.80, .72, .63) if hue < .6 else (.72, .70, .69), d * 1.1, rim=.6, rough=.08, soft=.15, blot=1.3)
            for q in range(3):
                gx = x0 + w * r.uniform(.2, .8)
                y = r.uniform(3, W - 14)
                s.brush([(gx, y), (gx + r.normal(0, .5), y + 5), (gx + r.normal(0, .3), y + r.uniform(8, 14))], .5, (.34, .25, .20), .5, .6, solid=False)
            s.brush([(x0 + w, a), (x0 + w + r.normal(0, .2), W / 2), (x0 + w, W - b)], .9, (.20, .17, .18), .85, .35, (.9, 1., .8))
            s.brush([(x0 + .4, W - b), (x0 + w - .4, W - b + r.uniform(-.2, .3))], 1.9, (.22, .19, .20), .85, .2, (1, 1, .9))
            s.brush([(x0 + .4, a), (x0 + w - .4, a)], .7, INK, .6, .4, (1, 1, .9))
            for yy in (6.2, W - 7.):
                s.dab(x0 + w * .5, yy, 1., .9, 0, INK, .7)
        twice(one, x)
    im = s.image().crop((pad * S, 0, (pad + L) * S, W * S))
    return im.transpose(Image.ROTATE_90) if vertical else im


def paper_tile(N=1152):
    """One seamless tile, 384 px across. R: how much the washes settle here, with their dried rims; G: ink marks (grass,
    dots) by rank: a mark shows where the ground is drawn freely enough; B: the paper's grain."""
    r = np.random.default_rng(77)
    a = noise((N, N), 150, 1, True) * .6 + noise((N, N), 60, 2, True) * .3 + noise((N, N), 20, 3, True) * .1
    wash = np.zeros((N, N))
    for i, th in enumerate((.44, .54)):                            # two washes; each dries hard on one side and runs out on the other
        q = np.roll(a, (i * 411, i * 297), (0, 1))
        hard = noise((N, N), 190, 20 + i, True)
        m = smooth(th - .16, th + .06, q) * (1 - hard) + smooth(th - .010, th + .014, q) * hard
        rim = np.clip(m - ndi.gaussian_filter(m, 7, mode="wrap"), 0, 1) * smooth(.45, .65, hard)
        wash += m * .36 + rim * .30
    wash = wash * (.7 + .6 * noise((N, N), 70, 5, True))
    grain = noise((N, N), 4.5, 6, True) * .55 + noise((N, N), 1.8, 7, True) * .3 + noise((N, N), 30, 8, True) * .15
    im = Image.new("L", (N * 2, N * 2), 0)
    d = ImageDraw.Draw(im)
    def mark(pts, w, v):
        c = spline(pts, 9)
        t = np.linspace(0, 1, 9)
        hw = w * .5 * np.sin(np.pi * (.12 + .86 * t)) + .15
        T = np.gradient(c, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        P = np.stack([-T[:, 1], T[:, 0]], 1) * hw[:, None]
        e = np.concatenate([c + P, (c - P)[::-1]])
        for dx in (-N, 0, N):
            for dy in (-N, 0, N):
                q = e + [dx, dy]
                if q.max() > 0 and q[:, 0].min() < N and q[:, 1].min() < N:
                    d.polygon([tuple(p * 2) for p in q], fill=v)
    for i in range(170):                                           # tufts: a few quick flicks from one foot
        x, y = r.uniform(0, N, 2)
        v = int(r.uniform(90, 255))
        lean = r.normal(0, .25)
        for q in range(r.integers(3, 8)):
            an = lean + r.normal(0, .5)
            l = r.uniform(14, 40)
            x0 = x + r.normal(0, 5)
            mark([(x0, y + r.normal(0, 1.5)), (x0 + np.sin(an) * l * .35, y - l * .55), (x0 + np.sin(an) * l * 1.05, y - l * np.cos(an) * .95)], 2.9, v)
    for i in range(260):                                           # moss dots
        x, y = r.uniform(0, N, 2)
        v = int(r.uniform(70, 200))
        for q in range(r.integers(1, 5)):
            px, py = x + r.normal(0, 9), y + r.normal(0, 5)
            mark([(px - 2.5, py), (px, py + .3), (px + 2.5, py)], 5., v)
    g = np.asarray(im.resize((N, N), Image.BOX)) / 255.
    g = ndi.gaussian_filter(g, .5, mode="wrap")
    return Image.fromarray((np.clip(np.dstack([wash, g, grain]), 0, 1) * 255).astype(np.uint8), "RGB")
