"""PASTEL ON SANDPAPER: the drawing engine behind Hollowsong's art. Built on the woodblock engine's sheet (tools/woodart/block.py:
a Print, its shapes and its supersampling), with none of its flat colour. What makes it pastel on sandpaper:

  tooth     the paper is dark and rough; colour stays on the grains the stick touched and the paper shows between them
  crumble   no edge is cut: it breaks along the grains, and a little dust lies outside it
  layers    colours are never mixed, only rubbed over one another: a base, then a lighter pass on the high grains

The sun is low in the west: lit on the left, violet on the right. Things are drawn at S texels a game px (3), files named "@3x".
Deterministic. Tools only; the PNGs are committed."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "woodart"))
from block import Print, K, S, noise, smooth, spline      # noqa: E402,F401
import numpy as np                                         # noqa: E402
from scipy import ndimage as ndi                           # noqa: E402

CREAM, SAND, ORANGE, CORAL = (1.0, .925, .775), (.930, .690, .430), (.885, .475, .225), (.755, .285, .165)
BRICK, PLUM, NIGHT = (.475, .165, .175), (.265, .140, .275), (.105, .175, .215)
TEAL, SAGE, LEAF, POOL = (.170, .335, .315), (.430, .540, .350), (.770, .740, .400), (.350, .665, .640)
GROUND = (.190, .100, .115)                                        # the bare sandpaper


class Grit(Print):
    def __init__(self, w, h, seed=0):
        super().__init__(w, h, seed)
        rank = lambda q: np.clip(.5 + (q - .5) * 1.9, 0, 1)
        self.tooth = rank(noise(self.shape, .50 * K, seed + 11) * .6 + noise(self.shape, 1.1 * K, seed + 12) * .4)
        self.tooth2 = rank(noise(self.shape, .70 * K, seed + 13))
        self.n = 0
        self.crumble, self.rim = .40, True                         # (small things: less of one, none of the other)

    def flat(self, shape, col, clip=None, solid=True, press=.88):
        """`col` rubbed inside a shape; the edge breaks along the grains. Gives back the crumbled shape."""
        m = shape if isinstance(shape, np.ndarray) and shape.shape == self.shape else self.poly(shape)
        if clip is not None:
            m = m * clip
        self.n += 1
        soft = ndi.gaussian_filter(m, (.42 if self.rim else .22) * K)
        m = smooth(.42, .56, soft + (self.tooth - .5) * self.crumble * np.clip(soft * 6, 0, 1))
        if clip is not None:
            m = m * clip
        drag = noise(self.shape, (1.0 * K, 7 * K), self.seed * 3 + self.n)
        c = np.array(col) * (.80 + .16 * self.tooth[..., None])
        hi = smooth(-.12, .12, .52 * drag * 2 - .12 - self.tooth2)[..., None]
        c = c * (1 - hi) + (np.array(col) * 1.08 + (.05, .035, .015)) * hi
        bare = smooth(-.10, .10, self.tooth - press - .3 * (drag - .5))[..., None]
        base = self.rgb if not solid else self.rgb * self.a[..., None] + np.array(GROUND) * (1 - self.a[..., None])
        c = c * (1 - bare) + (c * .42 + np.array(GROUND) * .58) * bare
        self.rgb = self.rgb * (1 - m[..., None]) + c * m[..., None]
        if solid:
            self.a = np.maximum(self.a, m)
        return m

    def image(self):
        """(with a rim of bare paper round everything, so it stands clear of the ground)"""
        if self.rim and self.a.max() > .9:
            rim = smooth(.10, .22, ndi.gaussian_filter(self.a, .50 * K) + (self.tooth - .5) * .10)
            rim = np.maximum(rim, self.a)
            self.rgb = self.rgb * self.a[..., None] + np.array(GROUND) * (1 - self.a[..., None])
            self.a = rim
        return super().image()

    def spray(self, m, col, dens):
        """`col` spattered inside `m`, `dens` (0..1) of the dots landing."""
        self.flat(m * (self.tooth2 < np.clip(dens, 0, 1)), col, solid=False)

    def taper(self, pts, w0, w1, col, bend=True):
        c = spline(pts, 18) if bend else np.array(pts, float)
        T = np.gradient(c, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        N = np.stack([-T[:, 1], T[:, 0]], 1) * (np.linspace(w0, w1, len(c)) * .5)[:, None]
        return self.flat(np.concatenate([c + N, (c - N)[::-1]]), col)
