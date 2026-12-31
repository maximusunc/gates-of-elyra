"""The animals for the glowing Nocthollow: one picture sheet a kind, with no colour or light in it yet, from their own 3D models.

    python3 tools/nightlight/pals.py [--godot PATH] [--facts DIR] [kind ...]        (from gates-of-elyra/)

The world lights them as it draws them (assets/glow_actor.gdshader), so a sheet only says what's where: red, which two of eight colours a dot is
between (three bits each) and how far (two); green and blue, which way it faces, right and up; alpha, how solid it is. A coat is eight colours
(COLOURS), carried along beside the sheet by GlowPals, so every coat of a kind shares one sheet. Where a nearer part passes a farther one, the
farther faces away from the light, which draws the line between them. Three dots to a game pixel, as people are there; cells are cut down to what's
ever in them. Sheets go to assets/pals/glow/, how they're laid out to data/glow_pals.json. Godot renders the facts (tests/bake_rig3d_codes.gd)."""
import argparse, json, os, sys
import numpy as np, cv2
from PIL import Image
H = os.path.dirname(os.path.abspath(__file__)); G = os.path.normpath(H + '/../..') + '/'
sys.path.insert(0, G + 'tools/rig3d')
import bake_pals, soft_pals
from styles import SIDES, decode, moved
DEN, K, WRAP = 3, 4, {'main': 16, 'poses': 20}
COLOURS = ('base', 'saddle', 'cream', 'sock', 'breast', 'nose', 'eye', 'spark')
AS = dict(wing='saddle', flight='sock', belly='cream', beak='nose', leg='nose', tail='breast')          # (a bird's, and a rabbit's tail)
OUT, INDEX = G + 'assets/pals/glow/', G + 'data/glow_pals.json'


def cells(what, turn, tones, how):
    """One picture's dots: [colours, right, up, solid], 0..255 each."""
    solid, part, depth, n = decode(what, turn)
    names = [None] + list(tones)
    for name in ('nose', 'eyes'):
        i = names.index(name) if name in names else 0
        if i and (part == i).any():
            part = np.where(soft_pals._bigger(part == i, how['eye' if name == 'eyes' else name] * 1.5) & solid & (part > 0), i, part)
    role = np.array([0] + [COLOURS.index(AS.get(tones[x]['role'], tones[x]['role'])) for x in names[1:]])
    r = role[part]
    eye = part == names.index('eyes')
    for m in _pieces(eye):                                   # a point of light in each eye, up toward the sky
        ys, xs = np.nonzero(m)
        if len(ys) > 40:
            y, x = ys.min() + np.ptp(ys) * .30, xs.min() + np.ptp(xs) * .40
            yy, xx = np.mgrid[:solid.shape[0], :solid.shape[1]]
            r = np.where(m & ((yy - y) ** 2 + (xx - x) ** 2 < 2.6 ** 2), COLOURS.index('spark'), r)
    w = solid.astype(np.float32)
    blur = lambda a: cv2.GaussianBlur(a.astype(np.float32), (0, 0), 2.2)
    n = np.dstack([blur(n[..., k] * w) for k in range(2)]) / np.maximum(blur(w), .02)[..., None] * 1.06
    n = np.where(eye[..., None], (0, .25), n)
    behind = np.zeros(solid.shape, bool)
    for dx, dy in SIDES:
        s, p, d = moved(solid, dx, dy, False), moved(part, dx, dy, 0), moved(depth, dx, dy, 9.)
        behind |= solid & s & (depth - d > np.where(p == part, .09, .05)) & ~eye
    behind = cv2.GaussianBlur(soft_pals._bigger(behind, 2).astype(np.float32), (0, 0), 1.1)[..., None]
    n = n * (1 - behind) + np.array((.45, -.86)) * behind
    h, wd = solid.shape
    block = lambda a: a.reshape(h // K, K, wd // K, K, *a.shape[2:]).swapaxes(1, 2).reshape(h // K, wd // K, K * K, *a.shape[2:])
    s, rb, nb = block(solid), block(r), block(n)
    count = np.stack([(s & (rb == i)).sum(-1) for i in range(8)], -1)
    order = np.argsort(-count, -1, kind='stable')
    a, b = order[..., 0], order[..., 1]
    most, next_ = (np.take_along_axis(count, x[..., None], -1)[..., 0] for x in (a, b))
    code = a | b << 3 | np.rint(3 * next_ / np.maximum(most + next_, 1)).astype(int) << 6
    tot = s.sum(-1)
    m = (nb * s[..., None]).sum(2) / np.maximum(tot, 1)[..., None]
    return np.dstack([np.where(tot > 0, code, 0), *(np.where(tot > 0, np.rint(np.clip(m[..., k] * .5 + .5, 0, 1) * 63) * 255 / 63, 0) for k in range(2)), tot / 16 * 255]).round().astype(np.uint8)


def _pieces(m):
    count, at = cv2.connectedComponents(m.astype(np.uint8))
    return [at == i for i in range(1, count)]


def pack(kind, facts, godot):
    data = json.load(open(G + f'data/rig3d/{kind}.json')); reg = json.load(open(G + 'data/pals.json'))
    how = dict(soft_pals.DEFAULTS, **(data['finish'] if isinstance(data['finish'], dict) else {})); size = reg['species'][kind].get('size', 1.)
    out = {}
    for put, k in (('main', dict(data)), ('poses', bake_pals.posed(data))):
        k['density'] = DEN; d = f'{facts}/{put}'; os.makedirs(d, exist_ok=True)
        if not os.path.exists(f'{d}/{kind}.turn.png'):
            json.dump(k, open(f'{d}/{kind}.json', 'w')); bake_pals.render_codes(f'{d}/{kind}.json', d, godot)
        what, turn = (Image.open(f'{d}/{kind}.{x}.png').convert('RGBA') for x in ('what', 'turn')); meta = json.load(open(f'{d}/{kind}.codes.json'))
        cw, ch = meta['cell']; cols, rows = len(meta['columns']), len(meta['rows']); one = {}
        for r in range(rows):
            for c in range(cols):
                box = (c * cw * K, r * ch * K, (c + 1) * cw * K, (r + 1) * ch * K); one[c, r] = cells(what.crop(box), turn.crop(box), k['tones'], how)
        solid = np.any([a[..., 3] > 0 for a in one.values()], 0); ys, xs = np.nonzero(solid); half = max(cw // 2 - xs.min(), xs.max() + 1 - cw // 2) + 1; y0, y1 = max(0, ys.min() - 1), min(ch, ys.max() + 2)
        w, h, wrap = half * 2, y1 - y0, WRAP[put]; bands = -(-cols // wrap); sheet = np.zeros((h * rows * bands, w * min(wrap, cols), 4), np.uint8)
        for (c, r), a in one.items(): x, y = c % wrap * w, (c // wrap * rows + r) * h; sheet[y:y + h, x:x + w] = np.pad(a, ((0, 0), (8, 8), (0, 0)))[y0:y1, cw // 2 + 8 - half:cw // 2 + 8 + half]
        feet = [int(y1 - 1 - np.nonzero((np.max([one[c, r][..., 3] for c in (range(8, 24) if put == 'main' else [0])], 0) > 128).any(1))[0].max()) for r in range(rows)]
        out[put] = dict(frame=[int(w), int(h)], density=DEN, wrap=wrap, wrap_rows=rows, cut=int(ch - y1)); os.makedirs(OUT, exist_ok=True); path = OUT + kind + ('' if put == 'main' else '_poses') + '.png'
        Image.fromarray(sheet, 'RGBA').save(path, optimize=True); print(path[len(G):], sheet.shape[1::-1], os.path.getsize(path) // 1024, 'KB', 'feet', feet, flush=True)
    coats = []
    for v in data['variants']:
        c = {AS.get(a, a): b for a, b in v.items() if a not in ('leg',)}
        coats.append([c.get('base'), c.get('saddle', c['base']), c['cream'], c.get('sock', c['base']), c.get('breast', c['cream']), c.get('nose', c['eye']), c['eye'], '#f2f6ff'])
    return dict(out, coats=coats)


if __name__ == '__main__':
    p = argparse.ArgumentParser(); p.add_argument('kinds', nargs='*'); p.add_argument('--godot', default=os.environ.get('GODOT', 'godot')); p.add_argument('--facts', default='/tmp/glow_pals'); a = p.parse_args()
    idx = json.load(open(INDEX)) if os.path.exists(INDEX) else {}
    from concurrent.futures import ProcessPoolExecutor
    kinds = a.kinds or ('fox', 'wolf', 'cat', 'rabbit', 'bird')
    with ProcessPoolExecutor(3) as e: idx.update(zip(kinds, e.map(pack, kinds, [a.facts] * 5, [a.godot] * 5)))
    idx['_comment'] = "How the animals' sheets for the glowing Nocthollow are laid out, and each coat's eight colours (tools/nightlight/pals.py; read by GlowPals). cut: how much of the empty space under a cell was cut off, sheet px."
    json.dump(idx, open(INDEX, 'w'), indent=1, sort_keys=True)
