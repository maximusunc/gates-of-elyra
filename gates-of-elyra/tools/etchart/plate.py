"""ENGRAVING: the drawing engine behind the Ruin's art (tools/etchart/ruin.py, baked by tools/gen_ruin_etch.py).

A plate is cut, inked and printed, then tinted by hand. So there is never a grey: a shade is a set of LINES, all lying one way,
that swell where it is darker and break into dots where it is lighter; where one set isn't dark enough a second crosses it, then
a third. Which way the lines lie follows the thing (level on a wall's face, round a column, along a leaf). Round everything goes a
contour that swells and thins. Over the print, thin flat washes of colour, a little out of register.

Things are drawn at S texels a game px (3), supersampled K/S times, files named "@3x". Deterministic. Tools only."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

S, K = 3, 9
PAPER = np.array([.945, .900, .800])
INK = np.array([.120, .085, .070])
TINT = dict(paper=(1, 1, 1), stone=(.90, .90, .88), cool=(.80, .85, .87), buff=(.97, .91, .79), moss=(.77, .80, .61), leaf=(.62, .74, .48),
            earth=(.90, .81, .67), slate=(.74, .79, .86), rust=(.88, .60, .38), flame=(1., .80, .38), red=(.90, .42, .28),
            bronze=(.86, .70, .42), water=(.62, .77, .76), plum=(.80, .70, .80), pale=(1., .985, .95), iron=(.62, .62, .66))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(shape, scale, seed, wrap=False):
    """0..1, features `scale` samples across."""
    z = max(1, int(scale // 4))          # (soft noise is made small and blown up: the same thing, much faster)
    pad = 0 if wrap or z == 1 else 2
    sh = (shape[0] // z + pad, shape[1] // z + pad)
    n = ndi.gaussian_filter(np.random.default_rng(seed).normal(0, 1, sh), scale / z, mode="wrap" if wrap else "reflect")
    if z > 1:
        yy, xx = np.mgrid[0:shape[0], 0:shape[1]] / z
        n = ndi.map_coordinates(n, [yy, xx], order=1, mode="grid-wrap" if wrap else "nearest")
    n = (n - n.mean()) / (n.std() + 1e-9)
    return np.clip(.5 + n * .22, 0, 1)


def spline(pts, n=24):
    p = np.array(pts, float)
    if len(p) == 2:
        return p[0] + (p[1] - p[0]) * np.linspace(0, 1, n)[:, None]
    q = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
    out, m = [], max(2, n // (len(p) - 1))
    t = np.linspace(0, 1, m, endpoint=False)[:, None]
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.concatenate(out + [p[-1:]])


def ellipse(x, y, rx, ry, n=48, a0=0., a1=2 * np.pi):
    t = np.linspace(a0, a1, n, endpoint=a1 - a0 < 6.28)
    return np.stack([x + np.cos(t) * rx, y + np.sin(t) * ry], 1)


class Plate:
    """A piece w x h game px. wrap: "", "x" or "xy" for a tile. `print()` gives the finished picture."""

    def __init__(self, w, h, seed=0, wrap=""):
        self.w, self.h, self.wrap, self.seed = w, h, wrap, seed
        self.shape = (int(round(h * K)), int(round(w * K)))
        self.ink = np.zeros(self.shape)
        self.tint = np.ones(self.shape + (3,))
        self.a = np.zeros(self.shape)
        self._ways = {}
        self.r = np.random.default_rng(seed)
        self.y, self.x = (np.mgrid[0:self.shape[0], 0:self.shape[1]] + .5) / K
        w_ = wrap != ""
        self.wob = (noise(self.shape, 40, seed + 1, w_) - .5) * 1.0        # the hand's own waver
        self.bite = noise(self.shape, 11, seed + 2, w_)                    # how well each bit of a line took the ink
        self.dots = noise(self.shape, 5, seed + 3, w_)

    # ---- masks (True inside), in game px
    def poly(self, pts):
        im = Image.new("L", (self.shape[1], self.shape[0]))
        d = ImageDraw.Draw(im)
        for ox, oy in self._copies():
            d.polygon([((x + ox) * K, (y + oy) * K) for x, y in pts], fill=1)
        return np.array(im, bool)

    def _copies(self):
        return [(ox, oy) for ox in ((-self.w, 0, self.w) if "x" in self.wrap else (0,)) for oy in ((-self.h, 0, self.h) if "y" in self.wrap else (0,))]

    # ---- shade
    def way(self, deg, gap=1.35):
        """Lines lying at `deg` (0 level), `gap` px apart; whole numbers of them to a tile."""
        key = (round(float(deg), 1), gap)
        if key in self._ways:
            return self._ways[key]
        t = np.radians(deg)
        a, b = -np.sin(t) / gap, np.cos(t) / gap
        if "x" in self.wrap:
            a = round(a * self.w) / self.w
        if "y" in self.wrap:
            b = round(b * self.h) / self.h
        self._ways[key] = self.x * a + self.y * b
        return self._ways[key]

    @staticmethod
    def _box(mask, grow=0):
        """The part of the plate a mask lies in (so nothing else is worked out)."""
        ys, xs = np.flatnonzero(mask.any(1)), np.flatnonzero(mask.any(0))
        if len(ys) == 0:
            return None
        return (slice(max(0, ys[0] - grow), ys[-1] + 1 + grow), slice(max(0, xs[0] - grow), xs[-1] + 1 + grow))

    def lines(self, dark, *ways, base=.12, box=None):
        """How much ink lies where: `dark` 0..1 cut as lines along ways[0], crossed by ways[1] and ways[2] as it gets darker."""
        b = box or (slice(None), slice(None))
        bite, dots, wob = self.bite[b], self.dots[b], self.wob[b]
        dark = np.broadcast_to(dark, self.shape)[b] + (bite - .5) * .12
        cov = np.zeros(dark.shape)
        for u, lo in zip(ways, [.10, .46, .70]):
            w = np.clip((dark - lo) / (.95 - lo), 0, 1) ** .85 * .66 + (dark > lo) * base
            w = w * (1 - (w < .24) * (dots < .47) * .95)              # a faint line is only dots
            f = np.abs((u[b] + wob) % 1 - .5) * 2
            cov = np.maximum(cov, smooth(w + .10, w - .10, f) * (w > .03))
        return cov

    def shade(self, mask, dark, ways, tint="stone", keep=False):
        """Lay a surface: it hides what is under it (unless `keep`), in lines of `dark` along `ways`, tinted."""
        mask = np.asarray(mask, bool)
        b = self._box(mask)
        if b is None:
            return
        m = mask[b]
        ink, here = self.lines(dark, *ways, box=b), self.ink[b]
        here[m] = np.maximum(here, ink)[m] if keep else ink[m]
        if tint is not None:
            self.tint[b][m] = np.array(TINT[tint] if isinstance(tint, str) else tint)
        self.a[b][m] = 1

    def wash(self, mask, tint, k=1.):
        t = np.array(TINT[tint] if isinstance(tint, str) else tint)
        m = (np.asarray(mask, float) * k)[..., None]
        self.tint *= 1 - m + m * t

    # ---- contour
    def stroke(self, pts, w=.5, ends=.25, swell=True, body=False, curve=True, ink=1.):
        """A burin's line: thin where it enters and leaves, `w` px at its widest."""
        p = spline(pts, max(8, 6 * len(pts))) if curve else np.repeat(np.array(pts, float), 1, 0)
        t = np.linspace(0, 1, len(p))
        d = np.gradient(p, axis=0)
        d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9
        nrm = np.stack([-d[:, 1], d[:, 0]], 1)
        ww = (w * (ends + (1 - ends) * np.sin(np.pi * t) ** .7) if swell else np.full(len(p), w))[:, None] * .5
        m = self.poly(np.concatenate([p + nrm * ww, (p - nrm * ww)[::-1]]))
        self.ink[m] = np.maximum(self.ink[m], ink) if ink >= .5 else ink
        if body:
            self.a[m] = 1

    def edge(self, mask, w=.42, low=.35, ink=1.):
        """A contour round a mask, inside it, heavier low and to the right."""
        mask = np.asarray(mask, bool)
        b = (slice(None), slice(None)) if self.wrap else self._box(mask, 3)
        if b is None:
            return
        k = mask[b]
        d = ndi.distance_transform_edt(np.pad(k, 2))[2:-2, 2:-2] / K
        gy, gx = np.gradient(ndi.gaussian_filter(k.astype(float), 5))
        s = np.clip(-(gx * .5 + gy * .85) / (np.hypot(gx, gy) + 1e-6), -1, 1)
        ww = (w + low * s) * (.72 + .5 * self.bite[b])
        self.ink[b][k & (d < ww)] = ink

    def clear(self, mask):
        self.ink[np.asarray(mask, bool)] = 0

    def cast(self, mask, dx, dy, dark=.62, deg=22, soft=2.5):
        """Its shadow on whatever it stands on: lines only, no ground."""
        m = ndi.shift(np.asarray(mask, float), (dy * K, dx * K), order=0) > .5
        d = ndi.distance_transform_edt(m) / K
        cov = self.lines(dark * smooth(0, soft, d) + .02, self.way(deg), self.way(deg + 58)) * m
        free = self.a < .5
        self.shadow = np.maximum(getattr(self, "shadow", 0), cov * free)

    def foliage(self, x, y, h, lean, w=1.5, tint="leaf", dark=.3):
        """One blade or leaf, from its foot."""
        tip = np.array([x + lean, y - h])
        mid = np.array([x + lean * .25, y - h * .62])
        L = spline([(x - w * .3, y), mid + (-w * .5, 0), tip], 12)
        R = spline([(x + w * .3, y), mid + (w * .5, 0), tip], 12)
        m = self.poly(np.concatenate([L, R[::-1]]))
        rgt = self.poly(np.concatenate([spline([(x, y), mid, tip], 12), R[::-1]]))
        self.shade(m, dark * .4 + rgt * dark, [self.way(-70, .9)], tint)
        self.edge(m, .22, .10)
        self.stroke([(x, y), mid, tip], .22)

    # ---- the print
    def print(self, opaque=False):
        tint = np.stack([ndi.gaussian_filter(np.roll(self.tint[..., i], (2, 3), (0, 1)), 2.5, mode="wrap" if self.wrap else "nearest") for i in range(3)], -1)
        fibre = 1 + (noise(self.shape, 4, self.seed + 9, self.wrap != "") - .5) * .035 + (noise(self.shape, 90, self.seed + 8, self.wrap != "") - .5) * .06
        paper = np.clip(PAPER * tint * fibre[..., None], 0, 1)
        plate = np.clip(self.ink, 0, 1) * (.90 + .10 * self.bite)
        a = np.ones(self.shape) if opaque else self.a
        rgb = paper * (1 - plate[..., None]) + INK * plate[..., None]
        sh = getattr(self, "shadow", None)
        if sh is not None and not opaque:
            sa = sh * (1 - a) * .92
            rgb = np.where((a > .5)[..., None], rgb, INK)
            a = np.maximum(a, sa)
        f = K // S
        pre = np.concatenate([rgb * a[..., None], a[..., None]], -1)
        pre = pre.reshape(self.shape[0] // f, f, self.shape[1] // f, f, 4).mean((1, 3))
        out = np.where(pre[..., 3:] > 1e-4, pre[..., :3] / np.maximum(pre[..., 3:], 1e-4), INK)
        return Image.fromarray((np.concatenate([out, pre[..., 3:]], -1) * 255 + .5).astype(np.uint8), "RGBA")
