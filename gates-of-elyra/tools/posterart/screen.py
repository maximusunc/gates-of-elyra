"""SCREEN PRINT: flat inks pushed through cut stencils, one after another. The drawing engine behind Hollowsong's travel-poster
art. Built on the woodblock engine's sheet (tools/woodart/block.py: a Print, its shapes and its supersampling), without its
key line and plank grain. What makes it a screen print:

  flat      every ink is one even colour with a cut edge; there are no outlines and nothing is blended
  few       the whole world is printed from the INKS below; light and shade are two inks, not two strengths of one
  spray     a fade is made of dots: one ink spattered over another, thicker to thinner

The sun is low in the west, so everything is lit on its left and plum on its right. Things are drawn at S texels a game px (3),
files named "@3x". Deterministic. Tools only; the PNGs are committed."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "woodart"))
from block import Print, K, S, noise, smooth, spline      # noqa: E402,F401
import numpy as np                                         # noqa: E402

CREAM, SAND, ORANGE, CORAL = (.985, .930, .800), (.965, .780, .465), (.940, .560, .270), (.850, .345, .230)
BRICK, PLUM, NIGHT = (.610, .195, .205), (.325, .125, .255), (.105, .225, .300)
TEAL, SAGE, LEAF, POOL = (.170, .385, .390), (.430, .590, .420), (.760, .770, .430), (.420, .745, .700)


class Poster(Print):
    def __init__(self, w, h, seed=0):
        super().__init__(w, h, seed)
        r = np.random.default_rng(seed + 9)
        n = r.random((self.shape[0] // 3 + 1, self.shape[1] // 3 + 1))
        self.specks = np.kron(n, np.ones((3, 3)))[:self.shape[0], :self.shape[1]]

    def flat(self, shape, col, clip=None, solid=True):
        m = shape if isinstance(shape, np.ndarray) and shape.shape == self.shape else self.poly(shape)
        if clip is not None:
            m = m * clip
        self.rgb = self.rgb * (1 - m[..., None]) + np.array(col) * m[..., None]
        if solid:
            self.a = np.maximum(self.a, m)
        return m

    def spray(self, m, col, dens):
        """`col` spattered inside `m`, `dens` (0..1) of the dots landing."""
        self.flat(m * (self.specks < np.clip(dens, 0, 1)), col, solid=False)

    def taper(self, pts, w0, w1, col, bend=True):
        c = spline(pts, 18) if bend else np.array(pts, float)
        T = np.gradient(c, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        N = np.stack([-T[:, 1], T[:, 0]], 1) * (np.linspace(w0, w1, len(c)) * .5)[:, None]
        return self.flat(np.concatenate([c + N, (c - N)[::-1]]), col)
