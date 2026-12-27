"""python paint.py <work dir> <out dir> [names...]: what bake.py left, painted, cut out and saved: <name><layer>@3x.png as it is by day, <name><layer>_eve.png
(a texel a px) how its colour changes by evening (assets/vale_light.gdshader reads it), and sizes.json: where each one's foot is."""
import sys, os, json, glob, zlib
from brush import *
WORK, OUT = sys.argv[1], sys.argv[2]; names = sys.argv[3:] or sorted(os.path.basename(p)[:-4] for p in glob.glob(WORK + '/*.npz') if not os.path.basename(p).startswith('g_')); os.makedirs(OUT, exist_ok=True); TX = 3; PZU = 14.24; info = {}
def png(p, c, a=None): q = (np.clip(c, 0, 1)[..., ::-1] * 255 + .5).astype('u1'); cv2.imwrite(p, q if a is None else np.dstack([q, (np.clip(a, 0, 1) * 255 + .5).astype('u1')]), [cv2.IMWRITE_PNG_COMPRESSION, 9])
def layer(z, suf, name):
    G = np.random.default_rng(zlib.crc32((name + suf).encode())); f = lambda k: z['%s|%s' % (suf, k)].astype('f'); L0, L1 = f('lit|0'), f('lit|1'); a = np.clip(L0[..., 3], 0, 1); un = lambda q: fill(np.clip(q[..., :3] / np.maximum(q[..., 3:], .02), 0, 40), a)
    k = np.rint(f('k|0')[..., 0]).astype(int); k = np.where(a > .3, k, 0); col = f('col|0') / np.maximum(a, .02)[..., None]; b0, b1 = day(un(L0)), eve(un(L1)); em = f('em|0'); em = enc(np.clip(em / np.maximum(em.max(-1, keepdims=True), .05), 0, 1)); q = (k == 13)[..., None]; b0, b1 = np.where(q, em * .97, b0), np.where(q, np.clip(em * 1.12 + .06, 0, 1), b1); can, cov = work(b0, k, enc(np.clip(col, 0, 1)), f('n|0'), a, G); can = fill(can, cov); r = cv2.GaussianBlur(b1 / np.maximum(b0, .03), (0, 0), 1.2); return can, np.where(cov < .03, 0, cov), np.clip(r, 0, 3)
for name in names:
    z = np.load(os.path.join(WORK, name + '.npz')); sufs = sorted({q.split('|')[0] for q in z if '|' in q}); L = {s: layer(z, s, name) for s in sufs}; H, W = L[sufs[0]][1].shape; foot = H / 2 + float(z['up']) * PZU * TX
    al = np.max([L[s][1] for s in sufs], 0) > .03; ys, xs = np.where(al); hw = min(W // 2, int(np.ceil((np.abs(xs - W / 2).max() + 3) / 6) * 6)); y0 = max(0, int(ys.min()) - 3); h = int(np.ceil((ys.max() + 4 - y0) / 6) * 6); x0 = W // 2 - hw       # one window for all its layers
    def cut(c, v=0.): o = np.full((h, 2 * hw) + c.shape[2:], v, 'f'); q = c[y0:y0 + h, x0:x0 + 2 * hw]; o[:q.shape[0], :q.shape[1]] = q; return o
    for s in sufs:
        c, a, r = L[s]; png('%s/%s%s@3x.png' % (OUT, name, s), cut(c), cut(a)); png('%s/%s%s_eve.png' % (OUT, name, s), np.sqrt(cv2.resize(cut(r, .6), (2 * hw // 3, h // 3), interpolation=cv2.INTER_AREA) / 3))
    info[name] = dict(size=[round(2 * hw / 3, 2), round(h / 3, 2)], foot=round((y0 + h - foot) / 3, 2))
p = os.path.join(OUT, 'sizes.json'); old = json.load(open(p)) if os.path.exists(p) else {}; old.update(info); json.dump(old, open(p, 'w'), indent=0, sort_keys=True); print(len(names), 'painted')
