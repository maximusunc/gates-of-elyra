"""
The Vale's own pixel art: a lush, sunlit, sparse old forest.

Everything the Vale stands on and grows is painted here, in ONE palette and ONE light, so the place reads
as a single world instead of a collection of sprites:

  * light comes from the upper left (LIGHT), warm; shadows are cool. Every ramp runs from a cool,
    blue-leaning dark to a warm, yellow-leaning light, so foliage, bark, stone and water share a mood;
  * no black ink: a thing's outline is its own darkest colour (a "selective outline"), darker still on its
    shadowed lower-right side, so neighbours never look cut out with a knife;
  * every UPRIGHT thing has height. Trees, bushes, ferns, flower clumps, mushrooms, rocks, logs, reeds and
    the props are drawn as standing sprites (feet at the bottom centre of the canvas, the house convention)
    so a perspective view (PerspectiveView) stands them up instead of laying them flat. Only things that
    really lie flat (tufts, clover, fallen leaves, pebbles, lily pads, the footbridge) are ground art.

Trees are painted, not stamped. A crown is a cloud of leaf CLUMPS: each clump is a sphere in a height field
(lower clumps sit nearer the viewer, so they overlap the ones above), lit by Lambert against the light and
blended with the whole crown's own roundness. Creases between clumps are darkened by ambient occlusion,
every pixel belongs to a small LEAF cell (a jittered Voronoi) with its own tilt and tone, and the result is
quantised onto the species' ramp with a whisper of ordered dither. Small holes in the shaded underside show
the branches behind. Trunks are tapered, rooted, barked and mossed.

Seeded and deterministic: every sprite is reproducible from the numbers below. numpy + Pillow (tools only).
Baked by gates-of-elyra/tools/gen_vale.py.
"""

import math
import random

import numpy as np
from PIL import Image

# ---------------------------------------------------------------- light + palette
LIGHT = np.array([-0.52, -0.62, 0.59])
LIGHT = LIGHT / np.linalg.norm(LIGHT)

BAYER4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=float) + 0.5) / 16.0


def _hex(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


def ramp(*hexes):
    return [(_hex(h)) for h in hexes]


# Foliage ramps, darkest first: cool and blue-leaning in the shadows, warm and golden in the sun.
FOLIAGE = {
    "oak":    ramp("16302e", "1f4236", "2c573c", "3e6e3f", "588a44", "7ba44e", "a7c063"),
    "beech":  ramp("1c3a33", "28503b", "386843", "4d8147", "6b9b4c", "93b658", "c2d274"),
    "birch":  ramp("223f35", "325a3e", "467446", "618f4b", "84aa54", "aac464", "d2dc84"),
    "pine":   ramp("0b1d20", "11302d", "184034", "214f3b", "2e6142", "44784a", "62925a"),
    "willow": ramp("1d3c34", "2a523b", "3c6b42", "538549", "72a053", "98ba62", "c4d47e"),
    "hawthorn": ramp("1a3833", "264d39", "37653f", "4d7e45", "6a984b", "8fb257", "bccd70"),
}
BLOSSOM = ramp("8a6a7a", "b79aa6", "dcc6c8", "f2e6e0", "fffaf2")

BARK = {
    "oak":    ramp("231a1c", "33262a", "47342f", "5e4636", "7a5c42", "98795a"),
    "beech":  ramp("2a2a30", "3b3c42", "50525a", "6a6c72", "878a8c", "a7aaa6"),
    "birch":  ramp("2a2628", "4a4644", "8d8984", "bdb9b0", "dedad0", "f3f1e8"),
    "pine":   ramp("221a1a", "33251f", "4a3426", "62462f", "7c5c3c", "987654"),
}
MOSS = ramp("223a2c", "30503a", "456a42", "61884c", "86a85a")
STONE = ramp("2a2e36", "3c424a", "535a60", "6e7676", "8e9690", "b2b8ac")
WOOD = ramp("2a1e1c", "3d2c26", "553e30", "6e523c", "8c6c4e", "ac8c68")
EARTH = ramp("2a201c", "3c2e26", "523e30", "6a5240", "866a52")


def darker(c, k):
    return tuple(max(0, int(v * (1.0 - k))) for v in c)


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


# ---------------------------------------------------------------- small numeric helpers
def _value_noise(w, h, scale, seed):
    """Smooth value noise in 0..1 over a w x h grid (cell size `scale` px)."""
    rng = np.random.default_rng(seed)
    gw, gh = int(w / scale) + 3, int(h / scale) + 3
    g = rng.random((gh, gw))
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    fx, fy = xs / scale, ys / scale
    x0, y0 = np.floor(fx).astype(int), np.floor(fy).astype(int)
    tx, ty = fx - x0, fy - y0
    tx = tx * tx * (3 - 2 * tx)
    ty = ty * ty * (3 - 2 * ty)
    a = g[y0, x0] * (1 - tx) + g[y0, x0 + 1] * tx
    b = g[y0 + 1, x0] * (1 - tx) + g[y0 + 1, x0 + 1] * tx
    return a * (1 - ty) + b * ty


def _leaf_cells(w, h, spacing, seed):
    """A jittered Voronoi of leaf cells: (cell id, dx, dy) per pixel, dx/dy the offset from its leaf's centre."""
    rng = np.random.default_rng(seed)
    gw, gh = int(w / spacing) + 3, int(h / spacing) + 3
    jx = rng.random((gh, gw)) * 0.8 + 0.1
    jy = rng.random((gh, gw)) * 0.8 + 0.1
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    cx, cy = np.floor(xs / spacing).astype(int), np.floor(ys / spacing).astype(int)
    best = np.full((h, w), 1e9)
    bid = np.zeros((h, w), dtype=int)
    bdx = np.zeros((h, w))
    bdy = np.zeros((h, w))
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            gx = np.clip(cx + ox, 0, gw - 1)
            gy = np.clip(cy + oy, 0, gh - 1)
            px = (gx + jx[gy, gx]) * spacing
            py = (gy + jy[gy, gx]) * spacing
            dx, dy = xs - px, (ys - py) * 1.35   # leaves are a little wider than tall
            d = dx * dx + dy * dy
            m = d < best
            best = np.where(m, d, best)
            bid = np.where(m, gy * gw + gx, bid)
            bdx = np.where(m, dx, bdx)
            bdy = np.where(m, dy, bdy)
    return bid, bdx, bdy, np.sqrt(best)


def _to_image(rgb, alpha):
    h, w = alpha.shape
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[..., :3] = rgb
    out[..., 3] = np.where(alpha, 255, 0)
    return Image.fromarray(out, "RGBA")


def _quantise(v, pal, x_off=0, y_off=0, dither=0.5):
    """Map a 0..1 shade field onto a ramp, with a little ordered dither between steps."""
    h, w = v.shape
    n = len(pal)
    ys, xs = np.mgrid[0:h, 0:w]
    b = BAYER4[(ys + y_off) % 4, (xs + x_off) % 4] - 0.5
    idx = np.clip(np.floor(v * (n - 1) + 0.5 + b * dither), 0, n - 1).astype(int)
    p = np.array(pal, dtype=np.uint8)
    return p[idx], idx


def _outline(rgb, alpha, inner_k=0.0, dark=None, sides_only=False):
    """Selective outline: add a 1px rim OUTSIDE the silhouette in a darkened copy of the neighbouring colour,
    darker on the lower-right (away from the light). Returns new (rgb, alpha) of the same size."""
    h, w = alpha.shape
    rgb = rgb.copy().astype(int)
    new_a = alpha.copy()
    for dy, dx, k in ((1, 0, 0.55), (0, 1, 0.5), (-1, 0, 0.32), (0, -1, 0.36)):
        src_a = np.zeros_like(alpha)
        src = np.zeros_like(rgb)
        ys0, ys1 = max(0, -dy), h - max(0, dy)
        xs0, xs1 = max(0, -dx), w - max(0, dx)
        # pixel (y, x) outside, with neighbour (y - dy, x - dx) inside
        src_a[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx] = alpha[ys0:ys1, xs0:xs1]
        src[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx] = rgb[ys0:ys1, xs0:xs1]
        m = src_a & ~new_a
        col = (src * (1.0 - k)).astype(int) if dark is None else np.array(dark)[None, None, :] * np.ones_like(src)
        rgb[m] = col[m]
        new_a = new_a | m
    return np.clip(rgb, 0, 255).astype(np.uint8), new_a


# ================================================================ TREES
def _crown_clumps(rng, cx, cy, rx, ry, n, rmin, rmax, flat_bottom=0.35):
    """Leaf clumps filling an ellipse crown (cx, cy, rx, ry): bigger ones toward the middle and top."""
    clumps = [(cx, cy, rmax)]
    tries = 0
    while len(clumps) < n and tries < n * 40:
        tries += 1
        a = rng.random() * math.tau
        rr = math.sqrt(rng.random())
        x = cx + math.cos(a) * rx * rr
        y = cy + math.sin(a) * ry * rr
        if y > cy + ry * (1 - flat_bottom) and rng.random() < 0.6:
            continue   # a crown is heavier on top; its underside is flatter
        edge = rr
        r = rmax - (rmax - rmin) * edge * (0.7 + 0.3 * rng.random())
        if clumps and min(math.hypot(x - c[0], y - c[1]) - c[2] for c in clumps) > r * 0.45:
            continue   # every clump grows out of the crown: no leaf masses floating loose
        clumps.append((x, y, r))
    return clumps


def paint_crown(w, h, clumps, pal, seed, leaf=3.2, crown=None, holes=0, hole_zone=None, fringe=1.4,
                ambient=0.3, ao=1.1, flecks=None):
    """Paint a leafy crown from clumps [(x, y, r)] onto a w x h canvas. Returns (rgb uint8, alpha bool).

    crown = (cx, cy, rx, ry) for the overall roundness blended into each clump's own normal.
    holes: how many small gaps to punch in the shaded underside (hole_zone = (x0, y0, x1, y1)).
    flecks: optional (pal, density) of blossom/berry flecks painted on lit leaves."""
    rng = random.Random(seed)
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    bid, ldx, ldy, ldist = _leaf_cells(w, h, leaf, seed + 7)
    # a fringe of leaf tips: each clump's edge is pushed in and out by the leaf cells, so the silhouette
    # is a ragged row of leaves, never a circle
    leaf_rand = np.random.default_rng(seed + 11).random(bid.max() + 1)
    tip = (leaf_rand[bid] - 0.5) * 2.0 * fringe - ldist * 0.35

    height = np.full((h, w), -1e9)
    nx = np.zeros((h, w))
    ny = np.zeros((h, w))
    nz = np.ones((h, w))
    owner = np.full((h, w), -1)
    ymin = min(c[1] - c[2] for c in clumps)
    ymax = max(c[1] + c[2] for c in clumps)
    for i, (x, y, r) in enumerate(clumps):
        dx, dy = xs - x, ys - y
        d = np.sqrt(dx * dx + dy * dy)
        rr = r + tip
        inside = d < rr
        # nearer the viewer = lower on the canvas (the 3/4 view): lower clumps overlap the ones above
        zc = (y - ymin) / max(1.0, ymax - ymin) * 22.0
        hgt = zc + np.sqrt(np.clip(rr * rr - d * d, 0, None)) * 0.9
        take = inside & (hgt > height)
        height = np.where(take, hgt, height)
        rsafe = np.maximum(rr, 0.5)
        nx = np.where(take, dx / rsafe, nx)
        ny = np.where(take, dy / rsafe, ny)
        nz = np.where(take, np.sqrt(np.clip(1 - (d / rsafe) ** 2, 0, 1)), nz)
        owner = np.where(take, i, owner)
    alpha = height > -1e8

    # the whole crown's roundness, blended in so the tree reads as one mass first, clumps second
    if crown is not None:
        ccx, ccy, crx, cry = crown
        gx = (xs - ccx) / crx
        gy = (ys - ccy) / cry
        gz = np.sqrt(np.clip(1 - gx * gx - gy * gy, 0.05, 1))
        nx, ny, nz = nx * 0.55 + gx * 0.45, ny * 0.55 + gy * 0.45, nz * 0.55 + gz * 0.45
    # every leaf tilts its own way a little, and is lit across its own face
    tilt = np.random.default_rng(seed + 3).random((bid.max() + 1, 2)) - 0.5
    nx = nx + tilt[bid, 0] * 0.28 + ldx * 0.06
    ny = ny + tilt[bid, 1] * 0.28 + ldy * 0.06
    nn = np.sqrt(nx * nx + ny * ny + nz * nz)
    lam = np.clip((nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]) / nn, 0, 1)

    # ambient occlusion: how much of the neighbourhood stands higher than this pixel (the creases where one
    # clump tucks under the next)
    occ = np.zeros((h, w))
    samples = 0
    for rr_ in (2, 4, 7):
        for k in range(8):
            a = k / 8.0 * math.tau + rr_
            ox, oy = int(round(math.cos(a) * rr_)), int(round(math.sin(a) * rr_))
            sh = np.full((h, w), -1e9)
            y0, y1 = max(0, oy), h + min(0, oy)
            x0, x1 = max(0, ox), w + min(0, ox)
            sh[y0 - oy:y1 - oy, x0 - ox:x1 - ox] = height[y0:y1, x0:x1]
            occ += np.clip((sh - height) / 6.0, 0, 1)
            samples += 1
    occ /= samples

    # a cast shadow: march toward the light through the height field
    shadow = np.zeros((h, w))
    ldir = np.array([LIGHT[0], LIGHT[1]]) / math.hypot(LIGHT[0], LIGHT[1])
    for s in range(2, 14, 2):
        ox, oy = int(round(ldir[0] * s)), int(round(ldir[1] * s))
        sh = np.full((h, w), -1e9)
        y0, y1 = max(0, oy), h + min(0, oy)
        x0, x1 = max(0, ox), w + min(0, ox)
        sh[y0 - oy:y1 - oy, x0 - ox:x1 - ox] = height[y0:y1, x0:x1]
        shadow = np.maximum(shadow, np.clip((sh - (height + s * 0.9)) / 4.0, 0, 1))

    v = ambient + (1 - ambient) * lam ** 1.35
    v = v * (1 - ao * occ) * (1 - 0.5 * shadow)
    # each clump's own lower-right edge rolls into shade (its terminator), which is what makes clumps read
    v -= np.clip(1 - nz / np.maximum(nn, 1e-3), 0, 1) * 0.18
    # a tone per leaf, and the crown's underside a touch deeper
    v += (leaf_rand[bid] - 0.5) * 0.09
    if crown is not None:
        # the whole crown darkens toward its underside and its shadowed (right) flank
        v -= np.clip((ys - crown[1]) / crown[3], 0, 1.2) * 0.2
        v -= np.clip((xs - crown[0]) / crown[2], 0, 1) * 0.08
        v += np.clip(-(ys - crown[1]) / crown[3], 0, 1) * 0.06
    # outermost leaves on the lit side catch a rim of light
    v = np.clip(v, 0, 1)
    rgb, idx = _quantise(v, pal, dither=0.55)

    if flecks is not None:
        fpal, density = flecks
        fr = np.random.default_rng(seed + 19).random(bid.max() + 1)
        pick = (fr[bid] < density) & (ldist < 1.15) & alpha & (v > 0.32)
        fv = np.clip(v * 1.05 + 0.1, 0, 1)
        frgb, _ = _quantise(fv, fpal, dither=0.3)
        rgb[pick] = frgb[pick]

    # holes in the shaded underside: the branches behind show through
    if holes and hole_zone is not None:
        x0, y0, x1, y1 = hole_zone
        for _ in range(holes):
            hx = rng.uniform(x0, x1)
            hy = rng.uniform(y0, y1)
            hr = rng.uniform(1.4, 2.6)
            m = ((xs - hx) ** 2 + ((ys - hy) * 1.3) ** 2 < hr * hr) & alpha & (v < 0.55)
            alpha = alpha & ~m

    rgb, alpha = _outline(rgb, alpha)
    return rgb, alpha


def paint_trunk(w, h, base_x, base_y, top_y, width_base, width_top, bark, seed, roots=3, branches=(), moss=0.4,
                lean=0.0, birch=False):
    """A tapered trunk from (base_x, base_y) up to top_y, root flare at the base, branches = [(y, dx, dy, width)]
    reaching from the trunk at row y by (dx, dy). Returns (rgb, alpha)."""
    rng = random.Random(seed)
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    alpha = np.zeros((h, w), dtype=bool)
    shade = np.zeros((h, w))     # -1 (lit left) .. 1 (shadow right)
    bark_n = _value_noise(w, h, 2.0, seed + 1) * 0.6 + _value_noise(w, h, 5.0, seed + 2) * 0.4
    span = max(1.0, base_y - top_y)
    t = np.clip((base_y - ys) / span, 0, 1)
    cx = base_x + lean * t * span
    half = (width_top + (width_base - width_top) * (1 - t) ** 1.8) * 0.5
    # root flare: the bottom few rows widen out
    flare = np.clip(1.0 - (base_y - ys) / 7.0, 0, 1) ** 2 * width_base * 0.55
    half = half + flare
    m = (np.abs(xs + 0.5 - cx) <= half) & (ys >= top_y) & (ys <= base_y)
    alpha |= m
    shade = np.where(m, (xs + 0.5 - cx) / np.maximum(half, 0.5), shade)
    # roots: little ridges running out along the ground
    for k in range(roots):
        side = -1 if k % 2 == 0 else 1
        length = rng.uniform(width_base * 0.6, width_base * 1.2)
        rx0 = base_x + side * width_base * 0.3
        for s in np.linspace(0, 1, 24):
            rx = rx0 + side * length * s
            ry = base_y - 1.5 + s * 1.2 + rng.uniform(-0.3, 0.3)
            rr = max(0.6, 2.2 * (1 - s))
            mm = (xs + 0.5 - rx) ** 2 + ((ys + 0.5 - ry) * 1.6) ** 2 < rr * rr
            alpha |= mm
            shade = np.where(mm & (shade == 0), side * 0.6 - 0.2 * (ys + 0.5 < ry), shade)
    for (by, bdx, bdy, bw) in branches:
        bx0 = base_x + lean * (base_y - by)
        for s in np.linspace(0, 1, 40):
            bx = bx0 + bdx * s
            byy = by + bdy * s - 4 * math.sin(s * math.pi) * (1 if bdy < 0 else 0)
            rr = max(0.55, bw * (1 - 0.6 * s) * 0.5)
            mm = (xs + 0.5 - bx) ** 2 + (ys + 0.5 - byy) ** 2 < rr * rr
            alpha |= mm
            shade = np.where(mm, np.sign(bdx) * 0.35, shade)
    v = 0.55 - shade * 0.38 + (bark_n - 0.5) * 0.45
    if birch:
        # pale bark with dark lenticels (horizontal dashes) and a darker base
        marks = (np.random.default_rng(seed + 5).random((h, w)) < 0.07) & (shade > -0.7)
        v = 0.78 - shade * 0.25 + (bark_n - 0.5) * 0.15
        dash = np.zeros((h, w), dtype=bool)
        mr = np.argwhere(marks)
        for (yy, xx) in mr:
            dash[yy, max(0, xx - 1):min(w, xx + 2)] = True
        v = np.where(dash, 0.12, v)
        v = np.where(ys > base_y - 5, v - 0.35, v)
    else:
        # vertical furrows
        furrow = (np.sin(xs * 1.7 + bark_n * 6.0) > 0.55) & (shade > -0.8)
        v = np.where(furrow, v - 0.18, v)
    v = np.clip(v, 0, 1)
    rgb, _ = _quantise(v, bark, dither=0.35)
    # moss creeping up the shaded, damp side of the base and along the roots
    if moss > 0:
        mn = _value_noise(w, h, 3.0, seed + 9)
        speck = np.random.default_rng(seed + 10).random((h, w))
        mm = alpha & (ys > base_y - span * 0.3 * moss - 2) & (mn > 0.55 - shade * 0.2 - (ys - base_y + span * 0.3 * moss) / max(1.0, span * 0.3 * moss) * 0.1) & (shade > -0.2) & (speck < 0.8)
        mv = np.clip(0.45 + (mn - 0.5) * 0.8 - shade * 0.2, 0, 1)
        mrgb, _ = _quantise(mv, MOSS, dither=0.4)
        rgb[mm] = mrgb[mm]
    rgb, alpha = _outline(rgb, alpha)
    return rgb, alpha


# ---------------------------------------------------------------- tree species
def _canvas(w, h):
    return w, h


def broadleaf(kind, seed, w, h, crown, trunk, n_clumps, rmin, rmax, leaf=3.2, branches=None, holes=10,
              flecks=None, lean=0.0, bark=None, moss=0.4):
    """A broadleaf tree (oak, beech, hawthorn...): returns (trunk_img, canopy_img) on one w x h canvas.
    crown = (cx, cy, rx, ry); trunk = (width_base, width_top, top_y)."""
    rng = random.Random(seed)
    cx, cy, rx, ry = crown
    clumps = _crown_clumps(rng, cx, cy, rx, ry, n_clumps, rmin, rmax)
    base_x, base_y = w / 2.0, h - 1.0
    wb, wt, top = trunk
    if branches is None:
        branches = []
        for k in range(4):
            side = -1 if k % 2 == 0 else 1
            by = top + (base_y - top) * rng.uniform(0.05, 0.35)
            branches.append((by, side * rx * rng.uniform(0.35, 0.7), -ry * rng.uniform(0.3, 0.7), wt * 0.8))
    trgb, ta = paint_trunk(w, h, base_x, base_y, top, wb, wt, bark or BARK["oak"], seed + 1, branches=branches,
                           lean=lean, moss=moss)
    hz = (cx - rx * 0.7, cy + ry * 0.05, cx + rx * 0.7, cy + ry * 0.75)
    crgb, ca = paint_crown(w, h, clumps, FOLIAGE[kind], seed + 2, leaf=leaf, crown=crown, holes=holes,
                           hole_zone=hz, flecks=flecks)
    return _to_image(trgb, ta), _to_image(crgb, ca)


def conifer(seed, w, h, tiers, top_y, trunk_w=5, pal=None):
    """A fir: tiers of drooping boughs. Each bough is a long narrow leaf mass hanging out and down from the
    trunk; lower tiers are wider and sit nearer the viewer, so they overlap the ones above, and every bough's
    tip breaks the silhouette into a jagged, needled edge rather than a smooth cone."""
    rng = random.Random(seed)
    pal = pal or FOLIAGE["pine"]
    base_x, base_y = w / 2.0, h - 1.0
    trgb, ta = paint_trunk(w, h, base_x, base_y, top_y + h * 0.35, trunk_w, 2, BARK["pine"], seed + 1, roots=2,
                           moss=0.25)
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    bottom = base_y - (h - top_y) * 0.15
    height = np.full((h, w), -1e9)
    nxa = np.zeros((h, w))
    nya = np.zeros((h, w))
    along = np.zeros((h, w))
    bid, ldx, ldy, ldist = _leaf_cells(w, h, 2.0, seed + 5)
    lr = np.random.default_rng(seed + 6).random(bid.max() + 1)
    fringe = (lr[bid] - 0.5) * 2.4
    for k in range(tiers):
        t = k / max(1, tiers - 1)           # 0 top .. 1 bottom
        ty = top_y + 3 + (bottom - top_y - 3) * (t ** 0.92)
        reach = 3 + (w * 0.47 - 3) * (t ** 0.8) * rng.uniform(0.86, 1.04)
        n = 3 + int(t * 5)
        for b in range(n):
            u = (b + 0.5) / n * 2 - 1                    # -1 left .. 1 right
            u += rng.uniform(-0.12, 0.12)
            ang = math.radians(90 - u * (70 + 10 * t))   # 90 = straight down
            length = reach * (0.55 + 0.45 * abs(u)) * rng.uniform(0.85, 1.1) + 3
            droop = (5 + 7 * t) * rng.uniform(0.8, 1.2)
            ox, oy = base_x + u * 2, ty - droop * 0.6
            dxv, dyv = math.cos(ang), math.sin(ang) * 0.55 + 0.25
            nrm = math.hypot(dxv, dyv)
            dxv, dyv = dxv / nrm, dyv / nrm
            px, py = xs - ox, ys - oy
            a_ = px * dxv + py * dyv                     # along the bough
            c_ = -px * dyv + py * dxv                    # across it
            half = (droop * 0.55) * np.clip(1 - a_ / length, 0, 1) ** 0.7 + 1.0
            m = (a_ >= -2) & (a_ <= length + fringe) & (np.abs(c_) <= half + fringe * 0.6)
            zc = t * 40 + (1 - abs(u)) * 4 + rng.uniform(0, 1.5)
            hgt = zc - np.abs(c_) * 0.4 + (1 - a_ / length) * 2
            take = m & (hgt > height)
            height = np.where(take, hgt, height)
            # a bough is a rounded mass: a cylinder normal across it, tipped a little up toward the sky
            q = np.clip(c_ / np.maximum(half, 1), -1, 1)
            nxa = np.where(take, -dyv * q * 0.85, nxa)
            nya = np.where(take, dxv * q * 0.85 - 0.35, nya)
            along = np.where(take, np.clip(a_ / length, 0, 1), along)
    tip = (np.abs(xs - base_x) <= np.clip((ys - top_y) * 0.3, 0, 2.5)) & (ys >= top_y) & (ys <= top_y + 7)
    height = np.where(tip & (height < -1e8), 0, height)
    nya = np.where(tip, -0.5, nya)
    alpha = height > -1e8
    nz = np.sqrt(np.clip(1 - nxa ** 2 - nya ** 2, 0.1, 1))
    lam = np.clip(nxa * LIGHT[0] + nya * LIGHT[1] + nz * LIGHT[2], 0, 1)
    v = 0.06 + 0.9 * lam ** 1.5 + (lr[bid] - 0.5) * 0.12 + along * 0.08
    occ = np.zeros((h, w))
    for s in (1, 2, 3, 5):
        sh = np.full((h, w), -1e9)
        sh[s:, :] = height[:-s, :]
        occ += np.clip((sh - height) / 4.0, 0, 1)
    v = v * (1 - 0.3 * occ)
    v -= np.clip((xs - base_x) / (w * 0.5), 0, 1) * 0.16
    v += np.clip((base_x - xs) / (w * 0.5), 0, 1) * 0.05
    v = np.clip(v, 0, 1)
    rgb, _ = _quantise(v, pal, dither=0.5)
    rgb, alpha = _outline(rgb, alpha)
    return _to_image(trgb, ta), _to_image(rgb, alpha)


def willow(seed, w, h):
    """A weeping willow: a rounded top and long hanging curtains of leaves that almost brush the ground."""
    rng = random.Random(seed)
    base_x, base_y = w / 2.0, h - 1.0
    cx, cy, rx, ry = w / 2.0, h * 0.34, w * 0.36, h * 0.2
    clumps = _crown_clumps(rng, cx, cy, rx, ry, 26, 6, 12)
    branches = [(h * 0.45, -rx * 0.6, -ry * 0.8, 3), (h * 0.5, rx * 0.55, -ry * 0.7, 3), (h * 0.55, 0, -ry, 3)]
    trgb, ta = paint_trunk(w, h, base_x, base_y, h * 0.4, 9, 5, BARK["oak"], seed + 1, branches=branches, lean=0.08)
    # hanging strands: thin clumps stacked downward from the crown's rim
    strands = []
    for k in range(30):
        a = math.pi * (0.0 + 1.0 * k / 29.0)
        sx = cx - math.cos(a) * rx * rng.uniform(0.75, 1.08)
        sy = cy + math.sin(a) * ry * 0.4 + rng.uniform(-3, 6)
        length = rng.uniform(h * 0.28, h * 0.5) * (0.65 + 0.35 * math.sin(a))
        for s in np.arange(0, length, 3.0):
            strands.append((sx + math.sin(s * 0.08 + k) * 1.5, sy + s, rng.uniform(2.6, 3.6) * (1 - 0.35 * s / length)))
    crgb, ca = paint_crown(w, h, clumps + strands, FOLIAGE["willow"], seed + 2, leaf=2.6, crown=(cx, cy + ry, rx, ry * 2.2),
                           holes=14, hole_zone=(cx - rx * 0.6, cy + ry * 0.4, cx + rx * 0.6, cy + ry * 2.4), fringe=1.1)
    return _to_image(trgb, ta), _to_image(crgb, ca)


def birch(seed, w, h):
    rng = random.Random(seed)
    cx, cy, rx, ry = w / 2.0 + rng.uniform(-2, 2), h * 0.38, w * 0.44, h * 0.34
    clumps = _crown_clumps(rng, cx, cy, rx, ry, 38, 4, 8.5)
    base_x, base_y = w / 2.0, h - 1.0
    branches = [(h * 0.62, -rx * 0.5, -ry * 0.9, 2), (h * 0.66, rx * 0.45, -ry * 0.8, 2), (h * 0.7, -rx * 0.3, -ry * 0.4, 1.5)]
    trgb, ta = paint_trunk(w, h, base_x, base_y, h * 0.3, 6, 3, BARK["birch"], seed + 1, roots=2, branches=branches,
                           moss=0.2, birch=True, lean=rng.uniform(-0.05, 0.05))
    crgb, ca = paint_crown(w, h, clumps, FOLIAGE["birch"], seed + 2, leaf=2.4, crown=(cx, cy, rx, ry), holes=22,
                           hole_zone=(cx - rx * 0.8, cy - ry * 0.3, cx + rx * 0.8, cy + ry * 0.9), fringe=1.2, ambient=0.36)
    return _to_image(trgb, ta), _to_image(crgb, ca)


# ---------------------------------------------------------------- the catalogue
def oak(seed, w=104, h=118):
    r = random.Random(seed)
    return broadleaf("oak", seed, w, h, (w / 2 + r.uniform(-3, 3), h * 0.4, w * 0.45, h * 0.32), (18, 8, h * 0.5),
                     50, 7, 15, leaf=3.2, holes=7)


def beech(seed, w=84, h=106):
    r = random.Random(seed)
    return broadleaf("beech", seed, w, h, (w / 2 + r.uniform(-2, 2), h * 0.4, w * 0.43, h * 0.33), (13, 6, h * 0.52),
                     42, 6, 13, leaf=3.0, holes=5, bark=BARK["beech"], moss=0.5)


def hawthorn(seed, w=58, h=62, blossom=True):
    r = random.Random(seed)
    return broadleaf("hawthorn", seed, w, h, (w / 2 + r.uniform(-2, 2), h * 0.42, w * 0.44, h * 0.3), (7, 4, h * 0.55),
                     22, 5, 10, leaf=2.6, holes=6, flecks=(BLOSSOM, 0.3) if blossom else None, lean=r.uniform(-0.12, 0.12))


def great_oak(seed, w=196, h=210):
    r = random.Random(seed)
    branches = [(h * 0.66, -44, -40, 12), (h * 0.64, 42, -44, 12), (h * 0.68, -18, -58, 9), (h * 0.66, 16, -62, 9)]
    return broadleaf("oak", seed, w, h, (w / 2, h * 0.4, w * 0.47, h * 0.33), (40, 16, h * 0.62), 120, 9, 22,
                     leaf=3.4, branches=branches, holes=36, moss=0.8)


def great_beech(seed, w=170, h=200):
    branches = [(h * 0.66, -36, -46, 10), (h * 0.64, 34, -50, 10), (h * 0.68, 0, -64, 9)]
    return broadleaf("beech", seed, w, h, (w / 2, h * 0.4, w * 0.46, h * 0.34), (30, 13, h * 0.6), 96, 8, 20,
                     leaf=3.2, branches=branches, holes=26, bark=BARK["beech"], moss=0.9)


TREES = {
    # name: builder() -> (trunk, canopy)
    "oak_a": lambda: oak(101),
    "oak_b": lambda: oak(202, 112, 122),
    "oak_c": lambda: oak(303, 96, 112),
    "beech_a": lambda: beech(404),
    "beech_b": lambda: beech(505, 90, 112),
    "beech_c": lambda: beech(606, 76, 98),
    "birch_a": lambda: birch(707, 52, 104),
    "birch_b": lambda: birch(808, 48, 96),
    "birch_c": lambda: birch(909, 56, 110),
    "fir_a": lambda: conifer(1001, 58, 118, 9, 2),
    "fir_b": lambda: conifer(1102, 52, 104, 8, 2),
    "fir_c": lambda: conifer(1203, 64, 128, 10, 2),
    "willow_a": lambda: willow(1304, 104, 108),
    "willow_b": lambda: willow(1405, 96, 100),
    "hawthorn_a": lambda: hawthorn(1506),
    "hawthorn_b": lambda: hawthorn(1607, 54, 58),
    "hawthorn_c": lambda: hawthorn(1708, 60, 64, blossom=False),
}
GREAT = {
    "great_oak": lambda: great_oak(2101),
    "great_beech": lambda: great_beech(2202),
}


def compose(trunk, canopy, bg=None):
    img = Image.new("RGBA", trunk.size, bg or (0, 0, 0, 0))
    img.alpha_composite(trunk)
    img.alpha_composite(canopy)
    return img


def preview_trees(path, scale=3, names=None):
    items = []
    for n, fn in list(TREES.items()) + list(GREAT.items()):
        if names and n not in names:
            continue
        t, c = fn()
        items.append(compose(t, c))
    pad = 8
    W = sum(i.width + pad for i in items) + pad
    H = max(i.height for i in items) + pad * 2
    out = Image.new("RGBA", (W, H), (104, 140, 76, 255))
    x = pad
    for i in items:
        out.alpha_composite(i, (x, H - pad - i.height))
        x += i.width + pad
    out = out.resize((W * scale, H * scale), Image.NEAREST)
    out.save(path)


# ================================================================ UNDERSTORY + PROPS
# Every one of these STANDS: a sprite whose feet are the bottom centre of its canvas.
FERN = ramp("163329", "1f4630", "2d5e36", "41783c", "5c9442", "82b04e")
GRASS = ramp("1e3c2a", "2c5232", "3e6a38", "56843e", "74a046", "9cbc58")
CAP_RED = ramp("4a1418", "7a1e1e", "a42e24", "c8482e", "e2704a")
CAP_TAN = ramp("3a2620", "5a3e2c", "7c5a3c", "a07a52", "c4a272")
STEM = ramp("6e6458", "9c9282", "c2b8a4", "e0d8c4", "f4eee0")
PINK = ramp("6a2a4a", "984068", "c0608a", "de8cac", "f2bccc")
BLUE = ramp("2a2e5e", "3c4686", "5664ae", "7c8ed0", "aab8ea")
WHITE = ramp("8a8a86", "b0b0aa", "d4d4cc", "eeeee6", "ffffff")
YELLOW = ramp("7a5a14", "a8801c", "d0aa2a", "ecd04a", "fbea8a")
BERRY = ramp("3e0e1e", "6e1a2a", "a02a36", "cc4446", "ec7868")
REED = ramp("2a3a22", "3e522a", "566c34", "728842", "94a656")
CATTAIL = ramp("2a1a14", "44281c", "623c26", "805234", "9c6a46")
WATER = ramp("1c3644", "28485a", "36607a", "4a7c94", "6c9eb0", "a6ccd4")


def _empty(w, h):
    return np.zeros((h, w, 3), dtype=np.uint8), np.zeros((h, w), dtype=bool)


def _over(dst_rgb, dst_a, rgb, a):
    dst_rgb[a] = rgb[a]
    return dst_rgb, dst_a | a


def _dist_in(alpha):
    """Chamfer distance from each inside pixel to the nearest outside one (a cheap distance transform)."""
    h, w = alpha.shape
    d = np.where(alpha, 1e6, 0.0)
    for _ in range(2):
        for y in range(h):
            for x in range(w):
                if d[y, x] == 0:
                    continue
                best = d[y, x]
                for dy, dx, c in ((-1, 0, 1), (0, -1, 1), (-1, -1, 1.414), (-1, 1, 1.414)):
                    yy, xx = y + dy, x + dx
                    v = d[yy, xx] + c if 0 <= yy < h and 0 <= xx < w else c
                    best = min(best, v)
                d[y, x] = best
        for y in range(h - 1, -1, -1):
            for x in range(w - 1, -1, -1):
                if d[y, x] == 0:
                    continue
                best = d[y, x]
                for dy, dx, c in ((1, 0, 1), (0, 1, 1), (1, 1, 1.414), (1, -1, 1.414)):
                    yy, xx = y + dy, x + dx
                    v = d[yy, xx] + c if 0 <= yy < h and 0 <= xx < w else c
                    best = min(best, v)
                d[y, x] = best
    return d


def shade_volume(alpha, pal, seed, bulge=4.0, grain=0.1, ambient=0.16, flat_top=None, dither=0.5, tilt=(0, 0)):
    """Light a silhouette as a rounded volume: its height swells from the rim inward (a dome over the
    distance to the edge), and every pixel is lit by the slope of that dome. Rocks, caps, mounds, logs."""
    h, w = alpha.shape
    d = _dist_in(alpha)
    hgt = np.sqrt(np.minimum(d, bulge) / bulge) * bulge
    if flat_top is not None:
        hgt = np.minimum(hgt, flat_top)
    gy, gx = np.gradient(hgt)
    nx, ny = -gx + tilt[0], -gy + tilt[1]
    nz = np.ones_like(hgt) * 0.9
    nn = np.sqrt(nx * nx + ny * ny + nz * nz)
    lam = np.clip((nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]) / nn, 0, 1)
    n = _value_noise(w, h, 2.0, seed) - 0.5
    v = ambient + (1 - ambient) * lam ** 1.3 + n * grain * 2
    ys, xs = np.mgrid[0:h, 0:w]
    rows = np.where(alpha.any(axis=1))[0]
    if rows.size:
        bottom = rows.max()
        v -= np.clip((ys - (bottom - 2)) / 3.0, 0, 1) * 0.25   # the foot sits in its own shade
    v = np.clip(v, 0, 1)
    rgb, _ = _quantise(v, pal, dither=dither)
    return rgb, v


def _poly_mask(w, h, pts):
    img = Image.new("L", (w, h), 0)
    from PIL import ImageDraw
    ImageDraw.Draw(img).polygon(pts, fill=255)
    return np.array(img) > 0


def _ellipse_mask(w, h, cx, cy, rx, ry):
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    return ((xs + 0.5 - cx) / rx) ** 2 + ((ys + 0.5 - cy) / ry) ** 2 <= 1.0


def _line(rgb, a, x0, y0, x1, y1, col, width=1.0):
    h, w = a.shape
    n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 2
    for t in np.linspace(0, 1, n):
        x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        for oy in range(-int(width // 2), int(width // 2) + 1):
            for ox in range(-int(width // 2), int(width // 2) + 1):
                xi, yi = int(round(x + ox)), int(round(y + oy))
                if 0 <= xi < w and 0 <= yi < h:
                    rgb[yi, xi] = col
                    a[yi, xi] = True


def _curve(x0, y0, dx, dy, bend, n=16):
    """Points along a quadratic arc from (x0, y0) reaching (dx, dy), bowed sideways by `bend`."""
    pts = []
    for t in np.linspace(0, 1, n):
        px = x0 + dx * t + bend * math.sin(t * math.pi) * (-dy / max(1e-3, math.hypot(dx, dy)))
        py = y0 + dy * t + bend * math.sin(t * math.pi) * (dx / max(1e-3, math.hypot(dx, dy)))
        pts.append((px, py))
    return pts


def _img(rgb, a, outline=True):
    if outline:
        rgb, a = _outline(rgb, a)
    return _to_image(rgb, a)


# ---------------------------------------------------------------- ferns + grasses
def fern(seed, w=30, h=20, pal=FERN):
    """A fern: fronds arching up and out from one crown, leaflets ticking off each side, the upper side lit."""
    rng = random.Random(seed)
    rgb, a = _empty(w, h)
    bx, by = w / 2.0, h - 2.0
    fronds = []
    n = rng.randint(7, 9)
    for k in range(n):
        u = (k + 0.5) / n * 2 - 1 + rng.uniform(-0.08, 0.08)
        length = rng.uniform(0.6, 1.0) * (h * 0.85 + abs(u) * w * 0.25)
        ang = math.radians(-90 + u * 78)
        dx, dy = math.cos(ang) * length, math.sin(ang) * length * 0.75
        fronds.append((abs(u), u, dx, dy))
    fronds.sort(key=lambda f: -f[0])   # outer fronds behind, upright ones in front
    pal_a = np.array(pal)
    for _, u, dx, dy in fronds:
        bend = 4.0 * (1 if u > 0 else -1) * (0.4 + abs(u))
        pts = _curve(bx, by, dx, dy + 6 * abs(u), bend, n=22)
        for i, (px, py) in enumerate(pts):
            t = i / (len(pts) - 1)
            leaf = (1 - t) * 3.2 + 0.6
            lit = 3 + (1 if u < 0 else 0) - (1 if t > 0.85 else 0)
            for side in (-1, 1):
                if i % 2 == 0 and t > 0.08:
                    lx = px + side * leaf * 0.9
                    ly = py - leaf * 0.35 + (0.6 if side > 0 else 0)
                    shade = lit + (1 if side < 0 else -1)
                    _line(rgb, a, px, py, lx, ly, tuple(pal_a[max(0, min(len(pal) - 1, shade))]))
            xi, yi = int(round(px)), int(round(py))
            if 0 <= xi < w and 0 <= yi < h:
                rgb[yi, xi] = pal_a[max(0, lit - 2)]
                a[yi, xi] = True
    return _img(rgb, a)


def grass_clump(seed, w=20, h=18, pal=GRASS, flowers=None, n=None):
    """A clump of long grass, blades curving out from the base and lit at the tips; optional flower heads
    [(ramp, count, size, height)] standing over them on thin stems."""
    rng = random.Random(seed)
    rgb, a = _empty(w, h)
    bx, by = w / 2.0, h - 1.0
    pal_a = np.array(pal)
    blades = []
    for k in range(n or rng.randint(12, 16)):
        u = rng.uniform(-1, 1)
        length = rng.uniform(0.45, 0.95) * h
        blades.append((abs(u), u, length))
    blades.sort(key=lambda b: -b[0])
    for _, u, length in blades:
        pts = _curve(bx + u * 3, by, u * w * 0.42, -length, u * 3 + rng.uniform(-1.5, 1.5), n=int(length) + 4)
        for i, (px, py) in enumerate(pts):
            t = i / (len(pts) - 1)
            shade = 1 + int(t * 4.2) + (1 if u < -0.2 else 0) - (1 if u > 0.5 else 0)
            xi, yi = int(round(px)), int(round(py))
            if 0 <= xi < w and 0 <= yi < h:
                rgb[yi, xi] = pal_a[max(0, min(len(pal) - 1, shade))]
                a[yi, xi] = True
    if flowers:
        for fr, count, size, hgt in flowers:
            fa = np.array(fr)
            for _ in range(count):
                fx = bx + rng.uniform(-w * 0.36, w * 0.36)
                fy = by - h * rng.uniform(hgt * 0.75, hgt)
                _line(rgb, a, fx, fy, bx + (fx - bx) * 0.4, by - 2, tuple(pal_a[2]))
                for oy in range(-size, size + 1):
                    for ox in range(-size, size + 1):
                        if ox * ox + oy * oy <= size * size + 0.5:
                            xi, yi = int(round(fx + ox)), int(round(fy + oy))
                            if 0 <= xi < w and 0 <= yi < h:
                                k = 3 - (1 if ox > 0 or oy > 0 else 0) + (1 if ox < 0 and oy < 0 else 0)
                                rgb[yi, xi] = fa[max(0, min(len(fr) - 1, k))]
                                a[yi, xi] = True
                if size >= 1 and fr is WHITE:   # a daisy's golden eye
                    xi, yi = int(round(fx)), int(round(fy))
                    if 0 <= xi < w and 0 <= yi < h:
                        rgb[yi, xi] = YELLOW[3]
    return _img(rgb, a)


def foxglove(seed, w=18, h=30):
    """Tall foxglove spikes: a rosette of broad leaves, two or three stems hung with bells that shrink to buds."""
    rng = random.Random(seed)
    base = grass_clump(seed, w, 10, pal=FERN, n=9)
    rgb, a = _empty(w, h)
    b = np.array(base)
    a[h - 10:, :] = b[..., 3] > 0
    rgb[h - 10:, :] = b[..., :3]
    pal_a = np.array(PINK)
    for k in range(rng.randint(2, 3)):
        sx = w / 2 + (k - 1) * 4 + rng.uniform(-1, 1)
        top = rng.uniform(1, 6)
        _line(rgb, a, sx, h - 5, sx + rng.uniform(-1, 1), top, tuple(FERN[2]))
        for j, y in enumerate(np.arange(h - 9, top, -2.2)):
            t = (h - 9 - y) / max(1, h - 9 - top)
            size = 2 if t < 0.65 else 1
            side = 1 if j % 2 == 0 else -1
            for oy in range(size):
                for ox in range(size + 1):
                    xi, yi = int(round(sx + side * (ox + 0.5))), int(round(y + oy))
                    if 0 <= xi < w and 0 <= yi < h:
                        rgb[yi, xi] = pal_a[min(4, 2 + (1 if side < 0 else 0) + (1 if oy == 0 else 0) - (1 if t > 0.8 else 0))]
                        a[yi, xi] = True
    return _img(rgb, a)


def bluebells(seed, w=20, h=16):
    rng = random.Random(seed)
    rgb, a = _empty(w, h)
    base = np.array(grass_clump(seed, w, h - 3, pal=GRASS, n=10))
    a[3:, :] = base[..., 3] > 0
    rgb[3:, :] = base[..., :3]
    pal_a = np.array(BLUE)
    for k in range(rng.randint(3, 4)):
        sx = w / 2 + rng.uniform(-6, 6)
        side = 1 if sx > w / 2 else -1
        pts = _curve(w / 2, h - 2, side * rng.uniform(4, 7), -h + rng.uniform(2, 4), side * 3, n=18)
        for (px, py) in pts:
            xi, yi = int(round(px)), int(round(py))
            if 0 <= xi < w and 0 <= yi < h:
                rgb[yi, xi] = GRASS[2]
                a[yi, xi] = True
        for j in range(4):
            px, py = pts[-1 - j * 3]
            for dy in (1, 2):
                xi, yi = int(round(px + side)), int(round(py + dy))
                if 0 <= xi < w and 0 <= yi < h:
                    rgb[yi, xi] = pal_a[3 if dy == 1 else 2]
                    a[yi, xi] = True
    return _img(rgb, a)


# ---------------------------------------------------------------- bushes
def bush(seed, w=34, h=26, kind="beech", flecks=None, n=16):
    rng = random.Random(seed)
    cx, cy, rx, ry = w / 2.0, h * 0.55, w * 0.44, h * 0.4
    clumps = _crown_clumps(rng, cx, cy, rx, ry, n, 3.5, 7.5, flat_bottom=0.1)
    rgb, a = paint_crown(w, h, clumps, FOLIAGE[kind], seed, leaf=2.4, crown=(cx, cy, rx, ry), flecks=flecks, fringe=1.0)
    return _to_image(rgb, a)


# ---------------------------------------------------------------- mushrooms
def mushrooms(seed, w=20, h=14, cap=CAP_RED, spots=True, n=None, big=4.6):
    rng = random.Random(seed)
    rgb, a = _empty(w, h)
    shrooms = []
    for k in range(n or rng.randint(3, 4)):
        size = rng.uniform(2.2, 4.2) * big / 4.6 if k else big
        x = w / 2 + (rng.uniform(-w * 0.32, w * 0.32) if k else rng.uniform(-1, 1))
        stem = size * rng.uniform(1.1, 1.6)
        shrooms.append((x, size, stem, h - 1 - rng.uniform(0, 2.5) * (1 if k else 0)))
    shrooms.sort(key=lambda s: s[3])
    for (x, size, stem, foot) in shrooms:
        srgb, sa = _empty(w, h)
        sm = (np.abs(np.mgrid[0:h, 0:w][1] + 0.5 - x) <= max(0.8, size * 0.32)) & (np.mgrid[0:h, 0:w][0] >= foot - stem) & (np.mgrid[0:h, 0:w][0] <= foot)
        cm = _ellipse_mask(w, h, x, foot - stem, size, size * 0.62) & (np.mgrid[0:h, 0:w][0] <= foot - stem + size * 0.25)
        stem_rgb, _ = shade_volume(sm, STEM, seed + int(x * 7), bulge=1.5, grain=0.05)
        cap_rgb, cv = shade_volume(cm, cap, seed + int(x * 11), bulge=2.5, grain=0.04)
        srgb[sm] = stem_rgb[sm]
        srgb[cm] = cap_rgb[cm]
        if spots:
            sp = cm & (np.random.default_rng(seed + int(x)).random((h, w)) < 0.16) & (cv > 0.3)
            srgb[sp] = WHITE[3]
        # the gills: a dark line under the cap's rim
        yy = int(round(foot - stem + size * 0.25))
        if 0 <= yy < h:
            gm = cm[yy - 1] if yy - 1 >= 0 else cm[yy]
            srgb[yy][gm] = darker(cap[0], 0.2) if yy < h else srgb[yy][gm]
            sa[yy] |= gm
        sa |= sm | cm
        srgb, sa = _outline(srgb, sa)
        rgb[sa] = srgb[sa]
        a |= sa
    return _to_image(rgb, a)


# ---------------------------------------------------------------- stones
def _rock_outline(rng, w, h, cx, base_y, rx, ry, k=9):
    pts = []
    for i in range(k):
        t = i / k * math.tau
        r = 1.0 + rng.uniform(-0.12, 0.1)
        x = cx + math.cos(t) * rx * r
        y = base_y - ry + math.sin(t) * ry * r
        y = min(y, base_y)   # a flat bed where it sits in the earth
        pts.append((x, y))
    return pts


def rock(seed, w=26, h=18, mossy=0.5, n=1):
    """A stone (or a little heap of them) bedded in the ground, lichen on the lit side, moss over the top."""
    rng = random.Random(seed)
    rgb, a = _empty(w, h)
    stones = []
    for k in range(n):
        if k == 0:
            stones.append((w / 2, h - 1, w * 0.42, h * 0.5))
        else:
            side = -1 if k % 2 else 1
            stones.append((w / 2 + side * w * rng.uniform(0.25, 0.34), h - 1, w * rng.uniform(0.16, 0.24), h * rng.uniform(0.24, 0.34)))
    stones.sort(key=lambda s: -s[3])
    for (cx, by, rx, ry) in stones:
        m = _poly_mask(w, h, _rock_outline(rng, w, h, cx, by, rx, ry))
        srgb, sv = shade_volume(m, STONE, seed + int(cx), bulge=max(2.5, ry * 0.7), grain=0.12, flat_top=ry * 0.55)
        if mossy > 0:
            mn = _value_noise(w, h, 3.0, seed + int(cx) + 5)
            ys = np.mgrid[0:h, 0:w][0]
            topness = np.clip((by - ry * 2 + ry * 1.4 - ys) / (ry * 1.2), 0, 1)
            mm = m & (mn * 0.9 + topness * 0.7 > 1.15 - mossy * 0.6)
            mrgb, _ = _quantise(np.clip(sv * 0.9 + 0.15, 0, 1), MOSS, dither=0.4)
            srgb[mm] = mrgb[mm]
        sa = m
        srgb, sa = _outline(srgb, sa)
        rgb[sa] = srgb[sa]
        a |= sa
    return _to_image(rgb, a)


# ---------------------------------------------------------------- wood
def log(seed, w=56, h=20, mossy=0.6, hollow=False):
    """A fallen log lying across the view: a long barked cylinder, a pale cut end with rings at the left,
    moss along its back and a sprig of fern."""
    rng = random.Random(seed)
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    r = h * 0.38
    cy = h - 1 - r
    x0, x1 = 6.0, w - 4.0
    body = (xs >= x0) & (xs <= x1) & (np.abs(ys + 0.5 - cy) <= r * (1 - 0.05 * np.sin(xs * 0.3)))
    # rounded far end
    body |= ((xs + 0.5 - x1) ** 2 / (r * 0.5) ** 2 + (ys + 0.5 - cy) ** 2 / r ** 2 <= 1)
    q = np.clip((ys + 0.5 - cy) / r, -1, 1)
    lam = np.clip(-q * LIGHT[1] * 1.2 + np.sqrt(1 - q * q) * LIGHT[2], 0, 1)
    n = _value_noise(w, h, 2.0, seed)
    furrow = np.sin(ys * 2.6 + n * 5.0) > 0.5
    v = 0.12 + 0.8 * lam ** 1.2 + (n - 0.5) * 0.3 - furrow * 0.15
    rgb, _ = _quantise(np.clip(v, 0, 1), BARK["oak"], dither=0.4)
    a = body.copy()
    # moss on its back
    mn = _value_noise(w, h, 3.5, seed + 3)
    mm = body & (q < -0.15) & (mn > 0.62 - mossy * 0.35)
    mrgb, _ = _quantise(np.clip(lam * 0.9 + 0.1 + (mn - 0.5) * 0.5, 0, 1), MOSS, dither=0.4)
    rgb[mm] = mrgb[mm]
    # the cut end, facing us at the left
    end = ((xs + 0.5 - x0) ** 2 / (r * 0.62) ** 2 + (ys + 0.5 - cy) ** 2 / r ** 2 <= 1)
    dd = np.sqrt(((xs + 0.5 - x0) / 0.62) ** 2 + (ys + 0.5 - cy) ** 2)
    ringv = 0.55 + 0.25 * np.sin(dd * 1.9) - (dd / r) * 0.2
    wood = ramp("6a4a30", "8c6a46", "ae8c60", "ccae80", "e2cca0")
    ergb, _ = _quantise(np.clip(ringv, 0, 1), wood, dither=0.2)
    if hollow:
        hole = dd < r * 0.55
        ergb[hole] = (24, 18, 18)
        ergb[hole & (ys + 0.5 > cy + r * 0.15)] = (40, 30, 26)
    rgb[end] = ergb[end]
    a |= end
    rgb, a = _outline(rgb, a)
    img = _to_image(rgb, a)
    # a sprig of fern growing up behind it
    if mossy > 0.3:
        f = fern(seed + 9, 18, 12)
        out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        out.alpha_composite(f.crop((0, 0, 18, 12)), (int(w * 0.55), 0))
        out.alpha_composite(img)
        img = out
    return img


def stump(seed, w=24, h=20):
    rng = random.Random(seed)
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    cx, top, r = w / 2.0, h * 0.42, w * 0.32
    ry = r * 0.45
    side = (np.abs(xs + 0.5 - cx) <= r) & (ys + 0.5 >= top) & (ys + 0.5 <= h - 3)
    side |= ((xs + 0.5 - cx) / r) ** 2 + ((ys + 0.5 - (h - 3)) / ry) ** 2 <= 1
    rgb_b, a = _empty(w, h)
    q = np.clip((xs + 0.5 - cx) / r, -1, 1)
    lam = np.clip(q * LIGHT[0] + np.sqrt(1 - q * q) * LIGHT[2], 0, 1)
    n = _value_noise(w, h, 2.0, seed)
    furrow = np.sin(xs * 1.9 + n * 4) > 0.55
    v = 0.15 + 0.8 * lam ** 1.2 + (n - 0.5) * 0.3 - furrow * 0.15
    rgb, _ = _quantise(np.clip(v, 0, 1), BARK["oak"], dither=0.4)
    a = side.copy()
    # roots
    for sx in (-1, 1):
        rm = ((xs + 0.5 - (cx + sx * r * 1.05)) / (r * 0.55)) ** 2 + ((ys + 0.5 - (h - 2.5)) / 2.0) ** 2 <= 1
        rgb[rm & ~a] = BARK["oak"][2 if sx < 0 else 1]
        a |= rm
    topm = ((xs + 0.5 - cx) / r) ** 2 + ((ys + 0.5 - top) / ry) ** 2 <= 1
    dd = np.sqrt(((xs + 0.5 - cx)) ** 2 + ((ys + 0.5 - top) / 0.45) ** 2)
    wood = ramp("6a4a30", "8c6a46", "ae8c60", "ccae80", "e2cca0")
    trgb, _ = _quantise(np.clip(0.62 + 0.2 * np.sin(dd * 1.6) - dd / r * 0.25, 0, 1), wood, dither=0.2)
    rgb[topm] = trgb[topm]
    a |= topm
    mn = _value_noise(w, h, 3.0, seed + 4)
    mm = side & ~topm & (mn > 0.55) & (q > -0.3)
    mrgb, _ = _quantise(np.clip(0.4 + (mn - 0.5), 0, 1), MOSS, dither=0.4)
    rgb[mm] = mrgb[mm]
    return _img(rgb, a)


def reeds(seed, w=18, h=26, cattails=True):
    rng = random.Random(seed)
    rgb, a = _empty(w, h)
    pal_a = np.array(REED)
    for k in range(rng.randint(9, 12)):
        u = rng.uniform(-1, 1)
        length = rng.uniform(0.5, 1.0) * (h - 2)
        x0 = w / 2 + u * 3
        pts = _curve(x0, h - 1, u * 4, -length, u * 2.5, n=int(length) + 3)
        for i, (px, py) in enumerate(pts):
            t = i / (len(pts) - 1)
            xi, yi = int(round(px)), int(round(py))
            if 0 <= xi < w and 0 <= yi < h:
                rgb[yi, xi] = pal_a[min(4, 1 + int(t * 3.5) + (1 if u < 0 else 0))]
                a[yi, xi] = True
    if cattails:
        ca = np.array(CATTAIL)
        for k in range(rng.randint(2, 3)):
            x = w / 2 + rng.uniform(-4, 4)
            top = rng.uniform(1, 5)
            _line(rgb, a, x, h - 3, x + rng.uniform(-1, 1), top, tuple(REED[2]))
            for yy in range(int(top) + 2, int(top) + 7):
                for xx in (int(round(x)), int(round(x)) + 1):
                    if 0 <= xx < w and 0 <= yy < h:
                        rgb[yy, xx] = ca[3 if xx == int(round(x)) else 1]
                        a[yy, xx] = True
    return _img(rgb, a)


UNDERSTORY = {
    "fern_a": lambda: fern(31),
    "fern_b": lambda: fern(32, 34, 22),
    "fern_c": lambda: fern(33, 24, 16),
    "grass_a": lambda: grass_clump(41),
    "grass_b": lambda: grass_clump(42, 24, 20),
    "grass_c": lambda: grass_clump(43, 16, 14),
    "daisies": lambda: grass_clump(51, 22, 14, flowers=[(WHITE, 6, 1, 0.9)]),
    "buttercups": lambda: grass_clump(52, 20, 14, flowers=[(YELLOW, 6, 1, 0.95)]),
    "campion": lambda: grass_clump(53, 20, 18, flowers=[(PINK, 5, 1, 0.95)]),
    "meadow_mix": lambda: grass_clump(54, 26, 18, flowers=[(WHITE, 3, 1, 0.8), (YELLOW, 3, 1, 0.9), (PINK, 2, 1, 1.0)]),
    "foxglove": lambda: foxglove(55),
    "bluebells": lambda: bluebells(56),
    "bush_a": lambda: bush(61),
    "bush_b": lambda: bush(62, 40, 28, kind="oak", n=20),
    "bush_c": lambda: bush(63, 28, 20, kind="birch", n=12),
    "bush_berry": lambda: bush(64, 34, 26, kind="hawthorn", flecks=(BERRY, 0.22)),
    "bush_bloom": lambda: bush(65, 34, 26, kind="hawthorn", flecks=(PINK, 0.3)),
    "mushrooms_red": lambda: mushrooms(71),
    "mushrooms_tan": lambda: mushrooms(72, cap=CAP_TAN, spots=False),
    "rock_a": lambda: rock(81),
    "rock_b": lambda: rock(82, 20, 14, mossy=0.2),
    "boulder": lambda: rock(83, 44, 30, mossy=0.7),
    "rocks": lambda: rock(84, 34, 18, mossy=0.4, n=3),
    "log": lambda: log(91),
    "log_b": lambda: log(92, 46, 18, mossy=0.9),
    "stump": lambda: stump(93),
    "reeds": lambda: reeds(94),
    "reeds_b": lambda: reeds(95, 14, 20, cattails=False),
}


def preview_sheet(path, items, scale=4, bg=(104, 140, 76, 255)):
    imgs = [fn() for fn in items]
    pad = 6
    W = sum(i.width + pad for i in imgs) + pad
    H = max(i.height for i in imgs) + pad * 2
    out = Image.new("RGBA", (W, H), bg)
    x = pad
    for i in imgs:
        out.alpha_composite(i, (x, H - pad - i.height))
        x += i.width + pad
    out.resize((W * scale, H * scale), Image.NEAREST).save(path)


# ---------------------------------------------------------------- props (the Vale's own, upright)
IRON = ramp("1a1a20", "2a2a32", "3c3c46", "56565e", "74747a")
GLASS_WARM = ramp("b05a1e", "e08a2a", "f6b648", "ffd87a", "fff2c0")
CRYSTAL = ramp("1e4a52", "2a6a6e", "3e928c", "62bcaa", "9ee0c8", "e0fff0")


def _plank(rgb, a, x0, y0, x1, y1, pal, lit_top=True):
    """A rectangle of wood with grain along x, lit on its top edge."""
    h, w = a.shape
    n = _value_noise(w, h, 2.0, x0 * 13 + y0 * 7)
    for y in range(int(y0), int(y1) + 1):
        for x in range(int(x0), int(x1) + 1):
            if 0 <= x < w and 0 <= y < h:
                v = 0.5 + (n[y, x] - 0.5) * 0.5 + (0.25 if (lit_top and y == int(y0)) else 0) - (0.25 if y == int(y1) else 0)
                v += 0.08 * math.sin(x * 0.9 + y * 3.1)
                rgb[y, x] = pal[max(0, min(len(pal) - 1, int(v * (len(pal) - 1) + 0.5)))]
                a[y, x] = True


def _post(rgb, a, x0, x1, y0, y1, pal):
    """A square post, lit on its left face, shadowed on its right."""
    h, w = a.shape
    n = _value_noise(w, h, 2.0, int(x0 * 31 + y1))
    for y in range(int(y0), int(y1) + 1):
        for x in range(int(x0), int(x1) + 1):
            if 0 <= x < w and 0 <= y < h:
                t = (x - x0) / max(1, x1 - x0)
                v = 0.72 - t * 0.5 + (n[y, x] - 0.5) * 0.35 + (0.12 if y == int(y0) else 0)
                rgb[y, x] = pal[max(0, min(len(pal) - 1, int(v * (len(pal) - 1) + 0.5)))]
                a[y, x] = True


def _paste(img, part, x, y):
    img.alpha_composite(part, (int(x), int(y)))
    return img


def _tuft_at(img, seed, x, y, w=12, h=8):
    g = grass_clump(seed, w, h, n=7)
    return _paste(img, g, x - w / 2, y - h + 1)


def p_signpost():
    w, h = 30, 36
    rgb, a = _empty(w, h)
    _post(rgb, a, 13, 16, 4, h - 2, WOOD)
    # two arms: one pointing left (toward the gate), one right, carved with notches
    for (y, x0, x1, tip) in ((7, 3, 26, 1), (14, 5, 27, -1)):
        _plank(rgb, a, x0, y, x1, y + 4, WOOD)
        tx = x1 + 1 if tip > 0 else x0 - 1
        for k in range(3):
            yy = y + 1 + k if k < 2 else y + 2
            xx = tx + (k if k < 2 else 0) * tip if False else tx
        # pointed ends
        if tip > 0:
            for k, (dx, dy) in enumerate(((1, 1), (1, 2), (1, 3), (2, 2))):
                rgb[y + dy, x1 + dx] = WOOD[3 if dy < 3 else 2]
                a[y + dy, x1 + dx] = True
        else:
            for (dx, dy) in ((-1, 1), (-1, 2), (-1, 3), (-2, 2)):
                rgb[y + dy, x0 + dx] = WOOD[3 if dy < 3 else 2]
                a[y + dy, x0 + dx] = True
        for k in range(4):   # the carved lettering, worn to notches
            xx = x0 + 3 + k * 4 + (1 if k % 2 else 0)
            rgb[y + 2, xx] = WOOD[1]
            rgb[y + 2, xx + 1] = WOOD[1]
    # a cap on the post
    _plank(rgb, a, 12, 2, 17, 3, WOOD)
    img = _img(rgb, a)
    _tuft_at(img, 101, 15, h - 1, 16, 9)
    return img


def p_dig_mound():
    w, h = 26, 14
    m = _ellipse_mask(w, h, w / 2, h - 3.5, w * 0.44, h * 0.42) | _ellipse_mask(w, h, w / 2 - 3, h - 2.5, w * 0.3, h * 0.36)
    rgb, v = shade_volume(m, EARTH, 7, bulge=5.0, grain=0.18)
    rng = random.Random(7)
    for _ in range(9):   # crumbs and little stones in the turned earth
        x, y = rng.randrange(3, w - 3), rng.randrange(3, h - 2)
        if m[y, x]:
            rgb[y, x] = EARTH[4] if rng.random() < 0.6 else STONE[4]
    return _img(rgb, m)


def p_berry_bush():
    return bush(64, 40, 32, kind="hawthorn", flecks=(BERRY, 0.26), n=22)


def p_chime_stone():
    """A standing stone, worn smooth, with a ring of grooves cut round it; lichen on its lit face."""
    w, h = 22, 34
    pts = [(5, h - 1), (4, 18), (5, 9), (8, 3), (12, 1), (16, 4), (18, 11), (18, 22), (17, h - 1)]
    m = _poly_mask(w, h, pts)
    rgb, v = shade_volume(m, STONE, 9, bulge=5.0, grain=0.1)
    for gy in (12, 16, 20):
        for x in range(w):
            if m[gy, x] and m[gy, max(0, x - 1)] and m[gy, min(w - 1, x + 1)]:
                rgb[gy, x] = STONE[1]
                if gy + 1 < h and m[gy + 1, x]:
                    rgb[gy + 1, x] = STONE[4] if x < w / 2 else STONE[3]
    ln = _value_noise(w, h, 2.5, 19)
    lic = m & (ln > 0.66) & (v > 0.45)
    rgb[lic] = ramp("8c9a6c")[0]
    img = _img(rgb, m)
    _tuft_at(img, 102, 8, h - 1, 12, 7)
    _tuft_at(img, 103, 16, h - 1, 10, 6)
    return img


def p_mushrooms():
    w, h = 46, 22
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pos = []
    for k in range(8):
        t = k / 8 * math.tau + 0.3
        pos.append((w / 2 + math.cos(t) * w * 0.38, h * 0.52 + math.sin(t) * h * 0.3, k))
    pos.sort(key=lambda p: p[1])
    for (x, y, k) in pos:
        r = random.Random(k)
        mm = mushrooms(200 + k, 10, 9, n=1, big=r.uniform(2.4, 3.4))
        img.alpha_composite(mm, (int(x - 5), int(y - 7)))
    return img


def p_crystal():
    """A cluster of sea-green crystal grown out of a mossy stone; each facet flat-shaded by how it faces the light."""
    w, h = 26, 34
    base = rock(110, w, 12, mossy=0.8)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rgb, a = _empty(w, h)
    shards = [(13, h - 6, 3.6, 24, -0.1), (8, h - 6, 2.6, 15, -0.45), (18, h - 5, 2.8, 14, 0.4), (11, h - 5, 2.0, 9, -0.7)]
    for (x, y, r, length, lean) in sorted(shards, key=lambda s: -s[3]):
        tipx, tipy = x + lean * length, y - length
        left = [(x - r, y), (x - r + lean * length * 0.75, y - length * 0.75), (tipx, tipy), (x + lean * length * 0.5, y - length * 0.5 + 1), (x, y + 1)]
        right = [(x, y + 1), (x + lean * length * 0.5, y - length * 0.5 + 1), (tipx, tipy), (x + r + lean * length * 0.75, y - length * 0.75), (x + r, y)]
        for poly, shade in ((left, 4), (right, 2)):
            m = _poly_mask(w, h, poly)
            rgb[m] = CRYSTAL[shade]
            a |= m
        # a bright edge down its spine
        _line(rgb, a, x, y, tipx, tipy, CRYSTAL[5])
    rgb, a = _outline(rgb, a)
    img.alpha_composite(_to_image(rgb, a))
    img.alpha_composite(base, (0, h - 12))
    return img


def p_lantern():
    """The common fire: a big iron lantern hung from a crooked wooden post, its glass glowing warm."""
    w, h = 26, 46
    rgb, a = _empty(w, h)
    _post(rgb, a, 7, 10, 6, h - 2, WOOD)
    _plank(rgb, a, 7, 5, 21, 7, WOOD)            # the arm it hangs from
    _line(rgb, a, 10, 12, 16, 7, WOOD[2])         # a brace
    _line(rgb, a, 19, 8, 19, 11, IRON[1])         # the hook
    # the lantern: a roof, a glass body in an iron frame, a foot
    for y, half, col in ((12, 2, IRON[3]), (13, 3, IRON[2]), (14, 4, IRON[1])):
        for x in range(19 - half, 19 + half + 1):
            rgb[y, x] = col
            a[y, x] = True
    for y in range(15, 25):
        for x in range(15, 24):
            edge = x in (15, 23) or y in (15, 24) or x == 19
            if edge:
                rgb[y, x] = IRON[2] if x < 19 else IRON[1]
            else:
                t = abs(x - 19) / 4 + abs(y - 20) / 6
                rgb[y, x] = GLASS_WARM[max(0, 4 - int(t * 4))]
            a[y, x] = True
    for x in range(16, 23):
        rgb[25, x] = IRON[1]
        a[25, x] = True
    img = _img(rgb, a)
    stones = rock(111, 18, 9, mossy=0.5, n=3)
    img.alpha_composite(stones, (0, h - 9))
    _tuft_at(img, 104, 18, h - 1, 12, 7)
    return img


def p_bench():
    """A weathered plank bench with a back, seen from the front and a little above."""
    w, h = 38, 26
    rgb, a = _empty(w, h)
    for x0 in (4, 32):            # back legs, then the back rail
        _post(rgb, a, x0, x0 + 2, 3, 16, WOOD)
    _plank(rgb, a, 3, 4, 34, 6, WOOD)
    _plank(rgb, a, 3, 8, 34, 10, WOOD)
    _plank(rgb, a, 2, 14, 35, 17, WOOD)          # the seat, a little in front
    for x0 in (4, 31):
        _post(rgb, a, x0, x0 + 2, 18, h - 2, WOOD)
    # moss in the corners of the seat
    for (x, y) in ((3, 14), (4, 14), (34, 15), (33, 14)):
        rgb[y, x] = MOSS[3]
    img = _img(rgb, a)
    _tuft_at(img, 105, 6, h - 1, 10, 7)
    _tuft_at(img, 106, 33, h - 1, 10, 6)
    return img


def p_log():
    return log(120, 58, 22, mossy=0.8, hollow=True)


def p_wildflowers():
    return grass_clump(121, 34, 20, flowers=[(PINK, 6, 1, 0.9), (WHITE, 4, 1, 0.8), (YELLOW, 3, 1, 0.95)], n=18)


def p_basin():
    """A quiet stone basin on a squat foot, brim-full of still water that holds the sky."""
    w, h = 30, 24
    foot = _poly_mask(w, h, [(10, h - 1), (11, 13), (19, 13), (20, h - 1)])
    bowl = _ellipse_mask(w, h, w / 2, 10, 13, 7) & (np.mgrid[0:h, 0:w][0] >= 6)
    bowl |= _ellipse_mask(w, h, w / 2, 7, 13, 4)
    rgb, v = shade_volume(foot | bowl, STONE, 12, bulge=4.0, grain=0.1)
    water = _ellipse_mask(w, h, w / 2, 7, 10.5, 2.6)
    wv = np.clip(0.75 - (np.mgrid[0:h, 0:w][1] - w / 2) / 20.0, 0, 1)
    wrgb, _ = _quantise(wv, WATER, dither=0.3)
    rgb[water] = wrgb[water]
    rgb[6, 11:14] = WATER[5]
    a = foot | bowl
    mn = _value_noise(w, h, 2.5, 13)
    mm = a & ~water & (mn > 0.62)
    rgb[mm] = MOSS[3]
    img = _img(rgb, a)
    _tuft_at(img, 107, 9, h - 1, 10, 6)
    _tuft_at(img, 108, 21, h - 1, 10, 7)
    return img


def p_rubble_pile():
    """A fallen stone, half-sunk and furred with moss along its edges."""
    w, h = 40, 18
    m = _poly_mask(w, h, [(3, h - 1), (5, 8), (12, 4), (30, 3), (37, 7), (38, h - 1)])
    rgb, v = shade_volume(m, STONE, 14, bulge=4.0, grain=0.12, flat_top=3.0)
    mn = _value_noise(w, h, 3.0, 15)
    d = _dist_in(m)
    mm = m & ((d < 2.5) | (mn > 0.6))
    mrgb, _ = _quantise(np.clip(v * 0.8 + 0.2, 0, 1), MOSS, dither=0.4)
    rgb[mm] = mrgb[mm]
    img = _img(rgb, m)
    for x in (6, 18, 33):
        _tuft_at(img, 109 + x, x, h - 1, 10, 6)
    return img


def p_carving():
    """The stone rolled over: two figures cut into its face, a tall one and a low one at its heel."""
    w, h = 40, 18
    m = _poly_mask(w, h, [(3, h - 1), (5, 8), (12, 4), (30, 3), (37, 7), (38, h - 1)])
    rgb, v = shade_volume(m, STONE, 16, bulge=4.0, grain=0.08, flat_top=3.0)
    cut = STONE[1]
    for (x, y) in [(15, 6), (15, 7), (15, 8), (15, 9), (15, 10), (14, 11), (16, 11), (14, 8), (16, 8), (15, 5),
                   (21, 10), (22, 9), (23, 9), (24, 9), (24, 10), (21, 11), (24, 11), (25, 8)]:
        rgb[y, x] = cut
        rgb[y + 1, x] = STONE[4]
    return _img(rgb, m)


def p_broken_pillar():
    """A fluted column broken off short and leaning, ivy climbing its shaded side."""
    w, h = 26, 48
    lean = 0.14
    rgb, a = _empty(w, h)
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    cx = 11 + (h - 1 - ys) * lean
    body = (np.abs(xs + 0.5 - cx) <= 5.0) & (ys >= 8) & (ys <= h - 5)
    top_edge = 8 + np.clip(np.sin(xs * 1.3) * 2 + (xs - cx) * 0.5, -3, 3)
    body &= ys >= top_edge
    q = np.clip((xs + 0.5 - cx) / 5.0, -1, 1)
    flute = np.cos(q * math.pi * 2.5) > 0.4
    v = 0.6 - q * 0.38 - flute * 0.12 + (_value_noise(w, h, 2, 17) - 0.5) * 0.25
    prgb, _ = _quantise(np.clip(v, 0, 1), STONE, dither=0.3)
    rgb[body] = prgb[body]
    a |= body
    base = (np.abs(xs + 0.5 - 11) <= 8) & (ys > h - 6) & (ys <= h - 1)
    brgb, _ = shade_volume(base, STONE, 18, bulge=2.5)
    rgb[base] = brgb[base]
    a |= base
    ivy = body & (q > 0.1) & (_value_noise(w, h, 2.5, 19) > 0.5) & (ys > 16)
    irgb, _ = _quantise(np.clip(0.3 + (_value_noise(w, h, 1.5, 20) - 0.5), 0, 1), FOLIAGE["oak"], dither=0.4)
    rgb[ivy] = irgb[ivy]
    img = _img(rgb, a)
    _tuft_at(img, 110, 5, h - 1, 10, 6)
    _tuft_at(img, 111, 19, h - 1, 12, 7)
    return img


def p_rod_post():
    """The weathered post at the pond's edge; the starter rod rests across its top (FishingDirector draws it)."""
    w, h = 14, 28
    rgb, a = _empty(w, h)
    _post(rgb, a, 5, 8, 4, h - 2, WOOD)
    _plank(rgb, a, 4, 3, 9, 4, WOOD)
    for (x, y) in ((10, 8), (11, 8), (11, 9), (11, 10), (10, 11)):   # the worn iron hook
        rgb[y, x] = IRON[3]
        a[y, x] = True
    img = _img(rgb, a)
    _tuft_at(img, 112, 7, h - 1, 12, 6)
    return img


PROPS = {
    "signpost": p_signpost,
    "dig_mound": p_dig_mound,
    "berry_bush": p_berry_bush,
    "chime_stone": p_chime_stone,
    "mushrooms": p_mushrooms,
    "crystal": p_crystal,
    "lantern": p_lantern,
    "bench": p_bench,
    "log": p_log,
    "wildflowers": p_wildflowers,
    "basin": p_basin,
    "rubble_pile": p_rubble_pile,
    "carving": p_carving,
    "broken_pillar": p_broken_pillar,
    "rod_post": p_rod_post,
}


# ================================================================ GROUND
# Terrain tiles in the shader's format (tools/pixelart/ground.py): R = a shade ROLE 0..3, G = 255 where a
# meadow flower ACCENT sits. Seamless: every mark wraps at the tile edge. Only fine grain lives here; the
# broad light/dark swells come from the shader's world-space noise.
TILE = 128
KINDS = ["grass", "lush", "meadow", "dirt", "sand"]   # grass, moss, sunny meadow, leaf-litter forest floor, shore


def _wrap_stamp(g, pts, x0, y0, acc=None):
    for dx, dy, s in pts:
        x, y = (x0 + dx) % TILE, (y0 + dy) % TILE
        g[y, x] = s
        if acc is not None:
            acc[y, x] = 1


def _periodic_noise(seed, freqs=(2, 3, 5), amp=(1.0, 0.6, 0.35)):
    """Smooth noise that tiles exactly: a sum of integer-frequency waves across the tile."""
    rng = np.random.default_rng(seed)
    ys, xs = np.mgrid[0:TILE, 0:TILE].astype(float) / TILE * math.tau
    out = np.zeros((TILE, TILE))
    for f, a in zip(freqs, amp):
        for _ in range(3):
            kx, ky = rng.integers(-f, f + 1), rng.integers(-f, f + 1)
            if kx == 0 and ky == 0:
                kx = f
            out += a * np.sin(kx * xs + ky * ys + rng.random() * math.tau)
    out -= out.min()
    return out / max(out.max(), 1e-6)


def _terrain(kind):
    rng = random.Random("vale-ground-" + kind)
    g = np.full((TILE, TILE), 2, dtype=int)
    acc = np.zeros((TILE, TILE), dtype=int)
    soft = _periodic_noise(hash(kind) % 1000)
    if kind in ("grass", "meadow", "lush"):
        # a sward: thousands of short blades, each a dark root and a lit tip, leaning a little with the wind
        n = {"grass": 1500, "meadow": 1100, "lush": 700}[kind]
        for _ in range(n):
            x, y = rng.randrange(TILE), rng.randrange(TILE)
            lean = rng.choice((-1, 0, 0, 1))
            tall = rng.random() < 0.5
            pts = [(0, 0, 1), (lean, -1, 2)]
            if tall:
                pts.append((lean, -2, 3 if soft[y, x] > 0.35 else 2))
            else:
                pts[-1] = (lean, -1, 3 if soft[y, x] > 0.5 else 2)
            _wrap_stamp(g, pts, x, y)
        for _ in range(260 if kind != "lush" else 120):   # deep gaps between the blades
            _wrap_stamp(g, [(0, 0, 0)], rng.randrange(TILE), rng.randrange(TILE))
        if kind == "lush":
            # moss and clover: soft round cushions, lit on their upper left
            for _ in range(170):
                x, y = rng.randrange(TILE), rng.randrange(TILE)
                _wrap_stamp(g, [(-1, 0, 2), (0, -1, 3), (0, 0, 3), (1, 0, 2), (0, 1, 1), (1, 1, 1), (-1, 1, 1)], x, y)
        if kind == "meadow":
            for _ in range(150):
                x, y = rng.randrange(TILE), rng.randrange(TILE)
                if rng.random() < 0.5:
                    _wrap_stamp(g, [(0, 0, 3)], x, y, acc)
                else:
                    _wrap_stamp(g, [(0, -1, 3), (-1, 0, 3), (1, 0, 3), (0, 0, 3), (0, 1, 0)], x, y, acc)
                    acc[(y + 1) % TILE, x] = 0
    elif kind == "dirt":
        # the forest floor: a mat of fallen leaves, lit on their upper edges, with dark gaps and a few twigs
        g[:] = 1
        for _ in range(900):
            x, y = rng.randrange(TILE), rng.randrange(TILE)
            s = 2 if soft[y, x] < 0.6 else 3
            _wrap_stamp(g, [(0, 0, s), (1, 0, s), (-1, 1, s - 1), (0, 1, s - 1), (1, 1, s - 1), (2, 1, 1), (0, 2, 0)], x, y)
        for _ in range(220):
            _wrap_stamp(g, [(0, 0, 0)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(26):
            x, y = rng.randrange(TILE), rng.randrange(TILE)
            dx = rng.choice((-1, 1))
            _wrap_stamp(g, [(k * dx, k // 3, 0 if k % 2 else 3) for k in range(rng.randint(4, 7))], x, y)
        for _ in range(140):   # moss sneaking through
            x, y = rng.randrange(TILE), rng.randrange(TILE)
            _wrap_stamp(g, [(0, 0, 2), (1, 0, 2)], x, y)
    else:   # sand: damp, fine shore with scattered grit
        for _ in range(900):
            _wrap_stamp(g, [(0, 0, 1)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(500):
            _wrap_stamp(g, [(0, 0, 3)], rng.randrange(TILE), rng.randrange(TILE))
        for _ in range(60):
            x, y = rng.randrange(TILE), rng.randrange(TILE)
            _wrap_stamp(g, [(0, 0, 3), (1, 0, 3), (0, 1, 1), (1, 1, 0)], x, y)
    return g, acc


def terrain_atlas():
    img = np.zeros((TILE, TILE * len(KINDS), 4), dtype=np.uint8)
    for k, kind in enumerate(KINDS):
        g, acc = _terrain(kind)
        img[:, k * TILE:(k + 1) * TILE, 0] = g * 85
        img[:, k * TILE:(k + 1) * TILE, 1] = np.where(acc > 0, 255, 0)
        img[:, k * TILE:(k + 1) * TILE, 3] = 255
    return Image.fromarray(img, "RGBA")


# The ground's colours, as the art block's ramps (four shades each, darkest first, 0..1).
def _f(*hexes):
    return [[round(v / 255.0, 3) for v in _hex(h)] for h in hexes]


GROUND_RAMPS = {
    "grass":  _f("38602f", "4a7636", "5a863c", "77a04a"),
    "lush":   _f("2c5030", "386036", "46703c", "5e8a48"),
    "meadow": _f("527a34", "64903c", "76a044", "98b858"),
    "dirt":   _f("3a3222", "524530", "6a6a3a", "9c8650"),
    "sand":   _f("5a5038", "6e6446", "827856", "9c9470"),
    "path":   _f("5a4630", "6e573c", "806848", "9a8460"),
    "worn":   _f("4a6232", "586e3a", "667a42", "7e9054"),
}
GROUND_ACCENTS = [[0.96, 0.94, 0.86], [0.98, 0.86, 0.36], [0.92, 0.62, 0.74], [0.66, 0.70, 0.96]]


# Fine LITTER: the things that really do lie flat (ASCII maps, '1' dark .. '3' light, '.' clear; ramp; outlined).
LEAF_G = ((150, 104, 40), (196, 146, 58), (232, 196, 102))
LEAF_R = ((122, 58, 34), (166, 88, 46), (210, 132, 76))
LEAF_GR = ((70, 98, 46), (100, 132, 58), (146, 172, 82))
PEB = ((70, 76, 80), (112, 118, 116), (160, 164, 152))
TWIG = ((52, 38, 30), (82, 62, 46), (120, 94, 70))
CLOV = ((44, 82, 44), (64, 110, 54), (104, 150, 72))
PETAL = ((200, 160, 176), (236, 206, 214), (255, 244, 246))
LILY = ((30, 74, 54), (48, 104, 66), (90, 146, 90))
LILY_F = ((210, 170, 190), (244, 220, 226), (255, 255, 255))
ACORN = ((70, 48, 28), (110, 78, 44), (150, 116, 70))
GRAY_T = ((110, 110, 110), (170, 170, 170), (230, 230, 230))

DETAILS = {
    "tuft_a": (GRAY_T, False, ["3.3..", ".2.3.", "12.2.", ".121."]),
    "tuft_b": (GRAY_T, False, [".3...", "32.3.", ".2.23", ".1212"]),
    "tuft_c": (GRAY_T, False, ["..3", ".32", "121"]),
    "clover": (CLOV, False, [".3.3.", "33233", ".212.", "..1.."]),
    "leaf_gold": (LEAF_G, False, [".33.", "3221", ".11."]),
    "leaf_rust": (LEAF_R, False, ["33..", "3221", ".11."]),
    "leaf_green": (LEAF_GR, False, [".3..", "322.", ".211"]),
    "leaves": (LEAF_G, False, ["33...", "321.3", ".1.32", "...21"]),
    "pebbles": (PEB, False, ["3....", "21.3.", "...21"]),
    "pebble": (PEB, True, ["33", "21"]),
    "twig": (TWIG, False, ["3.....", ".32...", "...21.", ".....1"]),
    "acorn": (ACORN, False, [".3.", "322", ".1."]),
    "petals": (PETAL, False, ["3...", "..3.", ".2..", "...2"]),
    "lily": (LILY, True, [".3333.", "332223", "32..21", ".2211."]),
    "lily_b": (LILY, True, [".333.", "3222.", "3221.", ".211."]),
    "lily_bloom": (LILY, True, [".3333.", "332223", "32..21", ".2211."]),
}


def _detail(name):
    ramp_, outlined, rows = DETAILS[name]
    h, w = len(rows), max(len(r) for r in rows)
    pad = 1 if outlined else 0
    img = np.zeros((h + 2 * pad, w + 2 * pad, 4), dtype=np.uint8)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != '.':
                img[y + pad, x + pad] = tuple(ramp_[int(ch) - 1]) + (255,)
    if name == "lily_bloom":
        img[1 + pad, 2 + pad] = LILY_F[2] + (255,)
        img[1 + pad, 3 + pad] = LILY_F[1] + (255,)
        img[2 + pad - 1, 2 + pad] = LILY_F[2] + (255,)
    if outlined:
        a = img[..., 3] > 0
        rgb = img[..., :3]
        rgb, a = _outline(rgb, a)
        img = np.dstack([rgb, np.where(a, 255, 0).astype(np.uint8)])
    return Image.fromarray(img, "RGBA")


def detail_atlas():
    imgs = {n: _detail(n) for n in DETAILS}
    width = sum(i.width + 1 for i in imgs.values())
    height = max(i.height for i in imgs.values())
    atlas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    index, x = {}, 0
    for n, im in imgs.items():
        atlas.paste(im, (x, 0), im)
        index[n] = [x, 0, im.width, im.height]
        x += im.width + 1
    return atlas, index


# ================================================================ WATER
POND = ramp("1e3c44", "244a50", "2c5a5c", "386a68", "4e8078", "8cb4a4", "cfe4d4")


def pond_tile(size=64):
    """Still woodland water: a deep green-teal that darkens in slow periodic swells, a few long soft ripple
    lines and the odd bright glint, all tiling seamlessly (integer frequencies across the tile)."""
    ys, xs = np.mgrid[0:size, 0:size].astype(float) / size * math.tau
    rng = np.random.default_rng(5)
    swell = np.zeros((size, size))
    for (kx, ky, a) in ((1, 1, 1.0), (2, -1, 0.6), (1, -2, 0.5), (3, 2, 0.3)):
        swell += a * np.sin(kx * xs + ky * ys + rng.random() * math.tau)
    swell = (swell - swell.min()) / (swell.max() - swell.min())
    ripple = np.sin(ys * 9 + np.sin(xs * 2 + 1.3) * 1.6 + np.sin(xs * 3) * 0.6)
    # ripples only here and there: broken by a second periodic field into short soft dashes
    keep = np.sin(xs * 3 + ys * 1 + 0.7) + np.sin(xs * 5 - ys * 2 + 2.1) * 0.6
    v = 0.34 + swell * 0.1
    v = np.where((ripple > 0.95) & (keep > 0.7), v + 0.2, v)
    v = np.where((ripple < -0.97) & (keep < -0.4), v - 0.08, v)
    glint = (np.random.default_rng(9).random((size, size)) < 0.012) & (ripple > 0.6)
    v = np.where(glint, 0.98, v)
    rgb, _ = _quantise(np.clip(v, 0, 1), POND, dither=0.25)
    out = np.dstack([rgb, np.full((size, size), 255, dtype=np.uint8)])
    return Image.fromarray(out, "RGBA")


# ================================================================ flat props (lie on the ground)
def footbridge(length=60, width=30):
    """A plank footbridge seen from above, spanning `length` px north-south, its rails along each side."""
    w, h = width, length
    rgb, a = _empty(w, h)
    for y in range(2, h - 2, 4):
        _plank(rgb, a, 4, y, w - 5, y + 2, WOOD)
        rgb[y + 3, 4:w - 4] = WOOD[0]
        a[y + 3, 4:w - 4] = True
    for x0 in (1, w - 4):
        _post(rgb, a, x0, x0 + 2, 0, h - 1, WOOD)
    return _img(rgb, a)


def stepping_stones():
    w, h = 28, 34
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for k, (x, y) in enumerate(((10, 3), (16, 13), (9, 22), (15, 30))):
        st = rock(300 + k, 12, 7, mossy=0.3)
        img.alpha_composite(st, (x - 6, y - 4))
    return img


FLAT_PROPS = {
    "vale_bridge": footbridge,
    "vale_stones": stepping_stones,
}


def preview_ground(path, scale=3):
    tiles = terrain_atlas()
    arr = np.array(tiles)
    out = np.zeros((TILE, TILE * len(KINDS), 3), dtype=np.uint8)
    for k, kind in enumerate(KINDS):
        rp = GROUND_RAMPS[kind]
        for s in range(4):
            m = arr[:, k * TILE:(k + 1) * TILE, 0] == s * 85
            out[:, k * TILE:(k + 1) * TILE][m] = [int(c * 255) for c in rp[s]]
        accm = arr[:, k * TILE:(k + 1) * TILE, 1] > 0
        out[:, k * TILE:(k + 1) * TILE][accm] = [245, 240, 220]
    im = Image.fromarray(out, "RGB")
    pt = pond_tile()
    big = Image.new("RGB", (im.width + 140, max(im.height, 128)))
    big.paste(im, (0, 0))
    for i in range(2):
        for j in range(2):
            big.paste(pt.convert("RGB"), (im.width + 8 + i * 64, j * 64))
    big.resize((big.width * scale, big.height * scale), Image.NEAREST).save(path)
