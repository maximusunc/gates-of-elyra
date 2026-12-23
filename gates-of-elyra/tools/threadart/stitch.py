"""EMBROIDERY: the drawing engine behind the Maze's art (tools/threadart/maze.py, baked by tools/gen_maze_thread.py).

Everything is made of single STITCHES: a length of wool lying on the cloth, round across, twisted along, tapering where it goes
down through the cloth at each end, with a little shadow beside it. Shapes are never filled with colour, only with stitches
(satin: side by side across a shape; long and short: broken up, so colours blend; stem: a rope along a line; a French knot).
Which way a stitch lies decides how much light it takes, so two patches of one colour laid two ways look different, as in silk.

Things are drawn at S texels a game px (3), supersampled K/S times, files named "@3x". Deterministic. Tools only."""
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

S, K = 3, 9
LIGHT = np.array([-.55, -.83])
FLOSS = dict(
    night=(.075, .120, .125), pine=(.105, .235, .175), leaf=(.190, .375, .205), moss=(.375, .520, .235), lime=(.610, .690, .330),
    sage=(.480, .580, .420), teal=(.110, .270, .290), sky=(.440, .640, .680), madder=(.610, .190, .165), rose=(.850, .420, .400),
    blush=(.950, .720, .640), gold=(.840, .610, .220), straw=(.960, .820, .500), cream=(.975, .925, .790), brown=(.330, .205, .130),
    oak=(.545, .355, .200), stone=(.660, .620, .540), plum=(.330, .165, .290), lilac=(.640, .490, .720), ink=(.130, .085, .090))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(shape, scale, seed, wrap=False):
    """0..1, features `scale` samples across."""
    r = np.random.default_rng(seed).normal(0, 1, shape)
    n = ndi.gaussian_filter(r, scale, mode="wrap" if wrap else "reflect")
    n = (n - n.mean()) / (n.std() + 1e-9)
    return np.clip(.5 + n * .22, 0, 1)


def spline(pts, n=24):
    """A smooth line through `pts` (Catmull-Rom)."""
    p = np.array(pts, float)
    if len(p) == 2:
        return p[0] + (p[1] - p[0]) * np.linspace(0, 1, n)[:, None]
    q = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
    out = []
    m = max(2, n // (len(p) - 1))
    for i in range(1, len(q) - 2):
        t = np.linspace(0, 1, m, endpoint=False)[:, None]
        a, b, c, d = q[i - 1:i + 3]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.concatenate(out + [p[-1:]])


def ellipse(x, y, rx, ry, turn=0., n=36):
    t = np.linspace(0, 2 * np.pi, n, endpoint=False)
    c, s = np.cos(turn), np.sin(turn)
    a, b = np.cos(t) * rx, np.sin(t) * ry
    return np.stack([x + a * c - b * s, y + a * s + b * c], 1)


class Cloth:
    """A piece w x h game px. wrap: "x" or "xy" for a tile."""

    def __init__(self, w, h, seed=0, wrap=""):
        self.w, self.h, self.wrap = w, h, wrap
        self.shape = (int(round(h * K)), int(round(w * K)))
        self.rgb = np.zeros(self.shape + (3,))
        self.a = np.zeros(self.shape)
        self.r = np.random.default_rng(seed)

    # ---- one stitch
    def stitch(self, p0, p1, w, col, sheen=1., shadow=.42, vary=.05):
        p0, p1 = np.array(p0, float), np.array(p1, float)
        if isinstance(col, str):
            col = FLOSS[col]
        col = np.array(col, float) * (1 + self.r.normal(0, vary))
        if self.wrap:
            for ox in ((-self.w, 0, self.w) if "x" in self.wrap else (0,)):
                for oy in ((-self.h, 0, self.h) if "y" in self.wrap else (0,)):
                    q0, q1 = p0 + (ox, oy), p1 + (ox, oy)
                    if max(q0[0], q1[0]) > -2 and min(q0[0], q1[0]) < self.w + 2 and max(q0[1], q1[1]) > -2 and min(q0[1], q1[1]) < self.h + 2:
                        self._lay(q0, q1, w, col, sheen, shadow)
        else:
            self._lay(p0, p1, w, col, sheen, shadow)

    def _lay(self, p0, p1, w, col, sheen, shadow):
        d = p1 - p0
        L = np.hypot(*d) + 1e-6
        d = d / L
        pad = w * .5 + .9
        lo = np.floor((np.minimum(p0, p1) - pad) * K).astype(int)
        hi = np.ceil((np.maximum(p0, p1) + pad) * K).astype(int)
        lo, hi = np.maximum(lo, 0), np.minimum(hi, (self.shape[1], self.shape[0]))
        if (hi <= lo).any():
            return
        X, Y = np.meshgrid((np.arange(lo[0], hi[0]) + .5) / K - p0[0], (np.arange(lo[1], hi[1]) + .5) / K - p0[1])
        n = np.array([-d[1], d[0]])
        box = np.s_[lo[1]:hi[1], lo[0]:hi[0]]
        s, v = X * d[0] + Y * d[1], X * n[0] + Y * n[1]
        t = np.clip(s / L, 0, 1)
        over = np.maximum(np.maximum(-s, s - L), 0)
        end = np.minimum(np.minimum(t, 1 - t) * L / (w * .9), 1)             # it narrows where it goes down
        half = w * .5 * (.62 + .38 * np.sqrt(end))
        u = np.hypot(v, over) / half
        # its shadow on what lies under it
        if shadow:
            sv = v - (n @ np.array([.28, .42]))
            ss = s - (d @ np.array([.28, .42]))
            so = np.maximum(np.maximum(-ss, ss - L), 0)
            sh = smooth(1.55, .7, np.hypot(sv, so) / half) * shadow * self.a[box]
            self.rgb[box] *= 1 - sh[..., None]
        m = smooth(1.06, .90, u)
        z = np.sqrt(np.clip(1 - np.clip(v / half, -1, 1) ** 2, 0, 1))
        side = np.clip(v / half, -1, 1) * (n @ LIGHT)                          # the side of the thread toward the light
        twist = np.sin((s * 1.9 / w + v / half * 1.1) * 2 * np.pi * .62)
        lie = 1 - abs(d @ LIGHT)                                              # a thread lying across the light shines
        shine = np.exp(-((t - .42) / .26) ** 2) * z ** 3 * (.10 + .30 * lie) * sheen
        c = col * (.50 + .42 * z + .26 * side + .055 * twist * z)[..., None] * (.80 + .20 * np.sqrt(end))[..., None]
        c = c + shine[..., None] * (.35 + .65 * col)
        self.rgb[box] = self.rgb[box] * (1 - m[..., None]) + np.clip(c, 0, 1) * m[..., None]
        self.a[box] = np.maximum(self.a[box], m)

    # ---- shapes
    def mask(self, poly):
        from PIL import ImageDraw
        im = Image.new("L", (self.shape[1], self.shape[0]))
        ImageDraw.Draw(im).polygon([tuple(p) for p in np.array(poly, float) * K], fill=255)
        return np.asarray(im) > 127

    def satin(self, shape, angle, col, w=.9, length=99., jitter=.35, sheen=1., gap=.84):
        """Stitches side by side at `angle` (radians) across a shape (a polygon, or a mask). `col`: a floss, a colour or
        f(x, y) -> either. Longer runs than `length` are broken up, unevenly, so rows interlock."""
        m = shape if isinstance(shape, np.ndarray) and shape.shape == self.shape else self.mask(shape)
        ys, xs = np.nonzero(m)
        if len(xs) == 0:
            return
        d = np.array([np.cos(angle), np.sin(angle)])
        n = np.array([-d[1], d[0]])
        P = np.stack([xs + .5, ys + .5], 1) / K
        V = P @ n
        T = P @ d
        step = w * gap
        row = np.floor((V - V.min()) / step).astype(int)
        for k in range(row.max() + 1):
            sel = np.abs(V - V.min() - (k + .5) * step) < .8 / K
            if not sel.any():
                continue
            t = np.sort(T[sel])
            cuts = np.nonzero(np.diff(t) > 2.5 / K)[0]
            for a, b in zip(np.r_[t[0], t[cuts + 1]], np.r_[t[cuts], t[-1]]):
                a, b = a + self.r.normal(0, jitter * .4), b + self.r.normal(0, jitter * .4)
                parts = [a]
                if b - a > length:
                    x = a + length * self.r.uniform(.35, 1.)
                    while x < b - length * .3:
                        parts.append(x)
                        x += length * self.r.uniform(.75, 1.2)
                parts.append(b)
                v = V.min() + (k + .5) * step
                for p, q in zip(parts[:-1], parts[1:]):
                    if q - p < .25:
                        continue
                    A, B = d * p + n * v, d * q + n * v
                    c = col((A[0] + B[0]) / 2, (A[1] + B[1]) / 2) if callable(col) else col
                    self.stitch(A, B, w, c, sheen)

    def rope(self, pts, w, col, bend=True, twist=.9, step=1.25):
        """Stem stitch along a line: short stitches lying aslant over one another."""
        c = spline(pts, 60) if bend else np.array(pts, float)
        seg = np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]
        n = max(1, int(seg[-1] / (w * step)))
        for i in range(n):
            s0, s1 = seg[-1] * (i - .15) / n, seg[-1] * (i + 1.35) / n
            a = np.array([np.interp(s0, seg, c[:, j]) for j in (0, 1)])
            b = np.array([np.interp(s1, seg, c[:, j]) for j in (0, 1)])
            d = (b - a) / (np.hypot(*(b - a)) + 1e-6)
            o = np.array([-d[1], d[0]]) * w * .22 * twist
            self.stitch(a + o, b - o, w * .82, col(i / n) if callable(col) else col, .6)

    def knot(self, x, y, r, col):
        """A French knot: wool wound round the needle and pulled down."""
        c = np.array(FLOSS[col] if isinstance(col, str) else col, float)
        for i, a in enumerate(np.linspace(0, 2 * np.pi, 6, endpoint=False) + self.r.uniform(0, 6)):
            b = a + 1.35
            self.stitch((x + np.cos(a) * r * .62, y + np.sin(a) * r * .55), (x + np.cos(b) * r * .62, y + np.sin(b) * r * .55), r * .80, c, .8)
        self.stitch((x - r * .28, y - r * .1), (x + r * .28, y + r * .05), r * .62, c * 1.08, 1.)

    def leaf(self, x, y, turn, length, wide, cols, w=.8):
        """A leaf in fishbone stitch: pairs of slanting stitches meeting along its middle, darker on the far side."""
        d = np.array([np.cos(turn), np.sin(turn)])
        n = np.array([-d[1], d[0]])
        k = max(2, int(length / (w * .92)))
        far = 1 if n @ LIGHT < 0 else -1
        for i in range(k):
            t = (i + .3) / k
            half = wide * .5 * np.sin(np.pi * min(1, t * .92 + .10)) ** .8
            mid = np.array([x, y]) + d * length * min(1, t + .16)
            for s in (far, -far):
                out = np.array([x, y]) + d * length * (t - .06) + n * s * half
                self.stitch(out, mid, w, cols[0] if s == far else cols[1])
        self.stitch(np.array([x, y]) + d * length * .82, np.array([x, y]) + d * length * 1.06, w * .9, cols[1])

    def under(self, soft=.7, dark=.38):
        """The shadow the whole piece drops on the cloth behind it (so it stands clear of the ground)."""
        sh = ndi.shift(ndi.gaussian_filter(self.a, soft * K), (.9 * K, .5 * K), order=1) * dark
        out = self.a + sh * (1 - self.a)
        self.rgb = np.where(out[..., None] > 1e-4, self.rgb * self.a[..., None] / np.maximum(out, 1e-4)[..., None], 0)
        self.a = out

    def image(self):
        f = K // S
        h, w = self.shape[0] // f * f, self.shape[1] // f * f
        a = self.a[:h, :w].reshape(h // f, f, w // f, f).mean((1, 3))
        c = (self.rgb * self.a[..., None])[:h, :w].reshape(h // f, f, w // f, f, 3).mean((1, 3)) / np.maximum(a, 1e-4)[..., None]
        return Image.fromarray((np.dstack([np.clip(c, 0, 1), np.clip(a, 0, 1)]) * 255 + .5).astype(np.uint8), "RGBA")
