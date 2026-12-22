"""EBBMERE in watercolour, the rest of it: the dunes' trees and bushes, the things the sea has left and people have made, the
sandcastles, what lives in the pools, the boats, the bottles, the portal. Baked by tools/gen_ebbmere_wash.py."""
from paint import *                                               # noqa: F401,F403
from paint import Paint, spline, smooth, noise, np, ndi, K, S
from ebbmere import trunk, crown, line, curve
from PIL import Image

SAND, WETSAND, GLASS, KELP = (.93, .76, .50), (.62, .52, .50), (.40, .74, .66), (.42, .46, .24)


def over(s, m, k=1.):
    """Lift what is under a shape about to be painted over it."""
    s.ab *= 1 - k * ndi.gaussian_filter(m, .14 * K)[..., None]
    return m


def lay(s, pts, cols, dens=.8, rim=.8, k=1., **kw):
    m = s.poly(np.asarray(pts, float))
    over(s, m, k)
    s.wet(m, cols, dens, rim, kw.pop("rough", .15), **kw)
    return m


def atlas(cells, cols):
    """Little pictures all one size, side by side (`cols` to a row)."""
    ims = [c.image() if hasattr(c, "ab") else c for c in cells]
    w, h = ims[0].size
    out = Image.new("RGBA", (w * cols, h * ((len(ims) + cols - 1) // cols)))
    for i, im in enumerate(ims):
        out.paste(im, (i % cols * w, i // cols * h))
    return out


# ---------------------------------------------------------------- trees and bushes
def dune_pine(seed, w=54, h=62):
    """A stone pine the wind has leaned on: flat shelves of dark green on a bare leaning trunk."""
    r = np.random.default_rng(seed)
    bl = [(28, 10, 10, 4.6), (21, 17, 12, 5), (34, 18.5, 11, 4.8), (16, 25.5, 10, 4.6), (30, 26, 13, 5.2), (38, 30, 7.5, 3.8)]
    bl = [(x + r.normal(0, 1.2), y + r.normal(0, .9), a * r.uniform(.92, 1.1), b * r.uniform(.94, 1.08)) for x, y, a, b in bl]
    t = trunk(w, h, seed, 14, 4 + r.normal(0, 1.2), 4.4, [(bl[3][0] + 1, bl[3][1] + 2, .55), (bl[5][0] - 1, bl[5][1] + 1, .5), (bl[2][0], bl[2][1] + 2, .72)])
    return t, crown(w, h, seed + 50, bl, [PINE, SAGE, (.34, .56, .42), OLIVE], [DEEP, PINE], leaf=(2.5, .8), leaves=210, sweep=2.5)


def tamarisk(seed, w=68, h=68):
    """Feathery grey-green, hung with pink blossom, its fine ends trailing."""
    r = np.random.default_rng(seed)
    bl = [(36, 13, 12, 8.5), (22, 22, 13, 9), (48, 23, 12.5, 9), (34, 27, 14, 9), (15, 31, 9, 6.5), (54, 32, 9, 6.5)]
    bl = [(x + r.normal(0, 1.5), y + r.normal(0, 1.2), a * r.uniform(.93, 1.08), b * r.uniform(.93, 1.08)) for x, y, a, b in bl]
    t = trunk(w, h, seed, 26, 2, 5.4, [(bl[1][0], bl[1][1] + 6, .45), (bl[2][0], bl[2][1] + 6, .5), (bl[4][0] + 3, bl[4][1] + 1, .35)])
    c = crown(w, h, seed + 50, bl, [SAGE, (.68, .80, .66), ROSE, SAGE], [PINE, SLATE], leaf=(2.1, .7), leaves=170, flecks=[ROSE, (.92, .56, .62), CORAL])
    for i in range(46):                                             # plumes: a hanging stroke, pink dabs down it
        x, y, rx, ry = bl[1 + r.integers(5)]
        px = x + r.uniform(-.95, .95) * rx
        py = y + ry * np.sqrt(max(0., 1 - ((px - x) / rx) ** 2)) * r.uniform(.3, .95)
        L = r.uniform(4, 10)
        c.brush([(px, py), (px + r.normal(0, .5), py + L * .5), (px + r.normal(.6, .8), py + L)], .9, [SAGE, PINE, SAGE][i % 3], .6, .3, (.8, 1, .1))
        if i % 3 != 1:
            for k in range(4):
                c.dab(px + r.normal(.2, .5), py + L * r.uniform(.2, .95), 1.3, 1.1, r.uniform(0, 3), [ROSE, (.90, .52, .60)][k % 2], .85)
    return t, c


def bush(seed, w=28, h=20, pink=False):
    r = np.random.default_rng(seed)
    bl = [(14, 7.5, 7, 5), (8, 11.5, 6.4, 5), (20, 11.5, 6.4, 5)]
    return crown(w, h, seed, bl, [SAGE, OLIVE, LIME], [PINE, SLATE], leaf=(1.9, .9), leaves=90, flecks=[ROSE, CORAL] if pink else [STRAW, LIME])


def stump():
    s = Paint(20, 16, 1010)
    m = lay(s, curve([(3, 14), (3.8, 8), (4.4, 5), (14.6, 4.6), (16, 9), (17.4, 14), (10, 15)]), [SIENNA, VIOLET, UMBER], .85, .8, run=4, lit=.7)
    lay(s, [(9.6 + 5.4 * np.cos(a), 5 + 2.4 * np.sin(a)) for a in np.linspace(0, 6.28, 30)], [STRAW, OCHRE], .5, 1.1, lit=.5)
    for q in (.62, .3):
        t = np.linspace(.4, 5.6, 14)
        s.pencil(np.stack([9.6 + 5.4 * q * np.cos(t), 5 + 2.4 * q * np.sin(t)], 1), .34, .6, 0)
    return s


# ---------------------------------------------------------------- props
def grass(s, x0, y0, n, spread, hi, cols, w=1.0, lean=1.4):
    r = s.r
    for i in range(n):
        u = r.uniform(-1, 1)
        x = x0 + u * spread * .35
        L = hi * r.uniform(.55, 1.) * (1 - .25 * abs(u))
        ex = x + u * spread * .8 + lean * L / 10
        s.brush([(x, y0 + r.uniform(-.4, .5)), (x + (ex - x) * .25, y0 - L * .55), (ex, y0 - L)], w * r.uniform(.8, 1.2), cols[i % len(cols)], .72, .15, (.9, 1, .06))


def marram():
    s = Paint(26, 26, 1020)
    s.wet(s.oval(12.5, 23, 7.5, 1.7), [OCHRE, VIOLET], .5, .5, .5)
    grass(s, 12.5, 23.6, 30, 9, 20, [OLIVE, SAGE, STRAW, LIME, PINE], 1.05)
    for i in range(3):                                              # a seed head or two
        x = 9 + i * 4.
        s.dab(x + 3.2, 5 + i * 2.2 % 4, 4.2, 1.3, -1.15, SIENNA, .8)
    return s


def driftwood():
    s = Paint(36, 20, 1030)
    r = s.r
    s.wet(s.oval(17, 16.4, 15, 1.9), [VIOLET, SLATE], .5, .4, .5, fade=.8 + 0 * s.x)
    for a in ([(11, 11), (12.5, 7), (14.6, 4.2)], [(23, 10.5), (25.4, 6.4), (26.4, 2.6)], [(25.2, 6.8), (28, 5)]):
        s.brush(a, 2.3, UMBER, .8, .2, (1, .8, .3))
        s.brush(np.array(a) - [.5, .1], .8, STRAW, .3, .3, (1, .8, .3))
    m = lay(s, curve([(2, 13), (3, 9.6), (10, 9.8), (20, 8.8), (29, 9.8), (34.4, 12.6), (30, 15.4), (18, 16.8), (6, 16.4)]), [SIENNA, VIOLET, SLATE, UMBER], .78, .8, run=6, lit=.85, bloom=.6)
    for i in range(9):
        x = r.uniform(6, 25); y = r.uniform(11, 15)
        s.brush([(x, y), (x + 3, y - .3), (x + r.uniform(4, 8), y + .1)], .42, UMBER, .55, .4, solid=False)
    e = s.oval(3.6, 13, 1.9, 3.3)
    over(s, e); s.wet(e, [STRAW, SIENNA], .55, 1.2, .1, bloom=0)
    s.pencil([(3.2, 11.6), (4.4, 13), (3.6, 14.4)], .34, .6, 0)
    return s


def rowboat():
    """Sat askew on the sand with its blue gone to chalk, one oar still in her."""
    s = Paint(48, 28, 1040)
    s.wet(s.oval(24, 24, 20, 2.6), [VIOLET, SLATE], .75, .4, .5)
    hull = [(2, 9.6), (10, 11.2), (24, 11.9), (38, 10.4), (45.6, 7), (43.6, 14.5), (39, 21.4), (33, 24.4), (14, 24.6), (7.4, 21)]
    inside = [(2.6, 9.6), (9, 6.9), (22, 5.6), (36, 5.4), (45, 7.2), (38, 10.6), (24, 12.2), (10, 11.6)]
    lay(s, curve(inside), [UMBER, SIENNA, VIOLET], 1.0, .7, run=5, lit=.25, light=(s.x - 24) / 20)
    for x in (13, 24, 34.5):                                        # thwarts
        lay(s, [(x - 1.6, 6.4), (x + 1.3, 6.2), (x + 1.7, 11.4), (x - 1.4, 11.7)], [OCHRE, SIENNA], .55, .8, lit=.4, bloom=0)
    P = np.concatenate([spline(hull[:5], 40), spline(hull[4:], 40)])
    m = lay(s, P, [BLUE, (.36, .58, .78), SLATE, (.62, .80, .86)], .95, .7, run=8, lit=.62, light=-(s.y - 15) / 9 - (s.x - 20) / 50, bloom=1.)
    for k, y in enumerate((14.6, 18.2, 21.6)):                      # her planks
        s.brush([(4.4 + k * 1.6, y - 1.6), (24, y + .4), (43.6 - k * 2.2, y - 2.8)], .5, DEEP, .7, .35, (.8, 1, .6), solid=False)
    s.brush([(2, 9.2), (10, 10.9), (24, 11.7), (38, 10.2), (46, 6.6)], 1.7, OCHRE, .55, .15, (1, 1, 1))
    s.brush([(2, 10.2), (10, 12), (24, 12.8), (38, 11.3), (45.6, 7.8)], .5, UMBER, .7, .3, (1, 1, 1))
    worn = m * smooth(.60, .72, s.field(4) + .1)                    # where the paint has gone
    s.ab *= 1 - .45 * ndi.gaussian_filter(worn, .3 * K)[..., None]
    s.brush([(12, 9), (26, 6), (40.4, 1.4)], 1.1, SIENNA, .85, .1, (1, 1, 1))
    lay(s, curve([(39, 2.8), (42, .6), (46, .4), (45, 2.4), (41, 3.6)]), [OCHRE, SIENNA], .7, .8, bloom=0)
    grass(s, 8, 25.6, 9, 4, 5, [OLIVE, SAGE], .8); grass(s, 37, 25.6, 8, 4, 4.4, [OLIVE, SAGE], .8)
    s.pencil([(2, 9.8), (4.6, 17.4), (9, 22.6), (14, 24.8)], .4, .5)
    return s


def groyne():
    s = Paint(18, 30, 1050)
    m = lay(s, curve([(4, 27), (4.2, 14), (4.6, 4), (8, 2.2), (12.4, 3.6), (13.2, 14), (13.8, 27), (9, 28.2)]), [SIENNA, UMBER, VIOLET], .9, .8, run=4, lit=.8, light=-(s.x - 8.8) / 4.6)
    for x in (6.8, 9.6, 11.6):
        s.brush([(x, 6), (x + .3, 14), (x - .1, 23)], .45, UMBER, .6, .45, solid=False)
    s.wet(m * smooth(19, 22.5, s.y + 3 * (s.field(2) - .5)), [KELP, PINE], .95, .5, .2, body=False)
    for i in range(13):
        s.wet(s.oval(s.r.uniform(5, 12.6), s.r.uniform(17.4, 25), .8, .7), [VIOLET], .55, 1.4, 0, lit=.9, bloom=0, body=False)
    over(s, s.oval(8.5, 3.8, 3.8, 1.5)); s.wet(s.oval(8.5, 3.8, 3.8, 1.5), [STRAW, SIENNA], .5, 1.1, .1, bloom=0)
    s.pencil([(3.8, 25), (4, 14), (4.4, 5)], .4, .5)
    return s


def tide_stone():
    """A tall slab with the tide's own line cut across it, over and over."""
    s = Paint(22, 34, 1060)
    P = curve([(3, 31), (3.4, 18), (4.6, 7), (9.6, 2.4), (15, 5), (17.4, 14), (18.8, 31), (11, 32.4)])
    m = lay(s, P, [SLATE, VIOLET, BLUE, SIENNA], .85, .85, run=7, lit=.85, light=-(s.x - 10.5) / 8 - (s.y - 17) / 28, bloom=1.)
    side = m * smooth(12.4, 14.2, s.x + 1.4 * (s.field(3) - .5) - (s.y - 17) * .05)
    s.wet(side, [SLATE, DEEP, VIOLET], .7, .8, .15, run=5, body=False)
    for i, y in enumerate((9.5, 14, 18.5, 23)):
        x = np.linspace(5.4, 15.8, 22)
        p = np.stack([x, y + np.sin(x * 1.45 + i) * 1.05], 1)
        s.brush(p + [.1, .55], .6, (1, 1, .98), .02, 0, (1, 1, 1))
        s.brush(p, 1.0, DEEP, .95, .15, (.7, 1, .6), solid=False)
    s.wet(m * smooth(26, 29, s.y + 3 * (s.field(2) - .5)), [OLIVE, PINE], .8, .5, .2, body=False)
    grass(s, 4.4, 32.4, 8, 3, 5, [OLIVE, SAGE, LIME], .8); grass(s, 17, 32.6, 7, 3, 4.4, [OLIVE, SAGE], .8)
    s.pencil(P[int(len(P) * .1):int(len(P) * .45):5] + [-.3, -.3], .42, .55)
    return s


def dollar_on(s, x, y, q, tilt=.72):
    """A sand-dollar: bare paper with a five-petalled flower pressed into it."""
    m = s.poly([(x + q * np.cos(a), y + q * tilt * np.sin(a)) for a in np.linspace(0, 6.28, 40)])
    over(s, m)
    s.wet(m, [OCHRE, VIOLET, ROSE], .40, 1.7, .06, run=q * .6, lit=.75, bloom=.2)
    for k in range(5):
        a = -np.pi / 2 + k * 2 * np.pi / 5
        ux, uy = np.cos(a), np.sin(a) * tilt
        t = np.linspace(0, 1, 12)
        wd = np.sin(t * np.pi) * q * .15
        c = np.stack([x + ux * q * (.16 + .56 * t), y + uy * q * (.16 + .56 * t)], 1)
        nx, ny = -np.sin(a), np.cos(a) * tilt
        s.wet(s.poly(np.concatenate([c + np.stack([nx * wd, ny * wd], 1), (c - np.stack([nx * wd, ny * wd], 1))[::-1]])), [ROSE, VIOLET], .62, 1.3, 0, bloom=0, body=False)
    s.wet(s.oval(x, y, q * .09, q * .08), [UMBER], .9, .5, 0, bloom=0, body=False)


def sand_dollar():
    s = Paint(22, 18, 1070)
    s.wet(s.oval(11.4, 11, 9.4, 5.6), [WETSAND, VIOLET], .7, .5, .4, bloom=.3)
    dollar_on(s, 11, 9, 8.2)
    return s


def spade():
    s = Paint(18, 28, 1080)
    s.wet(s.oval(9.4, 24.2, 6.6, 1.9), [OCHRE, VIOLET, SIENNA], .8, .6, .4, lit=.3)
    lay(s, [(5.4, 15.4), (13, 15.2), (13.4, 25), (5.2, 25)], [CORAL, (.84, .34, .28), ROSE], 1., .9, run=3, lit=.6)
    s.brush([(7.2, 16.6), (7.1, 24)], .5, (.70, .26, .24), .7, .2, solid=False); s.brush([(11.2, 16.4), (11.4, 24)], .5, (.70, .26, .24), .7, .2, solid=False)
    s.brush([(9.1, 4), (9.1, 10), (9.2, 18)], 2.1, SIENNA, .85, .05, (1, 1, 1))
    s.brush([(8.7, 5), (8.7, 14)], .5, (1, .96, .86), .05, 0, (1, 1, 1))
    s.brush([(6, 5.4), (5.8, 2.6), (9.1, 1.4), (12.4, 2.6), (12.2, 5.4), (9.1, 6.4), (6, 5.4)], 1.4, SIENNA, .95, .05, (1, 1, 1))
    m = s.oval(9.4, 25.2, 6.2, 2.); over(s, m); s.wet(m, [SAND, SIENNA], .8, .8, .3, lit=.6)
    s.pencil([(8, 5.4), (7.9, 14.8)], .36, .5)
    return s


def slipway():
    """Worn steps going down (up the picture) into the head of the creek: dry and warm this end, weeded the other."""
    s = Paint(40, 40, 1090)
    r = s.r
    rows = 6
    s.wet(s.poly([(9, 3), (31, 3), (37.6, 37.6), (2.4, 37.6)]), [VIOLET, SLATE], .8, .6, .6)
    for i in range(rows):
        t0, t1 = i / rows, (i + 1) / rows
        y0, y1 = 3 + 33 * t0, 3 + 33 * t1
        a0, a1 = 9.4 - 6 * t0, 9.4 - 6 * t1
        n = 2 + (i % 2)
        for j in range(n):
            u0, u1 = j / n + (.02 if j else 0), (j + 1) / n - .02
            xa, xb = a0 + (40 - 2 * a0) * u0, a0 + (40 - 2 * a0) * u1
            xc, xd = a1 + (40 - 2 * a1) * u1, a1 + (40 - 2 * a1) * u0
            jit = lambda: r.normal(0, .25)
            tread = [(xa + jit(), y0 + .5 + jit()), (xb + jit(), y0 + .5 + jit()), (xc + jit(), y1 - 1.5), (xd + jit(), y1 - 1.5)]
            lay(s, tread, [[SLATE, VIOLET, BLUE], [SLATE, SIENNA, VIOLET], [OCHRE, SIENNA, VIOLET]][min(2, i // 2)], .55, 1., run=4, lit=.55, bloom=.8)
            s.brush([(xd + .4, y1 - .9), ((xc + xd) / 2, y1 - .8), (xc - .2, y1 - .9)], 1.3, SLATE if i < 3 else UMBER, .85, .15, (1, 1, .9))
        if i < 3:                                                   # weed, thinning as it comes up
            for _ in range(9 - 3 * i):
                x = r.uniform(a0 + 1, 39 - a0); y = y0 + r.uniform(1, 4)
                s.brush([(x, y - 1), (x + r.normal(0, .8), y + .6), (x + r.normal(0, 1), y + 2)], 1.3, [KELP, PINE, OLIVE][_ % 3], .8, .2, solid=False)
    s.pencil([(9, 2.8), (6, 19), (2.6, 37)], .42, .5); s.pencil([(31, 2.8), (34, 19), (37.6, 37)], .42, .4)
    return s


def tide_pole():
    """The gauge by the landing: a white post, its marks painted on, a gold ring at the lowest water. 26 x 66, foot (13, 62)."""
    s = Paint(26, 66, 1100)
    x0, x1, top, bot = 9.6, 16.2, 5., 62.
    s.wet(s.oval(15.6, 62, 9, 2.4), [VIOLET, SLATE], .75, .4, .4)
    m = lay(s, [(x0, top), (x1, top - .2), (x1 + .5, bot), (x0 - .4, bot + .2)], [VIOLET, SLATE, OCHRE], .62, .7, run=7, lit=.92, light=-(s.x - 12.6) / 3.2)
    for i in range(6):                                              # the painted bands
        y = 58 - i * 9.2
        if i % 2 == 0:
            s.wet(s.poly([(x0 - .3, y), (x1 + .3, y - .1), (x1 + .2, y - 8.6), (x0 - .2, y - 8.5)]), [DEEP, BLUE], .85, .7, .15, run=4, lit=.55, light=-(s.x - 12.6) / 3.2, bloom=.7, body=False)
    for i in range(11):
        y = 58 - i * 4.6
        s.brush([(x1 - (3.6 if i % 5 == 0 else 2), y), (x1 + .4, y)], .5, DEEP if i % 4 > 1 else UMBER, .85, .1, (1, 1, 1), solid=False)
    lay(s, curve([(8.4, 5.4), (8.8, 3), (12.8, 1.4), (17, 3), (17.4, 5.4), (13, 6.4)]), [CORAL, (.80, .30, .26)], 1., .8, lit=.6, bloom=.2)
    grass(s, 9.4, 63, 9, 4, 6, [OLIVE, SAGE, LIME], .8); grass(s, 17, 63.2, 7, 3, 4.6, [OLIVE, PINE], .8)
    s.pencil([(9.2, 60), (9.3, 34), (9.5, 6)], .4, .5)
    return s


def pole_bits():
    """The gauge's moving parts, 26 x 14 each: the float (a cork ring), a float's arrow (up), the lowest mark's gold ring."""
    f = Paint(26, 14, 1110)
    lay(f, curve([(4, 7), (6, 3.8), (13, 2.9), (20.4, 3.8), (22, 7), (20.4, 10), (13, 11), (6, 10)]), [CORAL, (.86, .32, .26), ROSE], 1., .8, run=3, lit=.7)
    for x in (7.4, 18.4):
        lay(f, [(x - 1.5, 3.4), (x + 1.5, 3.2), (x + 1.6, 10.4), (x - 1.6, 10.4)], [VIOLET], .30, .6, bloom=0, lit=.9)
    a = Paint(26, 14, 1111)
    a.brush([(13, 11.5), (12.8, 7), (13, 3)], 1.5, DEEP, .9, .1, (1, 1, 1))
    a.brush([(9.6, 6.4), (11.2, 4), (13, 2)], 1.4, DEEP, .9, .1, (.4, 1, 1)); a.brush([(16.4, 6.4), (14.8, 4), (13, 2)], 1.4, DEEP, .9, .1, (.4, 1, 1))
    g = Paint(26, 14, 1112)
    lay(g, [(8.6, 5.4), (17.4, 5.2), (17.6, 8.6), (8.4, 8.8)], [(1., .76, .22), (.92, .58, .16), (1., .90, .50)], 1.05, .9, lit=.5, bloom=.3)
    g.dab(20.4, 7, 4.4, 2.2, 0, (.98, .70, .20), .95)
    return atlas([f, a, g], 3)


# ---------------------------------------------------------------- the shore's litter: 12 x 11 cells, middle (6, 5.5)
LITTER = ["cockle", "cockle_pink", "whelk", "razor", "scallop", "starfish", "wrack", "wrack_small", "pebbles", "driftchip", "lugworm", "pinholes", "marram", "thrift", "feather", "glass"]


def fan(s, x, y, q, cols, a=0., ribs=5):
    t = np.linspace(np.pi * .96, 2.04 * np.pi, 15)
    k = 1 + .05 * np.cos(t * ribs * 2)
    px, py = np.concatenate([np.cos(t) * q * k, [q * .18, -q * .18]]), np.concatenate([np.sin(t) * q * .92 * k, [q * .5, q * .5]])
    m = s.poly(np.stack([x + px * np.cos(a) - py * np.sin(a), y + px * np.sin(a) + py * np.cos(a)], 1))
    over(s, m); s.wet(m, cols, .72, 1.4, .05, run=2, lit=.75, bloom=0)
    for g in np.linspace(-.85, .85, ribs):
        s.brush([(x + np.sin(-a) * -q * .3, y + q * .3 * np.cos(a)), (x + np.sin(a + g) * q * .82, y - np.cos(a + g) * q * .78)], .24, SIENNA, .5, .1, (1, 1, .4), solid=False)


def star(s, x, y, q, cols, a0=.2):
    t = np.arange(10) * np.pi / 5 + a0
    p = np.stack([x + np.sin(t) * np.where(np.arange(10) % 2, .42, 1.) * q, y - np.cos(t) * np.where(np.arange(10) % 2, .42, 1.) * q * .86], 1)
    m = s.poly(curve(p, 90)); over(s, m); s.wet(m, cols, 1., .8, .05, run=2, lit=.55, bloom=.2)
    for k in range(0, 10, 2):
        for f in (.3, .55, .75):
            s.dab(x + (p[k][0] - x) * f, y + (p[k][1] - y) * f, .6, .5, 0, (1, .95, .85), .02)
    s.pencil([(x, y), tuple(p[0] * .7 + np.array([x, y]) * .3)], .3, .4, 0)


def litter():
    out = []
    for i, n in enumerate(LITTER):
        s = Paint(12, 11, 1200 + i); r = s.r
        s.wet(s.oval(6.3, 7.4, 3.2 if n not in ("lugworm", "pinholes", "marram", "wrack") else .1, 1.4), [VIOLET, SLATE], .55, .2, .2, bloom=0, soft=.5)
        if n == "cockle": fan(s, 6, 6, 3.4, [OCHRE, STRAW], .3)
        elif n == "cockle_pink": fan(s, 6, 6, 3.2, [ROSE, CORAL], -.4)
        elif n == "scallop": fan(s, 6, 6.2, 4.2, [CORAL, ROSE, OCHRE], .1, 7)
        elif n == "whelk":
            lay(s, curve([(2.4, 7.6), (3, 4.6), (5.4, 3.4), (8.4, 4), (10.4, 5.8), (8, 7.6), (5, 8.6)]), [SIENNA, OCHRE, VIOLET], .8, 1., lit=.6, bloom=0)
            for x in (5, 6.8, 8.4): s.brush([(x - .5, 3.8), (x + .3, 5.4), (x - .2, 7.6)], .4, UMBER, .6, .1, solid=False)
        elif n == "razor": lay(s, curve([(1, 6), (4, 4.6), (10.4, 4), (11, 5.4), (7, 6.8), (2, 7.4)]), [SIENNA, UMBER, OCHRE], .75, 1., lit=.7, bloom=0)
        elif n == "starfish": star(s, 6, 5.6, 4.7, [CORAL, (.94, .54, .26), OCHRE])
        elif n.startswith("wrack"):
            for k in range(9 if n == "wrack" else 5):
                x = r.uniform(3, 9); y = 6 + r.uniform(-1, 1.6)
                a = r.normal(-.12, .22); q = r.uniform(1.8, 3.2)      # ribbons lying the way the water left them
                s.brush([(x - q, y - q * a), (x - q * .3, y - .7), (x + q * .4, y + .5), (x + q, y + q * a)], 1.25, [OLIVE, SIENNA, KELP, OCHRE][k % 4], .62, .15, (.6, 1, .4))
            s.wet(s.oval(7, 5.4, .8, .7), [OCHRE, OLIVE], .9, 1, 0, bloom=0, lit=.5)
        elif n == "pebbles":
            for x, y, q, c in ((4, 6.4, 1.9, SLATE), (7.6, 6.8, 1.6, SIENNA), (6, 4.2, 1.4, VIOLET)):
                m = s.oval(x, y, q, q * .74); over(s, m); s.wet(m, [c, VIOLET], .8, 1., .1, lit=.75, bloom=0)
        elif n == "driftchip":
            s.brush([(2, 6.6), (6, 5.4), (10, 5.8)], 1.9, SIENNA, .75, .15, (.7, 1, .5)); s.brush([(3, 6), (6, 4.9), (9, 5.2)], .5, UMBER, .5, .2)
        elif n == "lugworm":
            t = np.linspace(0, 11, 34)
            s.brush(np.stack([6 + np.cos(t) * (3 - t * .2), 5.8 + np.sin(t) * (1.8 - t * .12)], 1), .95, UMBER, .72, .1, (1, 1, .6))
        elif n == "pinholes":
            for _ in range(5): s.wet(s.oval(r.uniform(2, 10), r.uniform(3, 8), .55, .42), [UMBER], .8, .8, 0, bloom=0)
        elif n == "marram": grass(s, 6, 9.4, 10, 3, 8, [OLIVE, STRAW, SAGE], .75, .8)
        elif n == "thrift":
            grass(s, 6, 9.2, 8, 3, 3.4, [SAGE, PINE], .7, 0)
            for x, y in ((4.4, 4.2), (7.4, 3.2), (6.2, 5.4)):
                s.brush([(6, 8.6), (x, y)], .4, OLIVE, .7, .1, (1, 1, 1)); s.wet(s.oval(x, y, 1.35, 1.1), [ROSE, (.90, .48, .62)], .95, .9, .2, bloom=.2, lit=.3)
        elif n == "feather":
            s.brush([(1.8, 7.6), (6, 5.6), (10.4, 3)], 1.9, (.86, .88, .93), .5, .3, (.2, 1, .2)); s.brush([(1.2, 8), (6, 5.7), (10, 3.4)], .35, SLATE, .8, .1, (1, 1, 1))
        elif n == "glass": lay(s, curve([(3.4, 6.6), (4.6, 4), (8, 4.2), (8.8, 6.6), (6, 7.6)]), [GLASS, BLUE], .85, 1.1, lit=.6, bloom=0)
        out.append(s)
    return atlas(out, 8)


# ---------------------------------------------------------------- the Building Sands. 30 x 28 cells, foot (15, 24)
DESIGNS = [([(0, 12, 4.6)], 0, True, False), ([(-6, 8, 3.6), (6, 8, 3.6), (0, 13.5, 4.1)], 2, True, False),
           ([(-8, 7, 3.3), (0, 10.5, 4.), (8, 7, 3.3)], -1, True, True), ([(-4, 9, 4.1), (5, 14, 3.7)], 1, False, True)]


def castle(d, stage):
    s = Paint(30, 28, 1300 + d * 7 + stage); r = s.r
    cx, cy = 15., 24.
    cols = [SAND, SIENNA, OCHRE] if stage < 1 else [SAND, SIENNA, VIOLET] if stage < 3 else [SIENNA, VIOLET, WETSAND]
    towers, flag, gate, shells = DESIGNS[d]
    s.wet(s.oval(cx + 1, cy, 13, 2.8), [VIOLET, SIENNA], .55, .3, .5)
    if stage == 3:
        lay(s, curve([(5, 24.4), (8, 21.8), (14, 20.4), (20, 21.4), (25, 24.2), (15, 26)]), cols, .8, .8, run=6, lit=.7)
        return s
    lay(s, curve([(2.4, 24.4), (6, 21.4), (15, 20.2), (24, 21.4), (27.6, 24.4), (15, 26.8)]), cols, .8, .9, run=6, lit=.6)
    sink = [1., .72, .36][stage]
    for k, (x, h, q) in enumerate(towers):
        hh = h * sink; X = cx + x; B = cy - .6
        q2 = q * (.84 if stage == 0 else .8 - .1 * stage); q1 = q * (1 + .22 * stage)
        top = B - hh - 2
        light = -(s.x - X) / q - .1
        if stage == 0:
            notch = [(X - q2 + 2 * q2 * j / 6., top + (0 if j % 2 == 0 else 1.2)) for j in range(7)]
            up = []
            for j in range(6):                                      # crenels
                a, b = X - q2 + 2 * q2 * j / 6, X - q2 + 2 * q2 * (j + 1) / 6
                yy = top if j % 2 == 0 else top + 1.4
                up += [(a, yy), (b, yy)]
            pts = [(X - q1, B)] + up + [(X + q1, B)]
        else:
            c = curve([(X - q2, top + 1.2), (X - q2 * .2, top + r.uniform(-.6, .4)), (X + q2, top + 1.4), (X + q1 * 1.1, B), (X, B + 1), (X - q1 * 1.1, B)])
            pts = c
        lay(s, pts, cols, .9, .9, run=4, lit=.85, light=light, bloom=.5)
        s.brush([(X + q2 * .5, top + 2.4), (X + q1 * .6, B - .6)], q * .55, [SIENNA, VIOLET][stage > 0], .55, .3, (1, 1, .6), solid=False)
        if stage < 2:
            for _ in range(3): s.dab(X + r.uniform(-q * .5, q * .5), B - hh * r.uniform(.2, .9), .9, .6, 0, UMBER, .5)
        s.pencil([(X - q1, B - 1), (X - q2, top + 1)], .34, .5, 0)
    if gate and stage < 2:
        x, h, q = max(towers, key=lambda t: t[1])
        w = 1.5
        s.wet(s.poly([(cx + x - w, 23.4), (cx + x - w, 20.6), (cx + x, 19.4), (cx + x + w, 20.6), (cx + x + w, 23.4)]), [UMBER, VIOLET], 1.1, .6, .1, bloom=0)
    if shells and stage < 2:
        for x in (-9, -3.4, 3.4, 9): fan(s, cx + x, cy + .2, 1.5, [ROSE, STRAW], r.uniform(-.4, .4), 3)
    if flag >= 0 and stage == 0:
        x, h, q = towers[flag]; X = cx + x; T = cy - h - 2.6
        s.brush([(X, T + .6), (X + .1, T - 5.4)], .7, UMBER, .9, .1, (1, 1, 1))
        if d == 3: s.brush([(X + .2, T - 1.6), (X + 1.6, T - 4), (X + 3.6, T - 6)], 1.9, (.82, .86, .93), .6, .2, (.3, 1, .2))
        else: lay(s, [(X + .2, T - 5.6), (X + 5, T - 4), (X + .2, T - 2.2)], [CORAL, ROSE], 1., .8, bloom=0)
    return s


def castles():
    return atlas([castle(d, st) for d in range(4) for st in range(4)], 4)


def patch():
    """Sand patted flat, waiting for someone. 34 x 18, middle."""
    s = Paint(34, 18, 1390)
    m = s.oval(17, 9, 13.6, 6.2)
    s.wet(m, [STRAW, SAND, ROSE], .30, 1.5, .5, run=6, bloom=.6)
    s.a *= .62
    r = s.r
    for i in range(7):                                              # hand-prints: four pats and a palm
        x, y = 17 + r.uniform(-9, 9), 9 + r.uniform(-3.4, 3.4)
        s.brush([(x, y), (x + 2.4, y - .3)], 1.1, SIENNA, .26, .2, (.5, 1, .4))
    return s


def moat(wet):
    """The ditch a companion digs. 44 x 24, middle."""
    s = Paint(44, 24, 1400 + wet)
    m = np.clip(s.oval(22, 12, 19.4, 9.8) - s.oval(22, 11.4, 14.6, 6.6), 0, 1)
    s.wet(m, [(.42, .78, .84), BLUE, VIOLET] if wet else [WETSAND, UMBER, VIOLET], .85, .8, .5, run=6, lit=.35, bloom=.6)
    for i in range(12):
        a = s.r.uniform(0, 6.28)
        s.dab(22 + np.cos(a) * 20.6, 12 + np.sin(a) * 10.6, 1.8, 1.3, a, SAND, .8)
    return s


# ---------------------------------------------------------------- the pools' life: 16 x 16 cells
def pool_life():
    c = [Paint(16, 16, 1500 + i) for i in range(12)]
    def fishy(s, cols, y=8.2, l=5.6, h=2.1, spots=0):
        lay(s, curve([(8 - l, y), (8 - l * .4, y - h), (8 + l * .4, y - h * .7), (8 + l * .8, y - .3), (8 + l * .4, y + h * .7), (8 - l * .4, y + h)]), cols, .9, .8, run=2, lit=.55, bloom=0)
        lay(s, [(8 + l * .65, y), (8 + l * 1.15, y - 2), (8 + l * .98, y), (8 + l * 1.15, y + 1.9)], cols, .8, .8, bloom=0)
        s.wet(s.oval(8 - l * .62, y - .5, .5, .5), [(.1, .1, .14)], 1.3, .3, 0, bloom=0)
        for _ in range(spots): s.dab(8 + s.r.uniform(-l * .4, l * .4), y + s.r.uniform(-1, 1), .9, .7, 0, UMBER, .8)
    def shrimpy(s, cols, k):
        t = np.linspace(.2, 2.7, 12)
        p = np.stack([8.6 + np.cos(t) * 4.2 * k, 10 - np.sin(t) * 4 * k], 1)
        s.brush(p, 2.8 * k, cols[0], .7, .05, (.3, 1, .5)); s.brush(p + [0, .5], 1., cols[1], .7, .2, (.3, 1, .4))
        for j in range(4): s.brush([p[3 + j * 2], p[3 + j * 2] + [-.2, 2.6]], .35, cols[1], .75, 0, (1, 1, .5))
        h = p[-1]
        s.brush([h, h + [-2, -2], h + [-4.4, -2.4]], .3, cols[1], .8, 0, (1, 1, .5)); s.brush([h, h + [-2.4, -.6], h + [-4.6, .6]], .3, cols[1], .8, 0, (1, 1, .5))
        s.dab(h[0] + .3, h[1] - .6, .8, .8, 0, (.1, .1, .14), 1.2)
    shrimpy(c[0], [ROSE, CORAL], .85)
    fishy(c[1], [OLIVE, UMBER, OCHRE], spots=6)
    s = c[2]                                                        # beadlet anemone
    for k in range(17):
        a = np.pi * (1.02 + .96 * k / 16) + s.r.normal(0, .05); L = s.r.uniform(3.8, 5)
        s.brush([(8 + np.cos(a) * 1.6, 9.6 + np.sin(a) * 1), (8 + np.cos(a) * L * .8, 9.4 + np.sin(a) * L * .8), (8 + np.cos(a) * L * 1.15, 9.8 + np.sin(a) * L)], 1., [CORAL, (.88, .26, .30)][k % 2], .85, .05, (1, 1, .5))
    lay(s, curve([(4.8, 12.6), (5, 9.6), (8, 8.8), (11, 9.6), (11.2, 12.6), (8, 13.6)]), [(.84, .24, .26), CORAL], 1.1, .7, lit=.5, bloom=0)
    star(c[3], 8, 8, 5.4, [(.95, .52, .26), CORAL, OCHRE], .35)
    s = c[4]                                                        # hermit crab
    for q in ((3.4, 11.6), (4.6, 12.8), (6.4, 13)): s.brush([(7, 10.4), (q[0] + 1, 10.6), q], .8, CORAL, .95, 0, (1, 1, .4))
    lay(s, curve([(2.4, 10.4), (3, 8.6), (4.8, 8.6), (5.4, 10.4), (4, 11.6)]), [CORAL], 1., .8, bloom=0)
    lay(s, curve([(5, 11.6), (5.6, 6.6), (9, 3.8), (12.6, 6.6), (13, 10.6), (9, 12.6)]), [SIENNA, OCHRE, VIOLET], .85, .9, lit=.75, bloom=.2)
    t = np.linspace(0, 8, 24); s.brush(np.stack([9.2 + np.cos(t) * t * .36, 8.4 + np.sin(t) * t * .34], 1), .5, UMBER, .75, .1, (1, 1, 1))
    s = c[5]                                                        # periwinkle
    lay(s, curve([(4.8, 10.6), (5, 7.6), (7.6, 5.2), (10.6, 7), (11.2, 10.4), (8, 11.8)]), [SLATE, DEEP, UMBER], 1.05, .9, lit=.65, bloom=0)
    t = np.linspace(0, 7, 20); s.brush(np.stack([8 + np.cos(t) * t * .3, 8.2 + np.sin(t) * t * .3], 1), .4, (.16, .18, .28), .8, .1, (1, 1, 1))
    fishy(c[6], [STRAW, SAGE, OCHRE], l=5, h=1.7, spots=3)
    shrimpy(c[7], [(.80, .88, .90), BLUE], 1.)
    s = c[8]                                                        # seahorse
    s.brush([(7, 3.4), (8.6, 5.4), (9.6, 8.2), (8.2, 10.8), (8.6, 13), (10.4, 13.4), (10.2, 11.9)], 3., (.98, .70, .24), .95, .05, (.7, 1.1, .2))
    s.brush([(7.6, 3.8), (5.4, 4.2), (3.6, 5)], 1.3, OCHRE, .95, .05, (1, 1, .7)); s.dab(7, 3.6, .8, .8, 0, (.12, .1, .14), 1.3)
    for j, (x, y) in enumerate(((10.2, 5.4), (11, 7), (10.9, 8.6))): s.dab(x, y, 1.8, .8, -.3, CORAL, .9)
    for y in (6.4, 7.8, 9.2, 10.6): s.brush([(8, y), (10, y - .3)], .35, SIENNA, .7, .1, solid=False)
    s = c[9]                                                        # little octopus
    for k in range(7):
        x = 3.6 + k * 1.45; s.brush([(8 + (x - 8) * .5, 8.6), (x - .4, 11), (x + (x - 8) * .2, 13), (x + (x - 8) * .36 + .6, 12.4)], 1.4, [(.84, .36, .44), ROSE][k % 2], .95, .05, (1, .9, .3))
    lay(s, curve([(4.2, 7.6), (5, 4), (8, 2.4), (11.2, 4), (11.8, 7.6), (8, 9.8)]), [(.84, .38, .46), VIOLET, CORAL], .95, .8, lit=.6, bloom=.5)
    for x in (6.4, 9.6): s.wet(s.oval(x, 7.4, .6, .7), [(.1, .1, .14)], 1.3, .3, 0, bloom=0)
    s = c[10]                                                       # moon jelly
    for k in range(9): x = 4.4 + k * .9; s.brush([(x, 8.4), (x + s.r.normal(0, .8), 11), (x + s.r.normal(0, 1), 14)], .5, VIOLET, .6, .15, (1, 1, .2))
    lay(s, curve([(2.8, 8.4), (4, 4.6), (8, 2.8), (12, 4.6), (13.2, 8.4), (8, 9.6)]), [(.80, .82, .96), VIOLET, (.74, .88, .96)], .6, 1.4, lit=.7, bloom=.5)
    for x, y in ((6.6, 5.4), (9.4, 5.4), (6.8, 7.2), (9.2, 7.2)): s.wet(s.oval(x, y, 1., .8), [VIOLET], .3, 1.6, 0, bloom=0, body=False)
    s = c[11]                                                       # pipefish
    s.brush([(1.4, 7.4), (5, 8.6), (10, 7.4), (14.8, 8.8)], 1.9, (.52, .68, .30), .95, .05, (.5, 1, .2)); s.brush([(4, 8), (9, 7.2), (13, 7.8)], .4, PINE, .7, .2, solid=False)
    s.dab(3, 7.6, .7, .7, 0, (.1, .1, .14), 1.3); s.dab(8.6, 6.4, 2., .8, -.2, SAGE, .6)
    return atlas(c, 12)


# ---------------------------------------------------------------- boats, bottles, the companion's digging
def boat():
    """0 a driftwood hull and mast, 1 the sail alone, in white, to be tinted. 16 x 16, foot (8, 12)."""
    a = Paint(16, 16, 1600)
    a.brush([(8, 11), (8.1, 1.6)], .9, UMBER, .9, .05, (1, 1, .8))
    lay(a, curve([(1.4, 9.4), (5, 10.4), (11, 10.4), (14.8, 9.2), (12.6, 13), (8, 13.8), (3.6, 13)]), [SIENNA, UMBER, OCHRE], .95, .9, lit=.55, bloom=.2)
    a.brush([(1.6, 9.5), (8, 10.7), (14.6, 9.3)], .8, STRAW, .3, .1, (1, 1, 1))
    N = (16 * S, 16 * S)
    b = Paint(16, 16, 1601)
    m = np.maximum(b.rough(b.poly(spline([(8.8, 1.8), (12.6, 5), (14.2, 9)], 12).tolist() + [(8.8, 9.2)]), .1), b.rough(b.poly(spline([(7.3, 3), (4.4, 6), (2.6, 9)], 12).tolist() + [(7.3, 9.2)]), .1))
    v = 1 - .30 * np.clip((b.y - 2) / 8, 0, 1) * b.field(3) - .16 * smooth(.3, .7, b.field(2)) - .25 * np.clip(m - ndi.gaussian_filter(m, .5 * K), 0, 1)
    im = np.dstack([v, v, v, ndi.gaussian_filter(m, .2 * K)])
    q = im.shape[0] // N[0]
    im = im.reshape(N[0], q, N[1], q, 4).mean((1, 3))
    return atlas([a, Image.fromarray((im.clip(0, 1) * 255).astype(np.uint8), "RGBA")], 2)


def bottle_on(s, a, b):
    a, b = np.array(a, float), np.array(b, float)
    u = (b - a) / np.linalg.norm(b - a); n = np.array([-u[1], u[0]]); L = np.linalg.norm(b - a)
    side = [(0, 1.6), (.5, 2.5), (L * .55, 2.5), (L * .72, 1.3), (L, 1.1)]
    p = [a + u * d + n * w for d, w in side] + [a + u * d - n * w for d, w in side[::-1]]
    m = s.poly(p); over(s, m, .7)
    s.wet(m, [GLASS, (.34, .64, .66), SAGE], .80, 1.3, .06, run=3, lit=.65, bloom=.3)
    s.brush([a + u * 1.6, a + u * L * .32 + n * .3, a + u * L * .55], 2., STRAW, .42, .05, (1, 1, 1))
    s.brush([a + u * 1.6 + n * .9, a + u * L * .55 + n * .9], .3, UMBER, .6, .1, (1, 1, 1))
    s.brush([a + u * 1. - n * 1.6, a + u * L * .5 - n * 1.6], .6, (1, 1, 1), .01, 0, (1, 1, 1))
    s.brush([b - u * .4, b + u * 2.2], 1.9, SIENNA, 1., .05, (1, 1, 1))


def bottle():
    """0 lying in the wrack, 1 afloat. 20 x 16, foot (10, 12)."""
    a, b = Paint(20, 16, 1610), Paint(20, 16, 1611)
    a.wet(a.oval(10.4, 12, 8.4, 2.1), [VIOLET, WETSAND], .7, .5, .4)
    for p in ([(1.6, 13), (4, 12), (7, 12.8)], [(12, 13.4), (15, 12.4), (18.6, 13)], [(14, 12.6), (16, 10.8), (17.8, 10.6)]):
        a.brush(p, 1.2, KELP, .9, .15, (.5, 1, .3))
    bottle_on(a, (3.6, 11), (13.2, 8.6))
    bottle_on(b, (8, 12.4), (12, 4.6))
    w = b.y > 11.2 + .5 * np.sin(b.x * 1.4)
    b.ab = np.where(w[..., None], b.ab * .55 + np.array([.7, .2, .15]) * .5 * b.a[..., None], b.ab); b.a = b.a * np.where(w, .6, 1)
    return atlas([a, b], 2)


def doodles():
    """The little drawings on a message: loose ink with a touch of colour. 16 x 16 cells: none, shell, star, boat, wave, heart."""
    c = [Paint(16, 16, 1620 + i) for i in range(6)]
    P = (.26, .22, .30)
    def pen(s, p, w=.7): s.brush(p, w, P, .95, .1, (.7, 1, .5))
    s = c[1]
    t = np.linspace(np.pi * .95, 2.05 * np.pi, 15); fanp = np.stack([8 + np.cos(t) * 6, 9.6 + np.sin(t) * 6.6], 1)
    s.wet(s.poly(np.concatenate([fanp, [(9.4, 13), (6.6, 13)]])), [CORAL, ROSE], .55, .7, .5)
    pen(s, fanp)
    for k in range(1, 6): pen(s, [(8, 12.8), fanp[int(k * 14 / 6)] * .95 + np.array([8, 10]) * .05], .45)
    pen(s, [(6, 13.4), (8, 13.8), (10.2, 13.3)])
    s = c[2]
    q = [(8 + np.cos(-np.pi / 2 + k * .8 * np.pi) * 6.3, 8.6 + np.sin(-np.pi / 2 + k * .8 * np.pi) * 6.3) for k in range(6)]
    s.wet(s.oval(8.2, 8.8, 4, 3.8), [(1, .80, .34)], .6, .6, .6)
    for a, b in zip(q[:-1], q[1:]): pen(s, line(a, b, 4))
    s = c[3]
    s.wet(s.poly([(8.6, 2.4), (13.4, 9), (8.6, 9)]), [CORAL], .6, .7, .4); s.wet(s.oval(8, 14.4, 6.6, 1.1), [BLUE], .7, .6, .5)
    for p in ([(2, 10), (8, 10.5), (14.2, 9.8)], [(2, 10), (4, 13), (8, 13.4)], [(14, 10), (12, 13), (8, 13.4)], [(8.1, 10.4), (8, 2)], [(8, 2), (11.4, 5.6), (13.4, 9)], [(8.4, 9), (13.4, 9)]): pen(s, p)
    s = c[4]
    for y in (5.4, 10.4):
        x = np.linspace(1.2, 14.8, 30); w = np.stack([x, y - np.sin((x - 1) * .92) * 1.7], 1)
        s.wet(s.poly(np.concatenate([w, [(14.8, y + 3), (1.2, y + 3)]])), [BLUE, (.44, .80, .84)], .55, .5, .4, fade=1 - smooth(y + .5, y + 3, s.y)); pen(s, w)
    s = c[5]
    t = np.linspace(0, 6.28, 40); h = np.stack([8 + 6 * np.sin(t) ** 3, 7.4 - (13 * np.cos(t) - 5 * np.cos(2 * t) - 2 * np.cos(3 * t) - np.cos(4 * t)) * .39], 1)
    s.wet(s.poly(h), [CORAL, ROSE], .85, .7, .4); pen(s, h[1:-1])
    return atlas(c, 6)


def digging():
    """24 x 18 cells, middle (12, 9): 0 a dug hole, then what came up: 1 shell, 2 sea-glass, 3 sand-dollar; 4, 5 a crab running;
    6 the dimple over something buried, 7 a lump of thrown sand."""
    c = [Paint(24, 18, 1700 + i) for i in range(8)]
    s = c[0]
    lay(s, curve([(9, 12.6), (11, 6.4), (16, 5), (21, 7), (22.4, 11), (16, 14.4)]), [SAND, SIENNA, VIOLET], .9, .8, run=4, lit=.65)
    lay(s, curve([(2.6, 9.6), (5, 6.4), (10, 5.6), (14, 7.4), (14.6, 10.6), (10, 13.4), (5, 12.8)]), [UMBER, VIOLET, SIENNA], 1.15, .6, run=4, lit=.45, light=(s.y - 9) / 4)
    for _ in range(9): s.dab(12 + s.r.normal(0, 6), 12 + s.r.normal(0, 2), 1.2, .9, 0, SIENNA, .7)
    for k in (1, 2, 3): c[k].wet(c[k].oval(12.6, 11, 4.6, 1.9), [VIOLET, SLATE], .6, .3, .3)
    fan(c[1], 12, 9, 4., [CORAL, OCHRE, ROSE], .3, 6)
    lay(c[2], curve([(9, 10), (10.4, 6.6), (14.4, 7), (15.2, 10), (12, 11.4)]), [GLASS, (.36, .72, .74), BLUE], .95, 1.2, lit=.6, bloom=.3)
    dollar_on(c[3], 12, 9, 5.2)
    for k in (4, 5):
        s = c[k]; f = 1 if k == 4 else -1
        for sx in (-1, 1):
            for j in range(3):
                s.brush([(12 + sx * 3, 9.6 + j * .5), (12 + sx * (6 + j * .4 + f * sx * .5), 8.8 + j), (12 + sx * (6.8 + j * .5 + f * sx * (.8 - j * .5)), 11.4 + j * .9)], .8, (.80, .30, .26), .95, .05, (1, 1, .4))
            s.brush([(12 + sx * 3.4, 8), (12 + sx * 6, 6.4), (12 + sx * 6, 4.4 + f * sx * .5)], 1.3, CORAL, 1., .05, (1, 1, 1))
            lay(s, curve([(12 + sx * 4.6, 4.6), (12 + sx * 5, 2.4), (12 + sx * 6.4, 3.4), (12 + sx * 7.6, 2.4), (12 + sx * 7.6, 4.8), (12 + sx * 6, 5.8)]), [CORAL, (.84, .30, .26)], 1., .8, bloom=0, lit=.3)
        lay(s, curve([(7.4, 9), (9, 6.4), (12, 5.8), (15, 6.4), (16.6, 9), (14.6, 11.8), (12, 12.4), (9.4, 11.8)]), [CORAL, (.86, .32, .26), OCHRE], 1., .9, lit=.65, bloom=.5)
        for sx in (-1, 1): s.brush([(12 + sx * 1.6, 6.4), (12 + sx * 1.8, 4.6)], .5, UMBER, .9, 0, (1, 1, 1)); s.wet(s.oval(12 + sx * 1.8, 4.3, .75, .75), [(.1, .1, .14)], 1.3, .3, 0, bloom=0)
    c[6].wet(c[6].oval(12, 9, 6.4, 3.3), [UMBER, VIOLET], .7, .7, .5, lit=.5, light=(c[6].y - 9) / 3)
    s = c[7]
    for x, y, q in ((12, 9, 2.), (9, 10.4, 1.1), (15, 8, 1.2)): s.wet(s.oval(x, y, q, q * .8), [SAND, SIENNA], .9, .9, .3, bloom=0)
    return atlas(c, 8)


def prints():
    """A shoe and a paw pressed into wet sand, heading right. 10 x 8 cells, middle."""
    a, b = Paint(10, 8, 1800), Paint(10, 8, 1801)
    a.wet(np.maximum(a.poly(curve([(3.9, 2.7), (6.6, 2.3), (8.6, 4), (6.8, 5.8), (4, 5.4)])), a.oval(2.4, 4, 1.25, 1.2)), [UMBER, VIOLET, SIENNA], .85, .9, .05, lit=.35, light=(a.y - 4) / 2, bloom=0)
    b.wet(b.oval(3.6, 4, 1.7, 1.45), [UMBER, VIOLET], .85, .8, .03, bloom=0)
    for x, y in ((5.6, 2.1), (6.8, 3.4), (6.8, 4.7), (5.6, 5.9)): b.wet(b.oval(x, y, .85, .6), [UMBER, VIOLET], .85, .6, 0, bloom=0)
    return atlas([a, b], 2)


def halo(n=96):
    """Colour let into wet paper: a soft round bloom with a crinkled edge, in white, to be tinted. n texels across."""
    y, x = np.mgrid[0:n, 0:n]; u, v = (x - n / 2 + .5) / (n / 2), (y - n / 2 + .5) / (n / 2)
    f = noise((n, n), 18, 1900) - .5
    d = np.hypot(u, v) + .30 * f * np.hypot(u, v)
    a = (1 - smooth(.0, .92, d)) ** 1.25 * .9 + .10 * np.exp(-((d - .80) / .035) ** 2)
    a *= .86 + .28 * noise((n, n), 3, 1901)
    return Image.fromarray((np.dstack([np.ones((n, n))] * 3 + [np.clip(a, 0, 1)]) * 255).astype(np.uint8), "RGBA")


# ---------------------------------------------------------------- the way home (cells and anchor as the other mediums' portals)
def portal(PW=60, PH=80, PANCHOR=71, PFRAMES=6):
    """A ring of sea-worn stones and one piece of driftwood, shells about its feet; the light in it is wet paint, turning."""
    cx, cy = PW / 2, PANCHOR - 8 - 18.
    f = Paint(PW, PH, 1950); r = f.r
    f.wet(f.oval(cx, PANCHOR + 1, 22, 3.2), [VIOLET, SLATE], .65, .3, .5)
    for i in range(15):
        a = np.pi * .70 + i / 14 * np.pi * 1.60
        x, y = cx + 16.6 * np.cos(a), cy + 24.2 * np.sin(a) + 3.4
        rx, ry = r.uniform(4.4, 5.3), r.uniform(4., 4.9)
        t = np.linspace(0, 2 * np.pi, 7)[:-1] + r.uniform(0, 1)
        k = r.uniform(.84, 1.14, 6)
        m = f.poly(curve(np.stack([x + np.cos(t) * rx * k * 1.04, y + np.sin(t) * ry * k * 1.04], 1))) * (f.y < PANCHOR + 1.4)
        over(f, m, .95)
        light = -((f.x - x) / rx * .55 + (f.y - y) / ry * .8)
        f.wet(m, [[SLATE, VIOLET, BLUE], [SIENNA, OCHRE, VIOLET], [SLATE, SAGE, VIOLET]][(i * 2) % 3], .85, .95, .2, run=4, lit=.88, light=light, bloom=.8)
        f.wet(m * smooth(.05, .35, -light), [SLATE, VIOLET], .5, .5, .2, body=False, bloom=0)
        t = np.linspace(np.pi * 1.0, np.pi * 1.6, 6); f.pencil(np.stack([x + np.cos(t) * rx * 1.03, y + np.sin(t) * ry * 1.05], 1), .4, .5)
    for x0 in (cx - 16, cx + 16): grass(f, x0, PANCHOR + 2, 12, 6, 7, [OLIVE, SAGE, LIME, STRAW], .9, .6)
    fan(f, cx - 9, PANCHOR + 1.6, 2.8, [CORAL, ROSE], -.2); fan(f, cx + 8, PANCHOR + 2, 2.4, [OCHRE, STRAW], .3); star(f, cx + 21, PANCHOR + .6, 3.2, [CORAL, OCHRE])
    N = (PH * S, PW * S)
    y, x = np.mgrid[0:N[0], 0:N[1]] / S
    q = np.hypot((x - cx) / 12.8, (y - cy) / 20.); a = np.arctan2((y - cy) / 20., (x - cx) / 12.8)
    gr = noise(N, 5, 1960) - .5; big = noise(N, 34, 1961) - .5
    inside = 1 - smooth(.95, 1.0, q + .05 * big)
    out = Image.new("RGBA", (N[1] * PFRAMES, N[0]))
    for k in range(PFRAMES):                                        # two washes chasing one another round, each with its dried edge
        w = np.sin(2 * a + q * 5.2 - k / PFRAMES * 2 * np.pi + 1.4 * big)
        e = np.exp(-((w - .1) / .10) ** 2)
        v = 1.04 - .20 * smooth(.0, .25, w) - .16 * e - .26 * smooth(.45, 1., q) + .10 * gr
        out.paste(Image.fromarray((np.dstack([v, v, v, inside * (.80 + .2 * smooth(.3, .9, q))]).clip(0, 1) * 255).astype(np.uint8), "RGBA"), (k * N[1], 0))
    d = np.hypot((x - cx) / 25., (y - cy - 1) / 33.) + .10 * big
    ray = .55 * np.exp(-((d - 1.02) / .05) ** 2) * (noise(N, 9, 1962) > .42) + .35 * (1 - smooth(.6, 1.05, d)) * smooth(.45, .7, d)
    ray *= 1 - smooth(PANCHOR - 14, PANCHOR - 6, y)
    ring = Image.fromarray((np.dstack([np.ones(N)] * 3 + [ndi.gaussian_filter(ray, 1.).clip(0, 1) * .6]) * 255).astype(np.uint8), "RGBA")
    return f, out, ring
