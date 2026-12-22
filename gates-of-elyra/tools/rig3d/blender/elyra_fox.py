"""
The fox: its body, its skeleton and how it moves (docs/3d-character-rigs-plan.md, Phase 3). elyra_rig3d.py's
Build fox uses it.

Everything is in a real red fox's measurements, in metres: f forward, x to its left, z up, the ground at 0.
to_blender() turns that into the tools' space (it faces -Y; 1 unit = 32 game pixels). About 0.40 m at the
shoulder, 0.7 m nose to rump, a 0.4 m brush.
"""

import math

import numpy as np

SCALE = 0.87          # Blender units a metre: nose to tail tip fills the game's 32 px cell
SHIFT = 0.04          # metres forward, so it turns about the middle of its body
VOXEL = 0.0060        # the skin's fineness, in metres


def to_blender(p):
    p = np.asarray(p, float)
    return np.stack([p[..., 1], -(p[..., 0] + SHIFT), p[..., 2]], -1) * SCALE


# ------------------------------------------------------------------ the joints (left side; f, x, z)

J = {
    "tail0": (-0.245, 0, 0.350), "tail1": (-0.315, 0, 0.312), "tail2": (-0.385, 0, 0.252),
    "tail3": (-0.450, 0, 0.196), "tail4": (-0.510, 0, 0.158), "tail5": (-0.580, 0, 0.138),
    "pelvis": (-0.200, 0, 0.345), "loin": (-0.090, 0, 0.345), "ribs": (0.040, 0, 0.345),
    "withers": (0.170, 0, 0.350), "nape": (0.268, 0, 0.440), "brow": (0.380, 0, 0.450),
    "blade": (0.120, 0.036, 0.372), "shoulder": (0.205, 0.050, 0.268), "elbow": (0.132, 0.050, 0.205),
    "wrist": (0.150, 0.045, 0.078), "knuckle": (0.166, 0.043, 0.020), "toe": (0.200, 0.043, 0.010),
    "hip": (-0.180, 0.040, 0.312), "knee": (-0.108, 0.052, 0.212), "hock": (-0.232, 0.046, 0.112),
    "hknuckle": (-0.214, 0.044, 0.020), "htoe": (-0.180, 0.044, 0.010),
    "ear0": (0.288, 0.040, 0.490), "ear1": (0.270, 0.059, 0.565),
    "eye": (0.352, 0.031, 0.470),
}


# ------------------------------------------------------------------ the body

def sculpt():
    """(vertices, quads) of the skin, in metres."""
    import elyra_sculpt
    F = elyra_sculpt.Field((-0.64, -0.13, -0.02), (0.47, 0.13, 0.62), VOXEL)

    # (f, x, z, half width, half height). The trunk: a deep narrow chest, a tucked-up waist, a sloping rump.
    F.tube([(-0.252, 0, 0.330, 0.036, 0.043), (-0.215, 0, 0.326, 0.056, 0.060), (-0.150, 0, 0.319, 0.064, 0.071),
            (-0.060, 0, 0.313, 0.063, 0.073), (0.030, 0, 0.305, 0.069, 0.083), (0.110, 0, 0.299, 0.073, 0.093),
            (0.175, 0, 0.306, 0.067, 0.087), (0.228, 0, 0.322, 0.047, 0.063)], 0.0)
    # Neck, thick with fur, and the ruff at the throat.
    F.tube([(0.140, 0, 0.330, 0.060, 0.070), (0.200, 0, 0.360, 0.062, 0.074), (0.248, 0, 0.403, 0.057, 0.064),
            (0.284, 0, 0.436, 0.049, 0.049)], 0.03)
    F.ball((0.236, 0, 0.350), (0.038, 0.043, 0.056), 0.03)
    # The head: a flat-topped skull, cheek ruffs swept back, and a long narrow muzzle with a slight stop.
    F.ball((0.302, 0, 0.457), (0.056, 0.051, 0.043), 0.02)
    F.tube([(0.322, 0.030, 0.438, 0.024, 0.028), (0.292, 0.047, 0.430, 0.027, 0.036),
            (0.262, 0.058, 0.414, 0.014, 0.022)], 0.016)
    F.tube([(0.322, 0, 0.450, 0.043, 0.037), (0.354, 0, 0.441, 0.031, 0.030), (0.390, 0, 0.433, 0.0210, 0.0220),
            (0.421, 0, 0.430, 0.0160, 0.0170)], 0.012)
    F.ball((0.340, 0.024, 0.467), (0.020, 0.012, 0.009), 0.010)     # the brow over each eye
    # Ears: broad triangles, their hollow fronts turned a third of the way outward.
    F.tube([(0.280, 0.036, 0.466, 0.035, 0.027), (0.278, 0.043, 0.496, 0.0345, 0.0215),
            (0.274, 0.050, 0.523, 0.0265, 0.0160), (0.270, 0.056, 0.549, 0.0145, 0.0110),
            (0.268, 0.059, 0.567, 0.0060, 0.0070)], 0.009, facing=32)
    F.tube([(0.304, 0.055, 0.486, 0.0175, 0.013), (0.298, 0.059, 0.508, 0.0180, 0.0140),
            (0.289, 0.062, 0.530, 0.0115, 0.0110), (0.281, 0.063, 0.546, 0.005, 0.007)], -0.008, facing=32)

    # The front leg: shoulder blade and upper arm lie against the chest; below the elbow it's straight and slim.
    F.tube([(0.128, 0.040, 0.350, 0.024, 0.042), (0.180, 0.048, 0.288, 0.027, 0.044),
            (0.158, 0.051, 0.236, 0.024, 0.038), (0.137, 0.053, 0.202, 0.018, 0.026)], 0.026)
    F.tube([(0.136, 0.050, 0.212, 0.020, 0.028), (0.143, 0.048, 0.155, 0.0175, 0.0215),
            (0.150, 0.045, 0.085, 0.0155, 0.0165), (0.157, 0.044, 0.048, 0.0155, 0.0155),
            (0.166, 0.043, 0.022, 0.0170, 0.0160)], 0.014)
    F.tube([(0.164, 0.043, 0.020, 0.017, 0.0150), (0.184, 0.043, 0.0150, 0.0185, 0.0140),
            (0.203, 0.043, 0.0105, 0.0140, 0.0095)], 0.010)

    # The hind leg: a big flat thigh, the knee forward, the hock high and back, a long upright foot.
    F.tube([(-0.186, 0.034, 0.320, 0.028, 0.058), (-0.160, 0.042, 0.272, 0.030, 0.060),
            (-0.130, 0.048, 0.230, 0.026, 0.042), (-0.122, 0.050, 0.206, 0.021, 0.030)], 0.026)
    F.tube([(-0.126, 0.050, 0.217, 0.022, 0.034), (-0.170, 0.049, 0.170, 0.019, 0.028),
            (-0.211, 0.047, 0.132, 0.0155, 0.020), (-0.231, 0.046, 0.108, 0.015, 0.018),
            (-0.226, 0.045, 0.062, 0.015, 0.016), (-0.214, 0.044, 0.022, 0.0165, 0.0155)], 0.014)
    F.tube([(-0.216, 0.044, 0.020, 0.017, 0.0150), (-0.196, 0.044, 0.0150, 0.0185, 0.0140),
            (-0.177, 0.044, 0.0105, 0.0140, 0.0095)], 0.010)

    # The brush: narrow where it leaves the rump, fullest past the middle, drawn to a point.
    F.tube([(-0.235, 0, 0.350, 0.026, 0.026), (-0.300, 0, 0.322, 0.032, 0.034), (-0.370, 0, 0.266, 0.047, 0.049),
            (-0.435, 0, 0.210, 0.054, 0.057), (-0.495, 0, 0.170, 0.047, 0.050), (-0.545, 0, 0.149, 0.029, 0.031),
            (-0.585, 0, 0.139, 0.007, 0.007)], 0.012)
    return F.skin(smooth=4)


# Eyes and nose are pieces of their own, each carried whole by one bone: (bone, region, centre, half sizes).
EXTRAS = [
    ("eye.L", "eyes", (0.3490, 0.0320, 0.4590), (0.0100, 0.0065, 0.0140)),
    ("eye.R", "eyes", (0.3490, -0.0320, 0.4590), (0.0100, 0.0065, 0.0140)),
    ("head", "nose", (0.4350, 0, 0.4370), (0.0100, 0.0130, 0.0095)),
]


REGIONS = {"coat": "#c85f23", "head": "#c85f23", "brush": "#c85f23", "saddle": "#9a4218", "sock": "#3a2420",
           "cream": "#f5e1c8", "nose": "#191419", "eyes": "#191419"}


def regions_of(c):
    """A region for each face, from its middle (an array of f, x, z): a red fox's markings. The head and the brush
    are the coat's own colour, but regions of their own, so the baker draws a line where one passes in front of
    the body: from ahead and behind, that line is what tells them apart."""
    f, x, z = c[:, 0], np.abs(c[:, 1]), c[:, 2]
    r = np.full(len(c), "coat", dtype=object)
    # A deeper stripe from the nape to the root of the brush, broadest over the shoulders.
    ridge = np.interp(f, [-0.26, -0.20, 0.11, 0.17, 0.25], [0.340, 0.350, 0.355, 0.375, 0.425])
    wide = np.interp(f, [-0.26, -0.10, 0.10, 0.25], [0.020, 0.030, 0.042, 0.026])
    r[(f > -0.26) & (f < 0.225) & (z > ridge) & (x < wide)] = "saddle"
    r[(f > -0.16) & (f < 0.12) & (z < 0.262) & (x < 0.045)] = "cream"                       # belly
    r[(f > 0.185) & (f < 0.30) & (z < 0.30 + (f - 0.185) * 1.15) & (z > 0.22)] = "cream"    # chest and throat
    r[(f > 0.09) & (f < 0.24) & (z < 0.165)] = "sock"
    r[(f > -0.27) & (f < -0.13) & (z < 0.100)] = "sock"
    r[f < -0.275] = "brush"
    r[f < -0.505] = "cream"                                                                 # its tip
    head = (f > 0.255) & (z > 0.40 + (0.30 - f) * 0.4)
    r[head] = "head"
    # White cheeks and lips, up to a line from under the ear, below the eye, to the nose.
    r[(f > 0.255) & (z > 0.36) & (z < np.interp(f, [0.26, 0.32, 0.36, 0.43], [0.436, 0.446, 0.440, 0.434]))
      & ((x > 0.012) | (z < 0.430))] = "cream"
    r[(z > 0.500) & (f < 0.283)] = "sock"                                                   # the ears' black backs
    r[(z > 0.488) & (f >= 0.283) & (x > 0.030)] = "cream"                                   # and pale insides
    return r


# ------------------------------------------------------------------ the skeleton

def _pair(name, parent, a, b):
    """A bone on each side; a parent ending in "." is that side's own."""
    out = []
    for side, sx in (("L", 1), ("R", -1)):
        h, t = [(J[k][0], sx * J[k][1], J[k][2]) for k in (a, b)]
        out.append(("%s.%s" % (name, side), parent + side if parent.endswith(".") else parent, h, t))
    return out


# (name, parent, head, tail) in metres. Spine and tail run in several bones, so both can bend and sway; the
# shoulder blade ("shoulder") swings on the ribs as a real one does, which is where much of a fox's reach comes from.
SKELETON = [
    ("root", None, (-SHIFT, 0, 0), (-SHIFT - 0.1, 0, 0)),
    ("hips", "root", J["pelvis"], J["loin"]),
    ("spine", "hips", J["loin"], J["ribs"]),
    ("chest", "spine", J["ribs"], J["withers"]),
    ("ribs", "chest", (0.040, 0, 0.275), (0.150, 0, 0.270)),
    ("neck", "chest", J["withers"], J["nape"]),
    ("head", "neck", J["nape"], J["brow"]),
    ("tail.1", "hips", J["tail0"], J["tail1"]),
] + [("tail.%d" % (i + 1), "tail.%d" % i, J["tail%d" % i], J["tail%d" % (i + 1)]) for i in range(1, 5)] + (
    _pair("shoulder", "chest", "blade", "shoulder") + _pair("front_leg", "shoulder.", "shoulder", "elbow")
    + _pair("front_shin", "front_leg.", "elbow", "wrist") + _pair("front_foot", "front_shin.", "wrist", "knuckle")
    + _pair("front_toes", "front_foot.", "knuckle", "toe")
    + _pair("hind_leg", "hips", "hip", "knee") + _pair("hind_shin", "hind_leg.", "knee", "hock")
    + _pair("hind_foot", "hind_shin.", "hock", "hknuckle") + _pair("hind_toes", "hind_foot.", "hknuckle", "htoe")
    + _pair("ear", "head", "ear0", "ear1")
) + [("eye.%s" % s, "head", (0.340, x, 0.459), (0.360, x, 0.459)) for s, x in (("L", 0.032), ("R", -0.032))]
SOCKETS = [("socket.top", "head", (0.280, 0, 0.560)), ("socket.middle", "chest", (0.0, 0, 0.310)),
           ("socket.mouth", "head", (0.415, 0, 0.415))]
SCALED = ("ribs", "eye.L", "eye.R")

BONES = [(n, p, tuple(to_blender(h)), tuple(to_blender(t))) for n, p, h, t in SKELETON]
BLENDER_SOCKETS = [(n, p, tuple(to_blender(h))) for n, p, h in SOCKETS]
_HEAD = {n: np.array(h, float) for n, _, h, _ in SKELETON}
_TAIL = {n: np.array(t, float) for n, _, _, t in SKELETON}
_PARENT = {n: p for n, p, _, _ in SKELETON}


# ------------------------------------------------------------------ posing: turns, and reaching for a paw's place

def tip(deg):
    """A turn that takes the top forward: nose down, a leg's top over its paw, a tail's end up."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def turn(deg):
    """Toward its left."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def roll(deg):
    """Its left side up."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def _swing_to(a, b):
    """The smallest turn taking direction a to direction b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(a @ b)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def _bend(a, target, l1, l2, toward):
    """Where the middle joint goes so two bones reach from a to target, bending toward a direction. Also returns
    how far short they fall (0 if they reach)."""
    d = target - a
    dist = np.linalg.norm(d)
    reach = min(dist, (l1 + l2) * 0.995)
    u = d / dist
    along = (l1 ** 2 - l2 ** 2 + reach ** 2) / (2 * reach)
    out = toward - u * (toward @ u)
    out /= np.linalg.norm(out)
    return a + u * along + out * math.sqrt(max(l1 ** 2 - along ** 2, 0.0)), dist - reach


class Body:
    """One pose. Every bone gets a turn from its rest (self.R, in the animal's own axes); its place follows from
    its parent's."""

    def __init__(self, move=(0, 0, 0)):
        self.move = np.array(move, float)
        self.R, self.P = {"root": np.eye(3)}, {"root": _HEAD["root"]}
        self.scale = {}
        self.short = 0.0

    def set(self, bone, R):
        par = _PARENT[bone]
        self.P[bone] = self.P[par] + self.R[par] @ (_HEAD[bone] - _HEAD[par])
        if bone == "hips":
            self.P[bone] = self.P[bone] + self.move
        self.R[bone] = R
        return self

    def leg(self, end, side, knuckle, heel, toes, blade=0.0):
        """Reaches one paw to its place. knuckle: where its ball stands; heel: how far the foot has rolled forward
        over it (degrees); toes: how far they droop."""
        s = "." + side
        front = end == "front"
        up, low, foot, toe = [end + "_" + n + s for n in ("leg", "shin", "foot", "toes")]
        if front:
            self.set("shoulder" + s, self.R["chest"] @ tip(blade))
        par = _PARENT[up]
        a = self.P[par] + self.R[par] @ (_HEAD[up] - _HEAD[par])
        Rf = tip(heel)
        ankle = np.asarray(knuckle, float) + Rf @ (_HEAD[foot] - _TAIL[foot])
        d1, d2 = _TAIL[up] - _HEAD[up], _TAIL[low] - _HEAD[low]
        mid, short = _bend(a, ankle, np.linalg.norm(d1), np.linalg.norm(d2),
                           np.array([-1.0 if front else 1.0, 0.0, 0.0]))
        self.short = max(self.short, short)
        self.set(up, _swing_to(self.R[par] @ d1, mid - a) @ self.R[par])
        self.set(low, _swing_to(self.R[up] @ d2, ankle - mid) @ self.R[up])
        self.set(foot, Rf)
        self.set(toe, tip(toes))

    def tail(self, raises, sways):
        for i, (r, w) in enumerate(zip(raises, sways)):
            self.set("tail.%d" % (i + 1), self.R["hips"] @ turn(w) @ tip(r))


def _smooth(keys, p):
    """A smooth line through (when, value) keys."""
    for (a, va), (b, vb) in zip(keys, keys[1:]):
        if p <= b:
            t = (p - a) / (b - a)
            return va + (vb - va) * t * t * (3 - 2 * t)
    return keys[-1][1]


def _through(keys, u):
    """A flowing curve through (when, value, value, ...) keys: no stop at each one, as _smooth makes."""
    k = np.asarray(keys, float)
    i = int(np.clip(np.searchsorted(k[:, 0], u, side="right") - 1, 0, len(k) - 2))
    slope = np.gradient(k[:, 1:], k[:, 0], axis=0)
    h = k[i + 1, 0] - k[i, 0]
    t = (u - k[i, 0]) / h
    return ((2 * t ** 3 - 3 * t ** 2 + 1) * k[i, 1:] + (t ** 3 - 2 * t ** 2 + t) * h * slope[i]
            + (3 * t ** 2 - 2 * t ** 3) * k[i + 1, 1:] + (t ** 3 - t ** 2) * h * slope[i + 1])


def _lean(v):
    """How far a bone leans from hanging straight down, in degrees; + when its lower end is behind."""
    return math.degrees(math.atan2(-v[0], -v[2]))


def _flat(a, b):
    """From joint a to joint b, seen from the side."""
    d = np.subtract(J[b], J[a])
    d[1] = 0
    return d


THIGH, SHIN, FOOT = _flat("hip", "knee"), _flat("knee", "hock"), _flat("hock", "hknuckle")


class HindSwing:
    """A hind leg coming forward, steered by its JOINTS (the front leg is steered by its paw). Left to follow a
    paw's path, the thigh swings up level and the hock goes straight; a real one folds at the hock, trails the
    paw, and the thigh never comes near level. folds: (when, thigh, shin, foot), each bone's lean in degrees; the
    ends are worked out from where the paw lifts off and lands."""

    def __init__(self, folds, drop):
        self.folds = folds
        self.hip = np.array(J["hip"]) + (0, 0, -drop)     # how low the hips are carried in this gait
        self.hip[1] = 0

    def _leans(self, knuckle, heel):
        ankle = np.array([knuckle[0], 0, knuckle[1]]) - tip(heel) @ FOOT
        knee, _ = _bend(self.hip, ankle, np.linalg.norm(THIGH), np.linalg.norm(SHIN), np.array([1.0, 0, 0]))
        return _lean(knee - self.hip), _lean(ankle - knee), _lean(FOOT) + heel

    def at(self, u, off, land):
        """(paw f, paw z, heel) at u of the swing; off and land: ((f, z), heel) at its two ends."""
        a = _through([(0, *self._leans(*off))] + self.folds + [(1, *self._leans(*land))], u)
        p = self.hip.copy()
        for bone, lean in zip((THIGH, SHIN, FOOT), a):
            p = p + tip(lean - _lean(bone)) @ bone
        return p[0], p[2], a[2] - _lean(FOOT)


class Gait:
    """How one kind of step goes. duty: the share of the stride a paw spends down. reach: how far ahead of (and
    behind) its middle a paw goes, in metres. lift: how high a front paw is carried; fold: how far it
    folds under. starts: when each paw lands. centres: where the middle of a paw's travel is, from where it stands. land: how far the foot reaches out as it lands (degrees)."""

    def __init__(self, duty, reach, lift, starts, fold, centres, land, hind):
        self.duty, self.reach, self.lift, self.starts, self.fold = duty, reach, lift, starts, fold
        self.centres, self.land, self.hind = centres, land, hind

    def paw(self, end, side, t):
        """(knuckle, heel, toes, how far ahead it is from -1 to 1) at time t of the stride (0 to 1)."""
        p = (t - self.starts[end + side]) % 1.0
        rest = J["knuckle" if end == "front" else "hknuckle"]
        A = self.reach[end]
        off, land = (34.0 if end == "front" else 42.0), self.land[end]
        if p < self.duty:                                   # down: straight back at the ground's own speed
            s = p / self.duty
            f, z = A * (1 - 2 * s), 0.008 * max(0.0, (s - 0.75) / 0.25) ** 2
            heel = _smooth([(0, land), (0.45, 0), (1, off)], s)
            toes = 0.0
        else:                                               # swung through: it folds up, passes under, reaches out
            u = (p - self.duty) / (1 - self.duty)
            toes = _smooth([(0, 0), (0.3, 55), (0.75, 5), (0.9, -10), (1, 0)], u)
            if end == "hind":
                mid = rest[0] + self.centre(end)
                f, z, heel = self.hind.at(u, ((mid - A, rest[2] + 0.008), off), ((mid + A, rest[2]), land))
                f, z = f - mid, z - rest[2]
            else:
                v = -2 * A * (1 - self.duty) / self.duty
                f = (-A * (2 * u ** 3 - 3 * u ** 2 + 1) + v * (u ** 3 - 2 * u ** 2 + u)
                     + A * (3 * u ** 2 - 2 * u ** 3) + v * (u ** 3 - u ** 2))
                z = 0.008 * (1 - u) ** 2 + self.lift * math.sin(math.pi * u ** 0.85) ** 1.3
                heel = _smooth([(0, off), (0.32, off + self.fold), (0.85, land - 5), (1, land)], u)
        x = rest[1] * (1 if side == "L" else -1)
        return np.array([rest[0] + self.centre(end) + f, x, rest[2] + z]), heel, toes, f / A

    def centre(self, end):
        return self.centres[end]

    def legs(self, body, t):
        for end in ("front", "hind"):
            for side in "LR":
                k, heel, toes, ahead = self.paw(end, side, t)
                body.leg(end, side, k, heel, toes, blade=-13.0 * ahead)

    def ahead(self, end, t):
        """How far the left paw is ahead of the right, -1 to 1."""
        return (self.paw(end, "L", t)[3] - self.paw(end, "R", t)[3]) / 2


TROT = Gait(0.42, {"front": 0.125, "hind": 0.125}, 0.050,
            {"frontL": 0.0, "hindR": 0.0, "frontR": 0.5, "hindL": 0.5}, 48,
            {"front": 0.012, "hind": -0.004}, {"front": -9, "hind": -24},
            HindSwing([(0.25, -14, 74, 30), (0.52, -34, 68, 12), (0.78, -48, 50, -12)], 0.008))
WALK = Gait(0.64, {"front": 0.100, "hind": 0.100}, 0.030,
            {"hindL": 0.0, "frontL": 0.22, "hindR": 0.5, "frontR": 0.72}, 36,
            {"front": 0.012, "hind": 0.006}, {"front": -9, "hind": -18},
            HindSwing([(0.25, -20, 70, 28), (0.52, -36, 64, 8), (0.78, -46, 44, -14)], 0.008))


def _sin(turns):
    return math.sin(2 * math.pi * turns)


def trot(t):
    """Diagonal pairs land together, with a moment in the air between. The back stays level, the head floats, the
    brush streams out behind and lags the body."""
    beat = 2 * (t - 0.21)                                   # two bounces a stride; lowest as a pair passes under
    b = Body((0, 0, -0.009 - 0.010 * math.cos(2 * math.pi * beat)))
    hy, cy = -3.5 * TROT.ahead("hind", t), -3.0 * TROT.ahead("front", t)
    hr = 1.8 * _sin(t + 0.04)
    b.set("hips", turn(hy) @ roll(hr) @ tip(1.2 * _sin(beat)))
    b.set("spine", turn((hy + cy) / 2) @ tip(0.6 * _sin(beat)))
    b.set("chest", turn(cy) @ roll(-hr * 0.7) @ tip(-0.8 * _sin(beat)))
    b.set("ribs", b.R["chest"])
    b.set("neck", turn(cy * 0.4) @ tip(25 - 3.0 * math.cos(2 * math.pi * beat)))
    b.set("head", tip(7 + 1.2 * _sin(beat - 0.1)))
    for s in "LR":
        b.set("ear." + s, b.R["head"] @ tip(-12 - 4 * _sin(beat - 0.25)))
        b.set("eye." + s, b.R["head"])
    b.tail([12 + 4 * _sin(beat - 0.15), 24 + 5 * _sin(beat - 0.27), 27 + 6 * _sin(beat - 0.40),
            23 + 7 * _sin(beat - 0.52), 8 + 8 * _sin(beat - 0.64)],
           [3 * _sin(t - 0.05), 5 * _sin(t - 0.12), 7 * _sin(t - 0.20), 9 * _sin(t - 0.28), 10 * _sin(t - 0.36)])
    TROT.legs(b, t)
    return b


def walk(t):
    """Four beats, a hind paw then the front paw on its side. The hips and shoulders sway against each other and
    the head nods as each front paw takes the weight."""
    beat = 2 * (t - 0.22 - 0.30)
    b = Body((0, 0.004 * _sin(t - 0.10), -0.008 + 0.004 * math.cos(2 * math.pi * 2 * (t - 0.32))))
    hy, cy = -4.5 * WALK.ahead("hind", t), -4.0 * WALK.ahead("front", t)
    hr = 2.6 * _sin(t - 0.02)
    b.set("hips", turn(hy) @ roll(hr))
    b.set("spine", turn((hy + cy) / 2) @ roll(hr * 0.3))
    b.set("chest", turn(cy) @ roll(2.0 * _sin(t - 0.24)) @ tip(0.8 * math.cos(2 * math.pi * beat)))
    b.set("ribs", b.R["chest"])
    b.set("neck", turn(cy * 0.3) @ tip(9 - 3.5 * math.cos(2 * math.pi * beat)))
    b.set("head", tip(5 - 1.5 * math.cos(2 * math.pi * (beat - 0.12))))
    for s in "LR":
        b.set("ear." + s, b.R["head"])
        b.set("eye." + s, b.R["head"])
    b.tail([2, 5, 6 + 1.5 * _sin(2 * t - 0.3), 6 + 2 * _sin(2 * t - 0.45), 4 + 3 * _sin(2 * t - 0.6)],
           [4 * _sin(t - 0.10), 7 * _sin(t - 0.18), 10 * _sin(t - 0.27), 12 * _sin(t - 0.36), 14 * _sin(t - 0.46)])
    WALK.legs(b, t)
    return b


def idle(t):
    """Standing: slow breaths (two a loop), a look to one side and back, a flick of an ear, a blink, the brush
    drifting. The paws stay where they are; the legs give with the weight."""
    i = t * 16
    breath = 0.5 - 0.5 * math.cos(4 * math.pi * t)
    look = _smooth([(0, 0), (2, 0), (4, 1), (8, 1), (10.5, 0), (16, 0)], i)
    b = Body((0, 0.004 * _sin(t), -0.004 + 0.003 * breath))
    b.set("hips", roll(0.8 * _sin(t)))
    b.set("spine", np.eye(3))
    b.set("chest", tip(-0.8 * breath))
    b.set("ribs", b.R["chest"])
    b.set("neck", turn(16 * look) @ tip(1 - 3 * breath - 3 * look))
    b.set("head", turn(34 * look) @ roll(-5 * look) @ tip(3 - 2 * breath))
    flick = _smooth([(0, 0), (12.4, 0), (13, 1), (13.6, 0.1), (14.1, 0.8), (15, 0), (16, 0)], i)
    b.set("ear.L", b.R["head"] @ tip(-24 * flick) @ roll(-10 * flick))
    b.set("ear.R", b.R["head"] @ tip(-4 * look))
    for s in "LR":
        b.set("eye." + s, b.R["head"])
    b.tail([1, 2, 2, 2 * _sin(t), 3 * _sin(t - 0.1)],
           [4 * _sin(t), 8 * _sin(t - 0.06), 13 * _sin(t - 0.13), 18 * _sin(t - 0.21), 22 * _sin(t - 0.30)])
    for end, k in (("front", "knuckle"), ("hind", "hknuckle")):
        for s in "LR":
            f, x, z = J[k]
            b.leg(end, s, (f, x if s == "L" else -x, z), 0, 0)
    b.scale["ribs"] = (1 + 0.05 * breath, 1, 1 + 0.05 * breath)
    if round(i) == 11:
        b.scale["eye.L"] = b.scale["eye.R"] = (0.01, 0.01, 0.01)
    return b


POSES = {"trot": (8, True, trot), "walk": (8, True, walk), "idle": (16, True, idle)}


# ------------------------------------------------------------------ into Blender

_M = np.array([[0.0, 1, 0], [-1, 0, 0], [0, 0, 1]])       # the animal's axes to Blender's


def keys(body):
    """What to key: {bone: a turn from rest, relative to its parent, in Blender's axes}, and the hips' move."""
    out = {}
    for bone, R in body.R.items():
        par = _PARENT[bone]
        out[bone] = _M @ ((body.R[par].T if par else np.eye(3)) @ R) @ _M.T
    return out, _M @ body.move * SCALE
