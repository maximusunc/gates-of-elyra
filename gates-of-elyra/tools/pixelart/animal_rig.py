"""The companion animals as small 3D PUPPETS, drawn as fine pixel art.

WHY. The first animals were hand-typed 32x32 maps: a head eight pixels across, with no
room for a face that can tilt, and every new pose a new drawing per animal per facing.
Here each animal is ONE model: balls and tapered tubes for a body, legs, neck, head,
muzzle, ears and tail, in the old sprite's units (so it stands as big as it did). A POSE
is where the joints are (feet are placed and the legs solve themselves), and the tool
draws that pose from any of the five facings. A new pose is a few numbers and appears in
every facing at once; a walk is a pose per frame.

HOW IT IS DRAWN. Every part is a row of spheres. Looking down at the animal from a
little above (PITCH), each sphere is a disc with a depth; the nearest surface wins each
sample, and what colour it is comes from the part's MATERIAL, a rule over the surface's
direction (a fox is cream where its body faces down or its chest faces forward). That
picture is made at SS samples per sprite pixel and each pixel takes the shade most of
its samples have, so edges are decided, not blurred: pixel art, at twice the old detail
(a 64-pixel cell shown at 32). Then one dark pixel goes round the outside, and a pixel
that sits just behind a nearer part is shaded, which is what separates a leg from the
body behind it.

Shades: the animal's three (animals.py: dark, base, light) plus the eye; any of them may
also be 'in shadow' (a darker step of the same colour).

    python animal_rig.py [outdir]     # <species>_turnaround.png for looking at
"""

import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import animals                      # noqa: E402
from generator import OUTLINE       # noqa: E402

UNITS = 32          # the old cell, in model units
CELL = 64           # the new cell, in pixels
SS = 4              # samples per pixel, each way
GROUND = 26.5       # the ground line, in units from the cell's top
PITCH = math.radians(28)
VIEWS = {"down": 90, "down_right": 45, "right": 0, "up_right": -45, "up": -90}

D, B, L, E, K = 1, 2, 3, 4, 5  # dark, base, light, eye, keratin (a beak, bare legs: not the coat)
SHADOW = 8                     # added to a shade: the same colour, a step darker


# ───────────────────────────── materials ─────────────────────────────
# A material turns a surface's direction (its normal, in the animal's own axes: x forward,
# y up, z to its right) into a shade.

def flat(tone):
    return lambda n, p: np.full(n.shape[0], tone, dtype=np.uint8)


def under(top, below, at=-0.25):
    """`below` where the surface faces down past `at` (a belly)."""
    return lambda n, p: np.where(n[:, 1] < at, below, top).astype(np.uint8)


def bib(top, below, at=-0.25, front=0.45):
    """A belly, and a chest too: `below` also where the surface faces forward."""
    return lambda n, p: np.where((n[:, 1] < at) | (n[:, 0] > front), below, top).astype(np.uint8)


def mask(top, face, fwd=0.15, up=0.55):
    """A face: `face` where the head's surface looks forward and not up."""
    return lambda n, p: np.where((n[:, 0] > fwd) & (n[:, 1] < up), face, top).astype(np.uint8)


# ───────────────────────────── the model ─────────────────────────────

class Parts:
    """A pose's spheres: (x, y, z, r, material index, shadowed)."""

    def __init__(self):
        self.s = []
        self.mats = []

    def _mat(self, m):
        if isinstance(m, int):
            m = flat(m)
        self.mats.append(m)
        return len(self.mats) - 1

    def ball(self, p, r, mat, shade=False):
        self.s.append((p[0], p[1], p[2], r, self._mat(mat), shade))

    def tube(self, p0, p1, r0, r1, mat, shade=False):
        """A tapered tube from p0 to p1: spheres close enough to read as one surface."""
        mi = self._mat(mat)
        p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
        n = max(2, int(np.linalg.norm(p1 - p0) / (0.35 * max(min(r0, r1), 0.3))) + 1)
        for i in range(n + 1):
            t = i / n
            p = p0 + (p1 - p0) * t
            self.s.append((p[0], p[1], p[2], r0 + (r1 - r0) * t, mi, shade))

    def chain(self, pts, radii, mat, shade=False):
        for (a, b), (ra, rb) in zip(zip(pts, pts[1:]), zip(radii, radii[1:])):
            self.tube(a, b, ra, rb, mat, shade)


def render(parts, yaw_deg):
    """-> (tone, depth) arrays at CELL x CELL. tone 0 is empty; depth grows toward the eye."""
    if hasattr(parts, "render"):      # a pose of a 3D model (model_rig.py) draws itself
        return parts.render(yaw_deg)
    n = CELL * SS
    k = CELL / UNITS * SS                       # samples per unit
    a = math.radians(yaw_deg)
    ca, sa, cp, sp = math.cos(a), math.sin(a), math.cos(PITCH), math.sin(PITCH)
    tone = np.zeros((n, n), np.uint8)
    depth = np.full((n, n), -1e9)
    for x, y, z, r, mi, shade in parts.s:
        vx = x * ca - z * sa                    # screen right
        tw = x * sa + z * ca                    # toward the viewer, along the ground
        su = y * cp - tw * sp                   # screen up
        dz = y * sp + tw * cp                   # toward the eye
        cx, cy, rr = (UNITS / 2 + vx) * k, (GROUND - su) * k, r * k
        x0, x1 = max(0, int(cx - rr)), min(n, int(cx + rr) + 2)
        y0, y1 = max(0, int(cy - rr)), min(n, int(cy + rr) + 2)
        if x0 >= x1 or y0 >= y1:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5 - cx, np.arange(y0, y1) + 0.5 - cy)
        d2 = rr * rr - gx * gx - gy * gy
        hit = d2 > 0
        if not hit.any():
            continue
        h = np.sqrt(np.where(hit, d2, 0.0))
        dep = dz * k + h
        win = hit & (dep > depth[y0:y1, x0:x1])
        if not win.any():
            continue
        # The surface's direction, back in the animal's own axes.
        nr, nu, nw = gx[win] / rr, -gy[win] / rr, h[win] / rr
        nvy = nu * cp + nw * sp
        ntw = -nu * sp + nw * cp
        normal = np.stack([nr * ca + ntw * sa, nvy, -nr * sa + ntw * ca], axis=1)
        t = parts.mats[mi](normal, None)
        if shade:
            t = np.where(t == E, t, t + SHADOW).astype(np.uint8)
        sub_t, sub_d = tone[y0:y1, x0:x1], depth[y0:y1, x0:x1]
        sub_t[win] = t
        sub_d[win] = dep[win]
    return _vote(tone, depth)


def _vote(tone, depth):
    """Each pixel takes the shade most of its samples have (an eye wins on a third)."""
    t = tone.reshape(CELL, SS, CELL, SS).transpose(0, 2, 1, 3).reshape(CELL, CELL, SS * SS)
    d = depth.reshape(CELL, SS, CELL, SS).transpose(0, 2, 1, 3).reshape(CELL, CELL, SS * SS)
    out = np.zeros((CELL, CELL), np.uint8)
    filled = (t > 0).sum(axis=2)
    best_n = np.zeros((CELL, CELL), int)
    for v in np.unique(t):
        if v == 0:
            continue
        c = (t == v).sum(axis=2)
        take = c > best_n
        out[take], best_n[take] = v, c[take]
    eye = (t == E).sum(axis=2) >= SS * SS * 0.3
    out[eye] = E
    out[filled < SS * SS * 0.5] = 0
    dm = np.where(t > 0, d, np.nan)
    import warnings
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        dmean = np.nanmean(dm, axis=2)
    dmean[out == 0] = -1e9
    return out, dmean


def colourise(tone, depth, ramp, step=1.1):
    """Shades -> colours, a shaded pixel just behind any nearer part, and the outline."""
    k = CELL / UNITS * SS
    t = tone.copy()
    behind = np.zeros(t.shape, bool)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        other = np.roll(depth, (dy, dx), axis=(0, 1))
        behind |= (other - depth > step * k) & (t > 0) & (np.roll(t, (dy, dx), axis=(0, 1)) > 0)
    t = np.where(behind & (t != E) & (t != K) & (t < SHADOW), t + SHADOW, t)
    cols = {D: ramp[0], B: ramp[1], L: ramp[2], E: (22, 18, 24), K: (222, 150, 58)}
    img = np.zeros((CELL, CELL, 4), np.uint8)
    for v in np.unique(t):
        if v == 0:
            continue
        base = cols[v & 7]
        if v >= SHADOW:
            base = tuple(int(c * 0.76) for c in base)
        img[t == v] = base + (255,)
    solid = t > 0
    edge = np.zeros(solid.shape, bool)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        sh = np.roll(solid, (dy, dx), axis=(0, 1))
        if dy == 1:
            sh[0, :] = False
        elif dy == -1:
            sh[-1, :] = False
        elif dx == 1:
            sh[:, 0] = False
        else:
            sh[:, -1] = False
        edge |= sh
    img[edge & ~solid] = OUTLINE
    return Image.fromarray(img, "RGBA")


# ───────────────────────────── a quadruped ─────────────────────────────

def _ik(hip, foot, a, b, bend):
    """The knee of a two-bone leg in the x/y plane. bend +1 = knee forward, -1 = back."""
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    d = max(1e-6, min(math.hypot(dx, dy), a + b - 1e-4))
    along = (a * a - b * b + d * d) / (2 * d)
    off = math.sqrt(max(a * a - along * along, 0.0))
    ux, uy = dx / math.hypot(dx, dy), dy / math.hypot(dx, dy)
    return (hip[0] + ux * along - uy * off * -bend, hip[1] + uy * along + ux * off * -bend)


STAND = {}


class Quadruped:
    """A four-legged animal. `spec` is its build; a pose is a dict over these defaults:

    hip, sho      (dx, dy) the hips' and shoulders' offset from standing
    feet          {"fl","fr","hl","hr": (dx, dy)} each foot's offset from where it stands
    neck          degrees the neck rises from level (standing: spec["neck"])
    head          degrees the nose is tipped DOWN from level
    turn          degrees the head is turned to its left (+) or right (-)
    tail          [(up, side), ...] degrees per tail segment, from straight back
    ears          degrees the ears are laid back
    blink         eyes shut
    """

    def __init__(self, spec):
        self.c = spec

    def build(self, pose=None):
        c, q = self.c, dict(pose or {})
        P = Parts()
        hx, hy = q.get("hip", (0, 0))
        sx, sy = q.get("sho", (0, 0))
        hip = np.array([-c["length"] / 2 + hx, c["hip_h"] + hy, 0.0])
        sho = np.array([c["length"] / 2 + sx, c["sho_h"] + sy, 0.0])
        feet = q.get("feet", {})
        body = c["body_mat"]

        # legs (drawn as part of one depth picture, so order here doesn't matter)
        for name, joint, bend, zs in (("fl", sho, -1, -1), ("fr", sho, -1, 1), ("hl", hip, 1, -1), ("hr", hip, 1, 1)):
            front = name[0] == "f"
            z = zs * c["stance"]
            top = np.array([joint[0], joint[1] - (c["sho_drop"] if front else c["hip_drop"]), z])
            fx, fy = feet.get(name, (0, 0))
            rest_x = (c["length"] / 2 + c["fore_x"]) if front else (-c["length"] / 2 + c["hind_x"])
            foot = (rest_x + fx, c["paw_r"] + fy)
            a, b = (c["fore"], c["fore"]) if front else (c["hind"], c["hind"])
            ft = np.array([foot[0], foot[1], z])
            shin = c.get("pastern" if front else "hock", 0.0)
            if shin > 0.0:
                # A real leg has THREE parts. The lowest (the long hind foot up to the hock, the
                # short pastern up to the wrist) stands nearly upright on the paw and tips back as
                # the paw lifts; the two above it are solved to reach its top. That gives the hind
                # leg its Z: thigh forward to the knee, shank back to a high hock, then straight down.
                lean = q.get("hock" if not front else "wrist", None)
                if isinstance(lean, dict):
                    lean = lean.get(name)
                if lean is None:
                    lean = c.get("pastern_lean" if front else "hock_lean", 8.0) + c.get("lift_lean", 22.0) * max(fy, 0.0)
                la = math.radians(lean)
                ankle = np.array([foot[0] - math.sin(la) * shin, foot[1] + math.cos(la) * shin, z])
                if ankle[1] < c["leg_r"]:
                    ankle[1] = c["leg_r"]
                if front:
                    a, b = c["upper"], c["fore"]
                else:
                    a, b = c["thigh"], c["hind"]
                kx, ky = _ik((top[0], top[1]), (ankle[0], ankle[1]), a, b, bend)
                if ky < c["leg_r"]:       # folded right down (sitting, lying): the joint goes up, not into the ground
                    kx, ky = _ik((top[0], top[1]), (ankle[0], ankle[1]), a, b, -bend)
                    ky = max(ky, c["leg_r"])
                knee = np.array([kx, ky, z])
                thick = c.get("thigh_r", c["leg_r"] * 1.9) if not front else c.get("upper_r", c["leg_r"] * 1.5)
                P.tube(top, knee, thick, c["leg_r"] * 1.2, c["leg_mat"])
                P.tube(knee, ankle, c["leg_r"] * 1.15, c["leg_r"] * 0.9, c.get("shank_mat", c["leg_mat"]) if not front else c.get("forearm_mat", c["sock_mat"]))
                P.tube(ankle, ft, c["leg_r"] * 0.9, c["leg_r"] * 0.8, c["sock_mat"])
                P.ball(ft + np.array([c["paw_r"] * 0.35, 0, 0]), c["paw_r"], c["sock_mat"])
                continue
            kx, ky = _ik((top[0], top[1]), foot, a, b, bend)
            knee = np.array([kx, ky, z])
            P.tube(top, knee, c["leg_r"] * (1.25 if not front else 1.1), c["leg_r"], c["leg_mat"])
            P.tube(knee, ft, c["leg_r"], c["leg_r"] * 0.85, c["sock_mat"])
            P.ball(ft + np.array([c["paw_r"] * 0.35, 0, 0]), c["paw_r"], c["sock_mat"])

        # body: a rump, a ribcage, and the waist between
        P.tube(hip, sho, c["rump_r"], c["chest_r"], body)
        P.ball(hip, c["rump_r"] * 1.04, body)
        P.ball(sho, c["chest_r"] * 1.04, body)

        # neck and head
        na = math.radians(q.get("neck", c["neck"]))
        base = sho + np.array([c["chest_r"] * 0.35, c["chest_r"] * 0.45, 0])
        hc = base + np.array([math.cos(na), math.sin(na), 0]) * c["neck_len"]
        P.tube(base, hc, c["chest_r"] * 0.78, c["head_r"] * 0.8, c["neck_mat"])
        pit, yaw = math.radians(q.get("head", 0.0)), math.radians(q.get("turn", 0.0))

        def at(x, y, z):
            # the head's own axes: x out of the nose, y out of the crown, z to its right
            x, y = x * math.cos(pit) + y * math.sin(pit), -x * math.sin(pit) + y * math.cos(pit)
            x, z = x * math.cos(yaw) + z * math.sin(yaw), -x * math.sin(yaw) + z * math.cos(yaw)
            return hc + np.array([x, y, z])

        r = c["head_r"]
        hm = c["head_mat"]
        # Materials read the surface in the ANIMAL's axes; a tipped or turned head keeps its
        # face because the mask is asked in the head's own.
        cpit, spit, cyaw, syaw = math.cos(pit), math.sin(pit), math.cos(yaw), math.sin(yaw)

        def head_local(m):
            def f(n, p):
                x = n[:, 0] * cyaw - n[:, 2] * syaw
                z = n[:, 0] * syaw + n[:, 2] * cyaw
                y = n[:, 1]
                x, y = x * cpit - y * spit, x * spit + y * cpit
                return m(np.stack([x, y, z], axis=1), p)
            return f

        P.ball(hc, r, head_local(hm))
        P.ball(at(r * 0.15, -r * 0.2, r * 0.42), r * 0.72, head_local(hm))     # cheeks
        P.ball(at(r * 0.15, -r * 0.2, -r * 0.42), r * 0.72, head_local(hm))
        P.tube(at(r * 0.5, -r * 0.22, 0), at(r * 0.5 + c["muzzle"], -r * 0.34, 0), c["muzzle_r"], c["muzzle_r"] * 0.62, c["muzzle_mat"])
        P.ball(at(r * 0.5 + c["muzzle"] + c["muzzle_r"] * 0.3, -r * 0.26, 0), c["nose_r"], D)
        if not q.get("blink", False):
            for zs in (-1, 1):
                P.ball(at(r * 0.80, r * 0.20, zs * r * 0.56), c["eye_r"], E)
        lay = math.radians(q.get("ears", 0.0))
        for zs in (-1, 1):
            root = at(-r * 0.2, r * 0.72, zs * r * 0.55)
            tip = at(-r * 0.2 - math.sin(lay) * c["ear"], r * 0.72 + math.cos(lay) * c["ear"], zs * (r * 0.55 + c["ear_splay"]))
            P.tube(root, tip, c["ear_r"], c["ear_r"] * c.get("ear_tip", 0.18), c["ear_mat"])
            P.tube(root + (tip - root) * 0.18 + np.array([0.25, 0, 0]), root + (tip - root) * 0.7 + np.array([0.2, 0, 0]),
                   c["ear_r"] * 0.55, c["ear_r"] * 0.12, D)

        # tail: segments, each turned a little from the last
        p = hip + np.array([-c["rump_r"] * 0.7, c["rump_r"] * 0.3, 0])
        up, side = math.radians(c["tail_up"]), 0.0
        pts, tail = [p], q.get("tail", [])
        for i, seg in enumerate(c["tail"]):
            du, ds = tail[i] if i < len(tail) else (0, 0)
            up += math.radians(du)
            side += math.radians(ds)
            p = p + np.array([-math.cos(up) * math.cos(side), math.sin(up), math.cos(up) * math.sin(side)]) * seg
            pts.append(p)
        tr = c["tail_r"]
        split = c.get("tail_tip", 0)
        P.chain(pts[:len(pts) - split] if split else pts, tr[:len(pts) - split] if split else tr, c["tail_mat"])
        if split:
            P.chain(pts[-split - 1:], tr[-split - 1:], c["tip_mat"])
            P.ball(pts[-1], tr[-1], c["tip_mat"])
        return P


# Proportions read off photographs of red foxes standing, trotting and sitting (Open Images):
# long thin legs (the belly is about half-way up), front legs straight columns, hind legs a Z
# with the hock a third of the way up, a slim body with a tucked waist, big ears, and a long
# brush that HANGS behind it when it stands and streams out when it trots.
FOX = Quadruped({
    "length": 8.4, "hip_h": 10.4, "sho_h": 9.75, "rump_r": 2.0, "chest_r": 2.65,
    "stance": 1.8, "hip_drop": 1.3, "sho_drop": 0.4, "fore_x": 0.4, "hind_x": -0.3,
    "upper": 2.5, "fore": 3.9, "pastern": 2.3, "thigh": 4.3, "hind": 3.5, "hock": 3.5, "forearm_mat": B,
    "hock_lean": 4, "pastern_lean": 2, "lift_lean": 20, "thigh_r": 1.45, "upper_r": 1.1,
    "leg_r": 0.62, "paw_r": 0.75,
    "neck": 50, "neck_len": 4.6, "head_r": 3.4, "muzzle": 3.3, "muzzle_r": 1.4, "nose_r": 0.7, "eye_r": 0.68,
    "ear": 3.9, "ear_r": 1.45, "ear_splay": 1.1,
    "tail_up": -52, "tail": [2.9, 2.9, 2.7], "tail_r": [1.2, 2.0, 2.3, 1.5], "tail_tip": 1,
    "body_mat": bib(B, L, -0.45, 0.7), "neck_mat": bib(B, L, -0.1, 0.35), "head_mat": mask(B, L, 0.1, 0.5),
    "muzzle_mat": L, "ear_mat": B, "leg_mat": B, "sock_mat": D, "tail_mat": B, "tip_mat": L,
    "gait": {"fl": 0.0, "hr": 0.0, "fr": 0.5, "hl": 0.5, "stride": 3.6, "lift": 1.5, "bob": 0.3,   # a trot
             "tail_lift": 30, "neck_drop": 14},
    "poses": {
        # Sat: haunches down with the long hind feet flat beside them, front legs straight columns.
        "sit": {"hip": (2.2, -7.4), "sho": (-1.2, -0.9), "hock": 84, "wrist": 2,
                "feet": {"hl": (4.6, 0), "hr": (4.6, 0), "fl": (-1.2, 0), "fr": (-1.2, 0)},
                "neck": 66, "head": 4, "tail": [(44, 60), (6, 40), (4, 30)]},
        "sniff": {"sho": (0.2, -1.6), "hip": (-0.3, 0.1), "neck": -34, "head": 30, "tail": [(18, 0), (4, 0), (2, 0)]},
        "stretch": {"sho": (-0.9, -6.7), "hip": (-0.5, 0.3), "wrist": 80, "feet": {"fl": (2.0, 0), "fr": (1.6, 0)},
                    "neck": 16, "head": -8, "tail": [(100, 0), (16, 0), (8, 0)], "ears": 25},
        "lie": {"hip": (0.4, -7.8), "sho": (-0.3, -7.7), "hock": 86, "wrist": 84,
                "feet": {"fl": (3.6, 0), "fr": (3.6, 0), "hl": (4.4, 0), "hr": (4.4, 0)},
                "neck": 36, "head": 6, "tail": [(46, 62), (4, 50), (4, 40)]},
    },
})


# ───────────────────────────── poses and motion ─────────────────────────────
# Written against the animal's own build, so every quadruped gets them; a species may
# replace any of them (SPECIES_POSES).

def _mix(a, b, t):
    """Part-way from pose a to pose b."""
    out = {}
    for k in set(a) | set(b):
        va, vb = a.get(k), b.get(k)
        if k == "feet":
            va, vb = va or {}, vb or {}
            out[k] = {n: tuple(np.array(va.get(n, (0, 0))) * (1 - t) + np.array(vb.get(n, (0, 0))) * t) for n in ("fl", "fr", "hl", "hr")}
        elif k == "tail":
            va, vb = va or [], vb or []
            m = max(len(va), len(vb))
            va, vb = list(va) + [(0, 0)] * (m - len(va)), list(vb) + [(0, 0)] * (m - len(vb))
            out[k] = [tuple(np.array(x) * (1 - t) + np.array(y) * t) for x, y in zip(va, vb)]
        elif k in ("hip", "sho"):
            out[k] = tuple(np.array(va or (0, 0)) * (1 - t) + np.array(vb or (0, 0)) * t)
        elif k == "blink":
            out[k] = bool(vb if t > 0.5 else va)
        else:
            out[k] = (va if va is not None else 0.0) * (1 - t) + (vb if vb is not None else 0.0) * t
    return out


def _own(c, name, pose):
    """A species may change any part of a pose: its build's "poses": {"sit": {...}}."""
    pose.update(c.get("poses", {}).get(name, {}))
    return pose


def _wave(i, n):
    return math.sin(math.tau * i / n)


def walk_frames(animal, n=8):
    c, g = animal.c, animal.c["gait"]
    out = []
    for i in range(n):
        t = i / n
        feet = {}
        for leg in ("fl", "fr", "hl", "hr"):
            u = (t + g[leg]) % 1.0
            if u < 0.5:      # planted: carried back under the body
                feet[leg] = (g["stride"] * (0.5 - 2 * u), 0.0)
            else:            # swung forward, lifted
                v = (u - 0.5) * 2
                feet[leg] = (g["stride"] * (v - 0.5), g["lift"] * math.sin(math.pi * v))
        bob = -g["bob"] * abs(math.cos(math.tau * t))
        sway = 9 * _wave(i, n)
        out.append({"feet": feet, "hip": (0, bob), "sho": (0, bob * 0.8), "neck": c["neck"] - g.get("neck_drop", 4),
                    "tail": [(g.get("tail_lift", 0), sway * 0.5), (0, sway), (0, sway)]})
    return out


def idle_frames(animal, n=16):
    """Standing about: it breathes, its tail swings, it blinks, an ear flicks."""
    out = []
    for i in range(n):
        a = 11 * _wave(i, n)
        out.append({"sho": (0, 0.18 * _wave(i, n)), "tail": [(0, a * 0.4), (0, a), (0, a)],
                    "blink": i == 11, "ears": 22 if i == 5 else 0})
    return out


def pose_sit(animal):
    c = animal.c
    return _own(c, "sit", {"hip": (1.6, -(c["hip_h"] - c["rump_r"] * 1.05)), "sho": (-1.9, 1.3),
            "feet": {"hl": (3.6, 0), "hr": (3.6, 0), "fl": (-1.9, 0), "fr": (-1.9, 0)},
            "neck": c["neck"] + 10, "head": 4, "tail": [(-10, 55), (6, 45), (4, 35)]})


def pose_sniff(animal):
    c = animal.c
    return _own(c, "sniff", {"sho": (0.3, -1.7), "hip": (-0.2, 0.2), "neck": -26, "head": 34,
            "tail": [(14, 0), (6, 0), (4, 0)]})


def pose_stretch(animal):
    c = animal.c
    return _own(c, "stretch", {"sho": (-0.6, -(c["sho_h"] - c["chest_r"] * 1.25)), "hip": (-1.2, 0.5),
            "feet": {"fl": (3.4, 0), "fr": (3.0, 0)}, "neck": 18, "head": -8,
            "tail": [(48, 0), (22, 0), (12, 0)], "ears": 25})


def pose_lie(animal):
    c = animal.c
    return _own(c, "lie", {"hip": (0.3, -(c["hip_h"] - c["rump_r"] * 1.05)), "sho": (-0.3, -(c["sho_h"] - c["chest_r"] * 1.08)),
            "feet": {"fl": (3.4, 0), "fr": (3.4, 0), "hl": (3.2, 0), "hr": (3.2, 0)},
            "neck": 34, "head": 6, "tail": [(-4, 60), (4, 50), (4, 40)]})


def sit_frames(animal):
    base = pose_sit(animal)
    out = []
    for i in range(4):
        q = dict(base)
        tail = list(base["tail"])               # the tip of the tail flicks
        tail[-1] = (tail[-1][0] + 10 * (i == 1), tail[-1][1] + 18 * (i in (1, 2)))
        q["tail"] = tail
        q["sho"] = (base["sho"][0], base["sho"][1] + 0.16 * (i in (1, 2)))
        q["blink"] = i == 3
        out.append(q)
    return out


def sniff_frames(animal):
    base = pose_sniff(animal)
    out = []
    for i, d in enumerate((0, 3, 0, -5)):
        q = dict(base)
        q["neck"], q["head"] = base["neck"] - d, base["head"] + d
        out.append(q)
    return out


def stretch_frames(animal):
    """Played once: down into the bow, held (the tail waves), and back up."""
    full, stand = pose_stretch(animal), {"neck": animal.c["neck"]}
    wag = dict(full)
    wag["tail"] = [(u, sd + w) for (u, sd), w in zip(full["tail"], (12, 14, 10, 10, 10))]
    return [_mix(stand, full, 0.55), full, wag, _mix(stand, full, 0.55)]


def lie_frames(animal):
    base = pose_lie(animal)
    out = []
    for i in range(4):
        q = dict(base)
        q["sho"] = (base["sho"][0], base["sho"][1] + 0.14 * (i in (1, 2)))
        q["blink"] = i == 3
        out.append(q)
    return out


# The sheet's columns, in order: (name, frames). An animal may bring its own (a method
# of the same name on it): the rabbit hops, the bird is not a quadruped at all.
def columns(animal):
    if hasattr(animal, "columns"):
        return animal.columns()
    return [("move", walk_frames(animal)), ("idle", idle_frames(animal)), ("sit", sit_frames(animal)),
            ("sniff", sniff_frames(animal)), ("stretch", stretch_frames(animal)), ("lie", lie_frames(animal))]

SPECIES = {"fox": FOX}


def _load_species():
    """Every other animal lives in its own file beside this one, rig_<species>.py, which
    defines ANIMAL (a Quadruped, or anything with build(pose) and the same column lists:
    see columns()). Its coat colours stay in animals.py."""
    import glob
    import importlib
    for path in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), "rig_*.py"))):
        name = os.path.basename(path)[4:-3]
        SPECIES[name] = importlib.import_module("rig_" + name).ANIMAL


def check_fit(species):
    """Every frame of every view must sit inside its cell with a pixel to spare for the
    outline. Returns a list of complaints ([] = it fits)."""
    animal, bad = SPECIES[species], []
    for name, frames in columns(animal) + list(getattr(animal, "extra_rows", lambda: [])()):
        for i, pose in enumerate(frames):
            for view, yaw in VIEWS.items():
                tone, _ = render(animal.build(pose), yaw)
                ys, xs = np.nonzero(tone)
                if len(xs) == 0:
                    bad.append("%s %d %s: empty" % (name, i, view))
                elif xs.min() < 1 or xs.max() > CELL - 2 or ys.min() < 1 or ys.max() > CELL - 2:
                    bad.append("%s %d %s: touches the cell edge (x %d-%d, y %d-%d)" % (name, i, view, xs.min(), xs.max(), ys.min(), ys.max()))
    return bad


def frame(species, view, pose=None, variant=0):
    tone, depth = render(SPECIES[species].build(pose), VIEWS[view])
    return colourise(tone, depth, animals.SPECIES[species][1][variant])


def turnaround(species, poses, path, variant=0, scale=4, bg=(86, 128, 84)):
    """Every view (columns) of every pose given (rows), enlarged, for looking at."""
    views = list(VIEWS)
    sheet = Image.new("RGBA", (CELL * len(views), CELL * len(poses)), bg + (255,))
    for c, v in enumerate(views):
        for r, p in enumerate(poses):
            f = frame(species, v, p, variant)
            sheet.paste(f, (c * CELL, r * CELL), f)
    sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST).save(path)


def main(argv):
    # python animal_rig.py <outdir> [species ...]
    out = argv[1] if len(argv) > 1 else "."
    for name in (argv[2:] or list(SPECIES)):
        animal = SPECIES[name]
        cols = dict(columns(animal))
        turnaround(name, [cols["idle"][0], cols["sit"][0], cols["sniff"][0], cols["stretch"][1], cols["lie"][0]],
                   os.path.join(out, name + "_turnaround.png"))
        turnaround(name, cols["move"], os.path.join(out, name + "_walk.png"), scale=3)
        print("saved", name + "_turnaround.png,", name + "_walk.png in", out)
        for line in check_fit(name):
            print("  DOES NOT FIT:", line)


if __name__ == "__main__":
    # Run as a script this file is "__main__", and the species files import "animal_rig":
    # hand over to that one copy, so there is a single SPECIES table.
    import animal_rig
    animal_rig.main(sys.argv)
else:
    _load_species()
