"""INK WASH: brush, water and paper. The drawing engine behind Steamhollow's art.

A Sheet is a piece of paper measured in GAME px. Everything put on it is pigment: a colour is what the ink lets
through, and layers darken one another as real washes do. Two marks make everything:

  wash    a pool of wet colour: its edge wanders, the pigment gathers in a darker rim as it dries, and it can be let
          run out into clean water on any side (`fade`)
  brush   a stroke of many hairs: it swells and thins along its way, and as it runs dry the hairs part and the paper
          shows through (`dry`)

`body` says where a thing is solid (its paper hides what is behind it); everything else is see-through. Things are
drawn at S texels a game px (3: one texel a pixel on a 1080p screen); files are named "@3x". Deterministic: every Sheet
has its own seeded generator. Tools only (numpy, scipy, Pillow); the PNGs are committed.
"""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.interpolate import CubicSpline

S = 3
SS = 2
K = S * SS
PAPER = np.array([0.957, 0.938, 0.890])
INK = (0.13, 0.14, 0.17)                 # (what a full load of black ink lets through)


def noise(shape, size, seed, wrap=False):
    """Smooth noise, about 0..1, with features `size` texels across."""
    r = np.random.default_rng(seed)
    n = ndi.gaussian_filter(r.standard_normal(shape), size * .5, mode="wrap" if wrap else "reflect")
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


class Sheet:
    def __init__(self, w, h, seed=0):
        self.w, self.h, self.seed = w, h, seed
        self.shape = (int(h * K), int(w * K))
        self.ab = np.zeros(self.shape + (3,))
        self.a = np.zeros(self.shape)
        self.r = np.random.default_rng(seed)
        self.grain = noise(self.shape, 5, seed + 1) * .6 + noise(self.shape, 2, seed + 2) * .4
        self.blot = noise(self.shape, 60, seed + 3) * .65 + noise(self.shape, 22, seed + 4) * .35
        self.wx = noise(self.shape, 26, seed + 5) - .5
        self.wy = noise(self.shape, 26, seed + 6) - .5
        self.y, self.x = np.mgrid[0:self.shape[0], 0:self.shape[1]] / K

    # ---- shapes (0..1 masks)
    def poly(self, *shapes):
        im = Image.new("L", self.shape[::-1], 0)
        d = ImageDraw.Draw(im)
        for pts in shapes:
            d.polygon([(float(x) * K, float(y) * K) for x, y in pts], fill=255)
        return np.asarray(im) / 255.

    def oval(self, x, y, rx, ry, a=0.):
        t = np.linspace(0, 2 * np.pi, 40)
        px, py = np.cos(t) * rx, np.sin(t) * ry
        return self.poly(np.stack([x + px * np.cos(a) - py * np.sin(a), y + px * np.sin(a) + py * np.cos(a)], 1))

    def rough(self, m, amt):
        """The same shape with a wandering edge, `amt` px."""
        yy, xx = np.mgrid[0:self.shape[0], 0:self.shape[1]].astype(float)
        return ndi.map_coordinates(m, [yy + self.wy * amt * K * 4, xx + self.wx * amt * K * 4], order=1)

    # ---- pigment
    def lay(self, d, col):
        """Pigment of colour `col` at density map `d`, settling into the paper's grain."""
        d = np.clip(d * (.78 + .44 * self.grain), 0, 3)
        self.ab += d[..., None] * -np.log(np.clip(np.array(col, float), .02, 1.))

    def wash(self, m, col, dens=.6, rim=.5, rough=.5, soft=.35, fade=None, blot=.6, rim_w=1.1):
        m = self.rough(m, rough) if rough else m
        s = ndi.gaussian_filter(m, soft * K)
        inner = ndi.gaussian_filter(m, rim_w * K)
        edge = np.clip(s - inner, 0, 1) * 2.2           # the pigment pushed out to the edge as it dries
        d = s * dens * (1 - blot * .5 + blot * self.blot) + edge * rim * dens
        if fade is not None:
            d = d * np.clip(fade, 0, 1)
        self.lay(d, col)

    def body(self, m, a=1., soft=.25, fade=None):
        s = ndi.gaussian_filter(m, soft * K) * a
        if fade is not None:
            s = s * np.clip(fade, 0, 1)
        self.a = np.maximum(self.a, s)

    def brush(self, pts, w, col=INK, dens=.9, dry=.2, press=(.35, 1., .15), solid=True, wob=.12, alpha=1.):
        """One stroke through `pts`, `w` px at its widest. `press`: how hard at the start, middle and end."""
        R = self.r
        P = np.array(pts, float)
        L = np.sum(np.hypot(*np.diff(P, axis=0).T))
        n = max(6, int(L * 1.6))
        c = spline(P, n)
        T = np.gradient(c, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        N = np.stack([-T[:, 1], T[:, 0]], 1)
        t = np.linspace(0, 1, n)
        pr = np.interp(t, [0, .06, .45, .9, 1], [press[0] * .5, press[0], press[1], (press[1] + press[2] * 2) / 3, press[2] * .4])
        pr = pr * (1 + wob * np.interp(t, np.linspace(0, 1, 9), R.normal(0, 1, 9)))
        hw = np.clip(w * .5 * pr, .12, None)
        x0, y0 = np.floor(c.min(0) - w - 1) * K
        x1, y1 = np.ceil(c.max(0) + w + 1) * K
        x0, y0 = int(max(0, x0)), int(max(0, y0))
        x1, y1 = int(min(self.shape[1], x1)), int(min(self.shape[0], y1))
        if x1 <= x0 or y1 <= y0:
            return
        im = Image.new("L", (x1 - x0, y1 - y0), 0)
        d = ImageDraw.Draw(im)
        off = np.array([x0, y0], float)
        hairs = max(1, int(w * K / 2.2))
        if hairs < 3:
            e = np.concatenate([c + N * hw[:, None], (c - N * hw[:, None])[::-1]]) * K - off
            d.polygon([tuple(p) for p in e], fill=235)
        else:
            for i in range(hairs):
                u = -1 + 2 * (i + .5) / hairs
                load = R.uniform(.78, 1.) * (1 - .10 * abs(u))
                out = R.uniform(1.0 - dry * .8, 1.5 - dry * .4)      # where this hair begins to run out of ink
                q = (c + N * (hw * u)[:, None]) * K - off
                ww = np.maximum(1, np.ceil(hw * 2 * K / hairs * 1.3)).astype(int)
                part = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, max(3, int(L / 7) + 2)), R.uniform(0, 1, max(3, int(L / 7) + 2)))
                f = load * smooth(dry * .30 - .12, dry * .30 + .16, part) * (1 - smooth(out, out + .22, t) * .9)
                for j in range(n - 1):
                    if f[j] > .04:
                        d.line([tuple(q[j]), tuple(q[j + 1])], fill=int(255 * f[j]), width=int(ww[j]))
        m = ndi.gaussian_filter(np.asarray(im) / 255., .55 * SS * .6)
        # (only the stroke's own patch of the sheet is touched: a tree is a thousand strokes)
        at = np.s_[y0:y1, x0:x1]
        g = m * (dens * (.86 + .28 * self.blot[at])) + np.clip(m - ndi.gaussian_filter(m, .35 * K), 0, 1) * dens * .5
        self.ab[at] += np.clip(g * (.78 + .44 * self.grain[at]), 0, 3)[..., None] * -np.log(np.clip(np.array(col, float), .02, 1.))
        if solid:
            self.a[at] = np.maximum(self.a[at], np.clip(m * 1.15, 0, 1) * min(1., .25 + dens) * alpha)

    def dab(self, x, y, l, w, a, col=INK, dens=.8, dry=.1):
        """A single touch of the brush: a teardrop."""
        dx, dy = np.cos(a) * l * .5, np.sin(a) * l * .5
        self.brush([(x - dx, y - dy), (x, y), (x + dx, y + dy)], w, col, dens, dry, (.5, 1., .25))

    # ---- out
    def image(self):
        rgb = PAPER * np.exp(-self.ab) * (1 - .035 * (self.grain[..., None] - .5))
        a = np.clip(self.a, 0, 1)
        out = np.dstack([rgb * a[..., None], a])
        H, W = out.shape[0] // SS, out.shape[1] // SS
        out = out[:H * SS, :W * SS].reshape(H, SS, W, SS, 4).mean((1, 3))
        al = out[..., 3:]
        # (clear texels keep the colour next to them, so nothing pale or dark shows round an edge when it is filtered)
        rgb = np.where(al > 1e-3, out[..., :3] / np.maximum(al, 1e-3), PAPER * .8)
        return Image.fromarray((np.clip(np.dstack([rgb, al]), 0, 1) * 255 + .5).astype(np.uint8), "RGBA")
