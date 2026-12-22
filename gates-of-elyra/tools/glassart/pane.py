"""GLASS PAINTING: enamel laid on the back of a pane. The drawing engine behind Stillglass's art.

A Pane is a sheet of glass measured in GAME px. The picture is painted on its far side and seen through it, so it is
painted in the order you'd never use on canvas: what is nearest you first. What that gives it, and paper can't:

  enamel     colour with no brush in it: smooth, deep at the edge, lit from inside
  line       one fine dark line round each thing, laid before the colour, so the colour never covers it
  touches    the lights: small, bright, wet-looking strokes, perfectly crisp because they went on first
  leaf       silver and gold leaf behind the glass, where the picture should answer the light (the lake is all silver)

Drawn at S texels a game px (3: one texel a pixel on a 1080p screen); files are named "@3x". Deterministic: every Pane
has its own seeded generator. Tools only (numpy, scipy, Pillow); the PNGs are committed.
"""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.interpolate import CubicSpline

S = 3
SS = 3
K = S * SS
LINE = (.055, .135, .175)                # bottle-dark
GOLD = (.955, .800, .450)
SILVER = (.835, .895, .915)
LIGHT = np.array((-.55, -.83))           # toward the light


def noise(shape, size, seed, wrap=False):
    r = np.random.default_rng(seed)
    n = ndi.gaussian_filter(r.standard_normal(shape), np.array(size) * .5, mode="wrap" if wrap else "reflect")
    n = (n - n.mean()) / (n.std() + 1e-9)
    return np.clip(.5 + n * .22, 0, 1)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def spline(pts, n):
    P = np.array(pts, float)
    if len(P) < 3:
        t = np.linspace(0, 1, n)[:, None]
        return P[0] * (1 - t) + P[-1] * t
    return CubicSpline(np.linspace(0, 1, len(P)), P)(np.linspace(0, 1, n))


def ramp(cols, f):
    """Colours evenly spaced along f (0..1), blended smoothly."""
    C = np.array(cols, float)
    x = np.clip(f, 0, 1) * (len(C) - 1)
    return np.stack([np.interp(x, np.arange(len(C)), C[:, i]) for i in range(3)], -1)


class Pane:
    def __init__(self, w, h, seed=0):
        self.w, self.h, self.seed = w, h, seed
        self.shape = (int(h * K), int(w * K))
        self.rgb = np.zeros(self.shape + (3,)) + LINE
        self.a = np.zeros(self.shape)
        self.r = np.random.default_rng(seed)
        self.y, self.x = np.mgrid[0:self.shape[0], 0:self.shape[1]] / K

    # ---- shapes
    def poly(self, *shapes):
        im = Image.new("L", self.shape[::-1], 0)
        d = ImageDraw.Draw(im)
        for pts in shapes:
            d.polygon([(float(x) * K, float(y) * K) for x, y in pts], fill=255)
        return np.asarray(im) / 255.

    def oval(self, x, y, rx, ry, a=0., wob=0., n=48):
        t = np.linspace(0, 2 * np.pi, n, endpoint=False)
        ph = self.r.uniform(0, 6.28, 2)
        k = 1 + wob * (np.sin(t * 2 + ph[0]) * .5 + np.sin(t * 3 + ph[1]) * .5)
        px, py = np.cos(t) * rx * k, np.sin(t) * ry * k
        return [(x + p * np.cos(a) - q * np.sin(a), y + p * np.sin(a) + q * np.cos(a)) for p, q in zip(px, py)]

    # ---- laying it on
    def lay(self, m, col, k=1.):
        """Colour (one, or an image of it) through a mask."""
        m = m * k
        self.rgb = self.rgb * (1 - m[..., None]) + np.asarray(col) * m[..., None]
        self.a = np.maximum(self.a, m)

    def enamel(self, m, cols, f=None, edge=2.2, deep=.35):
        """Smooth colour, `cols` from dark to light along f (how lit; worked out from the shape if not given), deepening
        toward the shape's edge as glass does."""
        if f is None:
            f = self.lit(m)
        d = ndi.distance_transform_edt(m > .5) / K
        f = f - deep * np.exp(-d / edge)
        self.lay(m, ramp(cols, f))

    def lit(self, m, k=4.):
        """How much a rounded shape faces the light (0..1)."""
        ys, xs = np.nonzero(m > .5)
        if len(ys) == 0:
            return m
        cx, cy = xs.mean() / K, ys.mean() / K
        rx, ry = max(1, (xs.max() - xs.min()) / K / 2), max(1, (ys.max() - ys.min()) / K / 2)
        return .52 + .46 * ((self.x - cx) / rx * LIGHT[0] + (self.y - cy) / ry * LIGHT[1])

    def touch(self, pts, w, col, taper=(.3, 1., .1), k=1., n=None):
        """One stroke of the brush: wet, tapering."""
        P = np.array(pts, float)
        n = n or max(6, int(np.sum(np.hypot(*np.diff(P, axis=0).T)) * 1.5))
        c = spline(P, n)
        T = np.gradient(c, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        N = np.stack([-T[:, 1], T[:, 0]], 1)
        hw = np.clip(w * .5 * np.interp(np.linspace(0, 1, n), [0, .5, 1], taper), .08, None)[:, None]
        outline = np.concatenate([c + N * hw, (c - N * hw)[::-1]])
        # only the bit of the pane it covers
        x0, y0 = np.maximum(0, np.floor((outline.min(0) - .3) * K)).astype(int)
        x1, y1 = np.ceil((outline.max(0) + .3) * K).astype(int) + 1
        x1, y1 = min(x1, self.shape[1]), min(y1, self.shape[0])
        if x1 <= x0 or y1 <= y0:
            return
        im = Image.new("L", (x1 - x0, y1 - y0), 0)
        ImageDraw.Draw(im).polygon([(px * K - x0, py * K - y0) for px, py in outline], fill=255)
        m = np.asarray(im) / 255. * k
        self.rgb[y0:y1, x0:x1] = self.rgb[y0:y1, x0:x1] * (1 - m[..., None]) + np.array(col) * m[..., None]
        self.a[y0:y1, x0:x1] = np.maximum(self.a[y0:y1, x0:x1], m)

    def dot(self, x, y, r, col, k=1.):
        self.touch([(x - r * .6, y), (x + r * .6, y)], r * 2, col, taper=(.7, 1, .7), k=k)

    def outline(self, m, w=.5, col=LINE, heavy=.35):
        inside = ndi.distance_transform_edt(m > .5) / K
        outside = ndi.distance_transform_edt(m <= .5) / K
        gy, gx = np.gradient(ndi.gaussian_filter(m, 1.2 * K))
        g = np.hypot(gx, gy) + 1e-9
        ww = w * (1 + heavy * np.clip(-(gx * -LIGHT[0] + gy * -LIGHT[1]) / g, -1, 1))
        self.lay(np.where(m > .5, inside < ww * .5, outside < ww * .5).astype(float), col)

    # ---- out
    def image(self):
        a = np.clip(self.a, 0, 1)
        out = np.dstack([self.rgb * a[..., None], a])
        H, W = self.shape[0] // SS, self.shape[1] // SS
        out = out[:H * SS, :W * SS].reshape(H, SS, W, SS, 4).mean((1, 3))
        al = out[..., 3:]
        rgb = np.where(al > 1e-3, out[..., :3] / np.maximum(al, 1e-3), np.array(LINE))
        return Image.fromarray((np.clip(np.dstack([rgb, al]), 0, 1) * 255 + .5).astype(np.uint8), "RGBA")
