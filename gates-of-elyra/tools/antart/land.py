"""What an ant walks on and under: soil that is boulders, a path of polished grains, the far garden out of focus, a cup like a tower."""
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree

from .ant import PX, Sheet, mix, noise, ss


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
