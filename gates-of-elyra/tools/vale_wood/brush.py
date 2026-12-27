"""The Vale's brushwork: a render's light and colour, laid down again by hand (soft patches, then leaf, blade and wash strokes, then a darker
brushed edge). The agreed look: tools/vale_styles/looks.py, "middle". Pictures are (H, W, 3) floats; U is how many texels a stroke's unit is."""
import numpy as np, cv2
U = 52.8 * 16.6 / 1600
enc = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.clip(c, 0, None) ** (1 / 2.4) - .055).astype('f')
def tone(c, e=1.): c = c * e; c = c * (1 + c / 16) / (1 + c * .62); return enc(np.clip(c, 0, 1))
sat = lambda c, s: np.clip(c.mean(-1, keepdims=True) + (c - c.mean(-1, keepdims=True)) * s, 0, 1)
B = lambda a, s: cv2.GaussianBlur(a, (0, 0), max(.3, s * U))
def day(lit): return sat(tone(lit, 1.72), 1.10) ** .93 * np.array([1.02, 1.0, .94], 'f') + np.array([.022, .034, .042], 'f')
def eve(lit): return sat(tone(lit, 2.7), 1.10) * np.array([1.0, .97, 1.02], 'f') + np.array([.035, .05, .10], 'f')
def kuwa(c, r, q=5):
    r = max(2, int(round(r * U))); acc = np.zeros_like(c); W0 = np.zeros(c.shape[:2], 'f')
    for a in np.arange(8) * np.pi / 4:
        K = np.zeros((2 * r + 1, 2 * r + 1), 'f'); y, x = np.mgrid[-r:r + 1, -r:r + 1]; d = np.hypot(x, y); an = np.abs((np.arctan2(y, x) - a + np.pi) % (2 * np.pi) - np.pi); K[(d <= r) & ((an < np.pi / 6) | (d < 1))] = 1; K /= K.sum()
        m = cv2.filter2D(c, -1, K, borderType=cv2.BORDER_REFLECT); v = (cv2.filter2D(c * c, -1, K, borderType=cv2.BORDER_REFLECT) - m * m).sum(-1); w = 1 / (1 + (np.sqrt(np.clip(v, 0, None)) * 60) ** q); acc += m * w[..., None]; W0 += w
    return acc / W0[..., None]
def dab(L, w, seed, leaf=True):
    r = np.random.default_rng(seed); n = int(L + 3); y, x = np.mgrid[-n:n + 1, -n:n + 1].astype('f'); s = np.clip((x + L) / (2 * L), 0, 1); half = w * (np.clip(np.sin(np.pi * s ** .8), 0, 1) ** .7 if leaf else np.clip(1.15 - s * .9, 0, 1) ** .6 * np.clip(s * 9, 0, 1))
    m = np.clip(half - np.abs(y) + .5, 0, 1) * ((x > -L) & (x < L)); st = cv2.resize(r.random((2 * n + 1, 3)).astype('f'), (2 * n + 1, 2 * n + 1)); return (m * np.clip(1.25 - np.clip(s - .55, 0, 1) * 1.6 * st, 0, 1)).astype('f')
def bank(sizes, leaf):
    o = []
    for i, (L, w) in enumerate(sizes): b = dab(L * U, max(.85, w * U), i, leaf); c = b.shape[0] // 2; o.append([cv2.warpAffine(b, cv2.getRotationMatrix2D((c, c), -a * 360 / 32, 1), b.shape[::-1]) for a in range(32)])
    return o
LB, GB, WB = bank([(5, 2.2), (6.5, 2.8), (8, 3.2), (4.2, 1.9)], True), bank([(7, 1.0), (10, 1.2), (5.5, .9)], False), bank([(12, 1.5), (18, 1.8), (9, 1.2)], True)
class Canvas:
    def __init__(self, can, cov, G, wrap=False): self.c, self.a, self.G, self.wrap = can, cov, G, wrap; self.H, self.W = cov.shape
    def pick(self, mask, step): p = np.argwhere(mask); return p[self.G.permutation(len(p))[:int(len(p) / (step * U) ** 2)]]
    def stamp(self, B_, i, a, x, y, c, al):
        b = B_[i][int(round((a % (2 * np.pi)) / (2 * np.pi) * 32)) % 32]; r = b.shape[0] // 2; c = np.clip(c, 0, 1).astype('f')
        for X, Y in ([(x + p, y + q) for p in (-self.W, 0, self.W) for q in (-self.H, 0, self.H)] if self.wrap else [(x, y)]):
            x0, x1, y0, y1 = max(0, X - r), min(self.W, X + r + 1), max(0, Y - r), min(self.H, Y + r + 1)
            if x1 > x0 and y1 > y0: m = b[y0 - Y + r:y1 - Y + r, x0 - X + r:x1 - X + r] * al; v = self.c[y0:y1, x0:x1]; v += (c - v) * m[..., None]; q = self.a[y0:y1, x0:x1]; q += (1 - q) * m
def work(b, k, alb, n, cov, G, wrap=False):
    """b painted: k says what each texel is (kit.KIND), alb its own colour, n which way it faces, cov how much of it there is (strokes may spill past the edge of it)."""
    H, W = k.shape; fig = np.isin(k, (8, 13)); s1 = kuwa(b, 2.2); big = kuwa(b, 8); base = np.where(fig[..., None], b * .6 + s1 * .4, b * .34 + s1 * .66).astype('f'); C = Canvas(base.copy(), cov.copy(), G, wrap); Lf = B(b.mean(-1), 1.5); lv = (k == 4) & (cov > .35); k = np.where(k == 15, 7, k)
    for lo, st, g in ((-1, 7.5, .90), (.22, 8, 1.08), (.40, 8.5, 1.22), (.56, 13, 1.32)):
        p = C.pick(lv & (Lf > lo), st); p = p[np.argsort(p[:, 0] + G.normal(size=len(p)) * 50)]
        for y, x in p: C.stamp(LB, G.integers(4), 1.2 + G.normal() * .9, x, y, (s1[y, x] * .6 + big[y, x] * .4) * g * (1 + G.normal() * .05) + (np.array([.03, .02, -.02]) if g > 1 else np.array([-.01, .0, .02])), .80)
    gr = ((k == 12) | ((k == 1) & (alb[..., 1] > alb[..., 0] * 1.04))) & (cov > .5)
    for st, g in ((8.5, .93), (8, 1.10), (13, 1.22)):
        for y, x in C.pick(gr, st): C.stamp(GB, G.integers(3), -1.57 + G.normal() * .42, x, y, (s1[y, x] * .65 + big[y, x] * .35) * g * (1 + G.normal() * .05) + (np.array([.02, .02, -.01]) if g > 1 else 0), .55)
    for m, st, al, an in ((k == 3, 12, .42, -.05), (k == 5, 10, .30, 1.57), (k == 6, 11, .25, .2), ((k == 1) & ~gr, 13, .28, 0.)):
        for y, x in C.pick(m & (cov > .9), st): C.stamp(WB, G.integers(3), G.normal() * .14 + an, x, y, s1[y, x] * G.choice([.90, 1.12]), al)
    keep = np.isin(k, (6, 7, 8, 9, 10, 11, 13, 14)); a = B(keep.astype('f'), .6)[..., None] * .92; can = C.c * (1 - a) + base * a
    kk = k.copy(); kk[(kk == 12) | (kk == 1)] = 0; e = np.maximum(np.abs(kk - np.roll(kk, 1, 0)), np.abs(kk - np.roll(kk, 1, 1))) > 0; own = np.isin(k, (5, 6, 8, 11, 14)); soft = np.clip((np.maximum(np.abs(n - np.roll(n, 1, 0)).max(-1), np.abs(n - np.roll(n, 1, 1)).max(-1)) - .5) / .4, 0, 1) * .7
    e = B(cv2.dilate(np.maximum(e & own, np.where(np.isin(k, (6, 11, 8)), soft, 0)).astype('f'), np.ones((2, 2), 'u1')), .7); can = can * (1 - e[..., None] * .42) + can * np.array([.38, .30, .34], 'f') * e[..., None] * .42
    return np.clip(can + (can - B(can, 2.2)) * .35, 0, 1), C.a
def fill(c, a):
    """Colour carried out past the edge of a cut-out, so nothing dark bleeds in when it's drawn smaller."""
    w = (a > .5).astype('f'); acc = c * w[..., None]; ww = w.copy(); o = c.copy(); done = w > 0
    for s in (1.2, 3, 8, 24):
        A, D = cv2.GaussianBlur(acc, (0, 0), s), cv2.GaussianBlur(ww, (0, 0), s); q = ~done & (D > 1e-3); o[q] = (A[q] / D[q][:, None]); done |= q
    o[~done] = c[w > 0].mean(0) if (w > 0).any() else 0; return o
