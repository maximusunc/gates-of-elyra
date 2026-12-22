"""SCRATCHBOARD: a black board, and light scratched out of it. The drawing engine behind Underroot's art.

Everything is drawn the way a scratchboard is: a thing is first laid down in solid INK, and then short tapered cuts
are scratched into it, more of them and brighter where the light falls (from the upper left), in the thing's own
colour, running along its form. What isn't cut stays black. Nothing here knows about the cave's darkness or its
lamps: every piece is drawn fully lit, and the client's dark (MistVeil, "medium": "scratch") multiplies the light's
colour and strength over it.

A Board is measured in GAME px and drawn at S texels a game px (3: a 1080p screen shows one texel a pixel), with
extra supersampling while drawing. Files made from it are named "@3x" and the client draws them at a third size.

Deterministic: each Board has its own seeded generator, so re-running the baker gives the same files.
Tools only (numpy, scipy, Pillow); the PNGs are committed.
"""
import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import CubicSpline

S = 3                                    # texels a game px in the finished file
SS = 3                                   # drawing supersample on top of that
INK = (9, 9, 13)


def C(*c):
    return np.array(c, float)


class Board:
    def __init__(self, w, h, seed=0):
        """A clear board, w x h game px."""
        self.w, self.h = w, h
        self.k = S * SS
        self.im = Image.new("RGBA", (int(round(w * self.k)), int(round(h * self.k))), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        self.r = np.random.default_rng(seed)

    # ---- marks
    def _fill(self, col, a=255):
        return tuple(int(v) for v in np.clip(col, 0, 255)) + (int(a),)

    def poly(self, pts, col=INK, a=255):
        self.d.polygon([(float(x) * self.k, float(y) * self.k) for x, y in pts], fill=self._fill(col, a))

    def ink(self, x, y, rx, ry):
        self.oval(x, y, rx, ry, INK)

    def oval(self, x, y, rx, ry, col):
        k = self.k
        self.d.ellipse([(x - rx) * k, (y - ry) * k, (x + rx) * k, (y + ry) * k], fill=self._fill(col))

    def cut(self, x, y, a, l, w, col, alpha=255):
        """One scratch: a long thin lozenge centred on (x, y) at angle a."""
        dx, dy = np.cos(a), np.sin(a)
        l, w = l * .5, w * .5
        self.poly([(x - dx * l, y - dy * l), (x - dy * w, y + dx * w), (x + dx * l, y + dy * l), (x + dy * w, y - dx * w)], col, alpha)

    def curve(self, pts, w, col, alpha=255):
        """A scratch along a line, swelling in the middle and lifting off at both ends."""
        P = np.array(pts, float)
        T = np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-6
        k = np.sin(np.pi * np.linspace(.12, .97, len(P)))[:, None]
        N = np.stack([-T[:, 1], T[:, 0]], 1) * w * .5 * (.35 + .85 * k)
        self.poly(np.concatenate([P + N, (P - N)[::-1]]), col, alpha)

    # ---- things
    def tube(self, pts, rad, col, dens=1., taper=0., fade=None, halo=.7, loop=None):
        """A root: long grain lines, bright on the upper-left, black in the crease. `fade(x, y)` 0..1 thins the cuts
        (a column dissolving upward). `loop`: also draw everything shifted by (dx, dy) either way, so a strip tiles."""
        R = self.r
        P = np.array(pts, float)
        t = np.linspace(0, 1, len(P))
        n = max(12, int(np.sum(np.hypot(*np.diff(P, axis=0).T)) / 2.3))
        tt = np.linspace(0, 1, n)
        cc = CubicSpline(t, P)(tt)
        T = np.gradient(cc, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-6
        N = np.stack([-T[:, 1], T[:, 0]], 1)
        rr = rad * (1 - taper * tt) * (1 if loop is not None else np.sqrt(np.clip(tt * n / 5, .15, 1)))   # (rounded where it starts)
        shifts = [np.zeros(2)] if loop is None else [np.zeros(2), np.array(loop, float), -np.array(loop, float)]
        edge = np.concatenate([cc + N * (rr + halo)[:, None], (cc - N * (rr + halo)[:, None])[::-1]])
        for s in shifts:
            self.poly(edge + s)

        def draw(seg, w, c):
            for s in shifts:
                self.curve(seg + s, w, c)

        def lit(p):
            return 1. if fade is None else float(fade(p[0], p[1]))
        for side in (-1, 1):
            i = 0
            while i < n - 2:
                j = min(n, i + int(R.integers(5, 16)))
                seg = cc[i:j] + N[i:j] * (rr[i:j] * side * .97)[:, None]
                f = lit(seg[len(seg) // 2])
                if len(seg) > 2 and R.random() < f * 1.2:
                    up = N[i] * side
                    draw(seg, .5, col * (.62 + .5 * np.clip(-up[0] * .35 - up[1] * .8, -.3, 1)) * (.4 + .6 * f))
                i = j + int(R.integers(0, 2))
        lines = max(2, int(rad * 3.4 * dens))
        for q in range(lines):
            u = -.88 + 1.76 * (q + .5) / lines
            i = int(R.integers(0, 6))
            while i < n - 3:
                j = min(n, i + int(R.integers(4, 13)))
                nn = N[i]
                sh = np.clip((u * nn[0] * -.35 + u * nn[1] * -.8) + np.sqrt(1 - u * u) * .35 + .16, 0, 1)
                f = lit(cc[(i + j) // 2])
                if R.random() < sh * 1.7 * f and j - i > 2:
                    wob = u + R.normal(0, .05)
                    draw(cc[i:j] + N[i:j] * (rr[i:j] * wob)[:, None], .24 + .3 * sh, col * (.42 + .72 * min(1, sh * 1.5)) * (.45 + .55 * f))
                i = j + int(R.integers(1, 4))

    def dome(self, x, y, rx, ry, col, power=1., step=1.13, ldir=(-.45, -.75, .5), rim=True, length=(1.7, 3.4)):
        """Contour cuts round a rounded thing centred on (x, y)."""
        R = self.r
        for yy in np.arange(-1, 1, step / ry * .8):
            for xx in np.arange(-1, 1, step / rx * 1.4):
                u = xx + R.normal(0, .04)
                v = yy + R.normal(0, .03)
                q = u * u + v * v
                if q > .93:
                    continue
                nz = np.sqrt(1 - q)
                sh = max(0, u * ldir[0] + v * ldir[1] + nz * ldir[2])
                p = sh * 1.2 * power
                if R.random() < p * 1.5:
                    a = np.arctan2(u * ry, -v * rx) if abs(v) > .02 else 1.5
                    self.cut(x + u * rx, y + v * ry, a, R.uniform(*length), .27 + .37 * sh, col * (.42 + .72 * p))
        if rim:
            th = np.linspace(3.0, 6.5, 30)
            self.curve(np.stack([x + rx * np.cos(th), y + ry * np.sin(th)], 1), .5, col)

    def stone(self, x, y, rx, ry, col, power=1., halo=.7):
        """A stone standing on (x, y)."""
        th = np.linspace(0, 2 * np.pi, 40)
        wb = 1 + .06 * np.sin(th * 3 + x) + .04 * np.sin(th * 5 + y)
        self.poly(np.stack([x + (rx + halo) * wb * np.cos(th), y - ry * .9 + (ry + halo) * wb * np.sin(th)], 1))
        self.dome(x, y - ry * .9, rx, ry, col, power)

    def tuft(self, x, y, h, col, n=7, halo=False):
        R = self.r
        for i in range(n):
            b = (i - (n - 1) / 2) / n * 2 + R.normal(0, .1)
            p = [(x + b * h * .18 + b * h * .65 * t * t, y - h * (1 - .35 * abs(b)) * t) for t in np.linspace(0, 1, 7)]
            if halo:
                self.curve(p, 1.0, C(*INK))
        for i in range(n):
            b = (i - (n - 1) / 2) / n * 2 + R.normal(0, .1)
            p = [(x + b * h * .18 + b * h * .65 * t * t, y - h * (1 - .35 * abs(b)) * t) for t in np.linspace(0, 1, 7)]
            self.curve(p, .42, col * R.uniform(.7, 1.05))

    def moss(self, x, y, r, col, flat=.36, dense=1.):
        """A patch of moss: dense short upward cuts, brightest at its heart."""
        R = self.r
        for i in range(int(r * 27 * dense)):
            a = R.random() * 6.28
            q = np.sqrt(R.random())
            self.cut(x + np.cos(a) * q * r, y + np.sin(a) * q * r * flat, -1.57 + np.cos(a) * q * .9 + R.normal(0, .2),
                     R.uniform(1.7, 4), R.uniform(.33, .7), col * (1.05 - .5 * q) * R.uniform(.7, 1.1))

    def sparks(self, x, y, r, n, col, flat=.33, size=(.5, .95)):
        R = self.r
        for i in range(n):
            a = R.random() * 6.28
            q = np.sqrt(R.random()) * .85
            w = R.uniform(*size)
            self.oval(x + np.cos(a) * q * r, y + np.sin(a) * q * r * flat - 1.3, w, w, col)

    def rays(self, x, y, r, col, reach=3.3, flat=.62, n=None, strength=.8):
        """Light scratched into the dark: short rays all round a thing that glows, thinning as they go out."""
        R = self.r
        for i in range(int(n if n is not None else r * 21)):
            a = R.random() * 6.28
            q = R.uniform(1.15, reach)
            f = (reach + .1 - q) / (reach - .7)
            if R.random() < f:
                self.cut(x + np.cos(a) * q * r, y + np.sin(a) * q * r * flat, np.arctan2(np.sin(a) * flat, np.cos(a)),
                         R.uniform(1.7, 5.3), R.uniform(.2, .47), col, 255 * strength * (.28 + .72 * f))

    def cap(self, x, y, h, col, stem=None, gills=17, wide=.62):
        """A mushroom, its cap a fan of gills."""
        st = col * .8 if stem is None else stem
        sw = max(.7, h * .075)
        self.poly([(x - sw * 1.4, y), (x - sw, y - h), (x + sw, y - h), (x + sw * 1.4, y)])
        for q in np.linspace(-.8, .8, 3 if h < 14 else 6):
            self.curve([(x + q * sw * 1.2, y), (x + q * sw, y - h * .5), (x + q * sw * .9, y - h)], .34, st * (1. - .35 * max(0, q)))
        r = h * wide
        th = np.linspace(np.pi, 2 * np.pi, 24)
        self.poly(np.stack([x + (r + .7) * np.cos(th), y - h + (r * .75 + .7) * np.sin(th) + .5], 1))
        for i in range(gills):
            t = np.pi + np.pi * (i + .5) / gills
            self.curve([(x + r * q * np.cos(t), y - h + r * .75 * q * np.sin(t)) for q in (.25, .5, .75, .98)],
                       .44 if h < 14 else .6, col * (.62 + .42 * self.r.random()) * (1. - .25 * max(0, np.cos(t))))
        self.curve([(x + r * u, y - h + .08 * h * (1 - u * u)) for u in np.linspace(-1, 1, 12)], .55, np.minimum(255, col * 1.2))

    # ---- finishing
    def done(self):
        """The finished picture at S texels a game px (downsampled with the coverage multiplied in, so no dark or
        light fringe), as an RGBA image."""
        a = np.asarray(self.im).astype(np.float32) / 255.
        a[..., :3] *= a[..., 3:]
        h, w = a.shape[0] // SS, a.shape[1] // SS
        a = a[:h * SS, :w * SS].reshape(h, SS, w, SS, 4).mean((1, 3))
        al = a[..., 3:]
        rgb = np.where(al > 0, a[..., :3] / np.maximum(al, 1e-4), np.array(INK) / 255.)
        return Image.fromarray((np.clip(np.concatenate([rgb, al], 2), 0, 1) * 255 + .5).astype(np.uint8), "RGBA")


def grey(img):
    """A picture's brightness only (a TINT layer: the client multiplies the instance's own colour in)."""
    a = np.asarray(img).astype(np.float32)
    v = a[..., :3].max(-1)
    out = np.stack([v, v, v, a[..., 3]], -1)
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def cut_tile(size, count, seed=3, length=(6, 20), width=(.9, 1.9), wander=.09):
    """The GROUND's cuts, one seamless tile (size x size texels) read by scratch_ground.gdshader: R = how much of the
    texel is cut, G = the cut's rank (it shows only where the light is stronger than that), B = its own brightness."""
    R = np.random.default_rng(seed)
    cov = np.zeros((size, size), np.float32)
    rank = np.zeros((size, size), np.float32)
    tone = np.zeros((size, size), np.float32)
    for i in range(count):
        x, y = R.random(2) * size
        a = R.normal(0, wander)
        l, w = R.uniform(*length) / 2, R.uniform(*width) / 2
        rk, tn = R.random(), R.random()
        rad = int(l + 3)
        ix, iy = np.arange(int(x) - rad, int(x) + rad + 1), np.arange(int(y) - 5, int(y) + 6)
        X, Y = np.meshgrid(ix + .5 - x, iy + .5 - y)
        u = X * np.cos(a) + Y * np.sin(a)
        v = -X * np.sin(a) + Y * np.cos(a)
        c = np.clip(w * (1 - np.abs(u) / l) - np.abs(v) + .5, 0, 1) * (np.abs(u) < l)
        gx, gy = np.meshgrid(ix % size, iy % size)
        on = c > cov[gy, gx]
        near = (np.abs(v) < w + 1.5) & (np.abs(u) < l + 1) & (cov[gy, gx] < .05)
        for arr, val in ((rank, rk), (tone, tn)):
            sub = arr[gy, gx]
            sub[on | near] = val
            arr[gy, gx] = sub
        cov[gy, gx] = np.maximum(cov[gy, gx], c)
    return Image.fromarray((np.stack([cov, rank, tone], -1) * 255 + .5).astype(np.uint8), "RGB")
