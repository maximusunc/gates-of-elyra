"""
The Ruin's halls: the stone the whole place is built from, in the Vale's palette and light (tools/pixelart/vale.py),
so walking down out of the Vale's wood into the Ruin feels like one world.

The Ruin is BURIED HALLS seen from above at the game's usual angle. Its ground is one shader (StoneGround,
assets/ru_stone.gdshader) that reads a grid of materials; this module paints the textures it samples:

  * FLOORS (128x128, seamless, world-locked): dressed flagstone, worn and cracked flagstone, mossy flagstone,
    rubble and earth, grass, forest floor, a packed dirt path, the Paired Hall's two-toned slabs, the Sanctum's
    pale veined stone;
  * CAPS (128x128): the tops of the walls. A wall's top is drawn where the wall stands, shifted up by its height:
    dressed coping stones at the edge, rough cut earth, roots and buried stones further in (the shader darkens it
    with depth into the rock); a grassy hilltop for the outside of the hill;
  * FACES (128x48): the south face of every wall, the only side the camera sees: masonry courses with moss coming
    down from the top, and for the hill's front, an earth bank with stones and hanging roots.

and the Ruin's own pieces, every one with its states (closed and open, cold and lit, idle and held):

  * the three ward doors (a carved plug filling a passage through a wall, seen from above; sunk into the floor
    once open), the Warren's four rubble-choked gaps (choked; cleared), a companion-plate (idle; held), the wedge,
    the Cistern's murals (lost in the dark; lit), the ember in its bowl (dead; kindled), the brazier (cold; lit),
    a wall torch, the carvings, the Warden's lantern (cold; lit);
  * and the upright stone that stands in the halls: pillars whole and broken, a statue of a pair and their
    companion, urns, heaps of fallen ceiling, the broken arch over the way in, steps going down.

Light from the upper left, warm; shadows cool. Seeded and deterministic. numpy + Pillow (tools only). Baked by
gates-of-elyra/tools/gen_the_ruin.py.
"""

import math
import random

import numpy as np
from PIL import Image

from vale import (BAYER4, LIGHT, MOSS, EARTH, GRASS, FERN, WATER, ramp, _quantise, _outline, _to_image, _empty,
                  _poly_mask, _ellipse_mask, shade_volume, _value_noise, mix, darker)

# ---------------------------------------------------------------- palette
# Floors are a warm grey (old dressed limestone), walls a cooler grey-green, so a room's floor and its walls part.
FLAG = ramp("2c2a2a", "3e3b38", "514d47", "67625a", "7f796e", "9a9384", "b6ae9c")
WALL = ramp("1f2328", "2c3237", "3b4247", "4d5558", "62696a", "7b827f", "9aa098")
SLATE = ramp("1e2026", "2b2e36", "3a3e48", "4c505c", "626672", "7c808a", "9a9ca4")
PALE = ramp("4a4640", "625d55", "7d776c", "999283", "b5ad9c", "cfc7b4", "e6dfcc")
DIRT = ramp("231b17", "33281f", "463729", "5b4834", "715a41", "8a7050")
ROOT = ramp("1c1512", "2e221b", "433226", "5a4433", "735a44")
DEEP = ramp("0e0d0e", "161414", "1f1b19", "29231f", "342c25")
LEAF = ramp("3a2414", "5a361a", "7c4c22", "9c6a2c", "bc8c3c")
BRONZE = ramp("1e1712", "33261a", "4d3a24", "6a5232", "8a6c42", "ab8c58", "cfb27a")
IRON = ramp("16161a", "24242a", "34343c", "48484f", "5e5e66")
FIRE = ramp("7a2a12", "b8461a", "e2702a", "f6a042", "ffd27a", "fff4c8")
GLOW = ramp("2a4446", "3a6264", "54888a", "7ab2ac", "a8d8cc", "e0fff4")

T = 128      # floor/cap tile size
FACE_H = 48  # a wall's height (the face band's depth), = StoneGround's wall_h


# ---------------------------------------------------------------- seamless helpers
def pnoise(w, h, cells_x, cells_y, seed):
    """Periodic value noise in 0..1, tiling seamlessly over w x h (cells_x x cells_y lattice cells)."""
    rng = np.random.default_rng(seed)
    g = rng.random((cells_y, cells_x))
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    fx, fy = xs / w * cells_x, ys / h * cells_y
    x0, y0 = np.floor(fx).astype(int), np.floor(fy).astype(int)
    tx, ty = fx - x0, fy - y0
    tx = tx * tx * (3 - 2 * tx)
    ty = ty * ty * (3 - 2 * ty)
    x1, y1 = (x0 + 1) % cells_x, (y0 + 1) % cells_y
    x0, y0 = x0 % cells_x, y0 % cells_y
    a = g[y0, x0] * (1 - tx) + g[y0, x1] * tx
    b = g[y1, x0] * (1 - tx) + g[y1, x1] * tx
    return a * (1 - ty) + b * ty


def pfbm(w, h, base, seed, octaves=4):
    v = np.zeros((h, w))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        c = base * (2 ** o)
        v += pnoise(w, h, c, max(1, int(c * h / w)), seed + o * 17) * amp
        tot += amp
        amp *= 0.5
    return v / tot


def _q(v, pal, dither=0.55):
    rgb, _ = _quantise(np.clip(v, 0, 1), pal, dither=dither)
    return rgb


def _wrap_disc(mask, cx, cy, rx, ry):
    """Set an ellipse in a toroidal mask (it wraps across the tile's edges)."""
    h, w = mask.shape
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    dx = (xs - cx + w / 2) % w - w / 2
    dy = (ys - cy + h / 2) % h - h / 2
    return mask | ((dx / rx) ** 2 + (dy / ry) ** 2 <= 1.0)


def _paving(w, h, rng, rows=(16, 26), widths=(20, 44), squareish=False):
    """A seamless random paving: rows of slabs of varied widths, each row offset. Returns a label map."""
    lab = np.zeros((h, w), dtype=int)
    y, rid, sid = 0, 0, 0
    heights = []
    while y < h:
        rh = rng.randint(*rows)
        if h - (y + rh) < rows[0]:
            rh = h - y
        heights.append((y, rh))
        y += rh
    for (y0, rh) in heights:
        off = rng.randint(0, w - 1)
        x = 0
        while x < w:
            sw = rh + rng.randint(-3, 6) if squareish else rng.randint(*widths)
            if w - (x + sw) < widths[0] // 2:
                sw = w - x
            for xx in range(x, x + sw):
                lab[y0:y0 + rh, (xx + off) % w] = sid
            sid += 1
            x += sw
    return lab


def _seams(lab):
    """Masks from a label map: the mortar line (left/top of each slab), the lit edge just inside it (top-left),
    and the shaded edge (bottom-right)."""
    left = lab != np.roll(lab, 1, axis=1)
    top = lab != np.roll(lab, 1, axis=0)
    mortar = left | top
    lit = (np.roll(mortar, 1, axis=1) | np.roll(mortar, 1, axis=0)) & ~mortar
    right = np.roll(left, -1, axis=1)
    bottom = np.roll(top, -1, axis=0)
    dark = (right | bottom) & ~mortar
    return mortar, lit, dark


def _crack(mask, rng, x, y, n, w, h):
    a = rng.uniform(0, math.tau)
    for _ in range(n):
        a += rng.uniform(-0.7, 0.7)
        x += math.cos(a)
        y += math.sin(a)
        mask[int(y) % h, int(x) % w] = True
    return mask


def flagstone(seed, worn=0.0, moss=0.0, pal=FLAG, rows=(18, 30), widths=(22, 48), holes=0.0):
    """Dressed flagstones. `worn` adds cracks, chips and lost slabs (earth showing); `moss` greens the seams and
    creeps over slabs."""
    rng = random.Random(seed)
    w = h = T
    lab = _paving(w, h, rng, rows, widths)
    mortar, lit, dark = _seams(lab)
    ids = lab.max() + 1
    tone = np.array([rng.uniform(-0.09, 0.09) for _ in range(ids)])
    tilt = np.array([rng.uniform(-0.04, 0.04) for _ in range(ids)])
    gone = np.array([rng.random() < holes for _ in range(ids)])
    grain = pfbm(w, h, 8, seed + 1) - 0.5
    fine = pnoise(w, h, 64, 64, seed + 2) - 0.5
    ys, xs = np.mgrid[0:h, 0:w]
    v = 0.56 + tone[lab] + grain * 0.22 + fine * 0.12 + tilt[lab] * ((xs % 32) / 32.0 - 0.5)
    v = np.where(lit, v + 0.13, v)
    v = np.where(dark, v - 0.12, v)
    # chips and pits
    pits = (pnoise(w, h, 32, 32, seed + 3) > 0.83) & (fine > 0.1)
    v = np.where(pits, v - 0.16, v)
    cracks = np.zeros((h, w), dtype=bool)
    for _ in range(int(3 + worn * 14)):
        cracks = _crack(cracks, rng, rng.randrange(w), rng.randrange(h), rng.randint(6, 18 + int(worn * 20)), w, h)
    v = np.where(cracks & ~mortar, v - 0.22, v)
    v = np.where(mortar, 0.12 + grain * 0.1, v)
    rgb = _q(v, pal)
    # earth where a slab has gone
    hole = gone[lab]
    if hole.any():
        e = _q(0.45 + (pfbm(w, h, 8, seed + 9) - 0.5) * 0.6, DIRT)
        rgb[hole] = e[hole]
        rim = hole & ~np.roll(hole, 1, axis=0)
        rgb[rim] = _q(np.full((h, w), 0.15), DIRT)[rim]
    # moss: in the seams first, then creeping over the slabs where the noise says damp
    if moss > 0:
        damp = pfbm(w, h, 4, seed + 5)
        mv = 0.35 + (pfbm(w, h, 16, seed + 6) - 0.5) * 0.7
        mrgb = _q(mv, MOSS)
        in_seam = (mortar | (cracks & (damp > 0.45))) & (damp > 0.62 - moss * 0.5)
        near_seam = (np.roll(mortar, 1, 0) | np.roll(mortar, -1, 0) | np.roll(mortar, 1, 1) | np.roll(mortar, -1, 1))
        creep = (damp + (fine * 0.5) > 1.05 - moss * 0.55) | (near_seam & (damp > 0.8 - moss * 0.4))
        m = in_seam | creep
        mlit = m & ~np.roll(m, 1, axis=0)
        rgb[m] = mrgb[m]
        rgb[mlit] = _q(np.clip(mv + 0.25, 0, 1), MOSS)[mlit]
    return Image.fromarray(rgb, "RGB")


def hall_slabs(seed, pal_a=SLATE, pal_b=PALE, size=32):
    """Large square slabs in two tones, chequered (the Paired Hall: every pair of stones a light and a dark),
    with a carved line inset round each."""
    rng = random.Random(seed)
    w = h = T
    ys, xs = np.mgrid[0:h, 0:w]
    cx, cy = xs // size, ys // size
    chk = (cx + cy) % 2 == 0
    lx, ly = xs % size, ys % size
    grain = pfbm(w, h, 8, seed + 1) - 0.5
    fine = pnoise(w, h, 64, 64, seed + 2) - 0.5
    tone = np.array([[rng.uniform(-0.06, 0.06) for _ in range(w // size)] for _ in range(h // size)])
    v = 0.52 + tone[cy, cx] + grain * 0.18 + fine * 0.1
    v = np.where((lx == 1) | (ly == 1), v + 0.14, v)
    v = np.where((lx == size - 1) | (ly == size - 1), v - 0.12, v)
    inset = ((lx == 5) | (lx == size - 6)) & (ly >= 5) & (ly <= size - 6) | ((ly == 5) | (ly == size - 6)) & (lx >= 5) & (lx <= size - 6)
    v = np.where(inset, v - 0.14, v)
    v = np.where((lx == 0) | (ly == 0), 0.1, v)
    cracks = np.zeros((h, w), dtype=bool)
    for _ in range(5):
        cracks = _crack(cracks, rng, rng.randrange(w), rng.randrange(h), rng.randint(6, 16), w, h)
    v = np.where(cracks, v - 0.2, v)
    # the pairs are told apart by tone, gently: a strong chequer shouts across the whole hall
    a = _q(v - 0.05, pal_a)
    b = _q(v + 0.03, pal_a)
    rgb = np.where(chk[..., None], a, b)
    return Image.fromarray(rgb, "RGB")


def sanctum_stone(seed):
    """Pale, warm, veined stone in big slabs, with faint glimmering inlay where the light fell."""
    rng = random.Random(seed)
    w = h = T
    lab = _paving(w, h, rng, (28, 40), (36, 60))
    mortar, lit, dark = _seams(lab)
    ids = lab.max() + 1
    tone = np.array([rng.uniform(-0.05, 0.05) for _ in range(ids)])
    grain = pfbm(w, h, 6, seed + 1) - 0.5
    vein = np.abs(pfbm(w, h, 4, seed + 4) - 0.5) < 0.018
    v = 0.6 + tone[lab] + grain * 0.14
    v = np.where(lit, v + 0.1, v)
    v = np.where(dark, v - 0.1, v)
    v = np.where(vein, v - 0.07, v)
    v = np.where(mortar, 0.22, v)
    rgb = _q(v, PALE)
    glint = (pnoise(w, h, 64, 64, seed + 7) > 0.93) & ~mortar
    rgb[glint] = _q(np.full((h, w), 0.8), GLOW)[glint]
    return Image.fromarray(rgb, "RGB")


def _pebbles(rgb, rng, n, pal, rmin=1.5, rmax=3.5):
    h, w, _ = rgb.shape
    for _ in range(n):
        cx, cy = rng.uniform(0, w), rng.uniform(0, h)
        rx = rng.uniform(rmin, rmax)
        ry = rx * rng.uniform(0.6, 0.9)
        m = _wrap_disc(np.zeros((h, w), dtype=bool), cx, cy, rx, ry)
        hi = _wrap_disc(np.zeros((h, w), dtype=bool), cx - rx * 0.3, cy - ry * 0.35, rx * 0.5, ry * 0.45) & m
        sh = _wrap_disc(np.zeros((h, w), dtype=bool), cx + 1, cy + 1.2, rx, ry) & ~m
        base = rng.uniform(0.35, 0.6)
        rgb[sh] = (rgb[sh] * 0.7).astype(np.uint8)
        rgb[m] = _q(np.full((h, w), base), pal)[m]
        rgb[hi] = _q(np.full((h, w), base + 0.25), pal)[hi]
    return rgb


def rubble_floor(seed):
    rng = random.Random(seed)
    w = h = T
    # grit and stone dust over broken paving: grey-brown, never mud
    v = 0.5 + (pfbm(w, h, 6, seed) - 0.5) * 0.26 + (pnoise(w, h, 64, 64, seed + 1) - 0.5) * 0.14
    rgb = _q(v, FLAG)
    dust = _q(v - 0.08, DIRT)
    damp = pfbm(w, h, 4, seed + 4) > 0.58
    rgb[damp] = ((rgb[damp].astype(np.int32) * 2 + dust[damp]) // 3).astype(np.uint8)
    rgb = _pebbles(rgb, rng, 110, WALL, 1.0, 2.6)
    rgb = _pebbles(rgb, rng, 18, WALL, 2.6, 4.6)
    return Image.fromarray(rgb, "RGB")


def _blades(rgb, rng, n, pal, hmin=3, hmax=6):
    h, w, _ = rgb.shape
    for _ in range(n):
        x, y = rng.randrange(w), rng.randrange(h)
        ln = rng.randint(hmin, hmax)
        lean = rng.choice((-1, 0, 0, 1))
        base = rng.uniform(0.45, 0.85)
        for k in range(ln):
            xx = (x + (lean if k > ln // 2 else 0)) % w
            yy = (y - k) % h
            rgb[yy, xx] = pal[min(len(pal) - 1, int((base + k / ln * 0.3) * (len(pal) - 1)))]
    return rgb


def grass(seed, pal=GRASS, base=0.5, n=520):
    rng = random.Random(seed)
    w = h = T
    v = base + (pfbm(w, h, 5, seed) - 0.5) * 0.5 + (pnoise(w, h, 64, 64, seed + 1) - 0.5) * 0.2
    rgb = _q(v, pal)
    rgb = _blades(rgb, rng, n, pal)
    return Image.fromarray(rgb, "RGB")


def forest_floor(seed):
    rng = random.Random(seed)
    w = h = T
    v = 0.46 + (pfbm(w, h, 5, seed) - 0.5) * 0.3
    rgb = _q(v, DIRT)
    g = pfbm(w, h, 4, seed + 3) > 0.46
    gr = _q(0.45 + (pnoise(w, h, 64, 64, seed + 4) - 0.5) * 0.4, GRASS)
    rgb[g] = gr[g]
    for _ in range(80):   # fallen leaves
        cx, cy = rng.uniform(0, w), rng.uniform(0, h)
        m = _wrap_disc(np.zeros((h, w), dtype=bool), cx, cy, rng.uniform(1.4, 2.4), rng.uniform(1.0, 1.6))
        rgb[m] = LEAF[rng.randrange(3)]
    rgb = _blades(rgb, rng, 160, GRASS)
    rgb = _pebbles(rgb, rng, 12, WALL, 1.0, 2.4)
    return Image.fromarray(rgb, "RGB")


def path_dirt(seed):
    rng = random.Random(seed)
    w = h = T
    # packed earth, with the old way's paving still showing through in places
    v = 0.66 + (pfbm(w, h, 6, seed) - 0.5) * 0.3 + (pnoise(w, h, 64, 64, seed + 1) - 0.5) * 0.14
    rgb = _q(v, DIRT)
    paved = np.array(flagstone(seed + 3, worn=0.7))
    keep = pfbm(w, h, 3, seed + 8) > 0.55
    rgb[keep] = paved[keep]
    rgb = _pebbles(rgb, rng, 40, FLAG, 1.0, 2.6)
    return Image.fromarray(rgb, "RGB")


# ---------------------------------------------------------------- wall tops (caps)
def coping(seed):
    """The dressed top of a masonry wall: big squared blocks, worn on the lit edges, moss in the joints."""
    rng = random.Random(seed)
    w = h = T
    lab = _paving(w, h, rng, (14, 22), (26, 52))
    mortar, lit, dark = _seams(lab)
    ids = lab.max() + 1
    tone = np.array([rng.uniform(-0.1, 0.1) for _ in range(ids)])
    grain = pfbm(w, h, 8, seed + 1) - 0.5
    v = 0.5 + tone[lab] + grain * 0.25 + (pnoise(w, h, 64, 64, seed + 2) - 0.5) * 0.12
    v = np.where(lit, v + 0.16, v)
    v = np.where(dark, v - 0.14, v)
    v = np.where(mortar, 0.1, v)
    rgb = _q(v, WALL)
    damp = pfbm(w, h, 4, seed + 5)
    m = (mortar & (damp > 0.45)) | (damp + (pnoise(w, h, 32, 32, seed + 8) - 0.5) * 0.4 > 0.74)
    rgb[m] = _q(0.35 + (pfbm(w, h, 16, seed + 6) - 0.5) * 0.6, MOSS)[m]
    return Image.fromarray(rgb, "RGB")


def deep_earth(seed):
    """Inside the walls: packed earth with buried stones and the roots of the wood above threading through."""
    rng = random.Random(seed)
    w = h = T
    v = 0.5 + (pfbm(w, h, 5, seed) - 0.5) * 0.6
    rgb = _q(v, DIRT)
    rgb = _pebbles(rgb, rng, 18, WALL, 3.0, 8.0)
    rgb = _pebbles(rgb, rng, 40, WALL, 1.0, 2.5)
    roots = np.zeros((h, w), dtype=bool)
    for _ in range(9):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        a = rng.uniform(0, math.tau)
        for k in range(rng.randint(40, 90)):
            a += rng.uniform(-0.25, 0.25)
            x += math.cos(a)
            y += math.sin(a)
            roots[int(y) % h, int(x) % w] = True
            if k % 3 == 0:
                roots[int(y + 1) % h, int(x) % w] = True
    rgb[roots] = _q(0.55 + (pnoise(w, h, 32, 32, seed + 3) - 0.5) * 0.5, ROOT)[roots]
    return Image.fromarray(rgb, "RGB")


def hilltop(seed):
    """The outside of the hill the Ruin is buried in: thick grass with stones breaking through."""
    rng = random.Random(seed)
    img = np.array(grass(seed, pal=GRASS, base=0.42, n=700))
    img = _pebbles(img, rng, 8, WALL, 3.0, 6.5)
    return Image.fromarray(img, "RGB")


# ---------------------------------------------------------------- wall faces
def masonry_face(seed, w=T, h=FACE_H):
    """A wall's south face: a coping course at the top, then courses of blocks; moss and damp running down from
    the top, roots creeping through a joint, a darker plinth and the floor's contact shade at the bottom."""
    rng = random.Random(seed)
    lab = np.zeros((h, w), dtype=int)
    courses = [(0, 7)]   # the coping's lip
    y = 7
    while y < h:
        ch = rng.randint(11, 14)
        if h - (y + ch) < 9:
            ch = h - y
        courses.append((y, ch))
        y += ch
    sid = 0
    for ci, (y0, ch) in enumerate(courses):
        off = rng.randint(0, w - 1)
        x = 0
        while x < w:
            bw = rng.randint(20, 40) if ci else rng.randint(30, 60)
            if w - (x + bw) < 12:
                bw = w - x
            for xx in range(x, x + bw):
                lab[y0:y0 + ch, (xx + off) % w] = sid
            sid += 1
            x += bw
    mortar, lit, dark = _seams(lab)
    mortar[0, :] = False
    ys, xs = np.mgrid[0:h, 0:w]
    tone = np.array([rng.uniform(-0.1, 0.1) for _ in range(sid)])
    # each block bulges a little (pillowed stone): lighter toward its top-left
    v = 0.5 + tone[lab] + (pfbm(w, h, 8, seed + 1) - 0.5) * 0.22
    v = np.where(lit, v + 0.12, v)
    v = np.where(dark, v - 0.12, v)
    v = np.where(mortar, 0.08, v)
    v = np.where(ys < 7, v + 0.1, v)                         # the coping is lit from above
    v = np.where(ys == 0, v + 0.18, v)
    v = np.where(ys == 7, v - 0.25, v)                        # its shadow line under the lip
    v -= np.clip((ys - 10) / (h - 10), 0, 1) * 0.16           # the face darkens toward the floor
    v = np.where(ys >= h - 2, v - 0.2, v)
    rgb = _q(v, WALL)
    # damp streaks and moss coming down from the top
    damp = pnoise(w, h, 16, 1, seed + 3)
    drip = (damp > 0.62) & (ys < 7 + (damp - 0.62) * 140)
    moss = drip & ((pnoise(w, h, 32, 8, seed + 4) > 0.4) | (ys < 10))
    rgb[drip & ~moss] = (rgb[drip & ~moss] * 0.8).astype(np.uint8)
    rgb[moss] = _q(0.3 + (pnoise(w, h, 64, 16, seed + 6) - 0.5) * 0.6 + (ys < 4) * 0.25, MOSS)[moss]
    # a root or two through the joints
    for _ in range(2):
        x = rng.randrange(w)
        y = 6
        for k in range(rng.randint(10, 26)):
            y += 1
            x += rng.choice((-1, 0, 0, 1))
            if y >= h - 2:
                break
            rgb[y, x % w] = ROOT[2 if k % 4 else 3]
    return Image.fromarray(rgb, "RGB")


def bank_face(seed, w=T, h=FACE_H):
    """The hill's front: an earth bank, grass hanging over its top, stones bedded in it, roots trailing down."""
    rng = random.Random(seed)
    ys, xs = np.mgrid[0:h, 0:w]
    v = 0.42 + (pfbm(w, h, 6, seed) - 0.5) * 0.5 - np.clip(ys / h, 0, 1) * 0.18
    rgb = _q(v, DIRT)
    # strata
    band = (np.sin((ys + pnoise(w, h, 8, 1, seed + 1) * 10) * 0.55) > 0.8)
    rgb[band] = (rgb[band] * 0.82).astype(np.uint8)
    rgb = _pebbles(rgb, rng, 14, WALL, 2.5, 6.0)
    # grass overhang: a ragged fringe at the top
    fringe = 3 + (pnoise(w, h, 24, 1, seed + 2) * 6).astype(int)
    g = ys < fringe
    rgb[g] = _q(0.45 + (pnoise(w, h, 64, 8, seed + 3) - 0.5) * 0.5 + (ys < 2) * 0.2, GRASS)[g]
    edge = (ys == fringe)
    rgb[edge] = (rgb[edge] * 0.55).astype(np.uint8)
    for _ in range(9):   # hanging roots
        x = rng.randrange(w)
        y = int(fringe[0, x])
        for k in range(rng.randint(6, 26)):
            y += 1
            if rng.random() < 0.35:
                x += rng.choice((-1, 1))
            if y >= h - 1:
                break
            rgb[y, x % w] = ROOT[3 if k < 4 else 2]
    rgb[h - 2:, :] = (rgb[h - 2:, :] * 0.7).astype(np.uint8)
    return Image.fromarray(rgb, "RGB")


# ---------------------------------------------------------------- the atlas
# The floor materials the grid's bytes name (StoneGround): id 10 + column in row 0.
FLOORS = ["flagstone", "worn", "mossy", "rubble", "grass", "forest", "path", "hall", "sanctum"]
CAPS = ["coping", "deep", "hilltop"]


DECAL = 32


def _decal_canvas():
    return np.zeros((DECAL, DECAL, 3), dtype=np.uint8), np.zeros((DECAL, DECAL), dtype=bool)


def _stones(rgb, a, rng, n, rmin, rmax, pal=WALL, cx=16, cy=16, spread=9):
    ys, xs = np.mgrid[0:DECAL, 0:DECAL].astype(float)
    for _ in range(n):
        x, y = cx + rng.uniform(-spread, spread), cy + rng.uniform(-spread * 0.7, spread * 0.7)
        rx = rng.uniform(rmin, rmax)
        ry = rx * rng.uniform(0.6, 0.85)
        m = ((xs - x) / rx) ** 2 + ((ys - y) / ry) ** 2 <= 1
        sh = (((xs - x - 1) / rx) ** 2 + ((ys - y - 1.3) / ry) ** 2 <= 1) & ~m & ~a
        hi = (((xs - x + rx * 0.3) / (rx * 0.5)) ** 2 + ((ys - y + ry * 0.4) / (ry * 0.5)) ** 2 <= 1) & m
        base = rng.uniform(0.46, 0.7)
        rgb[sh] = (44, 40, 34)
        a |= sh
        rgb[m] = _q(np.full((DECAL, DECAL), base), pal)[m]
        rgb[hi] = _q(np.full((DECAL, DECAL), base + 0.26), pal)[hi]
        a |= m


def decals():
    """Small things lying on the floor, scattered by the ground shader (one at most in each 48 px cell): pebbles,
    chips of fallen stone, dry leaves, a puddle, a tuft of moss or grass, a twig.
    RGBA, 32x32; alpha is only ever fully on or off (pixel art)."""
    out = []
    ys, xs = np.mgrid[0:DECAL, 0:DECAL].astype(float)
    # 0, 1 pebbles
    for sd in (1, 2):
        rgb, a = _decal_canvas()
        _stones(rgb, a, random.Random(sd), 4 + sd, 1.0, 2.6)
        out.append((rgb, a))
    # 2 a fallen chunk of coping with chips round it
    rgb, a = _decal_canvas()
    rng = random.Random(3)
    blk = (xs >= 10) & (xs < 21) & (ys >= 12) & (ys < 19)
    top = blk & (ys < 14)
    sh = (xs >= 11) & (xs < 21) & (ys >= 19) & (ys < 20)
    rgb[sh] = (30, 28, 24)
    a |= sh
    rgb[blk] = _q(np.where(xs < 13, 0.6, 0.44), WALL)[blk]
    a |= blk
    rgb[top] = _q(np.full((DECAL, DECAL), 0.74), WALL)[top]
    _stones(rgb, a, rng, 4, 0.8, 1.6, cx=16, cy=17, spread=10)
    out.append((rgb, a))
    # 3, 4 dry leaves
    for sd in (4, 5):
        rgb, a = _decal_canvas()
        rng = random.Random(sd)
        for k in range(4 + sd - 4):
            x, y = 16 + rng.uniform(-8, 8), 16 + rng.uniform(-6, 6)
            ang = rng.uniform(0, math.pi)
            u = (xs - x) * math.cos(ang) + (ys - y) * math.sin(ang)
            v = -(xs - x) * math.sin(ang) + (ys - y) * math.cos(ang)
            m = (u / 3.2) ** 2 + (v / 1.6) ** 2 <= 1
            vein = m & (np.abs(v) < 0.5)
            tone = rng.uniform(0.2, 0.5)
            rgb[m] = _q(np.full((DECAL, DECAL), tone), LEAF)[m]
            rgb[vein] = _q(np.full((DECAL, DECAL), tone - 0.25), LEAF)[vein]
            a |= m
        out.append((rgb, a))
    # 5 a puddle
    rgb, a = _decal_canvas()
    m = ((xs - 16) / 9.0) ** 2 + ((ys - 16) / 4.6) ** 2 + (_value_noise(DECAL, DECAL, 4, 6) - 0.5) * 0.5 <= 1
    rgb[m] = (62, 66, 62)
    lit = m & (((xs - 13) / 7) ** 2 + ((ys - 14) / 2.2) ** 2 <= 1)
    rgb[lit] = (92, 100, 96)
    glint = m & (np.abs(ys - 13) < 0.5) & (xs > 9) & (xs < 13)
    rgb[glint] = (120, 130, 124)
    rim = m & ~np.roll(m, 1, 0)
    rgb[rim] = (24, 22, 20)
    a |= m
    out.append((rgb, a))
    # 7, 8 tufts: moss, and grass coming up between the stones
    for sd, pal in ((8, MOSS), (9, GRASS)):
        rgb, a = _decal_canvas()
        rng = random.Random(sd)
        if pal is MOSS:
            m = ((xs - 16) / 7.0) ** 2 + ((ys - 17) / 4.2) ** 2 + (_value_noise(DECAL, DECAL, 2, sd) - 0.5) * 0.9 <= 1
            v = 0.3 + (_value_noise(DECAL, DECAL, 1.5, sd + 1) - 0.5) * 0.6 + np.where(ys < 15, 0.25, 0)
            rgb[m] = _q(v, MOSS)[m]
            a |= m
        else:
            for k in range(9):
                bx = 16 + rng.uniform(-6, 6)
                hgt = rng.randint(4, 9)
                lean = rng.uniform(-0.4, 0.4)
                for t in range(hgt):
                    x, y = int(bx + lean * t), 21 - t
                    rgb[y, x] = pal[min(len(pal) - 1, 1 + t * 4 // hgt)]
                    a[y, x] = True
        out.append((rgb, a))
    # 9 a twig
    rgb, a = _decal_canvas()
    for t in range(14):
        x, y = 9 + t, int(17 - t * 0.3 + math.sin(t * 0.6))
        rgb[y, x] = ROOT[3]
        rgb[y + 1, x] = ROOT[1]
        a[y, x] = a[y + 1, x] = True
    out.append((rgb, a))
    return out


def atlas():
    """ru_halls.png: row 0 the floors (128x128 each, in FLOORS order), row 1 the caps (CAPS order), row 2 the faces
    (masonry a, masonry b, bank a, bank b; 128 wide, FACE_H tall, top-aligned in their 128 cell), and below them a
    row of DECALs (32x32, alpha) the shader scatters over the floors."""
    cols = max(len(FLOORS), len(CAPS), 4)
    img = Image.new("RGBA", (cols * T, 3 * T + DECAL), (0, 0, 0, 255))
    floors = [flagstone(101), flagstone(202, worn=0.8, moss=0.25, holes=0.06), flagstone(303, worn=0.4, moss=0.85),
              rubble_floor(404), grass(505), forest_floor(606), path_dirt(707), hall_slabs(808), sanctum_stone(909)]
    for i, f in enumerate(floors):
        img.paste(f, (i * T, 0))
    for i, c in enumerate([coping(111), deep_earth(222), hilltop(333)]):
        img.paste(c, (i * T, T))
    for i, f in enumerate([masonry_face(41), masonry_face(42), bank_face(43), bank_face(44)]):
        img.paste(f, (i * T, 2 * T))
    for i, (rgb, a) in enumerate(decals()):
        img.paste(Image.fromarray(np.dstack([rgb, np.where(a, 255, 0).astype(np.uint8)]), "RGBA"), (i * DECAL, 3 * T))
    return img


# ================================================================ the pieces
def _canvas(w, h):
    return np.zeros((h, w, 3), dtype=np.uint8), np.zeros((h, w), dtype=bool)


def _put(rgb, a, m, col):
    rgb[m] = col if isinstance(col, (tuple, list)) else col[m]
    a |= m


def _rect(w, h, x0, y0, x1, y1):
    ys, xs = np.mgrid[0:h, 0:w]
    return (xs >= x0) & (xs < x1) & (ys >= y0) & (ys < y1)


def _cyl_shade(w, h, x0, x1, base=0.5, amp=0.4, seed=0, grain=0.08):
    """A vertical cylinder lit from the upper left: a value field across [x0, x1)."""
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    t = np.clip((xs + 0.5 - x0) / max(1, (x1 - x0)), 0, 1)
    v = base + amp * (0.55 - abs(t - 0.32) * 1.5)
    v += (_value_noise(w, h, 2.0, seed) - 0.5) * grain * 2
    return v


def _moss_on(rgb, a, seed, amount=0.5, top_bias=True):
    h, w = a.shape
    ys = np.mgrid[0:h, 0:w][0]
    n = _value_noise(w, h, 3.0, seed)
    k = n + (1 - ys / max(1, h)) * 0.25 * top_bias - (1 - amount) * 0.9
    m = a & (k > 0.62)
    rgb[m] = _q(0.3 + (_value_noise(w, h, 1.5, seed + 1) - 0.5) * 0.6, MOSS)[m]


def _shadow_ellipse(img_rgba, cx, cy, rx, ry, alpha=90):
    """A soft contact shadow under a sprite (RGBA pixels, behind what's there)."""
    h, w = img_rgba.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    d = ((xs + 0.5 - cx) / rx) ** 2 + ((ys + 0.5 - cy) / ry) ** 2
    m = (d < 1.0) & (img_rgba[..., 3] == 0)
    img_rgba[m] = (14, 16, 18, alpha)


def _rgba(rgb, a, outline=True, shadow=None):
    if outline:
        rgb, a = _outline(rgb, a)
    out = np.zeros(a.shape + (4,), dtype=np.uint8)
    out[..., :3] = rgb
    out[..., 3] = np.where(a, 255, 0)
    if shadow:
        _shadow_ellipse(out, *shadow)
    return Image.fromarray(out, "RGBA")


def pillar(seed, w=26, h=82, broken=False):
    """A column of the old halls: a square plinth, a fluted round shaft, a capital (or a snapped top), moss at its foot.
    Feet 4 px above the bottom (the art entity's foot: 4)."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    foot = h - 4
    cx = w / 2
    # plinth
    pl = _rect(w, h, 2, foot - 8, w - 2, foot + 1)
    v = np.full((h, w), 0.5)
    v = np.where(_rect(w, h, 2, foot - 8, w - 2, foot - 6), 0.72, v)
    v = np.where(_rect(w, h, w - 5, foot - 6, w - 2, foot + 1), 0.32, v)
    _put(rgb, a, pl, _q(v + (_value_noise(w, h, 2, seed) - 0.5) * 0.16, WALL))
    top = 10 if not broken else int(h * 0.48)
    sx0, sx1 = 5, w - 5
    shaft = _rect(w, h, sx0, top, sx1, foot - 8)
    if broken:
        ys, xs = np.mgrid[0:h, 0:w]
        jag = top + (np.abs(np.sin(xs * 1.7 + seed)) * 6).astype(int)
        shaft &= ys >= jag
    sv = _cyl_shade(w, h, sx0, sx1, 0.48, 0.42, seed)
    ys, xs = np.mgrid[0:h, 0:w]
    flutes = ((xs - sx0) % 4 == 3) & (xs > sx0) & (xs < sx1 - 1)
    sv = np.where(flutes, sv - 0.14, sv)
    _put(rgb, a, shaft, _q(sv, WALL))
    if broken:
        # the snapped face, lit from above
        ys2 = np.mgrid[0:h, 0:w][0]
        rim = shaft & ~np.roll(shaft, 1, axis=0)
        rgb[rim] = _q(np.full((h, w), 0.86), WALL)[rim]
    else:
        cap = _rect(w, h, 1, 2, w - 1, 10)
        cv = np.where(_rect(w, h, 1, 2, w - 1, 4), 0.8, 0.56)
        cv = np.where(_rect(w, h, 3, 8, w - 3, 10), 0.36, cv)
        cv = np.where(_rect(w, h, w - 4, 4, w - 1, 8), 0.4, cv)
        _put(rgb, a, cap, _q(cv + (_value_noise(w, h, 2, seed + 3) - 0.5) * 0.12, WALL))
    # cracks
    for _ in range(3):
        x = rng.randint(sx0 + 1, sx1 - 2)
        y = rng.randint(top + 4, foot - 14)
        for k in range(rng.randint(3, 8)):
            if a[y, x]:
                rgb[y, x] = WALL[1]
            y += 1
            x += rng.choice((-1, 0, 1))
            x = max(sx0, min(sx1 - 1, x))
    _moss_on(rgb, a, seed + 7, 0.35)
    # moss gathered round the foot
    m = a & (ys > foot - 12) & (_value_noise(w, h, 2, seed + 9) > 0.5)
    rgb[m] = _q(0.4 + (_value_noise(w, h, 1.5, seed + 10) - 0.5) * 0.5, MOSS)[m]
    return _rgba(rgb, a, shadow=(cx + 3, foot + 1, w * 0.5, 3.5))


def _figure(rgb, a, x, y, pal, h=14, facing=1):
    """A small carved person (relief): head, shoulders, a body narrowing to the feet; lit on its left."""
    H_, W_ = a.shape
    ys, xs = np.mgrid[0:H_, 0:W_]
    head = ((xs - x) ** 2 + (ys - (y - h + 2)) ** 2) <= 4
    body = (ys >= y - h + 4) & (ys <= y) & (np.abs(xs - x) <= np.where(ys < y - h + 8, 3, 2))
    m = head | body
    v = np.where(xs < x, 0.78, np.where(xs == x, 0.62, 0.42))
    _put(rgb, a, m, _q(v, pal))


def _critter(rgb, a, x, y, pal, face=1):
    """A small carved companion: a sitting animal, ears up, tail curled."""
    H_, W_ = a.shape
    ys, xs = np.mgrid[0:H_, 0:W_]
    body = ((xs - x) / 3.2) ** 2 + ((ys - (y - 2)) / 2.4) ** 2 <= 1
    head = ((xs - (x + 2 * face)) ** 2 + (ys - (y - 5)) ** 2) <= 3
    ear = (xs == x + 2 * face + face) & (ys == y - 8)
    tail = (xs == x - 4 * face) & (ys >= y - 4) & (ys <= y - 1)
    m = body | head | ear | tail
    v = np.where(xs < x, 0.8, 0.5)
    _put(rgb, a, m, _q(v, pal))


def statue(seed, w=44, h=74):
    """A pair's statue: a cloaked figure on a plinth, a hand on the head of its companion sitting at its side."""
    rgb, a = _canvas(w, h)
    foot = h - 4
    cx = w // 2
    ys, xs = np.mgrid[0:h, 0:w]
    plinth = _rect(w, h, 4, foot - 14, w - 4, foot + 1)
    pv = np.where(_rect(w, h, 4, foot - 14, w - 4, foot - 12), 0.74, 0.5)
    pv = np.where(_rect(w, h, w - 8, foot - 12, w - 4, foot + 1), 0.3, pv)
    pv = np.where(_rect(w, h, 8, foot - 9, w - 12, foot - 4), 0.4, pv)   # an inscription panel
    _put(rgb, a, plinth, _q(pv + (_value_noise(w, h, 2, seed) - 0.5) * 0.14, WALL))
    top = foot - 14
    # the figure: a cloak widening to the plinth, a hooded head
    fx = cx - 5
    cloak = (ys >= top - 40) & (ys < top) & (np.abs(xs - fx) <= 3 + (ys - (top - 40)) * 0.2)
    head = ((xs - fx) ** 2 / 16 + (ys - (top - 44)) ** 2 / 20) <= 1
    arm = (ys >= top - 34) & (ys <= top - 31) & (xs >= fx) & (xs <= fx + 11)
    m = cloak | head | arm
    v = 0.36 + 0.42 * np.clip((fx + 6 - xs) / 12.0, 0, 1) + (_value_noise(w, h, 2, seed + 1) - 0.5) * 0.12
    folds = ((xs - fx) % 3 == 0) & cloak & (ys > top - 30)
    v = np.where(folds, v - 0.12, v)
    _put(rgb, a, m, _q(v, PALE))
    # the companion, sitting, its head under the hand
    kx = fx + 13
    body = ((xs - kx) / 6.0) ** 2 + ((ys - (top - 9)) / 9.0) ** 2 <= 1
    khead = ((xs - (kx + 1)) / 4.5) ** 2 + ((ys - (top - 22)) / 4.0) ** 2 <= 1
    ears = ((xs == kx - 2) | (xs == kx + 3)) & (ys >= top - 29) & (ys <= top - 25)
    tail = (((xs - (kx + 7)) / 3.0) ** 2 + ((ys - (top - 3)) / 2.0) ** 2) <= 1
    km = (body | khead | ears | tail) & ~m
    kv = 0.36 + 0.42 * np.clip((kx + 6 - xs) / 12.0, 0, 1)
    _put(rgb, a, km, _q(kv, PALE))
    _moss_on(rgb, a, seed + 5, 0.4)
    return _rgba(rgb, a, shadow=(cx + 3, foot + 1, w * 0.46, 4))


def urn(seed, w=18, h=24):
    rgb, a = _canvas(w, h)
    foot = h - 4
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    cx = w / 2
    prof = np.where(ys < 4, 3.2, np.where(ys < 7, 2.6, 2.6 + np.sin((ys - 7) / (foot - 7) * math.pi) * 4.6))
    m = (np.abs(xs + 0.5 - cx) <= prof) & (ys >= 1) & (ys <= foot)
    v = 0.3 + 0.5 * np.clip(1 - np.abs(xs + 0.5 - cx + 1.6) / (prof + 0.5), 0, 1)
    v = np.where((ys > 9) & (ys < 11), v - 0.18, v)    # a band
    clay = ramp("2a1a14", "4a2c1e", "6c422a", "8c5a38", "ac7a4e", "c89a6a")
    _put(rgb, a, m, _q(v, clay))
    mouth = (ys >= 1) & (ys <= 2) & (np.abs(xs + 0.5 - cx) <= 2.2)
    rgb[mouth] = (24, 16, 12)
    if seed % 3 == 0:     # a chip out of the lip
        rgb[(ys <= 3) & (xs > cx + 1) & m] = (20, 14, 10)
    return _rgba(rgb, a, shadow=(cx + 1, foot + 1, 7, 2.5))


def rubble(seed, w=40, h=28, n=7, pal=WALL):
    """A heap of fallen ceiling: squared blocks and broken pieces piled on each other."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    foot = h - 4
    blocks = []
    for k in range(n):
        bw = rng.randint(6, 13)
        bh = rng.randint(5, 9)
        lvl = 0 if k < n * 0.55 else (1 if k < n * 0.85 else 2)
        x = rng.uniform(2 + lvl * 4, w - bw - 2 - lvl * 4)
        y = foot - bh - lvl * 5 - rng.randint(0, 2)
        blocks.append((y + bh, x, y, bw, bh))
    blocks.sort(key=lambda b: (-b[2] - b[4] * 0.3))
    for (_, x, y, bw, bh) in sorted(blocks, key=lambda b: b[0]):
        x0, y0 = int(x), int(y)
        top = 2 + rng.randint(0, 2)
        m = _rect(w, h, x0, y0, x0 + bw, y0 + bh)
        # a bevelled block: lit top, lit left, shaded front-right
        v = np.full((h, w), rng.uniform(0.42, 0.56))
        v = np.where(_rect(w, h, x0, y0, x0 + bw, y0 + top), 0.78, v)
        v = np.where(_rect(w, h, x0 + bw - 2, y0 + top, x0 + bw, y0 + bh), 0.3, v)
        v = np.where(_rect(w, h, x0, y0 + bh - 1, x0 + bw, y0 + bh), 0.26, v)
        v += (_value_noise(w, h, 2, seed + x0) - 0.5) * 0.14
        rgb[m] = _q(v, pal)[m]
        a |= m
    _moss_on(rgb, a, seed + 3, 0.3)
    return _rgba(rgb, a, shadow=(w / 2 + 2, foot, w * 0.48, 4))


def rubble_heap(seed, w=132, h=78):
    """A great heap of fallen ceiling (the Rockfall's): a mound of earth and stone with blocks sticking out, a broken
    beam. Its collision is a circle of about 60 under its middle."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    foot = h - 6
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    ang = np.arctan2(ys - foot, xs - w / 2)
    wob = 1.0 + (np.sin(ang * 5 + seed) * 0.08 + np.sin(ang * 11 + seed * 2) * 0.05)
    d = np.sqrt(((xs - w / 2) / (w * 0.47)) ** 2 + ((ys - foot) / (h * 0.62)) ** 2) / wob
    mound = (d <= 1) & (ys <= foot)
    gy, gx = np.gradient(-d)
    lam = np.clip(-(gx * 0.7 + gy * 0.9) * 40 + 0.45, 0, 1)
    v = 0.25 + lam * 0.5 + (_value_noise(w, h, 3, seed) - 0.5) * 0.3
    _put(rgb, a, mound, _q(v, DIRT))
    # blocks bedded in it
    for k in range(26):
        bw, bh = rng.randint(6, 16), rng.randint(5, 10)
        x = rng.uniform(w * 0.1, w * 0.9 - bw)
        y = rng.uniform(foot - h * 0.6, foot - bh)
        x0, y0 = int(x), int(y)
        if not mound[min(h - 1, y0 + bh // 2), min(w - 1, x0 + bw // 2)]:
            continue
        m = _rect(w, h, x0, y0, x0 + bw, y0 + bh)
        vv = np.full((h, w), rng.uniform(0.42, 0.58))
        vv = np.where(_rect(w, h, x0, y0, x0 + bw, y0 + 2), 0.8, vv)
        vv = np.where(_rect(w, h, x0 + bw - 2, y0 + 2, x0 + bw, y0 + bh), 0.28, vv)
        vv = np.where(_rect(w, h, x0, y0 + bh - 1, x0 + bw, y0 + bh), 0.22, vv)
        rgb[m] = _q(vv + (_value_noise(w, h, 2, seed + k) - 0.5) * 0.12, WALL)[m]
        a |= m
    # a broken timber across it
    bx, by = w * 0.2, foot - h * 0.42
    for t in np.linspace(0, 1, 60):
        x, y = int(bx + t * w * 0.5), int(by + t * 10)
        for o in range(3):
            if 0 <= y + o < h and 0 <= x < w:
                rgb[y + o, x] = ramp("2a1e1c", "553e30", "8c6c4e")[0 if o == 2 else (2 if o == 0 else 1)]
                a[y + o, x] = True
    _moss_on(rgb, a, seed + 4, 0.4)
    ferns = a & (_value_noise(w, h, 2, seed + 8) > 0.78) & (ys < foot - 8)
    rgb[ferns] = _q(0.5 + (_value_noise(w, h, 1.2, seed + 9) - 0.5) * 0.6, FERN)[ferns]
    return _rgba(rgb, a, shadow=(w / 2 + 3, foot + 1, w * 0.5, 6))


def toppled_pillar(seed, w=60, h=26):
    """A pillar on its side in the grass: a long fluted drum, its broken end toward you, the stump behind."""
    rgb, a = _canvas(w, h)
    foot = h - 4
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    shaft = (xs >= 8) & (xs < w - 10) & (ys >= foot - 12) & (ys < foot)
    t = (ys - (foot - 12)) / 12.0
    v = 0.4 + 0.42 * (0.5 - np.abs(t - 0.28) * 1.4) + (_value_noise(w, h, 2, seed) - 0.5) * 0.14
    v = np.where((ys - (foot - 12)) % 4 == 3, v - 0.12, v)
    _put(rgb, a, shaft, _q(v, WALL))
    end = ((xs - 8) / 5.0) ** 2 + ((ys - (foot - 6)) / 6.5) ** 2 <= 1
    ev = np.where(((xs - 8) / 3.0) ** 2 + ((ys - (foot - 6)) / 4.0) ** 2 <= 1, 0.56, 0.74)
    _put(rgb, a, end, _q(ev, WALL))
    stump = _rect(w, h, w - 12, foot - 20, w - 2, foot)
    sv = _cyl_shade(w, h, w - 12, w - 2, 0.46, 0.4, seed + 2)
    _put(rgb, a, stump & ~shaft, _q(sv, WALL))
    _moss_on(rgb, a, seed + 4, 0.55)
    return _rgba(rgb, a, shadow=(w / 2 + 2, foot, w * 0.5, 4))


def basin(seed, w=30, h=26, dry=False):
    """A cracked stone basin on a short pedestal, a little rainwater (or none)."""
    rgb, a = _canvas(w, h)
    foot = h - 4
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    cx = w / 2
    ped = _rect(w, h, int(cx - 4), foot - 10, int(cx + 4), foot + 1)
    _put(rgb, a, ped, _q(_cyl_shade(w, h, cx - 4, cx + 4, 0.44, 0.4, seed), WALL))
    bowl = ((xs + 0.5 - cx) / 13.5) ** 2 + ((ys - (foot - 14)) / 6.0) ** 2 <= 1
    bowl &= ys <= foot - 9
    bv = np.where(ys < foot - 15, 0.74, 0.46) + (_value_noise(w, h, 2, seed + 1) - 0.5) * 0.12
    bv = np.where(xs > cx + 8, bv - 0.14, bv)
    _put(rgb, a, bowl, _q(bv, WALL))
    inner = ((xs + 0.5 - cx) / 10.5) ** 2 + ((ys - (foot - 16)) / 3.2) ** 2 <= 1
    rgb[inner] = _q(np.full((h, w), 0.5), DIRT if dry else WATER)[inner]
    if not dry:
        rgb[inner & (xs < cx - 3) & (ys < foot - 16)] = WATER[4]
    rgb[(xs == int(cx + 5)) & (ys >= foot - 15) & (ys <= foot - 10)] = WALL[1]
    _moss_on(rgb, a, seed + 3, 0.3)
    return _rgba(rgb, a, shadow=(cx + 2, foot + 1, 11, 3))


def beam(seed, w=58, h=20):
    """A fallen roof beam, squared timber furred with moss."""
    rgb, a = _canvas(w, h)
    foot = h - 4
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    body = (ys >= foot - 10 + (xs > w * 0.6) * 1) & (ys < foot) & (xs >= 2) & (xs < w - 2)
    woodp = ramp("2a1e1c", "3d2c26", "553e30", "6e523c", "8c6c4e", "ac8c68")
    v = np.where(ys < foot - 6, 0.72, 0.42) + (_value_noise(w, h, 2, seed) - 0.5) * 0.12
    v = np.where((xs.astype(int) % 9 == 0), v - 0.12, v)
    _put(rgb, a, body, _q(v, woodp))
    end = _rect(w, h, 2, foot - 10, 5, foot)
    rgb[end] = woodp[4]
    _moss_on(rgb, a, seed + 2, 0.75)
    return _rgba(rgb, a, shadow=(w / 2 + 2, foot, w * 0.5, 3))


def lintel(seed, w=50, h=20):
    """The approach's fallen lintel: a long dressed stone face up in the grass, a relief almost worn away."""
    rgb, a = _canvas(w, h)
    foot = h - 4
    ys, xs = np.mgrid[0:h, 0:w]
    body = _rect(w, h, 2, foot - 9, w - 2, foot)
    v = np.where(ys < foot - 6, 0.76, 0.46) + (_value_noise(w, h, 2, seed) - 0.5) * 0.14
    v = np.where(xs > w - 6, v - 0.12, v)
    _put(rgb, a, body, _q(v, WALL))
    for fx in (18, 30):
        rgb[(np.abs(xs - fx) <= 1) & (ys >= foot - 8) & (ys <= foot - 7)] = WALL[2]
    rgb[(np.abs(xs - 24) <= 1) & (ys == foot - 7)] = WALL[2]
    _moss_on(rgb, a, seed + 4, 0.6)
    return _rgba(rgb, a, shadow=(w / 2 + 2, foot, w * 0.5, 3))


def crystal(seed, w=18, h=22):
    rgb, a = _canvas(w, h)
    foot = h - 4
    for (x, top, hw) in [(9, 2, 3), (5, 9, 2), (13, 8, 2)]:
        pts = [(x - hw, foot), (x - hw, top + hw), (x, top), (x + hw, top + hw), (x + hw, foot)]
        m = _poly_mask(w, h, pts)
        ys, xs = np.mgrid[0:h, 0:w]
        v = np.where(xs < x, 0.85, 0.5)
        _put(rgb, a, m, _q(v, GLOW))
    return _rgba(rgb, a, shadow=(w / 2, foot, 7, 2))


def facade(seed, w=260, h=180):
    """The way in: a broken arch in the hill's face. Two massive jambs, an arch of voussoirs with its right side fallen,
    the hill's turf and roots spilling over the top, the dark of the way down between. Its foot is the face's foot."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    foot = h - 4
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    cx = w / 2
    open_hw = 64                 # the opening's half-width (the passage under it is 192 wide)
    jamb_w = 34
    spring = foot - 96           # where the arch springs from the jambs
    # the jambs: coursed blocks
    for side in (-1, 1):
        x0 = cx - open_hw - jamb_w if side < 0 else cx + open_hw
        x1 = x0 + jamb_w
        jm = (xs >= x0) & (xs < x1) & (ys >= spring - 6) & (ys <= foot)
        course = ((ys - spring) // 13).astype(int)
        joint = ((ys - spring) % 13 == 0) | (((xs - x0 + course * 9) % 22) == 0)
        v = 0.5 + (_value_noise(w, h, 2.5, seed + side) - 0.5) * 0.2
        v = np.where(joint, 0.14, v)
        v = np.where(((ys - spring) % 13 == 1) & ~joint, v + 0.16, v)
        v = np.where(xs >= x1 - 4, v - 0.16, v)
        v = np.where(xs < x0 + 3, v + 0.1, v)
        _put(rgb, a, jm, _q(v, WALL))
    # the arch
    r_in, r_out = open_hw, open_hw + 26
    dx, dy = xs + 0.5 - cx, ys + 0.5 - spring
    rr = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(-dy, dx)                        # 0 east .. pi west, measured upward
    arch = (rr >= r_in) & (rr <= r_out) & (dy <= 0)
    fallen = arch & (ang < 0.95) & (ang > -0.1)      # the right shoulder has come down
    arch &= ~fallen
    vous = (np.floor(ang / (math.pi / 11)) % 2 == 0)
    joint = np.abs(((ang / (math.pi / 11)) % 1) - 0.0) < 0.08
    v = np.where(vous, 0.52, 0.46) + (_value_noise(w, h, 2.5, seed + 3) - 0.5) * 0.16
    v = np.where(rr > r_out - 3, v + 0.14, v)
    v = np.where(rr < r_in + 3, v - 0.16, v)
    v = np.where(joint, 0.14, v)
    _put(rgb, a, arch, _q(v, WALL))
    # keystone
    ks = (np.abs(dx) < 7) & (rr >= r_in - 2) & (rr <= r_out + 4) & (dy <= 0)
    _put(rgb, a, ks, _q(np.where(dx < 0, 0.7, 0.44), WALL))
    # turf and ivy along the top of the arch
    top = arch & (rr > r_out - 3) & (_value_noise(w, h, 2.5, seed + 7) > 0.42)
    rgb[top] = _q(0.5 + (_value_noise(w, h, 1.5, seed + 8) - 0.5) * 0.6, GRASS)[top]
    # rubble of the fallen shoulder at its foot
    for k in range(9):
        bx = cx + open_hw + rng.uniform(-30, 20)
        by = foot - rng.uniform(2, 20)
        bw, bh = rng.randint(7, 14), rng.randint(5, 8)
        m = _rect(w, h, int(bx), int(by), int(bx) + bw, int(by) + bh)
        vv = np.where(_rect(w, h, int(bx), int(by), int(bx) + bw, int(by) + 2), 0.78, 0.46)
        rgb[m] = _q(vv, WALL)[m]
        a |= m
    # roots and ivy hanging down the face of the arch
    for k in range(14):
        x = int(cx + rng.uniform(-open_hw - jamb_w, open_hw + jamb_w))
        y = int(spring - r_out + rng.uniform(0, 30))
        for s in range(rng.randint(10, 46)):
            y += 1
            if rng.random() < 0.3:
                x += rng.choice((-1, 1))
            if y >= foot - 8 or not (0 <= x < w):
                break
            if a[y, x] or (rr[y, x] < r_in and dy[y, x] < 0):
                rgb[y, x] = (MOSS[3] if s % 5 else MOSS[4]) if k % 3 else ROOT[3]
                a[y, x] = True
    _moss_on(rgb, a, seed + 9, 0.35)
    return _rgba(rgb, a)


def steps(seed, w=150, h=60):
    """Worn steps going down into the dark, seen from above: each tread darker than the one before."""
    rgb, a = _canvas(w, h)
    ys, xs = np.mgrid[0:h, 0:w]
    n = 5
    for k in range(n):
        y0 = k * 12
        tread = _rect(w, h, 4, y0, w - 4, y0 + 12)
        base = 0.26 + k * 0.1           # the far (north) treads are deeper down, darker
        v = np.full((h, w), base) + (_value_noise(w, h, 2.5, seed + k) - 0.5) * 0.16
        v = np.where(ys == y0 + 11, base - 0.3, v)             # each riser's shadow
        v = np.where(ys == y0, base + 0.12, v)
        wear = np.abs(xs - w / 2) < 30
        v = np.where(wear & (ys > y0 + 2) & (ys < y0 + 9), v + 0.06, v)
        rgb[tread] = _q(np.clip(v, 0, 1), FLAG)[tread]
        a |= tread
    return Image.fromarray(np.dstack([rgb, np.where(a, 255, 0).astype(np.uint8)]), "RGBA")


def roots_flat(seed, w=40, h=26):
    """Roots lifting the flagstones: thick roots snaking over cracked, tilted slabs (flat on the floor)."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    for (x0, y0, x1, y1) in [(3, 4, 18, 14), (20, 9, 36, 22)]:
        m = _rect(w, h, x0, y0, x1, y1)
        v = np.where(_rect(w, h, x0, y0, x1, y0 + 2), 0.7, 0.48)
        v = np.where(_rect(w, h, x0, y1 - 2, x1, y1), 0.24, v)
        rgb[m] = _q(v, FLAG)[m]
        a |= m
    for k in range(4):
        x, y = rng.uniform(0, 6), rng.uniform(4, h - 4)
        ang = rng.uniform(-0.4, 0.4)
        for s in range(60):
            ang += rng.uniform(-0.25, 0.25)
            x += math.cos(ang) * 0.7
            y += math.sin(ang) * 0.7
            if not (0 <= x < w - 1 and 0 <= y < h - 3):
                break
            th = 2 if s < 30 else 1
            for o in range(th):
                rgb[int(y) + o, int(x)] = ROOT[3 - o]
                a[int(y) + o, int(x)] = True
            rgb[int(y) + th, int(x)] = ROOT[0]
            a[int(y) + th, int(x)] = True
    return Image.fromarray(np.dstack([rgb, np.where(a, 255, 0).astype(np.uint8)]), "RGBA")


# ================================================================ the wards and the story, in stone
def _relief(rgb, m, base_v, pal, raised=True):
    """Shade a glyph mask cut into (or raised from) a stone surface: lit on its upper-left edges, shaded lower-right."""
    h, w = m.shape
    ul = m & ~(np.roll(m, 1, 0) & np.roll(m, 1, 1))
    lr = m & ~(np.roll(m, -1, 0) & np.roll(m, -1, 1))
    v = np.full((h, w), base_v + (0.08 if raised else -0.12))
    v = np.where(ul, base_v + (0.26 if raised else -0.26), v)
    v = np.where(lr, base_v + (-0.2 if raised else 0.12), v)
    rgb[m] = _q(v, pal)[m]


def _panel(w, h, pal=WALL, seed=0, inset=3):
    """A dressed stone panel set into a wall: a lit top-left rim, a shaded inner edge, a worn face."""
    rgb, a = _canvas(w, h)
    ys, xs = np.mgrid[0:h, 0:w]
    a[:] = True
    v = 0.5 + (_value_noise(w, h, 2.5, seed) - 0.5) * 0.18
    v = np.where((ys == 0) | (xs == 0), 0.8, v)
    v = np.where((ys == h - 1) | (xs == w - 1), 0.24, v)
    inner = (xs >= inset) & (xs < w - inset) & (ys >= inset) & (ys < h - inset)
    v = np.where(inner, v - 0.08, v)
    v = np.where(inner & ((ys == inset) | (xs == inset)), 0.26, v)
    v = np.where(inner & ((ys == h - inset - 1) | (xs == w - inset - 1)), 0.64, v)
    rgb[:] = _q(v, pal)
    return rgb, a


def _glyph_person(m, x, y, h=12):
    H_, W_ = m.shape
    ys, xs = np.mgrid[0:H_, 0:W_]
    m |= ((xs - x) ** 2 + (ys - (y - h + 2)) ** 2) <= 3
    m |= (ys >= y - h + 4) & (ys <= y) & (np.abs(xs - x) <= np.where(ys < y - h + 8, 2, 1))
    return m


def _glyph_critter(m, x, y, face=1):
    H_, W_ = m.shape
    ys, xs = np.mgrid[0:H_, 0:W_]
    m |= (((xs - x) / 2.6) ** 2 + ((ys - (y - 1)) / 1.8) ** 2) <= 1
    m |= ((xs - (x + 2 * face)) ** 2 + (ys - (y - 4)) ** 2) <= 2
    m |= (xs == x + 3 * face) & (ys == y - 6)
    m |= (xs == x - 3 * face) & (ys >= y - 4) & (ys <= y - 2)
    return m


def _glyph_door(m, x, y, hw=6, hh=14):
    H_, W_ = m.shape
    ys, xs = np.mgrid[0:H_, 0:W_]
    outer = (np.abs(xs - x) <= hw) & (ys <= y) & (ys >= y - hh) | (((xs - x) ** 2 + (ys - (y - hh)) ** 2) <= hw * hw) & (ys < y - hh)
    inner = (np.abs(xs - x) <= hw - 2) & (ys <= y) & (ys >= y - hh + 1) | (((xs - x) ** 2 + (ys - (y - hh)) ** 2) <= (hw - 2) ** 2) & (ys < y - hh + 1)
    m |= outer & ~inner
    return m


def _glyph_lamp(m, x, y):
    H_, W_ = m.shape
    ys, xs = np.mgrid[0:H_, 0:W_]
    m |= (np.abs(xs - x) <= 2) & (ys >= y - 5) & (ys <= y)
    m |= (np.abs(xs - x) <= 1) & (ys == y - 6)
    m |= (xs == x) & (ys >= y - 9) & (ys <= y - 7)
    return m


def door_plug(look, seed, w=64, h=96, open_=False):
    """A ward door seen from above: the carved top of a block filling the passage (closed), or that block sunk flush
    into the passage's floor with the slot round it (open). `look`: threshold / cistern / hall."""
    pal = {"threshold": WALL, "cistern": SLATE, "hall": ramp("221e2a", "302a3a", "40384c", "534a60", "6a6076", "857b8f", "a49aab")}[look]
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    ys, xs = np.mgrid[0:h, 0:w]
    a[:] = True
    if open_:
        # only the slab, sunk flush into the passage's floor, and the dark slot round it (the floor is the ground's)
        sx0, sx1, sy0, sy1 = 12, w - 12, 4, h - 4
        slot = (xs >= sx0 - 2) & (xs < sx1 + 2) & (ys >= sy0 - 2) & (ys < sy1 + 2)
        rgb[:] = DEEP[1]
        a[:] = slot
        slab = (xs >= sx0) & (xs < sx1) & (ys >= sy0) & (ys < sy1)
        v = 0.4 + (_value_noise(w, h, 2.5, seed) - 0.5) * 0.14
        v = np.where(slab & ((ys == sy0) | (xs == sx0)), 0.56, v)
        v = np.where(slab & ((ys == sy1 - 1) | (xs == sx1 - 1)), 0.26, v)
        rgb[slab] = _q(v, pal)[slab]
        m = np.zeros((h, w), dtype=bool)
        _motif(m, look, w // 2, h // 2)
        _relief(rgb, m & slab, 0.34, pal, raised=False)
        return Image.fromarray(np.dstack([rgb, (a * 255).astype(np.uint8)]), "RGBA")
    # closed: a dressed block's top, coursed at its ends where it meets the wall
    v = 0.5 + (_value_noise(w, h, 2.5, seed) - 0.5) * 0.16 + (pnoise(w, h, 16, 16, seed + 1) - 0.5) * 0.1
    v = np.where((ys < 2) | (xs < 2), 0.8, v)
    v = np.where((ys >= h - 2) | (xs >= w - 2), 0.26, v)
    border = (xs < 7) | (xs >= w - 7) | (ys < 7) | (ys >= h - 7)
    v = np.where(border & ~((ys < 2) | (xs < 2) | (ys >= h - 2) | (xs >= w - 2)), v + 0.06, v)
    v = np.where(((xs == 7) | (ys == 7)) & ~border, 0.24, v)
    v = np.where(((xs == w - 8) | (ys == h - 8)) & ~border, 0.66, v)
    rgb[:] = _q(v, pal)
    m = np.zeros((h, w), dtype=bool)
    _motif(m, look, w // 2, h // 2)
    _relief(rgb, m, 0.48, pal, raised=False)
    # iron rings at its ends (the threshold slab), dust in the carved lines
    if look == "threshold":
        for yy in (16, h - 17):
            ring = (np.abs(np.sqrt((xs - w / 2 + 0.5) ** 2 + (ys - yy) ** 2) - 3.5) < 0.9)
            rgb[ring] = IRON[3]
            rgb[ring & (ys > yy)] = IRON[1]
    _moss_on(rgb, a, seed + 4, 0.18)
    return Image.fromarray(np.dstack([rgb, np.full((h, w), 255, np.uint8)]), "RGBA")


def _motif(m, look, cx, cy):
    if look == "threshold":
        h, w = m.shape
        ys, xs = np.mgrid[0:h, 0:w]
        m |= (np.abs(xs - cx) <= 0) & (np.abs(ys - cy) <= 26)      # a groove down its length
        m |= (np.abs(np.sqrt((xs - cx) ** 2 + (ys - cy) ** 2) - 9) < 0.8)
        _glyph_critter(m, cx, cy + 4)
    elif look == "cistern":
        _glyph_lamp(m, cx, cy + 2)
        h, w = m.shape
        ys, xs = np.mgrid[0:h, 0:w]
        m |= (np.abs(np.sqrt((xs - cx) ** 2 + (ys - cy + 3) ** 2) - 13) < 0.8) & (ys < cy + 4)
        m |= (np.abs(xs - (cx - 9)) <= 1) & (ys >= cy + 3) & (ys <= cy + 9)
        m |= (np.abs(xs - (cx + 9)) <= 1) & (ys >= cy + 3) & (ys <= cy + 9)
    else:
        # the great door: two figures and two companions, side by side, under an arch
        _glyph_door(m, cx, cy + 22, hw=24, hh=30)
        for dx in (-10, 10):
            _glyph_person(m, cx + dx, cy + 10, 16)
            _glyph_critter(m, cx + dx + (6 if dx > 0 else -6), cy + 18, 1 if dx < 0 else -1)


def nook_plug(seed, w=64, h=80, open_=False):
    """One of the Warren's gaps, from above: choked with fallen stone to the wall's top (closed), or the stones shoved
    to its sides and a way through (open)."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    ys, xs = np.mgrid[0:h, 0:w]
    if open_:
        zones = [(0, 14), (h - 16, h)]
    else:
        v = 0.3 + (pfbm(w, h, 4, seed) - 0.5) * 0.4
        rgb[:] = _q(v, DIRT)
        a[:] = True
        zones = [(0, h)]
    for (z0, z1) in zones:
        for k in range(40 if not open_ else 9):
            bw, bh = rng.randint(7, 15), rng.randint(6, 11)
            x0 = rng.randint(-3, w - bw + 3)
            y0 = rng.randint(z0, max(z0, z1 - bh))
            m = _rect(w, h, x0, y0, x0 + bw, y0 + bh)
            vv = np.full((h, w), rng.uniform(0.4, 0.58))
            vv = np.where(_rect(w, h, x0, y0, x0 + bw, y0 + 2), 0.78, vv)
            vv = np.where(_rect(w, h, x0 + bw - 2, y0 + 2, x0 + bw, y0 + bh), 0.28, vv)
            vv = np.where(_rect(w, h, x0, y0 + bh - 2, x0 + bw, y0 + bh), 0.22, vv)
            rgb[m] = _q(vv + (_value_noise(w, h, 2, seed + k) - 0.5) * 0.12, WALL)[m]
            a |= m
    if not open_:
        _moss_on(rgb, a, seed + 5, 0.25)
        return Image.fromarray(np.dstack([rgb, np.full((h, w), 255, np.uint8)]), "RGBA")
    return _rgba(rgb, a, outline=False)


def nook_face(seed, w=40, h=44):
    """A gap that only LOOKS like a way: a dark arched opening in a wall's face, packed with rubble behind."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    ys, xs = np.mgrid[0:h, 0:w]
    cx = w / 2
    arch = ((np.abs(xs + 0.5 - cx) <= 15) & (ys >= 14)) | (((xs + 0.5 - cx) ** 2 + (ys - 14) ** 2) <= 225)
    inner = ((np.abs(xs + 0.5 - cx) <= 12) & (ys >= 14)) | (((xs + 0.5 - cx) ** 2 + (ys - 14) ** 2) <= 144)
    ring = arch & ~inner
    rgb[ring] = _q(np.where(xs < cx, 0.66, 0.4), WALL)[ring]
    rgb[inner] = DEEP[0]
    a |= arch
    for k in range(16):
        bw, bh = rng.randint(5, 9), rng.randint(4, 7)
        x0 = rng.randint(int(cx - 12), int(cx + 12 - bw))
        y0 = rng.randint(12, h - bh)
        m = _rect(w, h, x0, y0, x0 + bw, y0 + bh) & inner
        vv = np.where(_rect(w, h, x0, y0, x0 + bw, y0 + 2), 0.6, 0.34)
        rgb[m] = _q(vv, WALL)[m]
    return _rgba(rgb, a, outline=False)


def plate(seed, held=False, w=36, h=24):
    """A companion-plate, flush in the floor: a worn round stone, a paw cut in it; held, its lines glow."""
    rgb, a = _canvas(w, h)
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    cx, cy = w / 2, h / 2
    d = np.sqrt(((xs + 0.5 - cx) / 16.5) ** 2 + ((ys + 0.5 - cy) / 10.5) ** 2)
    rim = (d <= 1) & (d > 0.84)
    face = d <= 0.84
    rgb[rim] = _q(np.where(ys < cy, 0.36, 0.2), WALL)[rim]
    v = 0.54 + (_value_noise(w, h, 2, seed) - 0.5) * 0.14 + np.where(ys < cy - 3, 0.08, 0)
    rgb[face] = _q(v, WALL)[face]
    a |= d <= 1
    m = np.zeros((h, w), dtype=bool)
    m |= (np.abs(np.sqrt(((xs + 0.5 - cx) / 12.5) ** 2 + ((ys + 0.5 - cy) / 7.6) ** 2) - 1) < 0.07)
    pad = (((xs + 0.5 - cx) / 3.6) ** 2 + ((ys + 0.5 - cy - 1.5) / 2.4) ** 2) <= 1
    for (tx, ty) in ((-4, -2.5), (-1.4, -4.2), (1.4, -4.2), (4, -2.5)):
        pad |= ((xs + 0.5 - cx - tx) ** 2 + (ys + 0.5 - cy - ty) ** 2) <= 1.3
    m |= pad
    if held:
        rgb[m] = _q(np.full((h, w), 0.85), FIRE)[m]
    else:
        _relief(rgb, m, 0.5, WALL, raised=False)
    return _rgba(rgb, a, outline=False)


def wedge(seed, w=22, h=18):
    rgb, a = _canvas(w, h)
    foot = h - 4
    pts = [(2, foot), (w - 3, foot), (w - 4, foot - 5), (4, foot - 11)]
    m = _poly_mask(w, h, pts)
    ys, xs = np.mgrid[0:h, 0:w]
    top = _poly_mask(w, h, [(4, foot - 11), (w - 4, foot - 5), (w - 6, foot - 3), (3, foot - 8)])
    v = np.where(top, 0.76, 0.42) + (_value_noise(w, h, 2, seed) - 0.5) * 0.12
    _put(rgb, a, m | top, _q(v, WALL))
    return _rgba(rgb, a, shadow=(w / 2 + 1, foot, 9, 2.5))


MURALS = {
    # what each relief shows (the spec's labels say it in words)
    "mural_l": "pair_door", "mural_r": "door_open", "mural_gate": "lamp_hands", "sp_cis_mural": "sealed",
    "carving_1": "pair_walk", "gal_carving_rite": "procession", "gal_carving_hands": "companions",
    "rf_carving": "lamps_out", "grv_carving": "lone", "sp_thr_carving": "tally", "sp_gal_carving": "shrine",
    "sp_grv_carving": "drowned",
}


def relief(kind, seed):
    """A relief panel set into a wall's face (feet at its bottom edge)."""
    w, h = (76, 30) if kind == "procession" else ((56, 30) if kind in ("companions", "tally", "drowned", "lamps_out") else (40, 34))
    rgb, a = _panel(w, h, WALL, seed)
    m = np.zeros((h, w), dtype=bool)
    ys, xs = np.mgrid[0:h, 0:w]
    base = h - 6
    cx = w // 2
    if kind == "pair_door":
        _glyph_door(m, cx, base, hw=10, hh=14)
        for dx in (-9, 9):
            _glyph_person(m, cx + dx, base, 13)
            _glyph_critter(m, cx + dx + (4 if dx > 0 else -4), base, 1)
    elif kind == "door_open":
        _glyph_door(m, cx, base, hw=10, hh=14)
        light = (np.abs(xs - cx) <= 7) & (ys > base - 16) & (ys <= base)
        m |= light & ((xs + ys) % 3 == 0)
        _glyph_person(m, cx - 3, base, 10)
        _glyph_person(m, cx + 4, base, 10)
    elif kind == "lamp_hands":
        _glyph_lamp(m, cx, base - 10)
        m |= (np.abs(xs - (cx - 4)) <= 1) & (ys >= base - 8) & (ys <= base)
        m |= (np.abs(xs - (cx + 4)) <= 1) & (ys >= base - 8) & (ys <= base)
        m |= ((xs - (cx + 4)) ** 2 + (ys - (base - 8)) ** 2 <= 3)      # the paw
    elif kind == "sealed":
        _glyph_door(m, cx, base, hw=11, hh=12)
        m |= (np.abs(xs - cx) <= 7) & (ys >= base - 12) & (ys <= base) & ((ys - base) % 4 == 0)
        m |= (np.abs(xs - cx) <= 8) & (ys == 5)
    elif kind == "pair_walk":
        for k, dx in enumerate((-10, 2)):
            _glyph_person(m, cx + dx, base, 13)
        _glyph_critter(m, cx + 12, base, 1)
        m |= (ys == 6) & (xs > 6) & (xs < w - 6) & (xs % 3 != 0)     # the words, worn
    elif kind == "procession":
        for k in range(5):
            x = 9 + k * 14
            _glyph_person(m, x, base, 12)
            _glyph_person(m, x + 5, base, 12)
            _glyph_critter(m, x + 3, base + 1 if base + 1 < h - 4 else base, 1)
    elif kind == "companions":
        for row in (0, 1):
            for k in range(6):
                _glyph_critter(m, 7 + k * 8 + row * 4, 12 + row * 10, 1)
    elif kind == "lamps_out":
        for k, lit in enumerate((1, 1, 0, 0, 0)):
            x = 8 + k * 10
            _glyph_person(m, x, base, 11)
            if lit:
                _glyph_lamp(m, x + 5, base - 7)
            else:
                m |= (xs == x + 5) & (ys == base - 10)
    elif kind == "lone":
        _glyph_door(m, cx + 6, base, hw=11, hh=16)
        _glyph_person(m, cx - 8, base, 11)
        _glyph_critter(m, cx - 3, base, 1)
    elif kind == "tally":
        for k in range(22):
            x = 5 + k * 2 + (k // 5) * 2
            if x < w - 5:
                m |= (xs == x) & (ys >= 8) & (ys <= 20)
    elif kind == "shrine":
        _glyph_door(m, cx, base, hw=12, hh=12)
        for dx in (-5, 5):
            _glyph_person(m, cx + dx, base, 11)
            m |= (xs == cx + dx + (2 if dx > 0 else -2)) & (ys >= base - 14) & (ys <= base - 10)
        m |= (np.abs(xs - cx) <= 3) & (ys == base)
    elif kind == "drowned":
        for k in range(4):
            _glyph_person(m, 8 + k * 12, base + 2, 13)
            _glyph_lamp(m, 12 + k * 12, base - 6)
    _relief(rgb, m, 0.46, WALL, raised=True)
    if kind == "drowned":
        wet = ys > h * 0.55
        rgb[wet] = (rgb[wet] * np.array([0.82, 0.9, 0.95])).astype(np.uint8)
    _moss_on(rgb, a, seed + 3, 0.2)
    return _rgba(rgb, a, outline=False)


def torch(seed, w=14, h=28):
    """A wall torch: an iron bracket and a pitch-wrapped head (its flame is drawn live)."""
    rgb, a = _canvas(w, h)
    ys, xs = np.mgrid[0:h, 0:w]
    plate_ = _rect(w, h, 4, h - 12, 10, h - 2)
    _put(rgb, a, plate_, _q(np.where(xs < 6, 0.7, 0.4), IRON))
    arm = _rect(w, h, 6, 12, 8, h - 8)
    _put(rgb, a, arm, _q(np.where(xs < 7, 0.6, 0.3), IRON))
    cup = _rect(w, h, 3, 9, 11, 13)
    _put(rgb, a, cup, _q(np.where(ys < 10, 0.7, 0.36), IRON))
    head = _rect(w, h, 4, 3, 10, 10)
    _put(rgb, a, head, _q(np.where((ys % 2 == 0), 0.36, 0.52) + np.where(xs < 6, 0.1, 0), ramp("1e1410", "3a2618", "5a3c22", "7a5432")))
    return _rgba(rgb, a)


def ember_bowl(seed, kindled=False, w=26, h=16):
    rgb, a = _canvas(w, h)
    foot = h - 3
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    cx = w / 2
    bowl = (((xs + 0.5 - cx) / 11.5) ** 2 + ((ys - (foot - 5)) / 5.5) ** 2 <= 1) & (ys >= foot - 7)
    v = np.where(ys < foot - 5, 0.72, 0.4) + (_value_noise(w, h, 2, seed) - 0.5) * 0.12
    _put(rgb, a, bowl, _q(v, WALL))
    inner = ((xs + 0.5 - cx) / 9.0) ** 2 + ((ys - (foot - 7)) / 2.6) ** 2 <= 1
    coals = inner & (_value_noise(w, h, 1.3, seed + 1) > 0.35)
    rgb[inner] = DEEP[1]
    rgb[coals] = _q(_value_noise(w, h, 1.2, seed + 2) * 0.8 + (0.2 if kindled else 0), FIRE if kindled else DEEP)[coals]
    a |= inner
    crack = (xs == int(cx + 4)) & (ys >= foot - 6) & (ys <= foot - 2)
    rgb[crack] = WALL[0]
    return _rgba(rgb, a, shadow=(cx + 1, foot + 1, 11, 2.2))


def brazier(seed, lit=False, w=34, h=38):
    """The Cistern's brazier: a wide bronze bowl on three legs."""
    rgb, a = _canvas(w, h)
    foot = h - 4
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    cx = w / 2
    for lx, lean in ((cx - 9, -1), (cx, 0), (cx + 9, 1)):
        for y in range(int(foot - 18), int(foot + 1)):
            x = int(lx + lean * (y - (foot - 18)) * 0.25)
            rgb[y, x] = BRONZE[2 if lean <= 0 else 1]
            rgb[y, x + 1] = BRONZE[1]
            a[y, x] = a[y, x + 1] = True
    ring = (np.abs(ys - (foot - 10)) <= 0) & (np.abs(xs + 0.5 - cx) <= 9)
    _put(rgb, a, ring, BRONZE[3])
    bowl = (((xs + 0.5 - cx) / 15.5) ** 2 + ((ys - (foot - 22)) / 8.0) ** 2 <= 1) & (ys >= foot - 23)
    v = 0.3 + 0.5 * np.clip(1 - np.abs(xs + 0.5 - cx + 5) / 16, 0, 1)
    _put(rgb, a, bowl, _q(v, BRONZE))
    lip = ((xs + 0.5 - cx) / 15.5) ** 2 + ((ys - (foot - 23)) / 4.0) ** 2 <= 1
    inner = ((xs + 0.5 - cx) / 13.0) ** 2 + ((ys - (foot - 23)) / 2.8) ** 2 <= 1
    _put(rgb, a, lip & ~inner, _q(np.where(xs < cx, 0.86, 0.6), BRONZE))
    coals = inner & (_value_noise(w, h, 1.3, seed + 1) > 0.3)
    rgb[inner] = DEEP[0]
    rgb[coals] = _q(_value_noise(w, h, 1.2, seed + 2) * 0.7 + (0.3 if lit else 0), FIRE if lit else DEEP)[coals]
    a |= inner
    # verdigris
    vg = a & (_value_noise(w, h, 2, seed + 4) > 0.72) & ~inner
    rgb[vg] = ramp("2a4a44", "3e6a5e", "5a8c7a")[1]
    return _rgba(rgb, a, shadow=(cx + 2, foot + 1, 14, 3))


def warden_lantern(seed, lit=False, w=22, h=46):
    """The last Warden's lantern: an old iron lantern hung from a crook on a squared stone post."""
    rgb, a = _canvas(w, h)
    foot = h - 4
    ys, xs = np.mgrid[0:h, 0:w]
    post = _rect(w, h, 7, 14, 15, foot + 1)
    pv = np.where(xs < 9, 0.72, np.where(xs > 12, 0.32, 0.5)) + (_value_noise(w, h, 2, seed) - 0.5) * 0.12
    _put(rgb, a, post, _q(pv, WALL))
    cap = _rect(w, h, 5, 12, 17, 15)
    _put(rgb, a, cap, _q(np.where(ys < 13, 0.8, 0.44), WALL))
    crook = (_rect(w, h, 10, 2, 12, 12)) | _rect(w, h, 3, 2, 12, 4)
    _put(rgb, a, crook, IRON[3])
    cage = _rect(w, h, 1, 4, 8, 13)
    glass = _rect(w, h, 2, 6, 7, 12)
    _put(rgb, a, cage, IRON[2])
    rgb[glass] = _q(np.where(xs < 4, 0.95, 0.75) if lit else np.where(xs < 4, 0.5, 0.3), FIRE if lit else ramp("1a1a18", "2a2a26", "3c3a34", "4e4a40"))[glass]
    rgb[_rect(w, h, 1, 4, 8, 5)] = IRON[3]
    _moss_on(rgb, a, seed + 5, 0.2)
    return _rgba(rgb, a, shadow=(12, foot + 1, 8, 2.2))


def pieces_atlas():
    """ru_pieces.png and its index: every frame RuinArt draws, by name -> [x, y, w, h]."""
    frames = {}
    for look, sd in (("threshold", 1), ("cistern", 2), ("hall", 3)):
        frames["door_%s" % look] = door_plug(look, sd)
        frames["door_%s_open" % look] = door_plug(look, sd, open_=True)
    frames["nook"] = nook_plug(5)
    frames["nook_open"] = nook_plug(5, open_=True)
    frames["nook_face"] = nook_face(6)
    frames["plate"] = plate(7)
    frames["plate_held"] = plate(7, held=True)
    frames["wedge"] = wedge(8)
    for pid, kind in MURALS.items():
        frames["relief_" + kind] = relief(kind, 20 + len(kind))
    frames["torch"] = torch(9)
    frames["ember"] = ember_bowl(10)
    frames["ember_lit"] = ember_bowl(10, kindled=True)
    frames["brazier"] = brazier(11)
    frames["brazier_lit"] = brazier(11, lit=True)
    frames["pool"] = pool(13)
    frames["lantern"] = warden_lantern(12)
    frames["lantern_lit"] = warden_lantern(12, lit=True)
    # shelf-pack into rows 256 wide
    W = 256
    x = y = row_h = 0
    index = {}
    for name, img in frames.items():
        w, h = img.size
        if x + w > W:
            x, y, row_h = 0, y + row_h + 1, 0
        index[name] = [x, y, w, h]
        x += w + 1
        row_h = max(row_h, h)
    sheet = Image.new("RGBA", (W, y + row_h), (0, 0, 0, 0))
    for name, img in frames.items():
        sheet.paste(img, tuple(index[name][:2]))
    return sheet, index


def proc_stone(seed=30, w=30, h=22):
    """One of the Procession's paired stones: a pale slab set into the colonnade's floor, two pairs of feet worn into
    it side by side, a groove round its edge. The director lays two lanes of them and lights the ones a pair walks."""
    rgb, a = _canvas(w, h)
    ys, xs = np.mgrid[0:h, 0:w]
    a[:] = True
    v = 0.66 + (_value_noise(w, h, 2.5, seed) - 0.5) * 0.14
    v = np.where((ys == 0) | (xs == 0), 0.14, v)
    v = np.where((ys == 1) | (xs == 1), 0.8, v)
    v = np.where((ys == h - 1) | (xs == w - 1), 0.3, v)
    groove = ((xs == 4) | (xs == w - 5)) & (ys >= 4) & (ys <= h - 5) | ((ys == 4) | (ys == h - 5)) & (xs >= 4) & (xs <= w - 5)
    v = np.where(groove, 0.42, v)
    rgb[:] = _q(v, FLAG)
    m = np.zeros((h, w), dtype=bool)
    for fx in (9, 20):
        for dx, dy in ((-2, 0), (2, -2)):
            m |= ((xs - (fx + dx)) / 1.3) ** 2 + ((ys - (h // 2 + dy)) / 2.6) ** 2 <= 1
    _relief(rgb, m, 0.62, FLAG, raised=False)
    return _rgba(rgb, a, outline=False)


POOL_R = 84


def pool(seed, r=POOL_R):
    """A sunken pool, from above: still dark water inside a kerb of dressed blocks, a few of them tumbled in, moss
    on the kerb, lily pads. Its middle is the prop's point (RuinArt draws the ripples and the light on it)."""
    rng = random.Random(seed)
    n = 2 * (r + 14)
    rgb, a = _canvas(n, n)
    ys, xs = np.mgrid[0:n, 0:n].astype(float)
    cx = cy = n / 2
    ang = np.arctan2(ys - cy, xs - cx)
    d = np.hypot(xs - cx, ys - cy)
    wob = 1 + 0.05 * np.sin(ang * 3 + seed) + 0.03 * np.sin(ang * 7 + seed * 2)
    rn = d / (r * wob)
    water = rn <= 1.0
    depth = np.clip(1 - rn, 0, 1)
    v = 0.5 - depth * 0.38 + (_value_noise(n, n, 6, seed) - 0.5) * 0.08
    v = np.where(((ys - cy) < -r * 0.3) & (rn > 0.7), v + 0.08, v)    # the far bank's reflection
    deepw = ramp("0c1416", "142024", "1c2e30", "26403e", "34544e", "4c6e62")
    rgb[water] = _q(v, deepw)[water]
    a |= water
    # the kerb: a ring of blocks, each its own stone
    kerb = (rn > 1.0) & (rn <= 1.0 + 11.0 / r)
    seg = ((ang + math.pi) / math.tau * 34).astype(int) % 34
    missing = {rng.randrange(34) for _ in range(3)}
    tone = np.array([rng.uniform(-0.08, 0.08) for _ in range(34)])
    edge = (np.abs(((ang + math.pi) / math.tau * 34) - seg - 0.5) > 0.44)
    for k in missing:
        kerb &= seg != k
    kv = 0.52 + tone[seg] + np.where(ys < cy, 0.1, -0.06) + (_value_noise(n, n, 2, seed + 1) - 0.5) * 0.12
    kv = np.where(edge, 0.24, kv)
    kv = np.where(np.abs(rn - 1.0 - 11.0 / r) < 1.2 / r, kv - 0.14, kv)
    rgb[kerb] = _q(kv, WALL)[kerb]
    a |= kerb
    inner_shadow = water & (rn > 1.0 - 3.0 / r) & (ys < cy - r * 0.4)
    rgb[inner_shadow] = deepw[1]
    # moss on the kerb where it's damp
    moss = kerb & (_value_noise(n, n, 3, seed + 2) > 0.6)
    rgb[moss] = _q(0.45 + (_value_noise(n, n, 1.5, seed + 3) - 0.5) * 0.5, MOSS)[moss]
    # a tumbled block or two, lying in the shallows
    for k in list(missing)[:2]:
        t = (k + 0.5) / 34 * math.tau - math.pi
        bx, by = cx + math.cos(t) * r * 0.86, cy + math.sin(t) * r * 0.86
        blk = (np.abs(xs - bx) < 6) & (np.abs(ys - by) < 4)
        rgb[blk] = _q(np.where(ys < by - 2, 0.62, 0.4), WALL)[blk]
    # lily pads
    for _ in range(6):
        t = rng.uniform(0, math.tau)
        rr = rng.uniform(0.45, 0.85) * r
        px, py = cx + math.cos(t) * rr, cy + math.sin(t) * rr
        pr = rng.uniform(3.5, 6.0)
        pad = (((xs - px) / pr) ** 2 + ((ys - py) / (pr * 0.7)) ** 2 <= 1) & water
        notch = (np.abs(np.arctan2(ys - py, xs - px) - rng.uniform(-3, 3)) < 0.35)
        pad &= ~notch
        rgb[pad] = _q(np.where(ys < py, 0.7, 0.45), GRASS)[pad]
    return _rgba(rgb, a, outline=False)


# ================================================================ large rubble (the ruin has been falling a long time)
def _polym(w, h, pts):
    from PIL import ImageDraw
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon([(float(x), float(y)) for (x, y) in pts], fill=1)
    return np.array(im) > 0


def _box_masks(w, h, x, y, bw, bd, bh, skew=0):
    """An oblique block: its top face (bw wide, bd deep, sheared by skew as it comes toward you), its front face
    (bh high) and the end face the shear shows. (x, y) is the top face's back-left corner."""
    top = _polym(w, h, [(x, y), (x + bw, y), (x + bw + skew, y + bd), (x + skew, y + bd)])
    front = _polym(w, h, [(x + skew, y + bd), (x + bw + skew, y + bd), (x + bw + skew, y + bd + bh),
                          (x + skew, y + bd + bh)])
    if skew > 0:
        side = _polym(w, h, [(x, y), (x + skew, y + bd), (x + skew, y + bd + bh), (x, y + bh)])
        side_v = 0.6       # the left end, toward the light
    else:
        side = _polym(w, h, [(x + bw, y), (x + bw + skew, y + bd), (x + bw + skew, y + bd + bh), (x + bw, y + bh)])
        side_v = 0.3
    side &= ~top & ~front
    front &= ~top
    return top, front, side, side_v


def _block(rgb, a, rng, seed, x, y, bw, bd, bh, skew=0, pal=WALL, tone=0.0, cracks=1, chip=True, courses=0):
    """Paint one fallen block of dressed stone, lit from the upper left: a lit top with a bright front arris, a
    mid front, a lit or shaded end; a chipped corner, a crack or two. `courses` scores the top face with that many
    mortar lines (a piece of wall come down whole, lying on its back)."""
    h, w = a.shape
    top, front, side, side_v = _box_masks(w, h, x, y, bw, bd, bh, skew)
    if chip:
        cx = x + bw + skew if rng.random() < 0.5 else x + skew
        cs = rng.randint(3, max(4, min(bw, bh) // 2))
        cut = _polym(w, h, [(cx - cs, y + bd + bh + 1), (cx + cs, y + bd + bh + 1), (cx + cs, y + bd + bh - cs),
                            (cx - cs, y + bd + bh - cs)]) & _polym(w, h, [(cx, y + bd + bh - cs - 2),
                            (cx + (cs + 2) * (1 if cx > x + bw / 2 else -1), y + bd + bh + 1), (cx, y + bd + bh + 1)])
        front &= ~cut
        side &= ~cut
    grain = (_value_noise(w, h, 2.2, seed) - 0.5) * 0.16 + (_value_noise(w, h, 6.0, seed + 1) - 0.5) * 0.08
    ys, xs = np.mgrid[0:h, 0:w]
    vt = np.full((h, w), 0.76 + tone) + grain
    # the front arris catches the light; the back edge is a touch darker
    edge = top & ~np.roll(top, -1, axis=0)
    vt = np.where(edge, 0.92 + tone, vt)
    if courses:
        for k in range(1, courses + 1):
            yy = y + bd * k / (courses + 1)
            line = top & (np.abs(ys + 0.5 - yy) < 0.6)
            vt = np.where(line, 0.36 + tone, vt)
            # the joints between blocks in each course, staggered
            step = rng.randint(10, 16)
            off = rng.randint(0, step)
            for jx in range(int(x) + off, int(x + bw + abs(skew)), step):
                j = top & (np.abs(xs + 0.5 - (jx + (ys - y) * skew / max(1, bd))) < 0.6) & \
                    (ys >= yy - bd / (courses + 1)) & (ys < yy)
                vt = np.where(j, 0.38 + tone, vt)
    vf = np.full((h, w), 0.42 + tone) + grain
    vf = np.where(front & (ys >= y + bd + bh - 2), 0.3 + tone, vf)    # its foot in its own shadow
    vs = np.full((h, w), side_v + tone) + grain
    _put(rgb, a, side, _q(vs, pal))
    _put(rgb, a, front, _q(vf, pal))
    _put(rgb, a, top, _q(vt, pal))
    # cracks across the top and down the front
    for _ in range(cracks):
        px, py = rng.uniform(x + 3, x + bw - 3), y + 1
        for k in range(int(bd + bh)):
            ix, iy = int(px + (py - y) * skew / max(1, bd)), int(py)
            if 0 <= ix < w and 0 <= iy < h and (top[iy, ix] or front[iy, ix]):
                rgb[iy, ix] = pal[1]
            py += 1
            px += rng.choice((-1, 0, 0, 1))
    return top | front | side


def _chips(rgb, a, rng, seed, cx, cy, rx, ry, n, pal=WALL):
    """Small broken stone round the foot of something that fell: lit tops, dark undersides."""
    h, w = a.shape
    for _ in range(n):
        ang = rng.uniform(0, math.tau)
        d = math.sqrt(rng.random())
        x = cx + math.cos(ang) * rx * d
        y = cy + math.sin(ang) * ry * d
        s = rng.randint(2, 4)
        m = _polym(w, h, [(x, y), (x + s, y - 1), (x + s + 1, y + s - 1), (x + 1, y + s)]) & ~a
        if not m.any():
            continue
        v = np.where(_polym(w, h, [(x, y), (x + s, y - 1), (x + s, y + 1), (x, y + 1)]), 0.74, 0.38)
        _put(rgb, a, m, _q(v + rng.uniform(-0.06, 0.06), pal))


def _dust(rgb, a, rng, seed, cx, cy, rx, ry, pal=WALL):
    """A low spill of grit and broken stone the big pieces sit in: dithered, darker toward its rim."""
    h, w = a.shape
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    ang = np.arctan2(ys - cy, xs - cx)
    wob = 1.0 + np.sin(ang * 4 + seed) * 0.1 + np.sin(ang * 9 + seed * 2) * 0.06
    d = np.sqrt(((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2) / wob
    n = _value_noise(w, h, 4.0, seed + 30)
    m = (d <= 1.0) & ((d < 0.7) | (n > d - 0.2))
    gy, gx = np.gradient(-d)
    lam = np.clip(-(gx * 0.7 + gy * 0.9) * 30 + 0.45, 0, 1)
    v = 0.26 + lam * 0.34 + (n - 0.5) * 0.2 + (_value_noise(w, h, 9.0, seed + 31) - 0.5) * 0.18
    _put(rgb, a, m, _q(v, pal))
    return m


def big_block(seed, w=72, h=62):
    """One great squared block of the vault, come down whole and landed askew: cracked, a corner knocked off, moss
    on its top. Its collision is a circle of about 15 under its middle; feet 4 px above the bottom."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    foot = h - 4
    _dust(rgb, a, rng, seed, w / 2, foot - 5, w * 0.46, 9)
    bw, bd, bh = rng.randint(40, 48), rng.randint(16, 20), rng.randint(19, 24)
    skew = rng.choice((-8, -6, 6, 8))
    x = (w - bw - abs(skew)) / 2 + max(0, -skew)
    y = foot - bd - bh - 1
    _block(rgb, a, rng, seed, x, y, bw, bd, bh, skew, cracks=3)
    _chips(rgb, a, rng, seed, w / 2, foot - 2, w * 0.45, 5, 14)
    _moss_on(rgb, a, seed + 3, 0.45)
    return _rgba(rgb, a, shadow=(w / 2 + 3, foot, w * 0.5, 5))


def big_heap(seed, w=156, h=100, n=34):
    """A great heap where a stretch of vault fell in: dressed blocks of every size tumbled on each other in three
    tiers, over a spill of grit; the odd one standing on end. Collision about 30; feet 4 px above the bottom."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    foot = h - 4
    _dust(rgb, a, rng, seed, w / 2, foot - 10, w * 0.48, 19)
    pieces = []
    for k in range(n):
        tier = 0 if k < n * 0.5 else (1 if k < n * 0.82 else 2)
        bw = rng.randint(14, 30) - tier * 3
        bd = rng.randint(7, 12)
        bh = rng.randint(9, 16)
        if rng.random() < 0.15:           # one on end
            bw, bh = bw // 2 + 3, bh + 6
        spread = w * (0.4 - tier * 0.12)
        x = w / 2 - bw / 2 + rng.uniform(-spread, spread)
        x = max(2, min(w - bw - 8, x))
        y = foot - bd - bh - 4 - tier * 14 - rng.uniform(0, 6) + abs(x + bw / 2 - w / 2) * 0.12 * (tier + 1)
        pieces.append((y + bd + bh, x, y, bw, bd, bh, rng.choice((-4, -3, 3, 4, 0)), tier))
    for (_, x, y, bw, bd, bh, skew, tier) in sorted(pieces, key=lambda p: (p[7] * 0.0 + p[0])):
        _block(rgb, a, rng, seed + int(x * 7 + y), x, y, bw, bd, bh, skew, tone=rng.uniform(-0.06, 0.05),
               cracks=rng.randint(0, 1), chip=rng.random() < 0.6)
    _chips(rgb, a, rng, seed, w / 2, foot - 3, w * 0.48, 7, 30)
    _moss_on(rgb, a, seed + 4, 0.22)
    ys = np.mgrid[0:h, 0:w][0]
    ferns = a & (_value_noise(w, h, 2.5, seed + 8) > 0.8) & (ys < foot - 10)
    rgb[ferns] = _q(0.5 + (_value_noise(w, h, 1.2, seed + 9) - 0.5) * 0.6, FERN)[ferns]
    return _rgba(rgb, a, shadow=(w / 2 + 3, foot, w * 0.5, 7))


def ceiling_slab(seed, w=140, h=80):
    """A great slab of the vault's ceiling lying face up where it fell, one end propped on the rubble under it: you
    see its carved coffers, cracked across; its broken end jagged. Collision about 26; feet 4 px above the bottom."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    foot = h - 4
    _dust(rgb, a, rng, seed, w / 2, foot - 9, w * 0.48, 15)
    # what props it up, at its right end
    for k in range(4):
        _block(rgb, a, rng, seed + 50 + k, w * 0.6 + k * 8 - 4, foot - 24 - (k % 2) * 4, rng.randint(14, 19), 7,
               rng.randint(10, 13), rng.choice((-3, 3)), tone=-0.05, cracks=0)
    # the slab: a long top face rising toward its propped end, a thick front edge
    x0, x1 = 8, w - 12
    yl, yr = foot - 13, foot - 36
    dep = 24
    th = 9
    jag = [(x1 - 2 + rng.uniform(-3, 3), yr - dep + k * dep / 5 + rng.uniform(-1, 1)) for k in range(6)]
    top_pts = [(x0, yl - dep)] + [(x1 - 4, yr - dep)] + jag + [(x1 - 4, yr), (x0, yl)]
    top = _polym(w, h, top_pts)
    front = _polym(w, h, [(x0, yl), (x1 - 4, yr), (x1 - 4, yr + th), (x0, yl + th)]) & ~top
    end = _polym(w, h, [(x0, yl - dep), (x0, yl), (x0, yl + th), (x0 - 4, yl + th - 2), (x0 - 4, yl - dep + 2)]) & ~top
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    grain = (_value_noise(w, h, 2.4, seed) - 0.5) * 0.14
    # its carved face: a grid of sunk coffers (in the slab's own sloping frame), each with a lit lower-right lip
    slope = (yr - yl) / (x1 - 4 - x0)
    u = xs - x0
    vv = ys - (yl - dep + slope * u)         # 0 at the back edge, dep at the front
    cu, cv = (u - 4) % 18, (vv - 3) % 10.0
    coffer = top & (cu < 13) & (cv < 6.5) & (u > 2) & (vv > 1) & (vv < dep - 1)
    vt = np.full((h, w), 0.66) + grain
    vt = np.where(coffer, 0.48, vt)
    vt = np.where(coffer & (cu < 1.2), 0.36, vt)
    vt = np.where(coffer & (cv < 1.0), 0.34, vt)
    vt = np.where(top & (vv > dep - 1.5), 0.84, vt)
    _put(rgb, a, end, _q(np.full((h, w), 0.58) + grain, FLAG))
    _put(rgb, a, front, _q(np.full((h, w), 0.36) + grain, FLAG))
    _put(rgb, a, top, _q(vt, FLAG))
    # the break across it
    px, py = x0 + (x1 - x0) * rng.uniform(0.35, 0.55), 0.0
    for k in range(dep + th + 2):
        ix = int(px)
        iy = int(yl - dep + slope * (px - x0) + k)
        if 0 <= ix < w and 0 <= iy < h and a[iy, ix]:
            rgb[iy, ix] = FLAG[0]
            if ix + 1 < w and a[iy, ix + 1]:
                rgb[iy, ix + 1] = FLAG[1]
        px += rng.choice((-1, 0, 1))
    _chips(rgb, a, rng, seed, w / 2, foot - 3, w * 0.46, 7, 22, pal=FLAG)
    _moss_on(rgb, a, seed + 5, 0.35)
    return _rgba(rgb, a, shadow=(w / 2 + 3, foot, w * 0.5, 6))


def column_drums(seed, w=118, h=70):
    """A column come apart into its drums: two lying where they rolled, one still upright, fluted, their broken
    faces pale. Collision about 22; feet 4 px above the bottom."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    foot = h - 4
    _dust(rgb, a, rng, seed, w / 2, foot - 6, w * 0.46, 12)
    ys, xs = np.mgrid[0:h, 0:w].astype(float)

    def lying(x0, x1, cy, r, flip):
        body = (xs >= x0) & (xs < x1) & (np.abs(ys - cy) < r)
        t = (ys - (cy - r)) / (2 * r)
        v = 0.3 + 0.62 * np.clip(1.0 - np.abs(t - 0.3) * 1.9, 0, 1) + (_value_noise(w, h, 2, seed + x0) - 0.5) * 0.1
        v = np.where(((ys - (cy - r)) % 4 >= 3) & (t > 0.1) & (t < 0.9), v - 0.12, v)   # flutes run along it
        _put(rgb, a, body & ~a, _q(v, WALL))
        ex = x0 if flip else x1
        face = ((xs - ex) / (r * 0.45)) ** 2 + ((ys - cy) / r) ** 2 <= 1
        fv = np.where(((xs - ex) / (r * 0.3)) ** 2 + ((ys - cy) / (r * 0.7)) ** 2 <= 1, 0.62, 0.78)
        fv = fv + (_value_noise(w, h, 3, seed + 7 + x0) - 0.5) * 0.16
        _put(rgb, a, face, _q(fv, WALL))

    # the upright drum at the back
    ux, ur, uh = w * rng.uniform(0.55, 0.7), 15, rng.randint(22, 28)
    uy = foot - 20
    shaft = (np.abs(xs - ux) < ur) & (ys > uy - uh) & (ys <= uy)
    sv = _cyl_shade(w, h, ux - ur, ux + ur, 0.46, 0.42, seed + 2)
    sv = np.where(((xs - (ux - ur)) % 4 == 3), sv - 0.12, sv)
    _put(rgb, a, shaft, _q(sv, WALL))
    lid = ((xs - ux) / ur) ** 2 + ((ys - (uy - uh)) / 6.0) ** 2 <= 1
    _put(rgb, a, lid, _q(np.full((h, w), 0.8) + (_value_noise(w, h, 3, seed + 3) - 0.5) * 0.14, WALL))
    # two lying in front, one slewed further forward
    lying(6, int(w * 0.52), foot - 20, 11, False)
    lying(int(w * 0.38), w - 9, foot - 11, 11, True)
    _chips(rgb, a, rng, seed, w / 2, foot - 2, w * 0.46, 6, 20)
    _moss_on(rgb, a, seed + 6, 0.4)
    return _rgba(rgb, a, shadow=(w / 2 + 3, foot, w * 0.5, 5))


def wall_fall(seed, w=148, h=74):
    """A stretch of wall that came down whole and lies on its back: its coursed face looking up at the vault, both
    ends broken off ragged, loose blocks round it. Collision about 26; feet 4 px above the bottom."""
    rng = random.Random(seed)
    rgb, a = _canvas(w, h)
    foot = h - 4
    _dust(rgb, a, rng, seed, w / 2, foot - 9, w * 0.48, 15)
    bw, bd, bh = w - 44, 30, 13
    x, y = 22, foot - bd - bh - 6
    m = _block(rgb, a, rng, seed, x, y, bw, bd, bh, skew=rng.choice((-4, 4)), courses=3, cracks=2, chip=False)
    # ragged broken ends: eat into both ends with jagged notches
    for ex, sgn in ((x, 1), (x + bw, -1)):
        for k in range(5):
            yy = y + rng.uniform(0, bd + bh)
            d = rng.randint(3, 9)
            cut = _polym(w, h, [(ex - 9 * sgn, yy - 4), (ex + d * sgn, yy), (ex - 9 * sgn, yy + 5)])
            hit = cut & m
            rgb[hit] = 0
            a &= ~hit
    # blocks that came loose from it
    for k in range(3):
        side = -1 if k % 2 == 0 else 1
        bx = (x - 16) if side < 0 else (x + bw - 4)
        _block(rgb, a, rng, seed + 70 + k, bx + rng.uniform(-2, 6), foot - 20 - rng.uniform(0, 8), rng.randint(13, 18),
               7, rng.randint(9, 12), rng.choice((-3, 3)), tone=-0.04, cracks=0)
    _chips(rgb, a, rng, seed, w / 2, foot - 3, w * 0.48, 7, 26)
    _moss_on(rgb, a, seed + 7, 0.5)
    return _rgba(rgb, a, shadow=(w / 2 + 3, foot, w * 0.5, 6))
