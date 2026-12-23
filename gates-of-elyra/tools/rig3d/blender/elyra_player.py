"""
The player: a person's body, the starter clothes and how they move (docs/3d-character-rigs-plan.md, Phase 4).
elyra_rig3d.py's Build player uses it. It borrows the animals' way of posing (elyra_quadruped.py); its skeleton is a
person's, with the mannequin's bone names.

Everything is in a real person's measurements, in metres: f forward, x to their left, z up, the ground at 0; 1.72 m tall.
HEADS then says how many heads tall they are drawn (a real grown-up is about 7.5): fewer makes the head bigger and the
body under it shorter, and they stay as tall.

They are made in SKINS, one inside another: the head and hands, the hair, the top, the trousers, the shoes. Each
is its own closed surface on the one skeleton, so another haircut or coat is another skin and no other change.

They're modelled with their arms held out from the sides (an "A-pose"), so the sleeves don't melt into the body; every
pose brings the arms down.
"""

import functools
import math

import numpy as np

import elyra_quadruped
from elyra_quadruped import Body, _bend, _sin, _smooth, _swing_to, _through, roll, tip, turn

HEADS = 3.5           # how many heads tall
TALL = 1.72
SCALE = 0.84 / TALL   # Blender units a metre: as tall in the game as today's player, 26 px
SHIFT = 0.0
VOXEL = 0.0110        # the skins' fineness, in metres

# What HEADS does: the head grows about the top of the neck; the body is squeezed down to make room, and is a little
# broader for its height.
SKULL = 1.53                                    # the top of the neck
HEAD_K = TALL / HEADS / 0.23                    # a real head is 0.23 m
PIVOT = TALL - (TALL - SKULL) * HEAD_K
DOWN = PIVOT / SKULL
WIDE = HEAD_K ** 0.22


def _at(f, x, z):
    return (f * WIDE, x * WIDE, z * DOWN)


def _face(f, x, z):
    return (f * HEAD_K, x * HEAD_K, PIVOT + (z - SKULL) * HEAD_K)


def _tube(stations, fit=_at, k=WIDE):
    return ("tube", [(*fit(f, x, z), w * k, d * k) for f, x, z, w, d in stations])


def _head_tube(stations):
    return _tube(stations, _face, HEAD_K)


def _head_ball(centre, half):
    return ("ball", _face(*centre), tuple(h * HEAD_K for h in half))


# ------------------------------------------------------------------ the joints (left side)

OUT = math.radians(42)                          # how far out the arms are modelled
_ARM = np.array([0.0, math.sin(OUT), -math.cos(OUT)])
_shoulder = np.array(_at(-0.014, 0.146, 1.368))
J = {
    "seat": _at(-0.01, 0, 0.92), "waist": _at(-0.01, 0, 1.03), "ribs": _at(-0.015, 0, 1.20), "nape": _at(-0.022, 0, 1.43),
    "skull": (0.0, 0, PIVOT), "crown": _face(0, 0, TALL),
    "shoulder": tuple(_shoulder), "elbow": tuple(_shoulder + _ARM * 0.285 * DOWN),
    "wrist": tuple(_shoulder + _ARM * 0.535 * DOWN), "fingers": tuple(_shoulder + _ARM * 0.68 * DOWN),
    "hip": _at(0.0, 0.088, 0.885), "knee": _at(0.012, 0.086, 0.485), "ankle": _at(-0.018, 0.084, 0.088),
    "ball": _at(0.105, 0.088, 0.022), "toe": _at(0.180, 0.090, 0.018),
}


def _arm_tube(stations):
    """(metres down the arm, half width, half depth, how far forward)"""
    return ("tube", [(*(_shoulder + _ARM * s * DOWN + np.array([f, 0, 0])), w * WIDE, d * WIDE) for s, w, d, f in stations])


# ------------------------------------------------------------------ the skins

NECK = ("tube", [(*J["nape"], 0.062 * WIDE, 0.060 * WIDE), (0.002, 0, PIVOT + 0.02, 0.056 * WIDE, 0.056 * WIDE)])
CRANIUM = _head_ball((-0.002, 0, 1.622), (0.099, 0.086, 0.098))
JAW = _head_ball((0.022, 0, 1.556), (0.070, 0.073, 0.054))
NOSE = _head_ball((0.098, 0, 1.578), (0.011, 0.010, 0.011))
EAR = _head_ball((-0.006, 0.084, 1.592), (0.016, 0.012, 0.024))
HAND = _arm_tube([(0.525, 0.024, 0.029, 0.0), (0.585, 0.026, 0.042, 0.004), (0.640, 0.024, 0.040, 0.006), (0.685, 0.017, 0.024, 0.006)])
THUMB = _arm_tube([(0.560, 0.015, 0.015, 0.030), (0.612, 0.013, 0.013, 0.056)])

# A bob: a cap, cut away from the face under a fringe, falling to the jaw behind the ears and at the back.
CAP = _head_ball((-0.014, 0, 1.636), (0.112, 0.101, 0.101))
SIDES = _head_tube([(-0.030, 0.070, 1.655, 0.030, 0.064), (-0.054, 0.079, 1.590, 0.024, 0.042), (-0.056, 0.073, 1.545, 0.019, 0.034)])
BACK = _head_tube([(-0.064, 0, 1.650, 0.078, 0.046), (-0.076, 0, 1.590, 0.082, 0.040), (-0.070, 0, 1.540, 0.074, 0.030)])
FACE_CUT = _head_ball((0.110, 0, 1.566), (0.138, 0.150, 0.110))
FRINGE = [_head_tube([(0.060, 0.018, 1.700, 0.030, 0.026), (0.088, 0.027, 1.676, 0.026, 0.016), (0.095, 0.034, 1.653, 0.014, 0.010)]),
          _head_tube([(0.040, 0.050, 1.690, 0.026, 0.030), (0.056, 0.074, 1.650, 0.018, 0.022), (0.042, 0.084, 1.618, 0.010, 0.013)])]

HEM = _at(0, 0, 0.862)[2]           # where the sweater stops, cut off level
TORSO = _tube([(-0.008, 0, 0.840, 0.162, 0.124), (-0.008, 0, 0.920, 0.160, 0.122), (-0.008, 0, 1.060, 0.142, 0.106),
               (-0.010, 0, 1.210, 0.152, 0.112), (-0.014, 0, 1.320, 0.142, 0.098), (-0.018, 0, 1.395, 0.098, 0.074),
               (-0.018, 0, 1.432, 0.066, 0.064)])
SLEEVE = _arm_tube([(-0.02, 0.052, 0.060, 0.0), (0.10, 0.049, 0.056, 0.0), (0.285, 0.045, 0.049, 0.0), (0.44, 0.041, 0.044, 0.0),
                    (0.545, 0.038, 0.040, 0.0)])

SEAT = _tube([(-0.012, 0, 0.850, 0.138, 0.106), (-0.012, 0, 0.920, 0.142, 0.108), (-0.010, 0, 1.000, 0.128, 0.094)])
LEG = _tube([(-0.008, 0.076, 0.885, 0.070, 0.092), (0.000, 0.084, 0.720, 0.072, 0.080), (0.010, 0.086, 0.485, 0.058, 0.063),
             (-0.004, 0.084, 0.280, 0.056, 0.061), (-0.012, 0.084, 0.095, 0.053, 0.058)])

SHOE = _tube([(-0.066, 0.084, 0.044, 0.040, 0.044), (0.010, 0.085, 0.050, 0.044, 0.050), (0.085, 0.089, 0.040, 0.050, 0.041),
              (0.150, 0.090, 0.032, 0.043, 0.034)])
COLLAR = _tube([(-0.020, 0.084, 0.050, 0.042, 0.050), (-0.018, 0.084, 0.110, 0.043, 0.049)])

# (name, its shapes, how far they melt together, how smooth, which bones move which shapes, how sharply those hand over)
SKINS = [
    ("head", [(NECK, 0), (CRANIUM, 0.02), (JAW, 0.05), (NOSE, 0.012), (EAR, 0.008)], 2,
     [(("neck",), [NECK]), (("head",), [CRANIUM, JAW, NOSE, EAR])], 0.010),
    ("hand", [(HAND, 0), (THUMB, 0.012)], 2, [(("hand",), [HAND, THUMB])], 0.010),
    ("hair", [(CAP, 0), (SIDES, 0.03), (BACK, 0.03), (FACE_CUT, -0.010)] + [(f, 0.012) for f in FRINGE], 2, [(("head",), [CAP])], 0.010),
    ("top", [(TORSO, 0), (SLEEVE, 0.035)], 3,
     [(("hips", "spine", "chest"), [TORSO]), (("upper_arm", "forearm"), [SLEEVE])], 0.022),
    ("bottom", [(SEAT, 0), (LEG, 0.03)], 3, [(("hips",), [SEAT]), (("thigh", "shin"), [LEG])], 0.022),
    ("shoes", [(SHOE, 0), (COLLAR, 0.02)], 2, [(("foot", "toes"), [SHOE]), (("foot",), [COLLAR])], 0.012),
]

# The face is pieces of its own. The eyes are far bigger than life, as every small drawn person's are.
def _extra(bone, region, centre, half, least=(0, 0, 0)):
    return (bone, region, _face(*centre), tuple(max(h * HEAD_K, m) for h, m in zip(half, least)))


EXTRAS = [_extra("eye." + s, "eyes", (0.071, k * 0.044, 1.594), (0.013, 0.0150, 0.0230), (0, 0.034, 0.052)) for s, k in (("L", 1), ("R", -1))] + [
    _extra("head", "mouth", (0.083, 0, 1.541), (0.010, 0.0150, 0.0050), (0, 0.024, 0.012))] + [
    _extra("head", "blush", (0.056, k * 0.053, 1.557), (0.014, 0.012, 0.010)) for k in (1, -1)]

REGIONS = {"skin": "#eec3a1", "hand": "#eec3a1", "hair": "#7a4a2e", "top": "#c9603d", "sleeve": "#c9603d", "bottom": "#4f6a8a",
           "shoes": "#6b4630", "eyes": "#2a2030", "mouth": "#a0583c", "blush": "#e8a184"}


# ------------------------------------------------------------------ posing

class Pose(Body):
    """One pose: the trunk's turns, then the arms by their angles and the legs by where the feet are."""

    def trunk(self, hips, spine, chest, neck, head):
        for bone, R in (("hips", hips), ("spine", spine), ("chest", chest), ("neck", neck), ("head", head)):
            self.set(bone, R)
        for s in "LR":
            self.set("eye." + s, self.R["head"])
        return self

    def arm(self, side, swing, out, bend, inward=0.0, wrist=0.0):
        """swing: the upper arm forward of hanging (degrees); out: away from the side; bend: the elbow; inward: how far
        the forearm crosses in front; wrist: the hand's own bend."""
        s, k = "." + side, 1 if side == "L" else -1
        R = self.R["chest"]

        def way(a, o):
            a, o = math.radians(a), math.radians(o)
            return np.array([math.sin(a) * math.cos(o), k * math.sin(o), -math.cos(a) * math.cos(o)])

        rest = _ARM * (1, k, 1)
        self.set("upper_arm" + s, R @ _swing_to(rest, way(swing, out)))
        fore = R @ _swing_to(rest, way(swing + bend, out - inward))
        self.set("forearm" + s, fore)
        self.set("hand" + s, R @ _swing_to(rest, way(swing + bend + wrist, out - inward)))

    def foot(self, side, ankle, pitch=0.0, toes=None, splay=4.0, knee_out=0.06):
        """Reaches a foot to its place. pitch: heel up, toes down (degrees); toes: their own, flat if not given."""
        s, k = "." + side, 1 if side == "L" else -1
        a = self.P["hips"] + self.R["hips"] @ (self.a.HEAD["thigh" + s] - self.a.HEAD["hips"])
        d1, d2 = [self.a.TAIL[b + s] - self.a.HEAD[b + s] for b in ("thigh", "shin")]
        mid, short = _bend(a, np.asarray(ankle, float), np.linalg.norm(d1), np.linalg.norm(d2), np.array([1.0, k * knee_out, 0.0]))
        self.short = max(self.short, short)
        self.set("thigh" + s, _swing_to(self.R["hips"] @ d1, mid - a) @ self.R["hips"])
        self.set("shin" + s, _swing_to(self.R["thigh" + s] @ d2, ankle - mid) @ self.R["thigh" + s])
        self.set("foot" + s, turn(k * splay) @ tip(pitch))
        self.set("toes" + s, turn(k * splay) @ tip(pitch if toes is None else toes))


class Step:
    """How the feet go. duty: the share of the stride a foot is down. ahead, behind: where its ankle would be, standing
    flat, as it lands and as it leaves (metres from under the hip). land: how far the toes are up as the heel lands;
    off: how far the heel is up as it leaves. swing: the ankle's way through the air, (when, f, z, pitch)."""

    def __init__(self, duty, ahead, behind, land, off, flat, swing):
        self.duty, self.ahead, self.behind, self.land, self.off, self.flat = duty, ahead * DOWN, behind * DOWN, land, off, flat
        self.swing = [(u, f * DOWN, z * DOWN, p) for u, f, z, p in swing]

    def stride(self):
        """The ground one stride covers, in game pixels (as elyra_quadruped.Gait.stride)."""
        return (self.ahead - self.behind) / self.duty * SCALE * 32

    def _down(self, s):
        """(f, z, pitch, toes) of the ankle, s through its time on the ground: it goes back exactly as fast as they go
        forward, rolling from the heel, over the flat foot, off the ball."""
        f = self.ahead + (self.behind - self.ahead) * s
        pitch = _smooth([(0, self.land), (self.flat[0], 0), (self.flat[1], 0), (1, self.off)], s)
        ankle, ball = np.array(J["ankle"]), np.array(J["ball"])
        about = ball if pitch > 0 else np.array([ankle[0] - 0.055 * WIDE, ankle[1], 0.0])
        p = about + tip(pitch) @ (ankle - about) - ankle
        return f + p[0], ankle[2] + p[2], pitch, 0.0 if pitch > 0 else pitch

    def at(self, t):
        t %= 1.0
        if t < self.duty:
            return self._down(t / self.duty)
        u = (t - self.duty) / (1 - self.duty)
        a, b = self._down(1.0), self._down(0.0)
        f, z, pitch = _through([(0, *a[:3])] + self.swing + [(1, *b[:3])], u)
        return f, z, pitch, pitch + _smooth([(0, -self.off), (0.3, 0), (1, 0)], u)

    def feet(self, pose, t, narrow=0.75):
        """Both feet; walking people set them nearly in a line."""
        for s, k, start in (("L", 1, 0.0), ("R", -1, 0.5)):
            f, z, pitch, toes = self.at(t - start)
            pose.foot(s, (f + J["ankle"][0], k * J["ankle"][1] * narrow, z), pitch, toes)


STEPS = {
    "walk": Step(0.60, 0.27, -0.37, -17, 38, (0.16, 0.55),
                 [(0.28, -0.27, 0.215, 52), (0.60, 0.06, 0.155, 14), (0.85, 0.27, 0.125, -12)]),
    "run": Step(0.27, 0.26, -0.43, -4, 44, (0.10, 0.36),
                [(0.18, -0.56, 0.36, 84), (0.42, -0.24, 0.47, 82), (0.66, 0.24, 0.37, 30), (0.86, 0.42, 0.20, 0)]),
}


def _rise(m):
    return m * DOWN


def walk(a, t):
    """An easy walk. The left heel lands at 0. The hips turn with the leading leg and dip to the side that's in the air, the
    shoulders turn the other way, the arms swing against the legs, and the head stays level through all of it."""
    fwd = math.cos(2 * math.pi * (t - 0.02))                # 1 with the left leg leading
    b = Pose(a, (0.0, 0.016 * _sin(t - 0.04), _rise(-0.022 - 0.014 * math.cos(4 * math.pi * (t - 0.06)))))
    b.trunk(turn(-7 * fwd) @ roll(3.2 * _sin(t - 0.04)) @ tip(2), turn(-1 * fwd) @ roll(0.6 * _sin(t)) @ tip(2),
            turn(6 * fwd) @ roll(-1.4 * _sin(t - 0.04)) @ tip(3), turn(3 * fwd) @ tip(3), tip(1.2 * math.cos(4 * math.pi * (t - 0.12))))
    for s, k in (("L", 1), ("R", -1)):
        back = k * math.cos(2 * math.pi * (t - 0.05))
        b.arm(s, 2 - 24 * back, 9, 14 - 9 * back, 4)
    STEPS["walk"].feet(b, t)
    return b


def run(a, t):
    """A run, with both feet off the ground between steps: a lean, the elbows bent, the heels kicked up behind."""
    fwd = math.cos(2 * math.pi * (t - 0.0))
    b = Pose(a, (0.0, 0.008 * _sin(t), _rise(-0.045 - 0.030 * math.cos(4 * math.pi * (t - 0.135)))))
    b.trunk(turn(-9 * fwd) @ roll(3 * _sin(t)) @ tip(7), turn(-1 * fwd) @ tip(8), turn(9 * fwd) @ roll(-1.5 * _sin(t)) @ tip(9),
            turn(4 * fwd) @ tip(8), tip(3 + 2 * math.cos(4 * math.pi * (t - 0.2))))
    for s, k in (("L", 1), ("R", -1)):
        back = k * math.cos(2 * math.pi * (t - 0.02))
        b.arm(s, -8 - 40 * back, 13, 82 - 14 * back, 16)
    STEPS["run"].feet(b, t, 0.6)
    return b


def _stand(b, wide=1.0, forward=0.0):
    for s, k in (("L", 1), ("R", -1)):
        f, x, z = J["ankle"]
        b.foot(s, (f + forward * k, k * x * wide, z), splay=6, knee_out=0.10)


def idle(a, t):
    """Standing at ease: slow breaths, the weight drifting from one foot to the other, a look aside, a blink. Frame 0 is how
    they stand still."""
    i = t * 16
    breath = 0.5 - 0.5 * math.cos(4 * math.pi * t)
    look = _smooth([(0, 0), (3, 0), (5, 1), (9, 1), (11, 0), (16, 0)], i)
    b = Pose(a, (0, 0.010 * _sin(t), _rise(-0.0045 + 0.001 * breath)))
    b.trunk(roll(1.2 * _sin(t)), tip(0.5), tip(1 - 1.8 * breath) @ roll(-0.8 * _sin(t)), turn(9 * look) @ tip(2 - breath),
            turn(26 * look) @ roll(-3 * look) @ tip(-breath))
    for s in "LR":
        b.arm(s, 1 + 2 * breath, 9 + 1.5 * breath, 12, 5)
    _stand(b)
    if round(i) == 13:
        b.scale["eye.L"] = b.scale["eye.R"] = (1, 1, 0.12)
    return b


def sit(a, t):
    """On a chair: the seat 0.45 m up, feet flat on the floor, hands on the thighs."""
    b = Pose(a, (-0.16 * DOWN, 0, _rise(0.545 - 0.885)))
    b.trunk(tip(-6), tip(-3), tip(1), tip(3), tip(1))
    for s, k in (("L", 1), ("R", -1)):
        b.arm(s, 22, 10, 42, 12)
        b.foot(s, (0.27 * DOWN, k * 0.105 * WIDE, J["ankle"][2]), splay=8, knee_out=0.10)
    return b


def lie(a, t):
    """On their back, asleep: arms by their sides, toes to the sky."""
    b = Pose(a, (0.0, 0, 0.135 * WIDE - J["seat"][2]))
    down = tip(-90)
    b.trunk(down, down, down, down @ tip(4), down @ tip(9))
    for s, k in (("L", 1), ("R", -1)):
        b.arm(s, 6, 13, 8, 4)
        for bone in ("thigh.", "shin.", "foot.", "toes."):
            b.set(bone + s, down @ turn(0) @ roll(k * 3) @ (turn(k * 14) @ tip(22) if bone in ("foot.", "toes.") else np.eye(3)))
    b.scale["eye.L"] = b.scale["eye.R"] = (1, 1, 0.12)
    return b


def hold(a, t):
    """Both hands up on a grip in front of the chest: a rod, while the line is out."""
    b = Pose(a, (0, 0, _rise(-0.004)))
    b.trunk(turn(-6), tip(1), turn(-10) @ tip(2), tip(2), tip(3))
    b.arm("R", 24, 12, 66, 44)
    b.arm("L", 36, 10, 52, 40)
    _stand(b, 1.15, 0.03)
    return b


# ------------------------------------------------------------------ the person

class Player(elyra_quadruped.Animal):
    """See elyra_quadruped.Animal."""

    SCALED = ("eye.L", "eye.R")
    EXTRAS, REGIONS = EXTRAS, REGIONS

    def __init__(self):
        self.J, self.SCALE, self.SHIFT, self.big = J, SCALE, SHIFT, 1.0
        pair = self._pair
        eye = _face(0.045, 0.044, 1.594)
        self._bones([
            ("root", None, (0, 0, 0), (-0.25, 0, 0)), ("hips", "root", J["seat"], J["waist"]), ("spine", "hips", J["waist"], J["ribs"]),
            ("chest", "spine", J["ribs"], J["nape"]), ("neck", "chest", J["nape"], J["skull"]), ("head", "neck", J["skull"], J["crown"])]
            + pair("upper_arm", "chest", "shoulder", "elbow") + pair("forearm", "upper_arm.", "elbow", "wrist")
            + pair("hand", "forearm.", "wrist", "fingers")
            + pair("thigh", "hips", "hip", "knee") + pair("shin", "thigh.", "knee", "ankle")
            + pair("foot", "shin.", "ankle", "ball") + pair("toes", "foot.", "ball", "toe")
            + [("eye." + s, "head", (eye[0], k * eye[1], eye[2]), (eye[0] + 0.03, k * eye[1], eye[2])) for s, k in (("L", 1), ("R", -1))],
            [("socket.hand", "hand.R", tuple((_shoulder + _ARM * 0.61 * DOWN) * (1, -1, 1))),
             ("socket.shoulder", "chest", tuple(np.array(J["shoulder"]) * (1, -1, 1) + (-0.06, 0.02, 0.05))),
             ("socket.top", "head", (0, 0, TALL + 0.02)), ("socket.middle", "spine", _at(0, 0, 1.10))])
        self.GAITS = STEPS
        self.POSES = {n: (frames, loops, functools.partial(fn, self)) for n, frames, loops, fn in (
            ("walk", 8, True, walk), ("run", 8, True, run), ("idle", 16, True, idle), ("sit", 1, False, sit), ("lie", 1, False, lie),
            ("hold", 1, False, hold))}

    def sculpt(self):
        """(vertices, quads) of all the skins, in metres."""
        import elyra_sculpt
        pieces = []
        for name, shapes, smooth, _, _ in SKINS:
            points = np.vstack([np.array(s[1])[:, :3] if s[0] == "tube" else np.array([s[1]]) for s, join in shapes if join >= 0])
            fat = max(max(r[3:]) if s[0] == "tube" else max(s[2]) for s, join in shapes if join >= 0 for r in (s[1] if s[0] == "tube" else [()]))
            lo, hi = points.min(0) - fat - 0.03, points.max(0) + fat + 0.03
            F = elyra_sculpt.Field((lo[0], -hi[1], lo[2]), hi, VOXEL * (0.7 if name in ("hand", "shoes") else 1.0))
            for s, join in shapes:
                F.tube(s[1], join) if s[0] == "tube" else F.ball(s[1], s[2], join)
            v, q = F.skin(smooth=smooth)
            if name == "top":
                v[:, 2] = np.where(np.hypot(v[:, 0], v[:, 1]) < 0.24, np.maximum(v[:, 2], HEM), v[:, 2])
            if name == "shoes":
                v[:, 2] = np.maximum(v[:, 2], 0.0)          # flat soles
            pieces.append((v, q))
        self.vert_piece = np.concatenate([np.full(len(v), k) for k, (v, _) in enumerate(pieces)])
        self.quad_piece = np.concatenate([np.full(len(q), k) for k, (_, q) in enumerate(pieces)])
        first = np.cumsum([0] + [len(v) for v, _ in pieces])
        return np.vstack([v for v, _ in pieces]), np.vstack([q + n for (_, q), n in zip(pieces, first)])

    def weigh(self, sculpt, verts, quads):
        names = [n for n in self.HEAD if n != "root" and not n.startswith("eye")]
        out = np.zeros((len(verts), len(names)))
        bones = {n: (self.HEAD[n], self.TAIL[n]) for n in self.HEAD}
        for k, (_, _, _, parts, blend) in enumerate(SKINS):
            mine = self.vert_piece == k
            w, own = sculpt.part_weights(verts[mine], parts, bones, blend=blend)
            q = quads[self.quad_piece == k] - np.nonzero(mine)[0][0]
            w = sculpt.even_weights(w, own, verts[mine][:, 1], q, middle=0.03, rounds=10, soft=True)
            for i, n in enumerate(own):
                out[mine, names.index(n)] = w[:, i]
        return out, names

    def regions_of(self, c):
        """A region for each face: its skin's, except that a sleeve is its own, so an arm in front of the body gets a line."""
        names = np.array([{"head": "skin"}.get(n, n) for n, *_ in SKINS], dtype=object)
        r = names[self.quad_piece]
        s = np.stack([c[:, 0], np.abs(c[:, 1]), c[:, 2]], 1) - _shoulder
        r[(self.quad_piece == [n for n, *_ in SKINS].index("top")) & (s @ _ARM > 0.085 * DOWN) & (s[:, 1] > 0.0)] = "sleeve"
        return r


ANIMAL = Player()
