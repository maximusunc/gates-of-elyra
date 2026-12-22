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
