"""How an ant would see a garden (Thimblewick): smooth growth lit from behind, in ultraviolet colours.

Everything is painted at three texels a game px with numpy. The two things that make it an ant's: greens sink toward a blue dark and
light up only where the sun comes THROUGH a leaf, and flowers show the marks we can't see, rings and lines that point at the nectar.
"""
import numpy as np
from PIL import Image

PX = 3
SHADE = np.array([0.012, 0.070, 0.095])
DEEP = np.array([0.020, 0.170, 0.170])
MID = np.array([0.070, 0.390, 0.250])
LIT = np.array([0.420, 0.760, 0.260])
THROUGH = np.array([0.830, 0.980, 0.420])
RIM = np.array([0.560, 0.800, 1.000])


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None] if np.ndim(t) else t
    return a * (1 - t) + b * t


def noise(h, w, cell, seed):
    r = np.random.default_rng(seed)
    gh, gw = int(h / cell) + 3, int(w / cell) + 3
    g = r.random((gh, gw))
    y = np.arange(h) / cell
    x = np.arange(w) / cell
    y0, x0 = y.astype(int), x.astype(int)
    fy, fx = ss(0, 1, y - y0)[:, None], ss(0, 1, x - x0)[None]
    a = g[np.ix_(y0, x0)] * (1 - fx) + g[np.ix_(y0, x0 + 1)] * fx
    b = g[np.ix_(y0 + 1, x0)] * (1 - fx) + g[np.ix_(y0 + 1, x0 + 1)] * fx
    return a * (1 - fy) + b * fy


class Sheet:
    """A picture w x h game px; its origin (0, 0) is the foot of what stands in it, y up."""

    def __init__(self, w, h, foot=4, seed=1):
        self.w, self.h, self.foot = w, h, foot
        self.H, self.W = h * PX, w * PX
        self.rgb = np.zeros((self.H, self.W, 3))
        self.a = np.zeros((self.H, self.W))
        ys, xs = np.mgrid[0:self.H, 0:self.W]
        self.X = (xs + 0.5) / PX - w / 2
        self.Y = h - foot - (ys + 0.5) / PX
        self.grain = noise(self.H, self.W, 9, seed) * 0.6 + noise(self.H, self.W, 3, seed + 1) * 0.4
        self.r = np.random.default_rng(seed)

    def box(self, x0, y0, x1, y1):
        ax = int(np.clip((x0 + self.w / 2) * PX - 2, 0, self.W)); bx = int(np.clip((x1 + self.w / 2) * PX + 3, 0, self.W))
        ay = int(np.clip((self.h - self.foot - y1) * PX - 2, 0, self.H)); by = int(np.clip((self.h - self.foot - y0) * PX + 3, 0, self.H))
        return slice(ay, by), slice(ax, bx)

    def lay(self, box, rgb, a):
        b = self.a[box]
        out = a + b * (1 - a)
        self.rgb[box] = (rgb * a[..., None] + self.rgb[box] * (b * (1 - a))[..., None]) / np.maximum(out, 1e-6)[..., None]
        self.a[box] = out

    def save(self, path, dark_foot=70):
        # down among the stems it's dark
        k = ss(-6, dark_foot, self.Y)
        rgb = mix(self.rgb * np.array([0.22, 0.34, 0.46]), self.rgb, k)
        # bleed the colour out past the edge, so filtering never picks up black
        from scipy import ndimage
        solid = self.a > 0.02
        if solid.any():
            i = ndimage.distance_transform_edt(~solid, return_distances=False, return_indices=True)
            rgb = rgb[i[0], i[1]]
        out = np.dstack([np.clip(rgb, 0, 1), np.clip(self.a, 0, 1)])
        Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(path, optimize=True)


