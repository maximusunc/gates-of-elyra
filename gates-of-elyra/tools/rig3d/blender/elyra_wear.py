"""
The clothes and hats sold in the Bazaar (the tailor's and the hatter's), as more of the player's skins (elyra_player.py:
skins() is added to its SKINS). Everything a player could already wear is made there; this file only adds.

Two ways of making a skin. Cloth that hugs the body is sculpted as elyra_player does it, from tubes and balls. A HAT, a cape
and a poncho are thin, crisp things, which melted shapes make lumpy of, so they're MADE: rings of points joined into quads
("mesh"), with their own say on which bones move each point ("bind").

HATS are all built in one frame, tipped back a little (LINE, TILT): below that plane is the face, above it the hat. So that no
haircut, crest or robot's corner comes through, hair and heads carry a SHAPE KEY "hat" (a second place for every point, which
the game blends to when a hat is on) that presses what's above the line in under the hat. The crown of flowers presses only a
band where it sits ("crown"). Ears, horns and antennae are left alone: they poke through, as they would.
"""

import math

import numpy as np

# ------------------------------------------------------------------ the hat's frame, in hundredths of the head's radius

LINE = np.array([-4.0, 0.0, 28.0])      # where the hats' own middle is: (forward, to their left, up) from the head's middle
TILT = math.radians(12)                 # front up, back down: the eyes stay clear and the nape is covered
SEGMENTS = 44                           # round a hat


def _smoothstep(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def _local(lf, lx, u, roll=0.0):
    """(forward, left, up) in a hat's frame -> from the head's middle."""
    lf, lx, u = np.broadcast_arrays(*[np.asarray(a, float) for a in (lf, lx, u)])
    lx, u = lx * math.cos(roll) - u * math.sin(roll), lx * math.sin(roll) + u * math.cos(roll)
    return np.stack([LINE[0] + lf * math.cos(TILT) - u * math.sin(TILT), lx, LINE[2] + lf * math.sin(TILT) + u * math.cos(TILT)], -1)


def _grid(rows, wrap=True):
    """Quads between consecutive rows of points (each row the same length); wrap: a row's last point joins its first."""
    rows = np.asarray(rows, float)
    n, m = rows.shape[0], rows.shape[1]
    at = np.arange(n * m).reshape(n, m)
    nxt = np.roll(at, -1, 1) if wrap else at[:, 1:]
    here = at if wrap else at[:, :-1]
    quads = np.stack([here[:-1], here[1:], nxt[1:], nxt[:-1]], -1).reshape(-1, 4)
    return rows.reshape(-1, 3), quads


def _join(*parts):
    first = np.cumsum([0] + [len(v) for v, _ in parts])
    return np.vstack([v for v, _ in parts]), np.vstack([q + n for (_, q), n in zip(parts, first)])


def _revolve(profile, wide=1.02, roll=0.0, shift=None, ripple=None):
    """A hat's piece, turned on the lathe: profile is (radius, height) pairs from the middle of the top outward, down and
    back under. wide: how much wider than long. shift: height -> (forward, left) its middle leans by. ripple: (angle,
    height) -> how much further out."""
    t = np.linspace(0, 2 * math.pi, SEGMENTS, endpoint=False)
    rows = []
    for r, u in profile:
        lean = shift(u) if shift else (0.0, 0.0)
        out = r + (ripple(t, u) if ripple else 0.0)
        rows.append(_local(out * np.cos(t) + lean[0], out * np.sin(t) * wide + lean[1], u, roll))
    return _grid(rows)


def _ball(centre, half, way=(0, 0, 1), n=10, m=7):
    """A little egg: half sizes (across, across, along `way`)."""
    w = np.array(way, float) / np.linalg.norm(way)
    a = np.cross(w, (1, 0, 0) if abs(w[0]) < 0.9 else (0, 1, 0))
    a /= np.linalg.norm(a)
    b = np.cross(w, a)
    rows = []
    for k in range(m):
        e = math.pi * (0.5 - (k + 0.02) / (m - 1 + 0.04))
        rows.append([np.array(centre) + half[0] * math.cos(e) * math.cos(s) * a + half[1] * math.cos(e) * math.sin(s) * b
                     + half[2] * math.sin(e) * w for s in np.linspace(0, 2 * math.pi, n, endpoint=False)])
    return _grid(rows)


# ------------------------------------------------------------------ the hats: [(region, maker)] each

def _straw():
    crown = [(1, 92), (50, 91), (82, 85), (100, 70), (109, 45), (113, 16), (114, 2)]
    brim = [(112, 8), (134, 2), (156, -3), (170, -4), (174, -10), (168, -15), (142, -11), (112, -5), (96, -3)]
    weave = [(146, 1), (156, -1), (163, -2)]
    return [("hat", lambda: _revolve(crown)), ("hat", lambda: _revolve(brim)), ("hat_fold", lambda: _revolve(weave)),
            ("trim", lambda: _revolve([(111, 42), (117, 38), (119, 14), (114, 9)]))]


def _beanie():
    back = lambda u: (-0.0032 * max(u, 0) ** 2, 0.0)
    rib = lambda t, u: 1.6 * np.abs(np.sin(t * 11))
    crown = [(1, 112), (40, 109), (74, 96), (97, 74), (109, 46), (113, 18), (112, 2)]
    cuff = [(108, 30), (118, 27), (122, 14), (121, -2), (116, -9), (100, -7)]
    pom = lambda: _join(_ball(_local(-40, 0, 118), (26, 26, 24)), _ball(_local(-30, 9, 129), (13, 13, 12)),
                        _ball(_local(-52, -10, 122), (13, 13, 12)))
    return [("hat", lambda: _revolve(crown, shift=back)), ("hat_fold", lambda: _revolve(cuff, ripple=rib)), ("trim", pom)]


def _visor():
    """The cap's peak: a tongue out to the front, a little curved."""
    top, under = [], []
    for reach, drop in ((0.0, 0), (0.3, -1), (0.62, -5), (0.88, -10), (1.0, -14)):
        row_t, row_u = [], []
        for s in np.linspace(-1, 1, 17):
            a = s * math.radians(58)
            r = 108 + reach * 68 * max(0.0, 1 - abs(s) ** 3)
            p = (r * math.cos(a), r * math.sin(a) * 1.02)
            row_t.append(_local(p[0], p[1], 10 + drop - 16 * s * s * reach))
            row_u.append(_local(p[0], p[1], 0 + drop - 16 * s * s * reach))
        top.append(row_t)
        under.append(row_u)
    return _grid(top + under[::-1], wrap=False)


def _cap():
    crown = [(1, 100), (42, 97), (76, 86), (100, 64), (111, 34), (113, 8), (110, -2), (98, -2)]
    front = lambda: _join(_ball(_local(98, 0, 52), (34, 24, 9), way=_local(1, 0, 0.62) - LINE))
    return [("hat", lambda: _revolve(crown)), ("hat_fold", _visor), ("trim", front),
            ("trim", lambda: _ball(_local(0, 0, 103), (13, 13, 8)))]


def _beret():
    lean = lambda u: (-6.0, -0.22 * max(u - 30, 0))
    crown = [(1, 99), (46, 98), (90, 92), (120, 78), (131, 60), (124, 48), (112, 40), (104, 33), (96, 36)]
    band = [(103, 45), (111, 38), (108, 27), (100, 29)]
    return [("hat", lambda: _revolve(crown, roll=math.radians(9), shift=lean, wide=1.04)),
            ("hat_fold", lambda: _revolve(band, roll=math.radians(4))),
            ("hat_fold", lambda: _ball(_local(-6, -18, 110), (8, 8, 15), way=(0, -0.4, 1)))]


def _witch():
    def crook(u):
        t = max(u - 60, 0) / 120.0
        return (-52.0 * t ** 2, -34.0 * t ** 2)

    cone = [(1, 197), (7, 192), (16, 178), (27, 160), (42, 138), (60, 114), (80, 90), (96, 68), (108, 44), (113, 20), (113, 4)]
    brim = [(110, 10), (132, 3), (154, -5), (167, -9), (170, -15), (163, -19), (138, -13), (112, -6), (96, -3)]
    ripple = lambda t, u: 7 * np.sin(3 * t + 0.8) * (1 if u < -2 else 0)
    buckle = lambda: _ball(_local(116, 0, 26), (5, 14, 14), way=(0, 0, 1))
    return [("hat", lambda: _revolve(cone, shift=crook)), ("hat", lambda: _revolve(brim, ripple=ripple)),
            ("trim", lambda: _revolve([(108, 44), (116, 38), (120, 14), (113, 8)])), ("gold", buckle)]


def _flowers():
    """A vine round the head, leaves along it and seven flowers, fuller in front."""
    vine = [(106, 20), (112, 22), (117, 16), (112, 9), (106, 12)]
    out = [("leaf", lambda: _revolve(vine))]

    def flower(deg, size):
        def petals(a=math.radians(deg)):
            normal = _local(math.cos(a), math.sin(a), 0.30) - LINE
            normal /= np.linalg.norm(normal)
            centre = _local(120 * math.cos(a), 122 * math.sin(a), 20)
            along = np.cross(normal, (0, 0, 1))
            along /= np.linalg.norm(along)
            up = np.cross(along, normal)
            return _join(*[_ball(centre + size * 0.86 * (math.cos(k) * along + math.sin(k) * up),
                                 (size * 0.66, size * 0.66, size * 0.42), way=normal) for k in np.arange(5) * 2 * math.pi / 5 + math.pi / 2])

        def middle(a=math.radians(deg)):
            normal = _local(math.cos(a), math.sin(a), 0.30) - LINE
            normal /= np.linalg.norm(normal)
            return _ball(_local(120 * math.cos(a), 122 * math.sin(a), 20) + normal * size * 0.42, (size * 0.52, size * 0.52, size * 0.45), way=normal)

        return petals, middle

    for i, (deg, size) in enumerate(((0, 19), (48, 17), (-48, 17), (100, 18), (-100, 18), (152, 15), (-152, 15))):
        petals, middle = flower(deg, size)
        out += [(("hat", "trim")[(i + 1) // 2 % 2], petals), ("gold", middle)]
    for deg, lift in ((24, 27), (-24, 8), (74, 6), (-74, 30), (126, 27), (-126, 8), (180, 22)):
        a = math.radians(deg)
        out.append(("leaf", lambda a=a, lift=lift: _ball(_local(117 * math.cos(a), 119 * math.sin(a), lift), (9, 9, 20),
                                                      way=_local(-math.sin(a), math.cos(a), (lift - 17) / 30) - LINE)))
    return out


def _turban():
    """A full wrapped dome, two folds crossing over the brow with a jewel where they meet."""
    def body(t, u):
        return 2.5 * np.sin(2 * t + u / 14.0)

    dome = [(1, 118), (46, 115), (86, 100), (110, 76), (121, 48), (120, 20), (113, 2), (104, -6), (94, -4)]
    back = lambda u: (-0.0012 * max(u, 0) ** 2, 0.0)

    def fold(sign, high):
        def make():
            rows = []
            steps = np.linspace(0, 2 * math.pi, SEGMENTS, endpoint=False)
            ring = [(0, -8), (5, -5), (7, 2), (3, 9), (-3, 9)]
            for bulge, du in ring[::-1]:
                u = high + du + sign * 26 * np.sin(steps)
                r = np.interp(u, [-8, 2, 20, 48, 76, 100, 115, 130], [105, 114, 121, 122, 111, 88, 50, 2]) + bulge - 1
                rows.append(_local(r * np.cos(steps) - 0.0012 * np.maximum(u, 0) ** 2, r * np.sin(steps) * 1.02, u))
            return _grid(rows)
        return make

    jewel = lambda: _ball(_local(126, 0, 40), (13, 15, 10), way=(1, 0, 0.3))
    setting = lambda: _ball(_local(122, 0, 40), (19, 21, 9), way=(1, 0, 0.3))
    return [("hat", lambda: _revolve(dome, shift=back, ripple=body)), ("hat_fold", fold(1, 32)), ("hat", fold(-1, 40)),
            ("hat_fold", fold(1, 72)), ("gold", setting), ("trim", jewel)]


HATS = {"straw": _straw, "beanie": _beanie, "cap": _cap, "beret": _beret, "witch": _witch, "flowers": _flowers, "turban": _turban}
PRESSES = {"hat": "hat", "crown": "crown"}      # the shape keys that hair and heads carry


# ------------------------------------------------------------------ pressing hair and heads in under a hat

def press(p, how):
    """p: points from the head's middle (hundredths of its radius). Returns where each goes under a hat ("hat": all above the
    line, in under a dome) or under the crown of flowers ("crown": only where the vine runs)."""
    u = -(p[:, 0] - LINE[0]) * math.sin(TILT) + (p[:, 2] - LINE[2]) * math.cos(TILT)
    centre = np.array([LINE[0], 0.0, 12.0])
    away = p - centre
    far = np.linalg.norm(away, axis=1)
    if how == "hat":
        much, most = _smoothstep((u + 14) / 14), 101.0
    else:
        much, most = _smoothstep(1.6 - np.abs(u - 16) / 24), 108.0
    scale = np.where(far > most, most / np.maximum(far, 1e-6), 1.0)
    return p + away * ((scale - 1.0) * much)[:, None]


# ------------------------------------------------------------------ the clothes

def skins(P):
    """More of the player's objects. P: elyra_player, whose measures and helpers these are made with."""
    U, S = P.U, P.STRETCH
    at, tube = P._at, P._tube

    def on_head(make):
        def mesh():
            v, q = make()
            return (P.HEAD + v * P.R / 100) * U, q
        return mesh

    def head_only(v):
        return {"head": np.ones(len(v))}

    out = {}
    for name, make in HATS.items():
        out["hat_" + name] = [dict(region=region, mesh=on_head(m), bind=head_only) for region, m in make()]

    # ---- a shirt in the trim's colour, worn under the cape, the poncho and the waistcoat
    def shirt(paint=None, lines=()):
        s = P._top(P.TORSO, P.SLEEVE, 105, paint=paint, lines=lines)
        s["shirt"] = True      # its arms are "sleeve" (which the look colours as the shirt, under these tops)
        if paint is None:
            s["region"] = "trim"
        return s

    def ring(z, rx, ry, f, t, wave=0.0, waves=0):
        r = 1.0 + wave * np.sin(waves * t)
        return np.stack([(f + ry * r * np.cos(t)) * U, rx * r * np.sin(t) * U, np.full(len(t), z) * S * U], 1)

    def heights(v):
        return v[:, 2] / U / S

    def shares(v, **by_bone):
        return {b.replace("_L", ".L").replace("_R", ".R"): w for b, w in by_bone.items()}

    # ---- the cape: a cloth down the back from the shoulders, open in front. It has a bone of its own ("cape"), which the
    # walk and the run swing out behind.
    def cape_side(outer):
        rows = []
        for z, rx, ry, open_, f in ((222, 26, 24, 158, -2), (214, 46, 31, 142, -3), (198, 62, 39, 118, -4), (170, 63, 42, 104, -6), (140, 66, 45, 100, -8),
                                    (110, 70, 49, 100, -10), (80, 74, 53, 102, -12), (58, 77, 56, 103, -13)):
            a = np.radians(np.linspace(-open_, open_, 33))
            thin = 0.0 if outer else 3.0
            fold = 1.0 + 0.045 * np.cos(a * 9) * max(0.0, (200 - z) / 140)
            rows.append(np.stack([(f - (ry - thin) * fold * np.cos(a)) * U, (rx - thin) * fold * np.sin(a) * U,
                                  (z - (1.5 if not outer else 0) + (5 * np.cos(a * 9) if z < 60 else 0 * a)) * S * U], 1))
        return rows

    def cape_mesh():
        a, b = cape_side(True), cape_side(False)
        return _join(_grid([r[::-1] for r in a], wrap=False), _grid(b, wrap=False))

    def cape_bind(v):
        z = heights(v)
        swing = _smoothstep((200 - z) / 90)
        collar = _smoothstep((z - 196) / 20)
        return {"chest": (1 - swing), "cape": swing * (1 - 0 * collar)}

    clasp = [("ball", at(29, 16, 209), (6 * U, 9 * U, 9 * U))]
    out["shirt"] = [shirt()]
    out["top_cape"] = [
        dict(region="top", mesh=cape_mesh, bind=cape_bind, belly=True, drape=True),
        P._on_chest("gold", clasp[0], only=1), P._on_chest("gold", clasp[0], only=-1),
        P._on_chest("top", ("tube", [(*at(27, -15, 209), 3 * U, 3.5 * U), (*at(29, 15, 209), 3 * U, 3.5 * U)])),
    ]

    # ---- the poncho: a square of weave over the shoulders, coming to a point front and back, with bands along its hem
    drop = 52.0                                 # how much lower the points hang than the sides

    # (one row of the weave to the next: z, half width, half depth, and how far the points hang below the sides there)
    weave = np.array([(228, 19, 18, 0), (217, 34, 28, 0), (203, 59, 39, 0), (185, 73, 48, 0.10), (168, 81, 52, 0.32), (153, 86, 56, 0.64), (142, 89, 58, 1.0)])

    def poncho_rows(at_, thin):
        t = np.linspace(0, 2 * math.pi, 64, endpoint=False)
        point = np.abs(np.cos(t)) ** 1.5        # 1 at the front and the back
        rows = []
        for k in at_:
            z, rx, ry, low = [np.interp(k, np.arange(len(weave)), weave[:, i]) for i in range(4)]
            rows.append(ring(z, rx - thin, ry - thin, -2, t, 0.02 * low, 12))
            rows[-1][:, 2] -= point * drop * low * S * U
        return rows

    def poncho_band(first, last, inside=False):
        def mesh():
            rows = poncho_rows(np.linspace(first, last, int(math.ceil((last - first) * 3)) + 1), 3.0 if inside else 0.0)
            return _grid(rows[::-1] if inside else rows)
        return mesh

    def poncho_hem():
        return _grid([poncho_rows([6.0], 0.0)[0], poncho_rows([6.0], 3.0)[0]])

    def poncho_bind(v):
        x = v[:, 1] / U
        over = _smoothstep((np.abs(x) - 30) / 34) * _smoothstep((212 - heights(v)) / 40) * 0.5
        left = x > 0
        return {"chest": 1 - over, "upper_arm.L": over * left, "upper_arm.R": over * ~left}

    cloth = lambda region, mesh: dict(region=region, mesh=mesh, bind=poncho_bind, belly=True, drape=True)
    out["top_poncho"] = [
        cloth("top", poncho_band(0.0, 3.3)), cloth("trim", poncho_band(3.3, 3.95)), cloth("top", poncho_band(3.95, 4.5)),
        cloth("trim", poncho_band(4.5, 5.15)), cloth("top", poncho_band(5.15, 5.65)), cloth("trim", poncho_band(5.65, 6.0)),
        cloth("top", poncho_band(0.0, 6.0, inside=True)), cloth("trim", poncho_hem),
        P._on_chest("trim", ("tube", [(*at(20, 0, 221), 5 * U, 16 * U), (*at(34, 0, 204), 3.5 * U, 4 * U)]), only=1),
    ]

    # ---- the waistcoat: the shirt, with a sleeveless front and back over it
    def vest(f, x, z):
        deep = np.clip((z - 150) / 62, 0, 1)
        shirt_front = (f > 0) & (np.abs(x) < 25 * deep)
        below = z < 122 - np.where(f > 0, 15 * np.clip(1 - np.abs(np.abs(x) - 17) / 13, 0, 1), 0)
        return np.where(shirt_front | below | (z > 214), "trim", None)

    out["top_waistcoat"] = [shirt(paint=vest, lines=[(2, 214)])] + [P._on_chest("gold", ("ball", at(f, 0, z), (4 * U, 6 * U, 6 * U)))
                                                                    for f, z in ((28.5, 147), (29.5, 133))]

    # ---- the robe: long, wide-sleeved, belted
    robe = tube([(-1, 0, 36, 62, 41), (-1, 0, 62, 57, 37), (-1, 0, 92, 51, 33), (-1, 0, 124, 45, 29), (-1, 0, 160, 46, 30),
                 (-1, 0, 196, 42.5, 27.5), (-1, 0, 214, 29, 22), (0, 0, 224, 21, 20)])
    wide_sleeve = P._arm_tube([(-6, 12, 13, 0), (20, 12, 14, 0), (46, 13.5, 15.5, 0), (72, 17, 19.5, 0), (87, 20, 22, 0)])

    def robe_paint(f, x, z):
        return np.where((z > 118) & (z < 135), "trim", np.where(z < 49, "trim", np.where((f > 0) & (x > 2) & (x < 9) & (z > 135), "trim", None)))

    knot = ("tube", [(*at(30, 12, 126), 6 * U, 7 * U), (*at(36, 17, 108), 4.5 * U, 5 * U), (*at(41, 20, 86), 5.5 * U, 5 * U)])
    out["top_robe"] = [P._top(robe, wide_sleeve, 36, skirt=(122, 70), paint=robe_paint, lines=[(2, 49), (2, 118), (2, 135)]),
                       P._on_chest("trim", ("ball", at(29, 8, 126), (6 * U, 9 * U, 9 * U)), only=1), P._on_chest("trim", knot, only=1)]

    # ---- a skirt, and wide trousers gathered at the ankle
    flare = tube([(-1, 0, 62, 62, 44), (-1, 0, 90, 54, 36), (-1, 0, 118, 46, 30), (-1, 0, 136, 42, 26)])
    out["bottom_skirt"] = [dict(region="bottom", shapes=[(flare, 0)], smooth=3, hem=64, skirt=(122, 92), blend=0.022, weights=[(("hips", "spine"), [flare])])]
    baggy = tube([(-1, 23, 114, 22, 23), (1, 26, 88, 27, 27), (1, 27, 60, 28, 28), (-2, 26, 40, 24, 24), (-3, 24, 31, 13, 14)])
    cuff = tube([(-3, 24, 32, 15.5, 16.5), (-4, 24, 20, 14.5, 15.5)])
    out["bottom_baggy"] = [P._bottom(baggy), dict(region="bottom", shapes=[(cuff, 0)], weights=[(("shin",), [cuff])], blend=0.01, fine=0.7)]
    return out
