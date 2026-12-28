"""CUT PAPER, LIT FROM BEHIND: a stack of thin coloured sheets with a lantern on the far side. The drawing engine behind
Lanternfold's art.

A Stack is measured in GAME px and built from the back (nearest the lantern) to the front (nearest you). Nothing here is
painted: a colour is what one sheet lets through, so two sheets are deeper than one, and what stands behind a sheet shows
through it, softer the further back it is. What that gives it:

  sheet      a piece of thin paper: light comes through it, with whatever is behind it as a soft dark shape
  card       a piece too thick for light: only its cut edge catches any
  holes      cut out of a sheet, so the light comes straight through
  edge       every cut edge is a hair brighter: that's the paper's own thickness, glowing

The picture is how much light comes through (white: all of it). The game multiplies it by the light that reaches the
place the thing stands (assets/paper_light.gdshader), so one tree is gold by the lantern and plum far from it.

Drawn at S texels a game px (3); files are named "@3x". Deterministic: every Stack has its own seed. Tools only
(numpy, scipy, Pillow); the PNGs are committed.
"""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

S = 3
SS = 3
K = S * SS

CARD = (.135, .085, .150)
SHEETS = {
    "cream": (.99, .93, .78), "straw": (.99, .84, .52), "amber": (.98, .68, .30), "coral": (.96, .50, .34),
    "rose": (.93, .55, .56), "crimson": (.80, .25, .25), "plum": (.50, .24, .42), "indigo": (.29, .33, .58),
    "teal": (.24, .56, .56), "sea": (.45, .74, .66), "sage": (.62, .73, .44), "sky": (.60, .76, .82),
    "dusk": (.60, .50, .72),
}


def col(c):
    return np.array(SHEETS[c] if isinstance(c, str) else c, float)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(shape, size, seed):
    r = np.random.default_rng(seed)
    n = ndi.gaussian_filter(r.standard_normal(shape), np.array(size) * .5, mode="wrap")
    return (n - n.mean()) / (n.std() + 1e-9)


class Stack:
    def __init__(self, w, h, seed=0, zoom=1.):
        """`zoom`: everything drawn at that size (w and h too)."""
        self.w, self.h, self.z = w * zoom, h * zoom, zoom
        w, h = self.w, self.h
        self.shape = (int(round(h * K)), int(round(w * K)))
        self.t = np.ones(self.shape + (3,))        # the light coming through so far
        self.a = np.zeros(self.shape)
        self.r = np.random.default_rng(seed)
        # the paper itself: a few long fibres and a soft cloudiness, seen because the light is behind it
        n = noise(self.shape, (K * 3.5, K * 3.5), seed + 1) * .022 + noise(self.shape, (K * .3, K * 1.6), seed + 2) * .018 \
            + noise(self.shape, (K * 1.6, K * .3), seed + 3) * .018
        self.fibre = 1 + n
        self.y, self.x = np.mgrid[0:self.shape[0], 0:self.shape[1]] / K / zoom

    # ---- shapes: everything is lists of points in game px, y down
    def mask(self, *shapes, holes=()):
        im = Image.new("L", self.shape[::-1], 0)
        d = ImageDraw.Draw(im)
        for pts in shapes:
            d.polygon([(float(x) * K * self.z, float(y) * K * self.z) for x, y in pts], fill=255)
        for pts in holes:
            d.polygon([(float(x) * K * self.z, float(y) * K * self.z) for x, y in pts], fill=0)
        return np.asarray(im) / 255.

    def stroke(self, pts, w0, w1):
        """A tapering strip along pts, as a polygon."""
        P = np.array(pts, float)
        d = np.gradient(P, axis=0)
        n = np.stack([-d[:, 1], d[:, 0]], -1)
        n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
        w = np.linspace(w0, w1, len(P))[:, None] * .5
        return np.concatenate([P + n * w, (P - n * w)[::-1]])

    # ---- laying them down
    def lay(self, m, c, gap=1.6, k=1., deeper=None, edge=.30):
        """A sheet in front of everything so far, `gap` px nearer you. `deeper`: a map, 0 to 1, of where it is doubled over."""
        c = col(c)
        behind = self.t * self.a[..., None] + (1 - self.a[..., None])
        if gap > 0:
            behind = np.stack([ndi.gaussian_filter(behind[..., i], gap * K * .5) for i in range(3)], -1)
        thro = c[None, None] ** k * self.fibre[..., None] * (.22 + .78 * behind)
        if deeper is not None:
            thro = thro * (1 - deeper[..., None] * (1 - c) * .75)
        inner = ndi.gaussian_filter(m, K * .22)
        rim = np.clip((1 - inner) * 2.1, 0, 1) * m
        thro = thro + rim[..., None] * edge * (c * .30 + .70) * (.45 + .55 * behind)      # (the cut edge is the paper's white core)
        self.t = self.t * (1 - m[..., None]) + thro * m[..., None]
        self.a = np.maximum(self.a, m)
        return m

    def card(self, m, c=CARD, edge=.34, warm=(1., .72, .42)):
        """Too thick to see through."""
        inner = ndi.gaussian_filter(m, K * .20)
        rim = np.clip((1 - inner) * 2.0, 0, 1) * m
        body = np.array(c)[None, None] * self.fibre[..., None] + rim[..., None] * edge * np.array(warm)
        self.t = self.t * (1 - m[..., None]) + body * m[..., None]
        self.a = np.maximum(self.a, m)

    def light(self, m, c=(1., .80, .42)):
        """A window with a lamp of its own behind it."""
        self.t = self.t * (1 - m[..., None]) + np.array(c)[None, None] * self.fibre[..., None] * m[..., None]
        self.a = np.maximum(self.a, m)

    def drop(self, m, dx=0., dy=1.2, soft=1.4, k=.4):
        """The shadow a front sheet throws on what's behind it, where the light comes from the front (the cliff's frame)."""
        s = ndi.gaussian_filter(ndi.shift(m, (dy * K, dx * K), order=1), soft * K * .5) * k
        self.t *= (1 - s)[..., None]

    def glow(self, m, c, k=1.):
        self.t = self.t + (m * k)[..., None] * np.array(c)[None, None]

    def image(self):
        def down(q):
            h, w = q.shape[0] // SS, q.shape[1] // SS
            return q[:h * SS, :w * SS].reshape((h, SS, w, SS) + q.shape[2:]).mean((1, 3))
        a = down(self.a)
        rgb = down(self.t * self.a[..., None]) / np.maximum(a, 1e-3)[..., None]
        # what colour the clear edge texels are matters: they are filtered in
        solid = a > .5
        idx = ndi.distance_transform_edt(~solid, return_distances=False, return_indices=True)
        rgb = np.where(solid[..., None], rgb, rgb[idx[0], idx[1]])
        return Image.fromarray((np.clip(np.dstack([rgb, a]), 0, 1) * 255 + .5).astype(np.uint8), "RGBA")

    def save(self, path):
        self.image().save(path, optimize=True)


# ---- shapes everything is cut from
def leaf(x, y, a, n, w, tip=0.):
    """A leaf n long and w wide, pointing along a, its stalk at x, y."""
    t = np.linspace(0, 1, 9)
    half = np.sin(np.pi * t ** .8) * w * .5
    pts = np.concatenate([np.stack([t * n, half], -1), np.stack([t * n, -half], -1)[::-1]])
    c, s = np.cos(a), np.sin(a)
    return [(x + p * c - q * s, y + p * s + q * c) for p, q in pts]


def scallops(cx, cy, rx, ry, n, depth, a0=0., pointed=0., a1=None):
    """A round piece with n scallops round it (pointed: 0 round, 1 like leaves)."""
    th = np.linspace(a0, a0 + 2 * np.pi, n * 10, endpoint=False)
    f = np.abs(np.sin((th - a0) * n * .5))
    f = f ** (1 - .45 * pointed) if pointed < 0 else f * (1 - pointed) + (1 - np.abs(((th - a0) * n / (2 * np.pi)) % 1 * 2 - 1)) * pointed
    k = 1 - depth + depth * f
    return np.stack([cx + np.cos(th) * rx * k, cy + np.sin(th) * ry * k], -1)


def bend(x0, y0, x1, y1, k, n=14):
    """A curve between two points, bowed k of its length to one side."""
    t = np.linspace(0, 1, n)
    dx, dy = x1 - x0, y1 - y0
    b = np.sin(np.pi * t) * k
    return np.stack([x0 + dx * t - dy * b, y0 + dy * t + dx * b], -1)
