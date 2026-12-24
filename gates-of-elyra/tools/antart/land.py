"""What an ant walks on and under: soil that is boulders, a path of polished grains, the far garden out of focus, a cup like a tower."""
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree

from .ant import PX, Sheet, line, mix, noise, ss


def periodic(n, cells, seed):
    """Smooth noise that repeats: n texels, `cells` bumps across."""
    g = np.random.default_rng(seed).random((cells, cells))
    x = np.arange(n) * cells / n
    i = x.astype(int); f = ss(0, 1, x - i)
    a = g[np.ix_(i % cells, i % cells)]; b = g[np.ix_(i % cells, (i + 1) % cells)]
    c = g[np.ix_((i + 1) % cells, i % cells)]; d = g[np.ix_((i + 1) % cells, (i + 1) % cells)]
    fx, fy = f[None], f[:, None]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def grains(n, count, seed, flat=0.5, jag=0.0):
    """A heap of rounded grains: height, and which grain."""
    r = np.random.default_rng(seed)
    p = r.random((count, 2)) * n
    size = 0.75 + 0.7 * r.random(count) ** 2
    pts = np.concatenate([p + np.array([dx, dy]) * n for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    ys, xs = np.mgrid[0:n, 0:n]
    q = np.stack([xs, ys], -1).reshape(-1, 2).astype(float)
    d, i = cKDTree(pts).query(q, k=4)
    who = i % count
    d = d / size[who]
    o = np.argsort(d, 1)
    d = np.take_along_axis(d, o, 1); who = np.take_along_axis(who, o, 1)
    space = n / np.sqrt(count)
    gap = np.clip((d[:, 1] - d[:, 0]) / space, 0, 1).reshape(n, n)
    h = ss(0, 0.55, gap) * (1 - 0.4 * np.clip(d[:, 0].reshape(n, n) / space, 0, 1) ** 2)
    return h, who[:, 0].reshape(n, n), r.random((count, 3))


def lit(h, scale):
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * scale
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * scale
    k = 1 / np.sqrt(1 + gx * gx + gy * gy)
    nx, ny = -gx * k, -gy * k
    return np.clip(nx * -0.45 + ny * -0.62 + k * 0.62, 0, 1), np.clip(nx * -0.35 + ny * -0.55 + k * 0.76, 0, 1) ** 22


def soil(path, n=1024):
    h1, w1, r1 = grains(n, 520, 5)
    h2, w2, r2 = grains(n, 5200, 6)
    big = r1[w1][..., 0] > 0.55
    h = np.where(big, 0.35 + h1 * 1.0, h2 * 0.42)
    hs = ndimage.gaussian_filter(h, 1.0, mode="wrap")
    l, sp = lit(hs, 9.0)
    ra = np.where(big[..., None], r1[w1], r2[w2])
    earth = mix(np.array([0.045, 0.075, 0.115]), np.array([0.250, 0.200, 0.235]), ra[..., 1])
    earth = mix(earth, np.array([0.36, 0.27, 0.42]), (ra[..., 2] > 0.9) * 0.8)
    c = earth * (0.25 + 1.5 * l)[..., None] + (sp * 0.35)[..., None] * np.array([0.55, 0.75, 1.0])
    m = ss(0.46, 0.66, periodic(n, 5, 9) * 0.62 + periodic(n, 13, 10) * 0.38)          # moss, soft cushions of it
    tuft, wt, rt = grains(n, 9000, 11)
    lt, _ = lit(ndimage.gaussian_filter(tuft, 0.8, mode="wrap") + periodic(n, 13, 10) * 1.2, 5.0)
    moss = mix(np.array([0.015, 0.13, 0.12]), np.array([0.26, 0.58, 0.20]), np.clip(lt * 1.1 - 0.15 + 0.25 * (rt[wt][..., 0] - 0.5), 0, 1))
    c = mix(c, moss, np.clip(m * 1.3 - 0.35 + (tuft - 0.5) * 0.7, 0, 1))
    Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(path, optimize=True)


def sand(path, n=1024):
    h1, w1, r1 = grains(n, 1500, 15)
    h2, w2, r2 = grains(n, 8000, 16)
    big = r1[w1][..., 0] > 0.42
    h = ndimage.gaussian_filter(np.where(big, 0.3 + h1, h2 * 0.45), 0.9, mode="wrap")
    l, sp = lit(h, 8.0)
    ra = np.where(big[..., None], r1[w1], r2[w2])
    c0 = mix(np.array([0.40, 0.36, 0.52]), np.array([0.80, 0.72, 0.70]), ra[..., 1])
    c0 = mix(c0, np.array([0.55, 0.68, 0.95]), (ra[..., 2] > 0.84) * 0.8)
    c0 = mix(c0, np.array([0.92, 0.62, 0.60]), (ra[..., 2] < 0.10) * 0.7)
    c = c0 * (0.18 + 1.05 * l)[..., None] + (sp * 0.55)[..., None] * np.array([0.9, 0.95, 1.0])
    Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(path, optimize=True)


def far_garden(path, w=2048, h=420):
    """All round: the rest of the garden, too far for these eyes: tall soft shapes, and light in round drops between them. Wraps."""
    r = np.random.default_rng(40)
    ys, xs = np.mgrid[0:h, 0:w]
    up = 1 - ys / h
    out = np.zeros((h, w, 4))
    def put(rgb, a):
        a = a[..., None]
        out[..., :3] = np.where(out[..., 3:] + a > 0, (rgb * a + out[..., :3] * out[..., 3:] * (1 - a)) / np.maximum(a + out[..., 3:] * (1 - a), 1e-6), 0)
        out[..., 3:] = a + out[..., 3:] * (1 - a)
    for depth, (n, wide, col, blur) in enumerate([(46, 26, (0.42, 0.74, 0.68), 10), (40, 34, (0.24, 0.58, 0.54), 8), (26, 34, (0.11, 0.40, 0.39), 6)]):
        m = np.zeros((h, w))
        for _ in range(n):
            x0 = r.random() * w; top = (0.45 + 0.55 * r.random()) * (1.0 - 0.14 * depth); lean = r.normal() * 90; wd = wide * (0.4 + 0.9 * r.random())
            t = np.clip(up / top, 0, 1)
            cx = x0 + lean * t ** 2
            d = np.abs((xs - cx + w / 2) % w - w / 2)
            m = np.maximum(m, np.clip((wd * 0.5 * (1 - t ** 2.2) - d) + 0.5, 0, 1) * (up < top))
        for _ in range(12 - depth * 3):                         # flowers, from below and beside: a bowl of petals on a stem
            x0 = r.random() * w; y0 = 0.42 + 0.42 * r.random(); R = 26 + 30 * r.random(); tilt = r.uniform(-0.35, 0.35)
            dx = (xs - x0 + w / 2) % w - w / 2; dy = (up - y0) * h * 1.9
            ex, ey = dx + dy * tilt, dy - dx * tilt
            ang = np.arctan2(ey, ex)
            rim = R * (0.80 + 0.20 * np.abs(np.cos(ang * 3.5 + x0))) * np.where(ey < 0, 0.50, 0.85)
            m = np.maximum(m, np.clip((rim - np.hypot(ex, ey)) * 0.4, 0, 1))
            sway = np.sin(up * 5 + x0) * 14 * (y0 - up)
            m = np.maximum(m, np.clip(2.6 + depth - np.abs(dx - sway), 0, 1) * (up < y0))
        m = ndimage.gaussian_filter(m, (blur, blur), mode=("nearest", "wrap"))
        put(np.broadcast_to(np.array(col), out[..., :3].shape), m * 0.92)
        for _ in range(26):                                     # drops of light, and flowers beyond telling
            x0 = r.random() * w; y0 = r.random() ** 0.8 * h * 0.92; R = 6 + 15 * r.random()
            d = np.hypot((xs - x0 + w / 2) % w - w / 2, ys - y0) / R
            cc = [(0.80, 1.0, 0.72), (0.70, 0.62, 1.0), (0.98, 0.66, 0.92), (0.62, 0.90, 1.0), (1.0, 0.95, 0.70)][r.integers(5)]
            put(np.broadcast_to(np.array(cc), out[..., :3].shape), np.clip((1 - d) * R * 0.5, 0, 1) * (0.16 + 0.20 * ss(0.6, 1.0, d)))
    out[..., 3] *= ss(0, 0.05, up) * 0 + 1
    out[..., :3] = np.where(out[..., 3:] > 0.01, out[..., :3], np.array([0.4, 0.7, 0.65]))
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA").save(path, optimize=True)


def cup(path):
    """The teacup from its foot: china with the sun coming through it, a tower with a gold rim, its painted sprig glowing violet."""
    w, h = 330, 250
    s = Sheet(w, h, foot=26, seed=60)
    X, Y = s.X, s.Y
    R = 118.0
    def ell(y0, rx, ry, col, a=1.0, soft=1.0):
        d = 1 - np.hypot(X / rx, (Y - y0) / ry)
        s.lay((slice(None), slice(None)), np.broadcast_to(np.asarray(col, float), s.rgb.shape).copy() if np.ndim(col) == 1 else col, np.clip(d * min(rx, ry) * PX * soft + 0.5, 0, 1) * a)
    q = X / 150.0
    sau = mix(np.array([0.42, 0.52, 0.86]), np.array([0.95, 0.97, 1.0]), np.clip(ss(-0.9, 0.7, q) + 0.2 * (s.grain - 0.5), 0, 1))
    ell(-4, 152, 19, np.array([0.05, 0.10, 0.22]), 0.6, 0.12)
    ell(2, 150, 17, np.array([0.80, 0.62, 0.40])); ell(3.4, 147, 15.5, sau); ell(5, 96, 9, np.array([0.24, 0.30, 0.60]), 0.75, 0.15)
    top = 196.0
    t = np.clip((Y - 8) / (top - 8), 0, 1)
    half = 52 + (R - 52) * (1 - (1 - t) ** 2.3) + 5 * ss(0.86, 1, t)
    half = np.where(Y < 16, 58 - 0.7 * (Y - 8), half)
    ry = 15.0                                                      # we look up at the rim: it bows upward
    lid = top + ry * 0.55 * np.sqrt(np.clip(1 - (X / R) ** 2, 0, 1))
    foot = 8 - 8 * np.sqrt(np.clip(1 - (X / 58) ** 2, 0, 1))
    a = np.clip((half - np.abs(X)) * PX + 0.5, 0, 1) * np.clip((lid - Y) * PX + 0.5, 0, 1) * np.clip((Y - foot) * PX + 0.5, 0, 1)
    q = X / half
    turn = np.arcsin(np.clip(q, -1, 1))
    sun = np.clip(np.cos(turn - 0.75), 0, 1)
    c = mix(np.array([0.27, 0.34, 0.70]), np.array([0.93, 0.95, 1.0]), ss(0.05, 0.95, sun))
    tea = ss(0.20, 0.34, t) * (1 - ss(0.80, 0.84, t))                # the tea, warm through the china
    c = mix(c, c * np.array([1.0, 0.80, 0.66]) + np.array([0.10, 0.03, 0.0]), tea * 0.75)
    c = mix(c, np.array([1.0, 0.99, 0.94]), np.exp(-((turn - 0.62) / 0.13) ** 2) * ss(0.12, 0.3, t) * 0.85)
    c = mix(c, np.array([0.62, 0.82, 1.0]), np.exp(-((turn + 1.25) / 0.16) ** 2) * 0.55)
    c = mix(c, np.array([0.30, 0.52, 0.55]), (1 - ss(0.0, 0.22, t)) * 0.5)      # the grass thrown back at it
    crack = np.exp(-((X + 40 - 14 * np.sin(Y * 0.045) - 5 * np.sin(Y * 0.17)) / 0.5) ** 2) * ss(110, 125, Y)
    c = mix(c, np.array([0.18, 0.14, 0.34]), crack * 0.8)
    for y0, wd in ((0.945, 0.020), (0.885, 0.006)):
        b = np.exp(-((t - y0) / wd) ** 4)
        gold = mix(np.array([0.46, 0.20, 0.30]), np.array([1.0, 0.86, 0.42]), ss(0.1, 0.9, sun)); gold = mix(gold, np.array([1, 1, 0.9]), np.exp(-((turn - 0.62) / 0.12) ** 2))
        c = mix(c, gold, b * 0.95)
    s.lay((slice(None), slice(None)), np.clip(c, 0, 1), a)
    mask = s.a.copy(); keep = a > 0.5
    before = s.rgb.copy()
    for k in range(-3, 4):                                          # the painted sprigs, wrapped round the bowl
        th = k * 0.52 + 0.1
        if abs(th) > 1.4:
            continue
        cx = lambda y: np.sin(th) * np.interp(y, Y[:, 0][::-1], half[:, 0][::-1])
        fc = np.cos(th)
        pts = [(cx(y) + fc * 7 * np.sin((y - 60) * 0.05 + k), y) for y in range(64, 150, 6)]
        line(s, pts, 1.1, (0.16, 0.20, 0.62), 0.95)
        for i, y in enumerate(range(72, 146, 13)):
            side = 1 if i % 2 else -1
            p = np.array([cx(y) + fc * 7 * np.sin((y - 60) * 0.05 + k), y]); e = p + np.array([side * 13 * fc, 9])
            line(s, [p, p * 0.5 + e * 0.5 + np.array([0, -1.5]), e], 3.2, (0.24, 0.34, 0.86), 0.9)
        p = np.array([cx(150) + fc * 7 * np.sin(90 * 0.05 + k), 153])
        for j in range(6):
            an = j * np.pi / 3
            d = np.hypot((X - p[0] - 6.4 * np.cos(an) * fc) / max(fc, 0.2), Y - p[1] - 6.4 * np.sin(an))
            s.lay((slice(None), slice(None)), np.broadcast_to(np.array([0.66, 0.34, 1.0]), s.rgb.shape).copy(), np.clip((5.0 - d) * PX + 0.5, 0, 1))
        d = np.hypot((X - p[0]) / max(fc, 0.2), Y - p[1])
        s.lay((slice(None), slice(None)), np.broadcast_to(np.array([1.0, 0.55, 0.92]), s.rgb.shape).copy(), np.clip((3.6 - d) * PX + 0.5, 0, 1))
    shade = np.clip(0.45 + 0.6 * ss(0.05, 0.95, sun), 0, 1.05)[..., None]
    painted = np.abs(s.rgb - before).sum(-1, keepdims=True) > 0.02
    s.rgb = np.where(painted & keep[..., None], np.clip(s.rgb * shade, 0, 1), np.where(keep[..., None], before, s.rgb)); s.a = np.where(keep, mask, np.where(painted[..., 0], mask, s.a))
    s.save(path, dark_foot=1)


def dew(path):
    """A dewdrop: a ball of the whole garden, upside down."""
    w, h = 44, 44
    s = Sheet(w, h, foot=4, seed=70)
    R = 17.0
    x, y = s.X / R, (s.Y - R * 0.92) / (R * 0.94)
    d = np.hypot(x, y)
    k = 1 / np.sqrt(np.clip(1.15 - d ** 2, 0.08, 2))
    v = y * k                                                       # turned over: sky below, ground above
    c = mix(np.array([0.72, 0.92, 0.90]), np.array([0.10, 0.36, 0.34]), ss(-0.25, 0.10, v))
    c = mix(c, np.array([0.05, 0.12, 0.17]), ss(0.35, 1.2, v))
    bl = ss(0.35, 0.55, 0.5 + 0.5 * np.cos(x * k * 9 + 1.0)) * ss(-1.6, -0.3, v) * (1 - ss(0.0, 0.2, v))
    c = mix(c, np.array([0.05, 0.30, 0.27]), bl * 0.8)
    c = mix(c, np.array([0.70, 0.50, 1.0]), np.exp(-(((x * k + 0.55) / 0.28) ** 2 + ((v + 0.35) / 0.22) ** 2)) * 0.9)
    c = mix(c, np.array([0.85, 0.96, 1.0]), ss(0.82, 1.0, d) * 0.75)
    c = mix(c, np.array([1, 1, 1]), np.clip(1.6 - np.hypot((x + 0.36) / 0.17, (y - 0.46) / 0.12), 0, 1))
    c = mix(c, np.array([1, 1, 0.85]), np.exp(-(((x - 0.30) / 0.42) ** 2 + ((y + 0.62) / 0.14) ** 2)) * 0.8)
    s.lay((slice(None), slice(None)), np.clip(c, 0, 1), np.clip((1 - d) * R * PX + 0.5, 0, 1))
    s.save(path, dark_foot=-5)
