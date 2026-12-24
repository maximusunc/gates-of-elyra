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


def along(X, Y, pts):
    """For each place: how far along the line it's nearest to (0..1), and how far off it (signed, + to the right as it climbs)."""
    pts = np.asarray(pts, float)
    seg = pts[1:] - pts[:-1]
    ln = np.hypot(seg[:, 0], seg[:, 1])
    cum = np.concatenate([[0], np.cumsum(ln)])
    best = np.full(X.shape, 1e9); u = np.zeros(X.shape); v = np.zeros(X.shape)
    for i in range(len(seg)):
        dx, dy = X - pts[i, 0], Y - pts[i, 1]
        t = np.clip((dx * seg[i, 0] + dy * seg[i, 1]) / ln[i] ** 2, 0, 1)
        ex, ey = dx - t * seg[i, 0], dy - t * seg[i, 1]
        d = np.hypot(ex, ey)
        side = np.sign(dx * seg[i, 1] - dy * seg[i, 0])
        m = d < best
        best[m] = d[m]; u[m] = ((cum[i] + t * ln[i]) / cum[-1])[m]; v[m] = (d * side)[m]
    return u, v


def bend(x0, y0, x1, y1, lean, n=22, droop=0.0):
    """A stem's line from one point to another, bowed by `lean` px and hanging `droop` px at its end."""
    t = np.linspace(0, 1, n)
    x = x0 + (x1 - x0) * t ** 1.5 + lean * np.sin(np.pi * t)
    y = y0 + (y1 - y0) * (1 - (1 - t) ** 1.25) - droop * t ** 5
    return np.stack([x, y], 1)


def blade(s, pts, width, sun=0.6, seed=0, tip=1.0, through=0.9, veins=5, tint=None):
    """A blade of grass or a long leaf: parallel veins, a pale midrib, one half turned to the sun and lit through."""
    pts = np.asarray(pts)
    m = width + 2
    b = s.box(pts[:, 0].min() - m, pts[:, 1].min() - m, pts[:, 0].max() + m, pts[:, 1].max() + m)
    X, Y = s.X[b], s.Y[b]
    u, v = along(X, Y, pts)
    half = width * 0.5 * (0.55 + 0.45 * ss(0, 0.25, u)) * (1 - ss(0.35, 1.0, u) ** 1.4 * tip)
    a = np.clip((half - np.abs(v)) * PX + 0.5, 0, 1) * (u < 0.999)
    q = v / np.maximum(half, 0.2)
    g = s.grain[b]
    light = np.clip(sun * (0.30 + 0.75 * ss(-0.15, 0.35, q)) + 0.25 * ss(0.4, 1, u) + (g - 0.5) * 0.35, 0, 1)
    c = mix(DEEP, MID, ss(0.0, 0.45, light))
    c = mix(c, LIT, ss(0.35, 0.8, light))
    c = mix(c, THROUGH, ss(0.72, 1.05, light) * through)
    if tint is not None:
        c = c * tint
    c *= (1 - 0.16 * (0.5 + 0.5 * np.cos(q * np.pi * veins)) * ss(0.2, 0.5, half))[..., None]
    c = mix(c, THROUGH * 0.9, np.exp(-(v / 0.55) ** 2) * 0.40 * (half > 1.4))
    c = mix(c, RIM, np.exp(-((half - np.abs(v)) / 0.55) ** 2) * (0.18 + 0.55 * (q < 0)) * ss(0.05, 0.5, u))
    s.lay(b, c, a)


def stem(s, pts, width, seed=0, hairs=0.0, tint=None):
    """A round stem: dark on the far side, a cold rim, and light caught along it; fine hairs if it's that kind."""
    pts = np.asarray(pts)
    if hairs:
        for i in range(int(len(pts) * 7 * hairs)):
            k = s.r.random() * (len(pts) - 1.01)
            p = pts[int(k)] + (pts[int(k) + 1] - pts[int(k)]) * (k % 1)
            side = s.r.choice([-1, 1])
            L = 2.5 + s.r.random() * 4
            line(s, [p, p + np.array([side * (width * 0.5 + L), 1.5 + s.r.random() * 2])], 0.34, mix(LIT, RIM, 0.6), 0.75)
    m = width + 2
    b = s.box(pts[:, 0].min() - m, pts[:, 1].min() - m, pts[:, 0].max() + m, pts[:, 1].max() + m)
    u, v = along(s.X[b], s.Y[b], pts)
    half = width * 0.5 * (1.12 - 0.3 * u)
    a = np.clip((half - np.abs(v)) * PX + 0.5, 0, 1)
    q = v / half
    lit = np.clip(np.exp(-((q - 0.35) / 0.42) ** 2) * (0.55 + 0.6 * s.grain[b]), 0, 1)
    c = mix(mix(SHADE, DEEP, 0.8), MID, ss(-0.9, 0.4, q))
    c = mix(c, LIT, lit * 0.85)
    if tint is not None:
        c = c * tint
    c = mix(c, RIM, np.exp(-((q + 0.9) / 0.16) ** 2) * 0.6)
    s.lay(b, c, a)


def line(s, pts, width, color, alpha=1.0):
    pts = np.asarray(pts, float)
    m = width + 1
    b = s.box(pts[:, 0].min() - m, pts[:, 1].min() - m, pts[:, 0].max() + m, pts[:, 1].max() + m)
    if s.X[b].size == 0:
        return
    u, v = along(s.X[b], s.Y[b], pts)
    half = width * (1 - 0.6 * u)
    s.lay(b, np.broadcast_to(np.asarray(color, float), s.X[b].shape + (3,)).copy(), np.clip((half - np.abs(v)) * PX + 0.5, 0, 1) * alpha)


def leaf(s, base, tip, width, sun=0.7, seed=0, cup=0.0, mark=None):
    """A broad leaf with branching veins."""
    base, tip = np.asarray(base, float), np.asarray(tip, float)
    d = tip - base
    L = np.hypot(*d)
    n = np.array([d[1], -d[0]]) / L
    b = s.box(min(base[0], tip[0]) - width, min(base[1], tip[1]) - width, max(base[0], tip[0]) + width, max(base[1], tip[1]) + width)
    dx, dy = s.X[b] - base[0], s.Y[b] - base[1]
    t = (dx * d[0] + dy * d[1]) / L ** 2
    v = dx * n[0] + dy * n[1] + cup * (t * (1 - t)) * 4
    half = width * 0.5 * np.sqrt(np.clip(np.sin(np.pi * np.clip(t, 0, 1) ** 0.75), 0, 1))
    a = np.clip((half - np.abs(v)) * PX * 0.8 + 0.5, 0, 1) * (t > 0) * (t < 1)
    q = v / np.maximum(half, 0.3)
    g = s.grain[b]
    light = np.clip(sun * (0.35 + 0.65 * ss(-0.3, 0.5, q)) + 0.22 * t + (g - 0.5) * 0.45, 0, 1)
    c = mix(DEEP, MID, ss(0.05, 0.45, light)); c = mix(c, LIT, ss(0.38, 0.8, light)); c = mix(c, THROUGH, ss(0.7, 1.0, light) * 0.9)
    vein = np.abs(((t - np.abs(v) / L * 0.9) * 8.0) % 1.0 - 0.5) * L / 8.0
    c = mix(c, THROUGH, np.exp(-(vein / 0.42) ** 2) * 0.38 * (t > 0.05))
    c = mix(c, THROUGH, np.exp(-(v / 0.7) ** 2) * 0.6)
    c = mix(c, RIM, np.exp(-((half - np.abs(v)) / 0.7) ** 2) * (0.25 + 0.5 * (q < 0)))
    if mark is not None:
        c = mix(c, np.asarray(mark), np.exp(-(((t - 0.52 + 0.35 * q * q * 0.6)) / 0.05) ** 2) * 0.55)
    s.lay(b, c, a)


def flower(s, at, radius, petals, width, colors, squash=0.6, turn=0.0, heart=0.24, heart_color=(0.95, 0.98, 0.35), rows=2, notch=0.0, droop=0.12, seed=0, lines=7, dome=0.35):
    """A flower's face, tilted. `colors` run from the heart outward: [(how far out, rgb)...]: the ultraviolet marks."""
    cx, cy = at
    R = radius
    b = s.box(cx - R * 1.1, cy - R * 1.15, cx + R * 1.1, cy + R * 1.15)
    X, Y = s.X[b] - cx, s.Y[b] - cy
    g = s.grain[b]
    stops = np.array([k for k, _ in colors]); cols = np.array([c for _, c in colors])
    r = np.random.default_rng(seed + 77)
    todo = []
    for row in range(rows):
        for i in range(petals):
            th = turn + (i + row * 0.5) * 2 * np.pi / petals + r.normal() * 0.05
            todo.append((np.sin(th) - (1 - row) * 0.0 + (0 if row else 3), th, 1.0 if row else 0.96, r.random()))
    todo.sort(key=lambda k: -k[0])                 # the far side of it first
    for _, th, k, rnd in todo:
        L = R * k * (0.94 + 0.1 * rnd)
        ex, ey = np.cos(th), np.sin(th)
        yy = (Y + droop * R * (np.hypot(X, Y / squash) / R) ** 2) / squash
        t = (X * ex + yy * ey) / L
        v = (X * -ey + yy * ex)
        w = width * R * 0.5 * np.clip(ss(0.0, 0.62, t) * 0.75 + 0.25, 0, 1) * np.sqrt(np.clip(1 - ss(0.62, 1.0, t) ** 2.2 , 0, 1))
        if notch:
            w = w * (1 - notch * ss(0.8, 1.0, t) * np.exp(-(v / (width * R * 0.12)) ** 2))
        a = np.clip((w - np.abs(v)) * PX * 0.7 + 0.5, 0, 1) * (t > 0.02) * (t < 1)
        if not a.any():
            continue
        q = v / np.maximum(w, 0.3)
        c = np.stack([np.interp(t, stops, cols[:, j]) for j in range(3)], -1)
        c *= (0.80 + 0.28 * ss(-1, 0.6, q) + 0.16 * (g - 0.5) - 0.10 * (0.5 + 0.5 * np.cos(q * np.pi * lines)))[..., None]
        c *= 0.80 + 0.26 * (ey < 0) + 0.05 * rnd
        c = mix(c, np.array([0.92, 0.95, 1.0]), np.exp(-((w - np.abs(v)) / 0.6) ** 2) * 0.34)
        s.lay(b, c, a)
    if heart:
        hr = heart * R
        yy = (Y - dome * hr) / (squash + 0.18)
        d = np.hypot(X, yy) / hr
        a = np.clip((1 - d) * hr * PX * 0.7 + 0.5, 0, 1)
        h = np.asarray(heart_color, float)
        ang = np.arctan2(yy, X)
        dots = 0.5 + 0.5 * np.cos(ang * 21 + d * 30) * np.cos(d * hr * 2.3)
        c = h[None, None] * (0.40 + 0.75 * ss(1.0, 0.1, np.hypot(X + hr * 0.25, yy - hr * 0.35) / hr) + 0.35 * (dots - 0.5))[..., None]
        c = mix(c, np.array([0.18, 0.08, 0.45]), ss(0.72, 1.0, d) * 0.7)
        s.lay(b, np.clip(c, 0, 1), a)
