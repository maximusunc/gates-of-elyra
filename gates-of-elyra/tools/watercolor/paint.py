"""WATERCOLOUR: the painting engine behind Ebbmere's art. Built on the ink engine's sheet (tools/inkart/ink.py), with the
three things that make watercolour itself:

  wet       colours dropped into one wet shape, running into one another; the pigment gathers in a darker rim as it dries,
            settles in the paper's grain, and is washed back by a drop of clean water here and there (a bloom)
  lit       paper left bare where the light falls: white is never painted
  pencil    the loose drawing underneath, still showing

There is no outline. Things are drawn at S texels a game px (3), files named "@3x". Tools only; the PNGs are committed.
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "inkart"))
import ink                                                        # noqa: E402
from ink import Sheet, K, S, noise, smooth, spline                # noqa: E402,F401
import numpy as np                                                # noqa: E402
from scipy import ndimage as ndi                                  # noqa: E402

ink.PAPER = np.array([.990, .976, .942])
PAPER = ink.PAPER
LEAD = (.46, .45, .50)

SIENNA, OCHRE, ROSE, CORAL = (.80, .52, .32), (.96, .80, .50), (.93, .66, .62), (.95, .50, .38)
VIOLET, SLATE, BLUE, DEEP = (.66, .60, .78), (.46, .52, .64), (.42, .68, .86), (.20, .36, .58)
SAGE, OLIVE, PINE, LIME = (.60, .74, .54), (.48, .56, .30), (.26, .46, .44), (.84, .86, .48)
UMBER, STRAW = (.46, .36, .32), (.92, .82, .58)


class Paint(Sheet):
    def __init__(self, w, h, seed=0):
        super().__init__(w, h, seed)
        self.n = 0

    def field(self, size):
        self.n += 1
        return noise(self.shape, size * K, self.seed * 31 + self.n * 7 + 100)

    def wet(self, m, cols, dens=.7, rim=.7, rough=.35, run=5., lit=0., at=None, light=None, bloom=.5, soft=.22, fade=None, body=True, grain=1.):
        """One wet shape with `cols` let run together (`run` px across), leaving bare paper toward the upper left (`lit`)."""
        m = self.rough(m, rough) if rough else m
        s = ndi.gaussian_filter(m, soft * K)
        edge = np.clip(s - ndi.gaussian_filter(m, .85 * K), 0, 1) * 2.3
        d = s * dens * (.62 + .76 * self.field(run * 1.3))
        if bloom:                                                 # a drop of water pushes the colour out to a crinkled ring
            b = self.field(run) + .16 * (self.field(1.2) - .5)
            b = (b - np.percentile(b, 80)) * 9
            d = d * (1 - .45 * bloom * smooth(0, .8, b)) + s * dens * .5 * bloom * np.exp(-(b * 3.2) ** 2)
        if lit:
            if light is None:
                ys, xs = np.nonzero(m > .5)
                if len(xs):
                    u = (self.x - xs.mean() / K) / max(1., np.ptp(xs) / K / 2)
                    v = (self.y - ys.mean() / K) / max(1., np.ptp(ys) / K / 2)
                    light = -(u * .62 + v * .78)
                else:
                    light = np.zeros(self.shape)
            keep = smooth(.05, .62, light + .55 * (self.field(run * .6) - .5))
            d = d * (1 - lit * keep)
            edge = edge * (1 - .6 * lit * keep)
            d = d * (1 + .45 * lit * smooth(.0, 1., -light))
        d = d + edge * rim * dens
        if fade is not None:
            d = d * np.clip(fade, 0, 1)
        d = np.clip(d * (1 - .30 * grain + .60 * grain * self.grain), 0, 3)
        ws = [np.exp(3.4 * (self.field(run) - .5) * 2 + (0 if at is None else at[i])) for i in range(len(cols))]
        tot = sum(ws)
        for w, c in zip(ws, cols):
            self.ab += (d * w / tot)[..., None] * -np.log(np.clip(np.array(c, float), .02, 1.))
        if body:
            self.body(m, fade=fade)
        return m

    def pencil(self, pts, w=.42, dens=.55, over=1.):
        """A line of the drawing underneath: a little off, broken by the paper's tooth."""
        r = self.r
        p = np.array(pts, float) + r.normal(0, .16, (len(pts), 2))
        d = p[-1] - p[-2]
        p = np.vstack([p, p[-1] + d / (np.linalg.norm(d) + 1e-6) * over])
        self.brush(p, w, LEAD, dens, .5, (.8, 1., .5), wob=.3, alpha=.75)

    def splash(self, n, cols, box, size=(.3, .9), dens=.5):
        r = self.r
        for i in range(n):
            x, y = r.uniform(box[0], box[2]), r.uniform(box[1], box[3])
            q = r.uniform(*size)
            m = self.oval(x, y, q, q * r.uniform(.7, 1.))
            self.wet(m, [cols[r.integers(len(cols))]], dens, .8, 0, bloom=0)
