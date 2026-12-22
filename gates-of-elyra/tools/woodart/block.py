"""WOODBLOCK PRINT: blocks, a key line and paper. The drawing engine behind Drifthallow's art.

A Print is a piece of paper measured in GAME px. Nothing on it is brushed: every colour is a flat block with a cut
edge, laid one after another, and a last dark block, the key, carries the lines. What makes it a print and not a flat
drawing:

  grain      the plank shows in every flat, as fine streaks across it
  grade      (bokashi) a block wiped by hand before printing, so its colour runs out to nothing one way
  register   the colour blocks sit a hair off the key line, so a sliver of paper shows along one side
  paper      snow is where nothing was printed at all

Drawn at S texels a game px (3: one texel a pixel on a 1080p screen); files are named "@3x". Deterministic: every Print
has its own seeded generator. Tools only (numpy, scipy, Pillow); the PNGs are committed.
"""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.interpolate import CubicSpline

S = 3
SS = 3
K = S * SS
PAPER = (.958, .946, .912)
PALE = (.735, .815, .872)
MID = (.445, .590, .720)
DEEP = (.185, .325, .490)
KEY = (.085, .125, .225)                 # the key block: indigo, nearly black
OFF = (.38, .30)                         # how far the colour blocks sit off the key, px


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


class Print:
    def __init__(self, w, h, seed=0):
        self.w, self.h, self.seed = w, h, seed
        self.shape = (int(h * K), int(w * K))
        self.rgb = np.zeros(self.shape + (3,)) + PAPER
        self.a = np.zeros(self.shape)
        self.r = np.random.default_rng(seed)
        self.grain = noise(self.shape, (2.6, 90), seed + 1) * .65 + noise(self.shape, (6, 200), seed + 2) * .35
        self.y, self.x = np.mgrid[0:self.shape[0], 0:self.shape[1]] / K

    # ---- shapes (0..1 masks, hard edged)
    def poly(self, *shapes, off=(0, 0)):
        im = Image.new("L", self.shape[::-1], 0)
        d = ImageDraw.Draw(im)
        for pts in shapes:
            d.polygon([((float(x) + off[0]) * K, (float(y) + off[1]) * K) for x, y in pts], fill=255)
        return np.asarray(im) / 255.

    def oval(self, x, y, rx, ry, a=0., wob=0.):
        t = np.linspace(0, 2 * np.pi, 48, endpoint=False)
        k = 1 + wob * (np.sin(t * 2 + self.seed) * .5 + np.sin(t * 3 + self.seed * 1.7) * .5)
        px, py = np.cos(t) * rx * k, np.sin(t) * ry * k
        return [(x + p * np.cos(a) - q * np.sin(a), y + p * np.sin(a) + q * np.cos(a)) for p, q in zip(px, py)]

    # ---- printing
    def block(self, m, col, grain=.10, grade=None, clip=None, solid=True):
        """One flat colour through the cut shape `m`. `grade` (0..1) wipes it out; `clip` keeps it inside a shape."""
        if clip is not None:
            m = m * clip
        k = m if grade is None else m * np.clip(grade, 0, 1)
        # the plank: streaks where the colour printed thin
        k = k * (1 - grain * 1.6 * smooth(.52, .86, self.grain))
        c = np.array(col) * (1 + grain * .55 * (self.grain[..., None] - .5))
        self.rgb = self.rgb * (1 - k[..., None]) + c * k[..., None]
        if solid:
            self.a = np.maximum(self.a, m)

    def bare(self, m):
        """Paper: where the block was cut away."""
        self.rgb = self.rgb * (1 - m[..., None]) + np.array(PAPER) * m[..., None]
        self.a = np.maximum(self.a, m)

    def cut(self, pts, w, col=KEY, taper=(.35, 1., .25), n=None, wob=.10):
        """A carved line: crisp, swelling a little along its way and ending in a point."""
        P = np.array(pts, float)
        n = n or max(6, int(np.sum(np.hypot(*np.diff(P, axis=0).T)) * 1.5))
        c = spline(P, n)
        T = np.gradient(c, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        N = np.stack([-T[:, 1], T[:, 0]], 1)
        t = np.linspace(0, 1, n)
        hw = w * .5 * np.interp(t, [0, .5, 1], taper) * (1 + wob * np.interp(t, np.linspace(0, 1, 7), self.r.normal(0, 1, 7)))
        hw = np.clip(hw, .09, None)[:, None]
        m = self.poly(np.concatenate([c + N * hw, (c - N * hw)[::-1]]))
        self.rgb = self.rgb * (1 - m[..., None]) + np.array(col) * m[..., None]
        self.a = np.maximum(self.a, m)
        return m

    def outline(self, m, w=.55, col=KEY, heavy=.45):
        """The key line round a shape, inside and out, heavier along the lower right."""
        inside = ndi.distance_transform_edt(m > .5) / K
        outside = ndi.distance_transform_edt(m <= .5) / K
        sm = ndi.gaussian_filter(m, 1.2 * K)
        gy, gx = np.gradient(sm)
        g = np.hypot(gx, gy) + 1e-9
        low = np.clip((-gx * .5 - gy * .86) / g, -1, 1)
        ww = w * (1 + heavy * low)
        line = np.where(m > .5, inside < ww * .5, outside < ww * .5).astype(float)
        self.rgb = self.rgb * (1 - line[..., None]) + np.array(col) * line[..., None]
        self.a = np.maximum(self.a, line)
        return line

    # ---- out
    def image(self):
        a = np.clip(self.a, 0, 1)
        out = np.dstack([self.rgb * a[..., None], a])
        H, W = self.shape[0] // SS, self.shape[1] // SS
        out = out[:H * SS, :W * SS].reshape(H, SS, W, SS, 4).mean((1, 3))
        al = out[..., 3:]
        rgb = np.where(al > 1e-3, out[..., :3] / np.maximum(al, 1e-3), np.array(KEY))
        return Image.fromarray((np.clip(np.dstack([rgb, al]), 0, 1) * 255 + .5).astype(np.uint8), "RGBA")
