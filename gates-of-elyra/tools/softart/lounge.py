"""
Lingerlong's LOUNGE -- the art for the room the plaza became: a candlelit lounge on the floating slab, with a
night terrace behind it (docs/worlds/lingerlong.md). Same smooth G-buffer core as the plaza (lingerlong.py: lathes,
bevelled slabs, tubes, one shading pass), but lit by a different MOOD: candlelight, not afternoon. Shadows go a deep
warm plum instead of lilac, the bounce light from the floor is amber, metal is darker in shade. Walnut, honey wood,
velvet and brass; glowing bottles, lampshades and candles are emissive.

What is here (world px; every image @2x):
  * the NORTH WALL, in 80-wide pieces that tile: panelled wainscot, a chair rail, striped wallpaper, a crown
    moulding and the wall's top seen from above; variants with a picture, a lit sconce, a tall window onto the dusk,
    the bar's shelves of glowing bottles, and the back door (a real hole: the terrace floor shows through it);
  * the SIDE WALLS (just their tops: a wall running up the screen shows only its cap) and the low SOUTH WALL;
  * the BAR: counter pieces (plain, the cordial urn, a bowl of moonfruit, the rounded end) and its return;
  * round TABLES and booth tables (y-sorted, with a candle each), a FLOOR LAMP, the BOOTH's back seen from behind;
  * low PROPS drawn under everyone (WorldArt), velvet tinted per instance: chairs facing four ways, bar stools,
    booth benches.
No unseeded randomness. Pillow + numpy, tools-only.
"""

import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lingerlong as ll  # noqa: E402
import bobbledown as bd  # noqa: E402

GB, K, UP, FRONT = ll.GB, ll.K, ll.UP, ll.FRONT
MAT_MATTE, MAT_METAL, MAT_EMIT, MAT_MARBLE = ll.MAT_MATTE, ll.MAT_METAL, ll.MAT_EMIT, ll.MAT_MARBLE
slab, puffy, tube, sphere, lathe, emit, glow = ll.slab, ll.puffy, ll.tube, ll.sphere, ll.lathe, ll.emit, ll.glow
_norm, _v = ll._norm, ll._v
BRASS = ll.BRASS
DOWN = np.array([0.0, 0.95, 0.31])

MOOD = {
    "SH_MUL": np.array([0.50, 0.40, 0.48]),
    "PINK": (0.92, 0.60, 0.40),
    "LILAC": (0.42, 0.32, 0.50),
    "PERI": (0.30, 0.30, 0.52),
    "WARM": np.array([1.06, 0.98, 0.88]),
    "SHADOW_COL": (0.10, 0.05, 0.07),
    "REFLECT_TINT": (0.30, 0.18, 0.14),
    "METAL_DARK": np.array([0.42, 0.25, 0.16]),
}

WALNUT = (0.40, 0.25, 0.19)
WALNUT_D = (0.27, 0.16, 0.13)
HONEY = (0.62, 0.42, 0.27)
PAPER = (0.46, 0.25, 0.32)
PAPER_L = (0.53, 0.31, 0.38)
CREAM = (1.0, 0.90, 0.72)
SHADE_LIT = (1.0, 0.80, 0.52)
FLAME = (1.0, 0.86, 0.50)
AMBER_GLASS = (0.95, 0.58, 0.26)
CURTAIN = (0.14, 0.30, 0.34)
PLUM = (0.42, 0.17, 0.30)
JEWELS = [(0.96, 0.62, 0.24), (0.92, 0.36, 0.48), (0.40, 0.78, 0.52), (0.62, 0.48, 0.92), (0.38, 0.78, 0.90),
          (0.98, 0.84, 0.44), (0.86, 0.30, 0.30)]

# --------------------------------------------------------------------------------------------- sizes
WALL_W = 160          # 80 world: one north-wall piece
WALL_CAP = 40         # 20 world: the wall's thickness, its top seen from above
WALL_FACE = 192       # 96 world: how tall the wall stands
FOOT_M = 8            # 4 world below the foot line (a short reflection, a contact shadow)
SIDE_SEG = 160        # 80 world of side wall per piece
LOW_FACE = 48         # 24 world: the low south wall
BAR_TOP = 40          # 20 world deep
BAR_FACE = 68         # 34 world tall
BAR_HEAD = 48         # room above the counter for what stands on it
RETURN_LEN = 200      # 100 world: the bar's return, running up to the wall
PAINT_FRAME = (26, 62, 134, 232)     # the painting's gilt frame on its wall piece (2x px), standing on the floor...
PAINT_CANVAS = (36, 72, 124, 222)    # ...and its canvas: 44 x 75 world, its foot 5 world over the floor (full length)
GILT = (0.86, 0.66, 0.34)
GLOBE = (1.0, 0.89, 0.63)


def wood(gb, base, seed, along="x", fine=1.0):
    """A walnut albedo over the whole G-buffer: grain running `along` x or y."""
    if along == "x":
        g = ll.fbm(gb.X / (70.0 * fine), gb.Y / (4.5 * fine), seed, 4)
        s = np.sin(gb.Y / (3.0 * fine) + g * 9.0)
    else:
        g = ll.fbm(gb.X / (4.5 * fine), gb.Y / (70.0 * fine), seed, 4)
        s = np.sin(gb.X / (3.0 * fine) + g * 9.0)
    k = 0.80 + 0.30 * g + 0.06 * s
    return np.asarray(base)[None, None, :] * k[..., None]


def hstrip(gb, y0, y1, alb, r=2.0, mat=MAT_MATTE, gloss=0.3, x0=None, x1=None, face=FRONT):
    """A horizontal band that tiles left and right: rounded only top and bottom."""
    x0 = 0 if x0 is None else x0
    x1 = gb.w if x1 is None else x1
    m = (gb.Y >= y0) & (gb.Y < y1) & (gb.X >= x0) & (gb.X < x1)
    et = np.clip((gb.Y - y0) / max(r, 0.01), 0, 1)
    eb = np.clip((y1 - gb.Y) / max(r, 0.01), 0, 1)
    n = np.broadcast_to(np.asarray(face, float), gb.N.shape) + UP * (1 - et)[..., None] * 0.9 + DOWN * (1 - eb)[..., None] * 0.9
    gb.put_full(m, _norm(n), alb, mat=mat, gloss=gloss, vein=0.0)
    return m


def vstrip(gb, x0, x1, y0, y1, alb, r=2.0, mat=MAT_MATTE, gloss=0.3, face=UP):
    """A band running up the screen that tiles up and down: rounded only left and right."""
    m = (gb.X >= x0) & (gb.X < x1) & (gb.Y >= y0) & (gb.Y < y1)
    el = np.clip((gb.X - x0) / max(r, 0.01), 0, 1)
    er = np.clip((x1 - gb.X) / max(r, 0.01), 0, 1)
    n = np.broadcast_to(np.asarray(face, float), gb.N.shape) + np.array([-0.9, 0, 0]) * (1 - el)[..., None] \
        + np.array([0.9, 0, 0]) * (1 - er)[..., None]
    gb.put_full(m, _norm(n), alb, mat=mat, gloss=gloss, vein=0.0)
    return m


def rrect_slab(gb, x0, y0, x1, y1, r, alb, face=FRONT, rad=2.0, mat=MAT_MATTE, gloss=0.3, edge=1.0):
    m = gb.mask_rrect(x0, y0, x1, y1, r)
    slab(gb, m, face=face, radius=rad, edge=edge, alb=alb, mat=mat, gloss=gloss, vein=0.0)
    return m


def finish(cv, foot, shadow=None, refl=8, strength=0.16):
    img = cv.finish()
    return ll.bake_floor(img, foot, refl, shadow=shadow, strength=strength)


# ============================================================================================ the walls
def _wall_top(gb, seed):
    alb = wood(gb, WALNUT_D, seed)
    hstrip(gb, 0, WALL_CAP - 4, alb, r=3.0, face=UP, gloss=0.25)
    hstrip(gb, WALL_CAP - 4, WALL_CAP + 4, wood(gb, WALNUT, seed + 1), r=2.5, gloss=0.4)


def _wallpaper(gb, y0, y1):
    stripe = (np.floor(gb.X / 16.0) % 2) == 0
    alb = np.where(stripe[..., None], _v(PAPER), _v(PAPER_L))
    # a small damask dot down every stripe
    dots = ((gb.X % 16.0 - 8.0) ** 2 + ((gb.Y % 22.0) - 11.0) ** 2 * 0.6) < 5.0
    alb = np.where((dots & ~stripe)[..., None], alb * 1.10, alb)
    hstrip(gb, y0, y1, alb, r=0.5, gloss=0.05)


def _wainscot(gb, y0, y1, seed):
    hstrip(gb, y0, y1, wood(gb, WALNUT, seed, fine=1.2), r=1.0, gloss=0.3)
    for x0, x1 in ((10, 74), (86, 150)):
        rrect_slab(gb, x0, y0 + 7, x1, y1 - 7, 2.0, wood(gb, HONEY, seed + 3) * 0.78, rad=3.0, gloss=0.45)
        rrect_slab(gb, x0 + 6, y0 + 13, x1 - 6, y1 - 13, 1.5, wood(gb, WALNUT, seed + 5), rad=2.0, gloss=0.35, edge=-0.8)


def _wall_face(gb, seed, paper=True, wains=True):
    hstrip(gb, WALL_CAP + 4, WALL_CAP + 16, wood(gb, WALNUT, seed + 2), r=3.0, gloss=0.4)        # crown moulding
    tube(gb, [(0, WALL_CAP + 17), (gb.w, WALL_CAP + 17)], 1.3, alb=BRASS, gloss=0.8)
    if paper:
        _wallpaper(gb, WALL_CAP + 18, 158)
    hstrip(gb, 158, 166, wood(gb, HONEY, seed + 4) * 0.85, r=2.5, gloss=0.45)                     # chair rail
    if wains:
        _wainscot(gb, 166, 224, seed)
    hstrip(gb, 224, 232, wood(gb, WALNUT_D, seed + 6), r=2.0, gloss=0.3)                          # skirting


def _dusk_glass(gb, m, seed, top, bottom):
    """The dusk through a window: deep blue to rose, a few stars."""
    t = np.clip((gb.Y - top) / (bottom - top), 0, 1)
    stops = [(0.0, (0.08, 0.08, 0.24)), (0.55, (0.24, 0.17, 0.40)), (0.85, (0.60, 0.32, 0.44)), (1.0, (0.86, 0.50, 0.42))]
    col = np.zeros(gb.N.shape)
    for c in range(3):
        col[..., c] = np.interp(t, [s[0] for s in stops], [s[1][c] for s in stops])
    emit(gb, m, col)


def wall_piece(kind):
    w, h = WALL_W, WALL_CAP + WALL_FACE + FOOT_M
    foot = h - FOOT_M
    seed = sum(ord(c) for c in kind) + 7
    gb = GB(w, h, seed)
    _wall_top(gb, seed)
    stars = []
    hole = None
    if kind == "window":
        _wall_face(gb, seed, paper=True, wains=False)
        hstrip(gb, 214, 224, wood(gb, WALNUT, seed + 9), r=2.5, gloss=0.4)
        cx, top, bot = 80, 64, 212
        r = 50
        opening = ((gb.X >= cx - r) & (gb.X <= cx + r) & (gb.Y >= top + r) & (gb.Y <= bot)) | \
                  (((gb.X - cx) ** 2 + (gb.Y - top - r) ** 2 <= r * r) & (gb.Y < top + r + 1))
        frame = ((gb.X >= cx - r - 7) & (gb.X <= cx + r + 7) & (gb.Y >= top + r) & (gb.Y <= bot + 2)) | \
                (((gb.X - cx) ** 2 + (gb.Y - top - r) ** 2 <= (r + 7) ** 2) & (gb.Y < top + r + 1))
        slab(gb, frame, radius=3.0, alb=wood(gb, WALNUT, seed + 8), mat=MAT_MATTE, gloss=0.4, vein=0)
        _dusk_glass(gb, opening, seed, top, bot)
        rng = np.random.default_rng(seed)
        for _ in range(7):
            sx, sy = rng.uniform(cx - r + 6, cx + r - 6), rng.uniform(top + 10, top + 80)
            if (sx - cx) ** 2 + (sy - top - r) ** 2 < (r - 6) ** 2 or sy > top + r:
                stars.append((sx, sy, rng.uniform(0.6, 1.2)))
        for x in (cx,):
            tube(gb, [(x, top + 2), (x, bot)], 2.2, alb=WALNUT_D, mat=MAT_MATTE, gloss=0.3)
        tube(gb, [(cx - r, 150), (cx + r, 150)], 2.2, alb=WALNUT_D, mat=MAT_MATTE, gloss=0.3)
        # velvet curtains, gathered at either side
        for x0, x1 in ((4, 30), (130, 156)):
            m = (gb.X >= x0) & (gb.X <= x1) & (gb.Y >= 58) & (gb.Y <= 226)
            ph = (gb.X - x0) / (x1 - x0) * math.pi * 3.0
            n = np.stack([np.sin(ph) * 0.8, np.zeros_like(ph), np.ones_like(ph)], -1)
            shade = 0.85 + 0.15 * np.cos(ph)
            gb.put_full(m, _norm(n), np.asarray(CURTAIN)[None, None, :] * shade[..., None], mat=MAT_MATTE, gloss=0.35, vein=0)
        tube(gb, [(2, 58), (158, 58)], 2.0, alb=BRASS, gloss=0.9)
    elif kind == "bottles":
        _wall_face(gb, seed, paper=False, wains=False)
        m = (gb.Y >= WALL_CAP + 18) & (gb.Y < 196)
        t = np.clip((gb.Y - 60) / 140.0, 0, 1)
        sheen = np.exp(-(((gb.X + gb.Y * 0.7) % 120.0 - 60.0) / 9.0) ** 2) * 0.10
        col = np.stack([0.16 + 0.04 * t + sheen, 0.11 + 0.02 * t + sheen, 0.13 + 0.03 * t + sheen], -1)
        emit(gb, m, col)
        rng = np.random.default_rng(seed + 11)
        bottles = []
        for sy in (106, 148, 190):
            x = 4.0
            while x < 150:
                bw = rng.uniform(8, 13)
                bh = rng.uniform(20, 32)
                if x + bw > 156:
                    break
                bottles.append((x + bw / 2, sy, bw, bh, JEWELS[rng.integers(len(JEWELS))]))
                x += bw + rng.uniform(1.5, 4)
        for bx, by, bw, bh, c in bottles:
            body = gb.mask_rrect(bx - bw / 2, by - bh * 0.62, bx + bw / 2, by, 2.5)
            neck = gb.mask_rrect(bx - bw * 0.16, by - bh, bx + bw * 0.16, by - bh * 0.55, 1.0)
            shine = np.clip(1 - np.abs(gb.X - (bx - bw * 0.22)) / 1.6, 0, 1)
            col = np.asarray(c)[None, None, :] * (0.78 + 0.22 * np.clip((by - gb.Y) / bh, 0, 1))[..., None]
            col = col + (1 - col) * (shine * 0.55)[..., None]
            emit(gb, body | neck, col)
            emit(gb, gb.mask_rrect(bx - bw * 0.2, by - bh - 2, bx + bw * 0.2, by - bh + 1, 0.8), WALNUT_D)
        for sy in (106, 148, 190):
            hstrip(gb, sy, sy + 3, wood(gb, HONEY, seed + 3) * 0.9, r=1.2, face=UP, gloss=0.5)
            hstrip(gb, sy + 3, sy + 8, wood(gb, WALNUT, seed + 4), r=1.5, gloss=0.4)
            tube(gb, [(0, sy - 8), (w, sy - 8)], 0.9, alb=BRASS, gloss=0.9)
        _wainscot(gb, 196, 224, seed)
        hstrip(gb, 224, 232, wood(gb, WALNUT_D, seed + 6), r=2.0, gloss=0.3)
    elif kind == "painting":
        # THE PAINTING (Lingerlong's secret way): a big gilt frame round a canvas left see-through. The canvas is its
        # own picture (painting_view), drawn under this piece, so the companion can be drawn in between, inside it.
        _wall_face(gb, seed)
        fx0, fy0, fx1, fy1 = PAINT_FRAME
        cx0, cy0, cx1, cy1 = PAINT_CANVAS
        hole = (gb.X >= cx0) & (gb.X <= cx1) & (gb.Y >= cy0) & (gb.Y <= cy1)
        rrect_slab(gb, fx0, fy0, fx1, fy1, 2.5, GILT, mat=MAT_METAL, gloss=0.9, rad=4.0)
        rrect_slab(gb, fx0 + 5, fy0 + 5, fx1 - 5, fy1 - 5, 1.5, np.asarray(GILT) * 0.72, mat=MAT_METAL, gloss=0.7,
                   rad=2.0, edge=-0.8)
        for x, y in ((fx0 + 2.5, fy0 + 2.5), (fx1 - 2.5, fy0 + 2.5), (fx0 + 2.5, fy1 - 2.5), (fx1 - 2.5, fy1 - 2.5)):
            sphere(gb, x, y, 4.0, 4.0, alb=GILT, mat=MAT_METAL, gloss=1.0)
        # a little brass picture light over the frame
        tube(gb, [(64, fy0 - 2), (96, fy0 - 2)], 2.4, alb=BRASS, gloss=0.9)
        tube(gb, [(80, fy0 - 2), (80, fy0 + 4)], 1.4, alb=BRASS, gloss=0.9)
    elif kind == "door":
        _wall_face(gb, seed)
        x0, x1, top = 32, 128, 74
        hole = (gb.X >= x0) & (gb.X <= x1) & (gb.Y >= top) & (gb.Y <= foot + 6)
        arch_ = ((gb.X >= x0 - 8) & (gb.X <= x1 + 8) & (gb.Y >= top - 8) & (gb.Y <= foot)) & ~hole
        slab(gb, arch_, radius=3.0, alb=wood(gb, HONEY, seed + 2) * 0.85, mat=MAT_MATTE, gloss=0.45, vein=0)
        # a little brass plaque over the door
        rrect_slab(gb, 64, top - 24, 96, top - 12, 2.0, BRASS, mat=MAT_METAL, gloss=0.9)
    else:
        _wall_face(gb, seed)
        if kind == "picture":
            rrect_slab(gb, 46, 70, 114, 140, 2.0, BRASS, mat=MAT_METAL, gloss=0.85, rad=2.5)
            pic = (gb.X >= 52) & (gb.X <= 108) & (gb.Y >= 76) & (gb.Y <= 134)
            t = np.clip((gb.Y - 76) / 58.0, 0, 1)
            col = np.stack([0.30 + 0.45 * t, 0.22 + 0.22 * t, 0.42 - 0.05 * t], -1)
            hills = gb.Y > 112 + 6 * np.sin(gb.X / 9.0)
            col = np.where(hills[..., None], np.array([0.16, 0.14, 0.24]), col)
            emit(gb, pic, col)
        elif kind == "sconce":
            sphere(gb, 80, 112, 7, 9, alb=BRASS, mat=MAT_METAL, gloss=0.9)
            tube(gb, [(80, 112), (80, 104), (86, 98)], 1.6, alb=BRASS, gloss=0.9)
            shade = gb.mask_poly([(72, 76), (100, 76), (96, 98), (76, 98)])
            emit(gb, shade, SHADE_LIT)
    cv = gb.render()
    if kind == "window":
        for sx, sy, r_ in stars:
            glow(cv, sx, sy, 2.8 * r_, (1, 0.97, 0.9), 0.5)
            bd.flat_ellipse(cv, sx, sy, 0.7 * r_, 0.7 * r_, (1, 1, 1), 0.9)
        bd.flat_ellipse(cv, 104, 96, 5.0, 5.0, (0.98, 0.95, 0.86), 0.95)       # a crescent moon
        bd.flat_ellipse(cv, 106.5, 94.5, 4.6, 4.6, (0.10, 0.09, 0.26), 1.0)
    elif kind == "sconce":
        glow(cv, 86, 88, 34, SHADE_LIT, 0.45)
        glow(cv, 86, 88, 12, (1, 0.95, 0.8), 0.6)
        glow(cv, 86, 140, 30, SHADE_LIT, 0.14)       # light falling on the paper below
    elif kind == "painting":
        glow(cv, 80, PAINT_FRAME[1] + 2, 26, SHADE_LIT, 0.30)          # the picture light, falling on the frame
    elif kind == "bottles":
        for sy in (106, 148, 190):
            for x in range(10, 160, 30):
                glow(cv, x, sy - 14, 22, (1.0, 0.7, 0.45), 0.10)
    img = cv.finish()
    if hole is not None:
        a = ll._arr(img)
        a[..., 3] *= 1 - ll._down(hole.astype(float))
        img = ll._img(a)
    return ll.bake_floor(img, foot, 6, shadow=None, strength=0.14)


def easel_piece():
    """THE WAY BACK (Lingerlong): the painting of the lounge, full length on a wooden easel on the midnight terrace.
    The same gilt frame and canvas as the wall's painting (so the same doorway), with nothing behind it: a mast rising
    over the frame, two legs splayed out either side, a ledge it stands on. The canvas is left see-through."""
    w, h = WALL_W, WALL_CAP + WALL_FACE + FOOT_M
    foot = h - FOOT_M
    gb = GB(w, h, 83)
    fx0, fy0, fx1, fy1 = PAINT_FRAME
    cx0, cy0, cx1, cy1 = PAINT_CANVAS
    oak = wood(gb, HONEY, 84, along="y")
    # the mast, rising behind the frame to a little top clamp, and the legs splayed out to the floor
    tube(gb, [(80, 20), (80, fy0 + 6)], 3.6, alb=_v(HONEY) * 0.9, mat=MAT_MATTE, gloss=0.4)
    rrect_slab(gb, 68, fy0 - 10, 92, fy0 - 2, 2.0, oak, rad=2.0, gloss=0.4)
    for x0, x1 in ((fx0 + 10, 8), (fx1 - 10, w - 8)):
        tube(gb, [(x0, fy0 + 20), (x1, foot)], 3.2, alb=_v(HONEY) * 0.85, mat=MAT_MATTE, gloss=0.35)
    hole = (gb.X >= cx0) & (gb.X <= cx1) & (gb.Y >= cy0) & (gb.Y <= cy1)
    rrect_slab(gb, fx0, fy0, fx1, fy1 - 8, 2.5, GILT, mat=MAT_METAL, gloss=0.9, rad=4.0)
    rrect_slab(gb, fx0 + 5, fy0 + 5, fx1 - 5, fy1 - 13, 1.5, np.asarray(GILT) * 0.72, mat=MAT_METAL, gloss=0.7,
               rad=2.0, edge=-0.8)
    for x, y in ((fx0 + 2.5, fy0 + 2.5), (fx1 - 2.5, fy0 + 2.5), (fx0 + 2.5, fy1 - 10.5), (fx1 - 2.5, fy1 - 10.5)):
        sphere(gb, x, y, 4.0, 4.0, alb=GILT, mat=MAT_METAL, gloss=1.0)
    # the ledge it stands on, just off the floor
    rrect_slab(gb, fx0 - 6, fy1 - 9, fx1 + 6, fy1 - 1, 1.5, wood(gb, HONEY, 85), rad=2.0, gloss=0.45)
    cv = gb.render()
    img = cv.finish()
    a = ll._arr(img)
    a[..., 3] *= 1 - ll._down(hole.astype(float))
    return ll.bake_floor(ll._img(a), foot, 6, shadow=(80, foot - 2, 60, 6, 0.20), strength=0.14)


def _lounge_picture(gb, m, cx0, cy0, cx1, cy1):
    """The lounge at dusk, as a painting: rose wallpaper and a tall window onto the dusk, the panelling, a wood floor
    running away, two candlelit tables. Returns the glows to put on after rendering."""
    X, Y = gb.X, gb.Y
    cx = (cx0 + cx1) / 2
    horizon = cy0 + 64
    stripe = (np.floor((X - cx0) / 7.0) % 2) == 0
    wall = np.where(stripe[..., None], _v(PAPER) * 1.15, _v(PAPER_L) * 1.15)
    wall = np.where((Y > horizon - 20)[..., None], _v(WALNUT) * 1.2, wall)                 # the panelling
    wall = np.where(((Y > horizon - 22) & (Y < horizon - 18))[..., None], _v(HONEY), wall)  # its rail
    # a tall arched window onto the dusk, on the left
    wx, wt, wb, wr = cx0 + 22, cy0 + 12, horizon - 24, 11
    win = ((np.abs(X - wx) <= wr) & (Y >= wt + wr) & (Y <= wb)) | (((X - wx) ** 2 + (Y - wt - wr) ** 2 <= wr * wr) & (Y < wt + wr))
    dusk = ll._sky(Y, wt, wb, [(0.0, (0.10, 0.09, 0.28)), (0.6, (0.32, 0.20, 0.44)), (1.0, (0.86, 0.50, 0.42))])
    wall = np.where(win[..., None], dusk, wall)
    dy = np.maximum(Y - horizon, 0.35)
    z = 20.0 * 60.0 / dy
    xf = (X - cx) * z / 60.0
    plank = np.floor(xf / 7.0)
    board = np.floor(z / 26.0 + plank * 0.37)
    k = 0.82 + 0.18 * np.sin(plank * 12.9 + board * 7.3)
    floor = _v(HONEY) * 0.8 * k[..., None]
    floor = np.where((np.abs(xf / 7.0 - np.round(xf / 7.0)) < 0.04 * (1 + z / 60))[..., None], floor * 0.7, floor)
    far = np.clip(1 - (Y - horizon) / 26.0, 0, 1) ** 1.5      # the far floor melts into one tone (no shimmer)
    floor = floor + (_v(HONEY) * 0.62 - floor) * far[..., None]
    pic = np.where((Y < horizon)[..., None], wall, floor)
    warm = np.exp(-(((X - cx) / 40.0) ** 2 + ((Y - horizon - 20) / 50.0) ** 2))
    pic = pic * (0.70 + 0.45 * warm)[..., None]
    strokes = ll.fbm((X + Y * 0.6) / 3.0, (Y - X * 0.6) / 14.0, 72, 3)
    pic = pic * (0.92 + 0.16 * strokes)[..., None]
    emit(gb, m, pic)
    glows = []
    for tx, ty, r in ((cx + 16, horizon + 18, 7.0), (cx - 12, horizon + 44, 11.0)):
        tube(gb, [(tx, ty), (tx, ty - r)], 1.2, alb=BRASS, gloss=0.6)
        slab(gb, gb.mask_ellipse(tx, ty - r, r, r * 0.32), face=UP, radius=0.8, alb=(0.36, 0.20, 0.16), gloss=0.5, vein=0)
        sphere(gb, tx - r, ty - r * 0.3, r * 0.28, r * 0.5, alb=PLUM, mat=MAT_MATTE, gloss=0.2)
        sphere(gb, tx + r, ty - r * 0.3, r * 0.28, r * 0.5, alb=PLUM, mat=MAT_MATTE, gloss=0.2)
        glows.append((tx, ty - r - 2, r * 0.9))
    glows.append((cx + 30, horizon - 40, 9.0))     # a sconce on the right
    return glows


def painting_view(kind="midnight"):
    """The PAINTING's canvas (the same size as a wall piece, see-through outside the canvas): the lounge's own terrace
    at midnight, a table laid for two under the stars. Brushwork on top, so it reads as paint."""
    w, h = WALL_W, WALL_CAP + WALL_FACE + FOOT_M
    gb = GB(w, h, 61)
    X, Y = gb.X, gb.Y
    cx0, cy0, cx1, cy1 = PAINT_CANVAS
    m = (X >= cx0 - 1) & (X <= cx1 + 1) & (Y >= cy0 - 1) & (Y <= cy1 + 1)
    cx = (cx0 + cx1) / 2
    if kind == "lounge":
        glows = _lounge_picture(gb, m, cx0, cy0, cx1, cy1)
        gb.erase(~m)
        cv = gb.render()
        for gx, gy, r in glows:
            glow(cv, gx, gy, r * 2.2, SHADE_LIT, 0.55)
            glow(cv, gx, gy, r * 0.6, FLAME, 0.7)
        a = ll._arr(cv.finish())
        a[..., 3] *= ll._down(m.astype(float))
        return ll._img(a)
    horizon = cy0 + 64
    sky = ll._sky(Y, cy0, horizon, [(0, (0.03, 0.04, 0.12)), (0.55, (0.07, 0.08, 0.22)), (0.9, (0.18, 0.15, 0.36)),
                                     (1.0, (0.30, 0.22, 0.42))])
    floor, _z = ll._checker_floor(X, Y, cx, horizon, (0.30, 0.30, 0.44), (0.17, 0.17, 0.30), tile=20.0, cam=20.0)
    haze = np.clip(1 - (Y - horizon) / 20.0, 0, 1) ** 2
    floor = floor + (_v((0.34, 0.26, 0.46)) - floor) * (haze * 0.75)[..., None]
    floor = floor * (0.78 + 0.22 * np.clip((Y - horizon) / 40.0, 0, 1))[..., None]
    pic = np.where((Y < horizon)[..., None], sky, floor)
    band = np.exp(-(((X - cx) * 0.6 + (Y - cy0 - 22) * 0.8) / 14.0) ** 2) * (Y < horizon)
    pic = pic + (_v((0.55, 0.52, 0.78)) - pic) * (band * 0.35)[..., None]
    # brushwork: short slanting strokes, a little lighter and darker
    strokes = ll.fbm((X + Y * 0.6) / 3.0, (Y - X * 0.6) / 14.0, 71, 3)
    pic = pic * (0.90 + 0.20 * strokes)[..., None]
    emit(gb, m, pic)
    # the table for two: a round table, a candle, two chairs facing each other, a lamp post either side
    for lx in (cx - 30, cx + 30):
        tube(gb, [(lx, horizon + 20), (lx, horizon - 6)], 1.1, alb=BRASS, gloss=0.6)
        sphere(gb, lx, horizon - 9, 3.6, 3.6, alb=GLOBE, mat=MAT_EMIT)
    tx, ty = cx, horizon + 26
    tube(gb, [(tx, ty), (tx, ty - 9)], 1.3, alb=BRASS, gloss=0.6)
    slab(gb, gb.mask_ellipse(tx, ty - 10, 10, 3.2), face=UP, radius=0.8, alb=(0.90, 0.84, 0.92), gloss=0.5, vein=0)
    sphere(gb, tx - 10, ty - 4, 3.0, 5.0, alb=(0.62, 0.42, 0.56), mat=MAT_MATTE, gloss=0.2)
    sphere(gb, tx + 10, ty - 4, 3.0, 5.0, alb=(0.62, 0.42, 0.56), mat=MAT_MATTE, gloss=0.2)
    gb.erase(~m)
    cv = gb.render()
    rng = np.random.default_rng(42)
    for _ in range(34):
        sx, sy = rng.uniform(cx0 + 4, cx1 - 4), rng.uniform(cy0 + 3, horizon - 10)
        r = rng.uniform(0.5, 1.0)
        glow(cv, sx, sy, 2.6 * r, (1, 0.97, 0.9), 0.5)
        bd.flat_ellipse(cv, sx, sy, 0.7 * r, 0.7 * r, (1, 1, 1), 0.95)
    mx, my = cx + 22, cy0 + 14
    glow(cv, mx, my, 12, (0.85, 0.88, 1.0), 0.45)
    bd.flat_ellipse(cv, mx, my, 5.0, 5.0, (0.97, 0.96, 0.90), 1.0)
    for lx in (cx - 30, cx + 30):
        glow(cv, lx, horizon - 9, 12, GLOBE, 0.55)
        bd.flat_ellipse(cv, lx, horizon + 26, 1.8, 6, GLOBE, 0.30, soft=1.0)
    glow(cv, tx, ty - 12, 6, GLOBE, 0.65)
    a = ll._arr(cv.finish())
    a[..., 3] *= ll._down(m.astype(float))
    return ll._img(a)


def side_piece(end=False):
    """A wall running up the screen: only its top shows, WALL_FACE above where it stands. `end`: the south end, whose
    front face we see."""
    w, h = WALL_CAP, SIDE_SEG + WALL_FACE + FOOT_M
    foot = h - FOOT_M
    gb = GB(w, h, 33 + end)
    vstrip(gb, 0, w, 0, SIDE_SEG, wood(gb, WALNUT_D, 33, along="y"), r=4.0, face=UP, gloss=0.25)
    tube(gb, [(w - 4, 0), (w - 4, SIDE_SEG)], 1.2, alb=BRASS, gloss=0.6)
    if end:
        rrect_slab(gb, 0, SIDE_SEG - 2, w, foot, 1.5, wood(gb, WALNUT, 34, along="y"), rad=2.5, gloss=0.35)
        rrect_slab(gb, 6, SIDE_SEG + 18, w - 6, foot - 14, 1.5, wood(gb, HONEY, 35, along="y") * 0.8, rad=2.0, gloss=0.4)
    cv = gb.render()
    return ll.bake_floor(cv.finish(), foot, 6 if end else 0, shadow=None, strength=0.14)


def low_wall(kind="plain"):
    """The low south wall (a cutaway, so you see into the room): a cap with a brass rail, a panelled face."""
    w, h = WALL_W, WALL_CAP + LOW_FACE + FOOT_M + (40 if kind == "post" else 0)
    foot = h - FOOT_M
    top = h - FOOT_M - LOW_FACE - WALL_CAP
    seed = 51
    gb = GB(w, h, seed)
    if kind == "post":
        w2 = 40
        gb = GB(w2, h, seed)
        rrect_slab(gb, 2, 6, w2 - 2, foot, 3.0, wood(gb, WALNUT, seed, along="y"), rad=3.0, gloss=0.4)
        rrect_slab(gb, 0, 0, w2, 14, 3.0, wood(gb, HONEY, seed + 1) * 0.85, face=_norm(UP + FRONT), rad=3.0, gloss=0.5)
        sphere(gb, w2 / 2, -2 + 8, 8, 7, alb=BRASS, mat=MAT_METAL, gloss=1.0)
        rrect_slab(gb, 8, 30, w2 - 8, foot - 10, 2.0, wood(gb, HONEY, seed + 2) * 0.7, rad=2.0, gloss=0.4, edge=-0.8)
        cv = gb.render()
        return ll.bake_floor(cv.finish(), foot, 6, shadow=(w2 / 2 + 2, foot - 1, 20, 4, 0.30), strength=0.14)
    hstrip(gb, top, top + WALL_CAP - 4, wood(gb, WALNUT_D, seed), r=3.0, face=UP, gloss=0.3)
    tube(gb, [(0, top + WALL_CAP - 8), (w, top + WALL_CAP - 8)], 2.2, alb=BRASS, gloss=0.9)
    hstrip(gb, top + WALL_CAP - 4, foot - 6, wood(gb, WALNUT, seed + 1), r=3.0, gloss=0.35)
    for x0, x1 in ((10, 74), (86, 150)):
        rrect_slab(gb, x0, top + WALL_CAP + 4, x1, foot - 12, 2.0, wood(gb, HONEY, seed + 3) * 0.75, rad=2.5, gloss=0.4)
    hstrip(gb, foot - 6, foot, wood(gb, WALNUT_D, seed + 4), r=1.5, gloss=0.3)
    cv = gb.render()
    return ll.bake_floor(cv.finish(), foot, 6, shadow=None, strength=0.14)


# ============================================================================================== the bar
def bar_piece(kind):
    w = WALL_W if kind != "return" else WALL_CAP
    if kind == "return":
        h = RETURN_LEN + BAR_FACE + FOOT_M
        foot = h - FOOT_M
        gb = GB(w, h, 61)
        vstrip(gb, 0, w, 0, RETURN_LEN, wood(gb, HONEY, 61, along="y") * 0.92, r=4.0, face=UP, gloss=0.55)
        tube(gb, [(3, 0), (3, RETURN_LEN)], 1.6, alb=BRASS, gloss=0.9)
        cv = gb.render()
        return ll.bake_floor(cv.finish(), foot, 0, shadow=None)
    h = BAR_HEAD + BAR_TOP + BAR_FACE + FOOT_M
    foot = h - FOOT_M
    top0, top1 = BAR_HEAD, BAR_HEAD + BAR_TOP
    seed = 70 + sum(ord(c) for c in kind)
    gb = GB(w, h, seed)
    x1 = w - (6 if kind == "end" else 0)
    hstrip(gb, top0, top1 - 3, wood(gb, HONEY, seed) * 0.95, r=2.0, face=UP, gloss=0.7, x1=x1)
    hstrip(gb, top1 - 3, top1 + 6, wood(gb, WALNUT, seed + 1), r=2.5, gloss=0.5, x1=x1)
    tube(gb, [(0, top1 - 1), (x1, top1 - 1)], 1.6, alb=BRASS, gloss=0.9)
    hstrip(gb, top1 + 6, foot - 8, wood(gb, WALNUT, seed + 2, fine=1.3), r=1.5, gloss=0.35, x1=x1)
    for px0, px1 in ((10, 74), (86, 150)):
        if px1 <= x1:
            rrect_slab(gb, px0, top1 + 14, px1, foot - 22, 2.0, wood(gb, HONEY, seed + 3) * 0.72, rad=2.5, gloss=0.4)
    hstrip(gb, foot - 8, foot, wood(gb, WALNUT_D, seed + 4), r=1.5, gloss=0.3, x1=x1)
    tube(gb, [(0, foot - 14), (x1, foot - 14)], 2.4, alb=BRASS, gloss=0.95)          # the foot rail
    for px in (40, 120):
        if px < x1:
            tube(gb, [(px, foot - 14), (px, foot - 4)], 1.2, alb=BRASS, gloss=0.9)
    if kind == "end":
        # the rounded end, then the return's top rising from it toward the wall
        m = gb.mask_rrect(w - 46, top0, w, foot, 10)
        slab(gb, m & (gb.X > w - 30), radius=6.0, alb=wood(gb, WALNUT, seed + 5), mat=MAT_MATTE, gloss=0.45, vein=0)
        vstrip(gb, w - WALL_CAP, w, 0, top0 + 4, wood(gb, HONEY, 61, along="y") * 0.92, r=4.0, face=UP, gloss=0.55)
        tube(gb, [(w - WALL_CAP + 3, 0), (w - WALL_CAP + 3, top0 + 2)], 1.6, alb=BRASS, gloss=0.9)
    glows = []
    ty = top0 + 22      # where things stand on the counter top
    if kind == "a":
        for gx, c in ((44, JEWELS[1]), (60, JEWELS[4])):
            tube(gb, [(gx, ty), (gx, ty - 8)], 0.8, alb=(0.9, 0.9, 0.95), mat=MAT_METAL, gloss=1.0)
            sphere(gb, gx, ty - 13, 5.0, 5.5, alb=c, mat=MAT_EMIT)
            glows.append((gx, ty - 13, 9, c, 0.35))
        rrect_slab(gb, 98, ty - 6, 124, ty + 2, 2.0, (0.92, 0.88, 0.82), face=_norm(UP + FRONT), rad=2.0, gloss=0.2)
    elif kind == "b":
        # the cordial urn: a brass belly, a spigot, three glass globes glowing on top
        cx = 80
        lathe(gb, cx, ty + 2, [(0, 12), (3, 13), (6, 8), (10, 9), (22, 17), (34, 15), (40, 9), (44, 7)],
              alb=BRASS, mat=MAT_METAL, gloss=0.9, vein=0)
        tube(gb, [(cx, ty - 18), (cx + 4, ty - 10), (cx + 6, ty - 8)], 1.5, alb=BRASS, gloss=1.0)
        for k, c in enumerate((JEWELS[0], JEWELS[3], JEWELS[2])):
            gx = cx - 14 + k * 14
            tube(gb, [(gx, ty - 44), (gx, ty - 50)], 1.2, alb=BRASS, gloss=0.9)
            sphere(gb, gx, ty - 56, 6.5, 7.0, alb=c, mat=MAT_EMIT)
            glows.append((gx, ty - 56, 13, c, 0.40))
        for gx in (30, 130):
            tube(gb, [(gx, ty), (gx, ty - 7)], 0.8, alb=(0.9, 0.9, 0.95), mat=MAT_METAL, gloss=1.0)
            sphere(gb, gx, ty - 11, 4.6, 5.0, alb=(0.9, 0.9, 0.96), mat=MAT_METAL, gloss=1.0)
    elif kind == "c":
        lathe(gb, 52, ty, [(0, 8), (2, 10), (8, 16), (9, 16)], alb=BRASS, mat=MAT_METAL, gloss=0.9, cap=False, vein=0)
        for fx, fy in ((46, ty - 11), (56, ty - 12), (51, ty - 15), (60, ty - 9), (43, ty - 8)):
            sphere(gb, fx, fy, 4.2, 4.2, alb=(0.92, 0.94, 0.80), mat=MAT_EMIT)
            glows.append((fx, fy, 7, (0.95, 0.96, 0.75), 0.18))
        lathe(gb, 112, ty, [(0, 7), (1, 7), (7, 6), (10, 3), (12, 1.5)], alb=BRASS, mat=MAT_METAL, gloss=1.0, vein=0)
        sphere(gb, 112, ty - 13, 1.8, 1.8, alb=BRASS, mat=MAT_METAL, gloss=1.0)
    cv = gb.render()
    for gx, gy, r, c, a in glows:
        glow(cv, gx, gy, r, c, a)
    return ll.bake_floor(cv.finish(), foot, 6, shadow=(w / 2, foot - 1, 74, 5, 0.30), strength=0.14)


# ============================================================================================ tables
def _candle(gb, cx, cy):
    lathe(gb, cx, cy, [(0, 4.5), (8, 5.0), (10, 4.0)], alb=AMBER_GLASS, mat=MAT_EMIT, cap=True, vein=0)
    flame = gb.mask_poly([(cx, cy - 22), (cx + 2.0, cy - 17), (cx + 1.6, cy - 14), (cx - 1.6, cy - 14), (cx - 2.0, cy - 17)])
    emit(gb, flame, FLAME)


def _candle_glow(cv, cx, cy):
    glow(cv, cx, cy - 16, 22, (1.0, 0.70, 0.40), 0.40)
    glow(cv, cx, cy - 16, 5, (1, 1, 0.88), 0.9)
    glow(cv, cx, cy - 4, 16, AMBER_GLASS, 0.3)


def table(kind):
    w, h = 96, 116
    foot = h - 12
    cx = w / 2
    seed = 80 + sum(ord(c) for c in kind)
    gb = GB(w, h, seed)
    lathe(gb, cx, foot - 12 * K, [(0, 13), (2, 13.5), (4, 9), (6, 4), (8, 3.5)], alb=BRASS, mat=MAT_METAL, gloss=0.9,
          cap=False, vein=0)
    lathe(gb, cx, foot - 10, [(0, 4), (36, 3.4), (40, 5)], alb=WALNUT_D, mat=MAT_MATTE, gloss=0.4, cap=False, vein=0)
    ty = foot - 52
    R = 40
    edge = gb.mask_ellipse(cx, ty + 5, R, R * K) & ~gb.mask_ellipse(cx, ty, R, R * K)
    edge = edge | (gb.mask_ellipse(cx, ty + 5, R, R * K) & (gb.Y > ty))
    slab(gb, edge, radius=1.0, alb=wood(gb, WALNUT_D, seed), mat=MAT_MATTE, gloss=0.5, vein=0)
    top = gb.mask_ellipse(cx, ty, R, R * K)
    slab(gb, top, face=UP, radius=1.5, edge=0.8, alb=wood(gb, WALNUT, seed + 1, fine=0.8), mat=MAT_MATTE, gloss=0.75, vein=0)
    ring = top & ~gb.mask_ellipse(cx, ty, R - 3, (R - 3) * K)
    gb.put_full(ring, UP, BRASS, mat=MAT_METAL, gloss=0.9, vein=0)
    _candle(gb, cx, ty + 1)
    extra = []
    if kind == "a":
        for gx, c in ((cx - 20, JEWELS[0]), (cx + 18, JEWELS[3])):
            tube(gb, [(gx, ty + 2), (gx, ty - 5)], 0.7, alb=(0.9, 0.9, 0.95), mat=MAT_METAL, gloss=1.0)
            sphere(gb, gx, ty - 9, 3.8, 4.4, alb=c, mat=MAT_EMIT)
            extra.append((gx, ty - 9, 7, c, 0.3))
    elif kind == "b":
        lathe(gb, cx + 20, ty + 2, [(0, 3), (6, 4.5), (11, 2.2), (14, 1.6)], alb=(0.70, 0.80, 0.86), mat=MAT_METAL, gloss=1.0, vein=0)
        tube(gb, [(cx + 20, ty - 13), (cx + 22, ty - 24)], 0.6, alb=(0.30, 0.50, 0.32), mat=MAT_MATTE, gloss=0.2)
        sphere(gb, cx + 22, ty - 26, 3.4, 3.0, alb=(0.98, 0.86, 0.90), mat=MAT_MATTE, gloss=0.4)
        bd_card = gb.mask_poly([(cx - 26, ty - 2), (cx - 14, ty - 2), (cx - 13, ty + 4), (cx - 27, ty + 4)])
        gb.put_full(bd_card, _norm(UP + FRONT), (0.95, 0.90, 0.82), mat=MAT_MATTE, gloss=0.2, vein=0)
    elif kind == "c":
        for gx in (cx - 22, cx - 14):
            lathe(gb, gx, ty + 3, [(0, 3.2), (7, 3.6)], alb=(0.86, 0.88, 0.94), mat=MAT_METAL, gloss=1.0, cap=True, vein=0)
        lathe(gb, cx + 20, ty + 3, [(0, 4), (2, 4), (9, 6.5), (10, 6.5)], alb=(0.96, 0.94, 0.90), mat=MAT_MATTE, gloss=0.5, cap=True, vein=0)
    cv = gb.render()
    _candle_glow(cv, cx, ty + 1)
    for gx, gy, r, c, a in extra:
        glow(cv, gx, gy, r, c, a)
    return ll.bake_floor(cv.finish(), foot, 8, shadow=(cx + 2, foot - 1, 30, 7, 0.34), strength=0.12)


def booth_table():
    w, h = 112, 92
    foot = h - 12
    cx = w / 2
    gb = GB(w, h, 91)
    for x in (cx - 26, cx + 26):
        tube(gb, [(x, foot - 34), (x, foot - 2)], 2.4, alb=WALNUT_D, mat=MAT_MATTE, gloss=0.4)
    ty = foot - 44
    face = gb.mask_rrect(cx - 48, ty + 12, cx + 48, ty + 20, 2.0)
    slab(gb, face, radius=1.5, alb=wood(gb, WALNUT_D, 91), mat=MAT_MATTE, gloss=0.5, vein=0)
    top = gb.mask_rrect(cx - 48, ty - 12, cx + 48, ty + 13, 4.0)
    slab(gb, top, face=UP, radius=1.5, alb=wood(gb, WALNUT, 92, fine=0.8), mat=MAT_MATTE, gloss=0.75, vein=0)
    _candle(gb, cx, ty + 2)
    for gx, c in ((cx - 28, JEWELS[5]), (cx + 26, JEWELS[2])):
        tube(gb, [(gx, ty + 3), (gx, ty - 4)], 0.7, alb=(0.9, 0.9, 0.95), mat=MAT_METAL, gloss=1.0)
        sphere(gb, gx, ty - 8, 3.8, 4.4, alb=c, mat=MAT_EMIT)
    cv = gb.render()
    _candle_glow(cv, cx, ty + 2)
    return ll.bake_floor(cv.finish(), foot, 8, shadow=(cx + 2, foot - 1, 50, 7, 0.34), strength=0.12)


def booth_back():
    """A booth bench's high back, seen from behind (it stands south of the people sitting at it)."""
    w, h = 112, 66
    foot = h - 8
    gb = GB(w, h, 93)
    rrect_slab(gb, 2, 6, w - 2, foot, 4.0, wood(gb, WALNUT, 93, along="x"), rad=3.0, gloss=0.4)
    rrect_slab(gb, 10, 18, w - 10, foot - 8, 2.5, wood(gb, HONEY, 94) * 0.72, rad=2.5, gloss=0.4, edge=-0.8)
    puffy(gb, gb.mask_rrect(0, 0, w, 14, 7.0), 6.0, face=_norm(UP + FRONT * 0.6), alb=PLUM, gloss=0.4)
    for x in range(14, w - 10, 14):
        sphere(gb, x, 14, 1.6, 1.6, alb=BRASS, mat=MAT_METAL, gloss=1.0)
    cv = gb.render()
    return ll.bake_floor(cv.finish(), foot, 6, shadow=(w / 2, foot - 1, 54, 5, 0.30), strength=0.12)


def floor_lamp():
    w, h = 64, 212
    foot = h - 12
    cx = w / 2
    gb = GB(w, h, 95)
    lathe(gb, cx, foot - 12 * K, [(0, 12), (3, 12), (5, 6), (8, 3)], alb=BRASS, mat=MAT_METAL, gloss=0.9, cap=True, vein=0)
    tube(gb, [(cx, foot - 8), (cx, foot - 150)], 1.8, alb=BRASS, gloss=0.9)
    sy = foot - 172
    lathe(gb, cx, sy + 26, [(0, 22), (26, 15)], alb=SHADE_LIT, mat=MAT_EMIT, cap=False, vein=0)
    for k in range(-10, 11):
        x = cx + k * 2.1
        tube(gb, [(x, sy + 26 + 22 * K * math.sqrt(max(0, 1 - (k / 10.5) ** 2))), (x, sy + 33)], 0.5,
             alb=(0.96, 0.78, 0.50), mat=MAT_MATTE, gloss=0.1)
    cv = gb.render()
    glow(cv, cx, sy + 12, 44, SHADE_LIT, 0.35)
    glow(cv, cx, sy + 14, 14, (1, 0.95, 0.8), 0.5)
    return ll.bake_floor(cv.finish(), foot, 8, shadow=(cx + 2, foot - 1, 16, 4, 0.30), strength=0.12)


# ======================================================================== low props (drawn under everyone)
# The tint layer (velvet) is grayscale, x the prop's colour in the spec; the base layer is wood and brass.
def p_chair_s(b, t, g, cx, foot, ov):
    # facing us: the back stands behind the seat
    for x in (cx - 13, cx + 13):
        tube(b, [(x, foot - 58), (x, foot - 24)], 1.8, alb=WALNUT, mat=MAT_MATTE, gloss=0.45)
    rrect_slab(b, cx - 15, foot - 62, cx + 15, foot - 56, 2.5, wood(b, WALNUT, 5), face=_norm(UP + FRONT), rad=2.0, gloss=0.5)
    puffy(t, t.mask_rrect(cx - 11, foot - 56, cx + 11, foot - 30, 4.0), 4.0, gloss=0.4)
    for x in (cx - 13, cx + 13):
        tube(b, [(x, foot - 20), (x, foot - 1)], 1.8, alb=WALNUT_D, mat=MAT_MATTE, gloss=0.4)
    rrect_slab(b, cx - 16, foot - 24, cx + 16, foot - 17, 2.0, wood(b, WALNUT, 6), rad=1.6, gloss=0.4)
    puffy(t, t.mask_ellipse(cx, foot - 26, 16, 16 * K + 1), 3.5, face=UP, gloss=0.4)


def p_chair_n(b, t, g, cx, foot, ov):
    # facing away: we see the seat, then the back in front of it
    puffy(t, t.mask_ellipse(cx, foot - 28, 16, 16 * K + 1), 3.5, face=UP, gloss=0.4)
    for x in (cx - 13, cx + 13):
        tube(b, [(x, foot - 20), (x, foot - 1)], 1.8, alb=WALNUT_D, mat=MAT_MATTE, gloss=0.4)
    rrect_slab(b, cx - 15, foot - 50, cx + 15, foot - 18, 4.0, wood(b, WALNUT, 7, along="y"), rad=3.0, gloss=0.45)
    rrect_slab(b, cx - 10, foot - 45, cx + 10, foot - 24, 2.0, wood(b, HONEY, 8, along="y") * 0.75, rad=2.0, gloss=0.4, edge=-0.8)


def p_chair_side(b, t, g, cx, foot, ov, east=True):
    s = -1 if east else 1     # the back is on the side it faces away from
    bx = cx + s * 12
    for x in (cx - 12, cx + 12):
        tube(b, [(x, foot - 20), (x, foot - 1)], 1.8, alb=WALNUT_D, mat=MAT_MATTE, gloss=0.4)
    rrect_slab(b, cx - 16, foot - 24, cx + 16, foot - 18, 2.0, wood(b, WALNUT, 9), rad=1.6, gloss=0.4)
    puffy(t, t.mask_rrect(cx - 15, foot - 30, cx + 15, foot - 22, 3.5), 3.0, face=_norm(UP + FRONT), gloss=0.4)
    tube(b, [(bx, foot - 24), (bx - s * 2, foot - 58)], 2.4, alb=WALNUT, mat=MAT_MATTE, gloss=0.45)
    puffy(t, t.mask_rrect(min(bx, bx - s * 6) - 3, foot - 56, max(bx, bx - s * 6) + 3, foot - 30, 3.0), 3.0, gloss=0.4)


def p_chair_e(b, t, g, cx, foot, ov):
    p_chair_side(b, t, g, cx, foot, ov, east=True)


def p_chair_w(b, t, g, cx, foot, ov):
    p_chair_side(b, t, g, cx, foot, ov, east=False)


def p_stool(b, t, g, cx, foot, ov):
    lathe(b, cx, foot - 9 * K, [(0, 9), (2, 9), (3, 4), (4, 2.5)], alb=BRASS, mat=MAT_METAL, gloss=0.9, cap=False, vein=0)
    tube(b, [(cx, foot - 6), (cx, foot - 34)], 2.0, alb=BRASS, gloss=0.9)
    ring_y = foot - 16
    for a0 in np.linspace(0, math.pi, 8):
        pass
    tube(b, [(cx - 9, ring_y), (cx + 9, ring_y)], 1.0, alb=BRASS, gloss=0.9)
    rrect_slab(b, cx - 13, foot - 38, cx + 13, foot - 33, 2.0, BRASS, mat=MAT_METAL, gloss=0.9, rad=1.5)
    puffy(t, t.mask_ellipse(cx, foot - 40, 13, 13 * K + 2), 3.5, face=UP, gloss=0.45)


def p_booth_s(b, t, g, cx, foot, ov):
    # a booth bench facing us: a high tufted back behind its seat
    rrect_slab(b, cx - 54, foot - 74, cx + 54, foot - 22, 4.0, wood(b, WALNUT, 11), rad=3.0, gloss=0.45)
    back = t.mask_rrect(cx - 48, foot - 68, cx + 48, foot - 28, 6.0)
    n = ll.bevel_normals(back, FRONT, 6.0, 1.6)
    for k in range(-3, 4):
        for row in (foot - 56, foot - 40):
            d = np.hypot(t.X - (cx + k * 14), (t.Y - row) * 1.3)
            pull = np.exp(-(d / 5.0) ** 2)
            n[..., 0] += (t.X - (cx + k * 14)) / 5.0 * pull * -0.3
            n[..., 1] += (t.Y - row) / 5.0 * pull * -0.3
    t.put_full(back, _norm(n), (1, 1, 1), mat=MAT_MATTE, gloss=0.45, vein=0)
    rrect_slab(b, cx - 54, foot - 20, cx + 54, foot - 1, 3.0, wood(b, WALNUT_D, 12), rad=2.5, gloss=0.4)
    puffy(t, t.mask_rrect(cx - 50, foot - 30, cx + 50, foot - 18, 5.0), 5.0, face=_norm(UP * 0.6 + FRONT * 0.4), gloss=0.45)


def p_booth_seat(b, t, g, cx, foot, ov):
    # the seat of a booth bench whose back is in front of it (booth_back, drawn y-sorted over the sitters)
    rrect_slab(b, cx - 54, foot - 20, cx + 54, foot - 1, 3.0, wood(b, WALNUT_D, 13), rad=2.5, gloss=0.4)
    puffy(t, t.mask_rrect(cx - 50, foot - 30, cx + 50, foot - 16, 5.0), 5.0, face=_norm(UP * 0.7 + FRONT * 0.3), gloss=0.45)


def p_settee_s(b, t, g, cx, foot, ov):
    # a little velvet settee facing us: a low curved back behind its seat, a walnut frame, short turned legs
    top = [(cx + 52 * math.cos(a), foot - 40 - 10 * math.sin(a)) for a in np.linspace(0, math.pi, 24)]
    back = t.mask_poly([(cx + 52, foot - 22)] + top + [(cx - 52, foot - 22)])
    n = ll.bevel_normals(back, FRONT, 6.0, 1.6)
    for k in range(-3, 4):
        d = np.hypot(t.X - (cx + k * 13), (t.Y - (foot - 36)) * 1.3)
        pull = np.exp(-(d / 4.5) ** 2)
        n[..., 0] += (t.X - (cx + k * 13)) / 4.5 * pull * -0.3
        n[..., 1] += (t.Y - (foot - 36)) / 4.5 * pull * -0.3
    t.put_full(back, _norm(n), (1, 1, 1), mat=MAT_MATTE, gloss=0.45, vein=0)
    tube(b, top, 2.0, alb=WALNUT, mat=MAT_MATTE, gloss=0.5)
    for x in (cx - 46, cx + 46):
        lathe(b, x, foot - 2, [(0, 2.4), (4, 3.4), (8, 2.2), (10, 2.8)], alb=WALNUT_D, mat=MAT_MATTE, gloss=0.5, vein=0)
    rrect_slab(b, cx - 54, foot - 22, cx + 54, foot - 10, 3.0, wood(b, WALNUT, 21), rad=2.5, gloss=0.45)
    puffy(t, t.mask_rrect(cx - 50, foot - 30, cx + 50, foot - 18, 5.0), 5.0, face=_norm(UP * 0.6 + FRONT * 0.4), gloss=0.45)
    tube(b, [(cx - 54, foot - 12), (cx + 54, foot - 12)], 1.1, alb=BRASS, gloss=0.9)


def p_settee_n(b, t, g, cx, foot, ov):
    # the same settee seen from behind: its seat, then the curved back in front of it
    puffy(t, t.mask_rrect(cx - 50, foot - 34, cx + 50, foot - 24, 5.0), 5.0, face=UP, gloss=0.45)
    for x in (cx - 46, cx + 46):
        lathe(b, x, foot - 2, [(0, 2.4), (4, 3.4), (8, 2.2), (10, 2.8)], alb=WALNUT_D, mat=MAT_MATTE, gloss=0.5, vein=0)
    top = [(cx + 52 * math.cos(a), foot - 36 - 10 * math.sin(a)) for a in np.linspace(0, math.pi, 24)]
    back = b.mask_poly([(cx + 52, foot - 8)] + top + [(cx - 52, foot - 8)])
    slab(b, back, radius=4.0, alb=wood(b, WALNUT, 22), mat=MAT_MATTE, gloss=0.45, vein=0)
    inset = [(cx + 42 * math.cos(a), foot - 32 - 7 * math.sin(a)) for a in np.linspace(0, math.pi, 20)]
    pan = t.mask_poly([(cx + 42, foot - 14)] + inset + [(cx - 42, foot - 14)])
    puffy(t, pan, 4.0, gloss=0.4)
    tube(b, top, 2.0, alb=WALNUT, mat=MAT_MATTE, gloss=0.5)


PROPS = {
    "settee_s": ((56, 32), p_settee_s, True, (54, 6, 0.34)),
    "settee_n": ((56, 32), p_settee_n, True, (54, 6, 0.34)),
    "chair_s": ((22, 32), p_chair_s, True, (16, 5, 0.34)),
    "chair_n": ((22, 28), p_chair_n, True, (16, 5, 0.34)),
    "chair_e": ((22, 30), p_chair_e, True, (16, 5, 0.34)),
    "chair_w": ((22, 30), p_chair_w, True, (16, 5, 0.34)),
    "stool": ((18, 22), p_stool, True, (12, 4, 0.34)),
    "booth_s": ((56, 38), p_booth_s, True, (54, 6, 0.34)),
    "booth_seat": ((56, 16), p_booth_seat, True, (54, 6, 0.30)),
}


def make_prop(name):
    ll.PROPS.update(PROPS)
    ll.set_mood(MOOD)
    try:
        return ll.make_prop(name)
    finally:
        ll.set_mood(None)


def tex_wood(size=256):
    """Seamless wood grain for the plank floor (grayscale: light = pale grain)."""
    ys, xs = np.mgrid[0:size, 0:size].astype(float)
    u, v = xs / size, ys / size
    g = ll.fbm(u * 4, v * 16, 17, 4, 4, 16)
    rings = np.sin((v * 16 + g * 3.0) * math.pi * 2) * 0.5 + 0.5
    val = 0.55 * g + 0.45 * rings ** 3
    val = (val - val.min()) / (val.max() - val.min())
    a = (val * 255).astype(np.uint8)
    from PIL import Image
    return Image.fromarray(np.stack([a, a, a, np.full_like(a, 255)], -1), "RGBA")


def tall_sprites():
    """{file stem: (image, foot world px)} for the lounge's standing sprites, lit by the lounge's mood."""
    ll.set_mood(MOOD)
    try:
        out = {}
        for k in ("panel", "picture", "painting", "sconce", "window", "bottles", "door"):
            out["ll_wall_" + k] = (wall_piece(k), FOOT_M // 2)
        out["ll_wall_side"] = (side_piece(False), FOOT_M // 2)
        out["ll_wall_side_end"] = (side_piece(True), FOOT_M // 2)
        out["ll_wall_low"] = (low_wall(), FOOT_M // 2)
        out["ll_wall_post"] = (low_wall("post"), FOOT_M // 2)
        for k in ("a", "b", "c", "end", "return"):
            out["ll_bar_" + k] = (bar_piece(k), FOOT_M // 2)
        for k in ("a", "b", "c"):
            out["ll_round_table_" + k] = (table(k), 6)
        out["ll_booth_table"] = (booth_table(), 6)
        out["ll_booth_back"] = (booth_back(), 4)
        out["ll_floor_lamp"] = (floor_lamp(), 6)
        return out
    finally:
        ll.set_mood(None)
