"""
The bird: its body, its markings and how it moves (docs/3d-character-rigs-plan.md, Phase 3). elyra_rig3d.py's Build bird
uses it. It borrows the other animals' way of posing (elyra_quadruped.py), but its skeleton is its own: two legs, two
wings, and a head that does most of the talking.

Everything is in a real songbird's measurements (a bluebird's), in metres: f forward, x to its left, z up, the ground at
0. About 0.20 m from beak to tail, 0.14 m tall, 0.34 m across the wings.

A folded wing and an open one are different SHAPES (some twenty feathers slide over each other to get from one to the
other), so the bird wears both: a folded pair against its sides and an open pair. In every pose one pair is shrunk to
nothing inside the body, the same trick as a blink. In the rest pose, where you edit it, you see both.
"""

import functools
import math

import numpy as np

import elyra_quadruped
from elyra_quadruped import Body, _lean, _sin, _smooth, roll, tip, turn

SCALE = 2.00          # Blender units a metre: the smallest of the five, still far bigger than life, so it can be seen and tapped
SHIFT = 0.018         # metres forward, so it turns about the middle of its body
VOXEL = 0.0018        # the skin's fineness, in metres
GONE = (0.01, 0.01, 0.01)


# ------------------------------------------------------------------ the joints (left side; f, x, z)

J = {
    "rump": (-0.046, 0, 0.060), "back": (0.004, 0, 0.082), "nape": (0.036, 0, 0.106), "brow": (0.070, 0, 0.126),
    "tail0": (-0.050, 0, 0.056), "tail1": (-0.118, 0, 0.024),
    "hip": (-0.010, 0.014, 0.070), "knee": (0.012, 0.016, 0.056), "hock": (-0.016, 0.0155, 0.034),
    "hknuckle": (0.002, 0.0155, 0.0055), "htoe": (0.020, 0.0155, 0.0035),
    "fold0": (0.030, 0.024, 0.096), "fold1": (-0.080, 0.012, 0.044),
    "wing0": (0.014, 0.014, 0.094), "wrist": (0.018, 0.072, 0.097), "wingtip": (-0.028, 0.170, 0.095),
}


# ------------------------------------------------------------------ the body

# A tube is (f, x, z, half width, half height) along a part; a ball is a centre and half sizes.
# The trunk: an egg stood up on its small end, full in the breast.
TRUNK = ("tube", [
        (-0.060, 0, 0.053, 0.0110, 0.0110), (-0.044, 0, 0.061, 0.0225, 0.0205), (-0.018, 0, 0.073, 0.0325, 0.0305),
        (0.010, 0, 0.083, 0.0350, 0.0340), (0.030, 0, 0.098, 0.0285, 0.0280), (0.040, 0, 0.112, 0.0205, 0.0205)])
HEAD = ("ball", (0.0480, 0, 0.1250), (0.0245, 0.0225, 0.0215))
BEAK = ("tube", [(0.066, 0, 0.1215, 0.0060, 0.0055), (0.077, 0, 0.1200, 0.0038, 0.0036), (0.087, 0, 0.1185, 0.0016, 0.0018)])
TAIL = ("tube", [
        (-0.050, 0, 0.056, 0.0120, 0.0075), (-0.082, 0, 0.041, 0.0125, 0.0052), (-0.120, 0, 0.0235, 0.0155, 0.0042)])
THIGH = ("tube", [(-0.006, 0.0150, 0.064, 0.0110, 0.0140), (-0.008, 0.0155, 0.049, 0.0075, 0.0090), (-0.014, 0.0155, 0.037, 0.0042, 0.0045)])
SHANK = ("tube", [(-0.015, 0.0155, 0.036, 0.0027, 0.0027), (0.000, 0.0155, 0.007, 0.0025, 0.0025)])
TOES = ("tube", [(-0.010, 0.0155, 0.0024, 0.0022, 0.0022), (0.002, 0.0155, 0.0032, 0.0034, 0.0026), (0.018, 0.0155, 0.0024, 0.0040, 0.0022)])

# The folded wing: a long teardrop laid against the side, its tip over the root of the tail, and its upper edge, which
# leans in to lie on the back.
FOLDED = [(0.033, 0.0240, 0.098, 0.0050, 0.0100), (0.016, 0.0325, 0.088, 0.0065, 0.0165), (-0.018, 0.0315, 0.072, 0.0062, 0.0175),
          (-0.052, 0.0175, 0.057, 0.0050, 0.0115), (-0.092, 0.0055, 0.0400, 0.0035, 0.0045)]
SHOULDER = [(0.020, 0.0235, 0.103, 0.0070, 0.0070), (-0.010, 0.0245, 0.089, 0.0080, 0.0075), (-0.045, 0.0125, 0.068, 0.0060, 0.0060),
            (-0.074, 0.0055, 0.050, 0.0035, 0.0040)]
# The open one, straight out: (f, x, z, half its breadth, half its thickness), a blunt fast curve to a rounded tip.
OPEN = [(-0.002, 0.010, 0.093, 0.0280, 0.0055), (0.000, 0.042, 0.096, 0.0300, 0.0050), (0.000, 0.076, 0.097, 0.0285, 0.0042),
        (-0.007, 0.112, 0.096, 0.0240, 0.0034), (-0.018, 0.146, 0.095, 0.0170, 0.0030), (-0.027, 0.170, 0.095, 0.0075, 0.0026)]

PARTS = [(("hips",), [TRUNK]), (("head",), [HEAD, BEAK]), (("neck",), [("ball", (0.038, 0, 0.110), (0.012, 0.018, 0.012))]),
         (("tail",), [TAIL]), (("hind_leg",), [("ball", (-0.004, 0.015, 0.062), (0.010, 0.010, 0.012))]),
         (("hind_shin",), [("tube", THIGH[1][1:])]), (("hind_foot",), [SHANK]), (("hind_toes",), [TOES])]


# A bird's eyes are on the sides of its head.
EXTRAS = [("eye.L", "eyes", (0.0635, 0.0155, 0.1300), (0.0062, 0.0052, 0.0062)),
          ("eye.R", "eyes", (0.0635, -0.0155, 0.1300), (0.0062, 0.0052, 0.0062))]

REGIONS = {"coat": "#3062a8", "head": "#3062a8", "wing": "#28528f", "flight": "#1c3a76", "tail": "#28528f",
           "breast": "#c8703c", "belly": "#e8e4dc", "beak": "#2a2830", "leg": "#3c343c", "eyes": "#191419"}


# ------------------------------------------------------------------ its poses

def _bird(a, move, body, neck, head, tail, open_wings=""):
    """The parts every pose sets. body: tipped forward from how it stands (degrees); head: a turn of its own, level with
    the ground whatever the body does, as a bird holds it; open_wings: the sides whose wing is out."""
    b = Body(a, move)
    b.set("hips", body)
    b.set("neck", body @ tip(neck))
    b.set("head", head)
    b.set("tail", body @ tip(tail))
    for s in "LR":
        b.set("eye." + s, b.R["head"])
        b.set("fold." + s, body)
        b.set("wing." + s, body)
        b.set("hand." + s, body)
        b.scale[("fold." if s in open_wings else "wing.") + s] = GONE
    return b


def _legs(a, b, f, z, heel, toes):
    """Both feet to the same place: f ahead of where they stand, z off the ground."""
    k = a.J["hknuckle"]
    for s, side in (("L", 1), ("R", -1)):
        b.leg("hind", s, (k[0] + f, side * k[1], k[2] + z), heel, toes)


LOW = -0.007          # how far its legs give when it stands: a songbird is mostly body
HOP = 0.090           # metres a hop
DOWN = 0.46           # the share of it its feet are on the ground


def hop(a, t):
    """Both feet at once: a crouch, a push, a moment in the air, a landing it sinks into. The head stays level, and
    the tail pumps."""
    up = max(0.0, math.sin(math.pi * (t - DOWN) / (1 - DOWN))) if t > DOWN else 0.0
    sink = math.sin(math.pi * t / DOWN) if t < DOWN else 0.0
    b = _bird(a, (0, 0, LOW + 0.020 * up - 0.006 * sink), tip(5 - 6 * math.cos(2 * math.pi * (t - 0.12))), 0, tip(2 * sink),
              -1 + 7 * math.cos(2 * math.pi * (t - 0.62)))
    half = HOP * DOWN / 2
    if t < DOWN:
        s = t / DOWN
        _legs(a, b, half * (1 - 2 * s), 0.004 * max(0.0, (s - 0.7) / 0.3) ** 2, _smooth([(0, -8), (0.4, 0), (1, 30)], s), 0)
    else:
        u = (t - DOWN) / (1 - DOWN)
        _legs(a, b, half * (2 * u * u * (3 - 2 * u) - 1), 0.022 * math.sin(math.pi * u) + 0.004 * (1 - u) ** 2,
              _smooth([(0, 30), (0.4, 38), (1, -8)], u), _smooth([(0, 0), (0.35, 40), (0.85, -10), (1, 0)], u))
    return b


HIGH = 0.085          # how high off the ground it flies


def fly(a, t):
    """One wingbeat: the wings come down broad and flat and lift it, then fold at the wrist to slip back up. The body
    lies along the air, the head level, the feet tucked away behind."""
    beat = math.cos(2 * math.pi * (t - 0.03))                 # 1 with the wings at their highest, -1 at their lowest
    late = math.cos(2 * math.pi * (t - 0.15))                 # the hand follows the arm
    rising = max(0.0, _sin(t - 0.53))                         # the way back up
    body = tip(33 - 3 * beat)
    b = _bird(a, (0, 0, HIGH - 0.010 * math.cos(2 * math.pi * (t - 0.10))), body, -10, tip(4), -4 + 5 * late, "LR")
    for s, k in (("L", 1), ("R", -1)):
        arm = tip(4 - 8 * _sin(t)) @ turn(k * 14 * rising) @ roll(k * (14 + 46 * beat))
        b.set("wing." + s, arm)
        b.set("hand." + s, arm @ turn(k * 34 * rising) @ roll(k * (20 * (late - beat) - 32 * rising)))
        b.set("hind_leg." + s, body @ tip(-20))
        b.set("hind_shin." + s, tip(78 - _lean(a.TAIL["hind_shin.L"] - a.HEAD["hind_shin.L"])))
        b.set("hind_foot." + s, tip(96 - _lean(a.TAIL["hind_foot.L"] - a.HEAD["hind_foot.L"])))
        b.set("hind_toes." + s, b.R["hind_foot." + s] @ tip(35))
    return b


def idle(a, t):
    """A bird never eases into a look: its head is in one place and then in another. It looks aside, cocks its head at
    something, looks back; it breathes, flicks its tail twice, and blinks."""
    i = t * 16
    breath = 0.5 - 0.5 * math.cos(6 * math.pi * t)
    aside = _smooth([(0, 0), (1.6, 0), (2.2, 1), (6.6, 1), (7.2, 0), (16, 0)], i)
    cock = _smooth([(0, 0), (7.0, 0), (7.8, 1), (11.0, 1), (11.8, 0), (16, 0)], i)
    flick = _smooth([(0, 0), (11.4, 0), (12, 1), (12.6, 0), (13, 0.8), (14, 0), (16, 0)], i)
    b = _bird(a, (0, 0, LOW + 0.002 * breath), tip(-1.5 * breath + 2 * flick), 0,
              turn(48 * aside - 24 * cock) @ roll(-20 * cock) @ tip(4 * cock), 15 * flick)
    _legs(a, b, 0, 0, 0, 0)
    if round(i) == 14:
        b.scale["eye.L"] = b.scale["eye.R"] = GONE
    return b


# ------------------------------------------------------------------ and what it does at rest: the same seven as the
# four-legged ones (elyra_rests.py), done the way a bird does them.

SHUT = (1.25, 0.9, 0.3)
DOWN_ON = -0.041      # how far it sinks to rest its breast on the ground


def _leg(a, b, s, f, x, z, heel, toes):
    """One foot: f ahead of where it stands, x further out, z off the ground."""
    k, side = a.J["hknuckle"], 1 if s == "L" else -1
    b.leg("hind", s, (k[0] + f, side * (k[1] + x), k[2] + z), heel, toes)


def _settled(a, b):
    for s in "LR":
        _leg(a, b, s, 0.006, 0, 0, -58, 0)


def _shut(b):
    b.scale["eye.L"] = b.scale["eye.R"] = SHUT


def sit(a, t):
    """Perched: low on its legs, its head drawn in, looking to one side and then the other."""
    i = t * 8
    aside = _smooth([(0, 0), (1.4, 0), (2, 1), (3.6, 1), (4.2, -0.8), (6, -0.8), (6.6, 0), (8, 0)], i)
    b = _bird(a, (0, 0, -0.020), tip(-10), -26, turn(40 * aside) @ tip(2), 9)
    _legs(a, b, 0, 0, -20, 0)
    if round(i) == 7:
        b.scale["eye.L"] = b.scale["eye.R"] = GONE
    return b


def lie(a, t):
    """Settled on the ground like a hen on eggs, awake."""
    breath = 0.5 - 0.5 * math.cos(2 * math.pi * t)
    b = _bird(a, (0, 0, DOWN_ON + 0.0015 * breath), tip(8 - 1.5 * breath), -34, tip(3), -6)
    _settled(a, b)
    if round(t * 8) == 5:
        b.scale["eye.L"] = b.scale["eye.R"] = GONE
    return b


def curl(a, t):
    """Asleep as birds sleep: down on its breast, its head turned right round and its bill in the feathers of its back."""
    breath = 0.5 - 0.5 * math.cos(2 * math.pi * t)
    b = _bird(a, (0, 0, DOWN_ON + 0.002 * breath), tip(6 - 2 * breath), -40, turn(-158) @ tip(26 + 2 * breath), -4)
    _settled(a, b)
    _shut(b)
    return b


def stretch(a, t):
    """One wing and the leg on that side, out and back together, balanced on the other leg. Once, not a loop."""
    i = t * 8
    k = _smooth([(0, 0.15), (1.5, 0.75), (2.5, 1), (5, 1), (6.5, 0.4), (8, 0)], i)
    b = _bird(a, (0.004 * k, 0.004 * k, LOW + 0.004 * k), tip(14 * k) @ roll(6 * k), 4 * k, tip(-2 * k), 6 * k, "R" if k > 0.35 else "")
    arm = turn(-46 + 22 * k) @ roll(34 + 10 * k) @ tip(-6)
    b.set("wing.R", arm)
    b.set("hand.R", turn(-26 + 14 * k) @ arm)
    _leg(a, b, "L", 0.002 * k, -0.004 * k, 0, 0, 0)
    _leg(a, b, "R", -0.040 * k, 0.004 * k, 0.004 * k, 52 * k, 60 * k)
    return b


def sniff(a, t):
    """Pecking about: two quick pecks at the ground, then its head up for a look."""
    i = t * 8
    down = _smooth([(0, 1), (1, 0.62), (2, 1), (3, 0.62), (4, 0), (6, 0), (7, 0.7), (8, 1)], i)
    b = _bird(a, (-0.006 * down, 0, LOW - 0.012 * down), tip(48 * down), 40 * down, turn(30 * (1 - down)) @ tip(74 * down), 4 * down)
    _legs(a, b, 0.004 * down, 0, -14 * down, 0)
    return b


def scratch(a, t):
    """Its head bent down to one foot, which goes at its cheek; it stands on the other."""
    w = _sin(t)
    b = _bird(a, (-0.004, 0.012, LOW + 0.002), tip(10) @ roll(-6), 34, turn(-14) @ roll(44 - 3 * w) @ tip(20 + 3 * w), 6)
    _leg(a, b, "L", -0.004, -0.004, 0, 0, 0)
    _leg(a, b, "R", 0.044 + 0.005 * w, 0.012, 0.074 + 0.006 * _sin(t - 0.25), -60 + 14 * w, -30)
    _shut(b)
    return b


def shake(a, t):
    """Every feather up and rattled back into place, head first and tail last, the wings held a little off its sides."""
    w = lambda lag: _sin(2 * t - lag)
    b = _bird(a, (0, 0, LOW - 0.008), tip(-4) @ roll(13 * w(0.2)), -16, tip(8) @ roll(34 * w(0)), 8)
    b.set("tail", b.R["hips"] @ turn(18 * w(0.45)) @ tip(6))
    for s, k in (("L", 1), ("R", -1)):
        b.set("fold." + s, b.R["hips"] @ turn(-k * 14) @ roll(k * (14 + 8 * w(0.3))))
    _legs(a, b, 0, 0, 0, 0)
    _shut(b)
    return b


# ------------------------------------------------------------------ the animal

class Hop:
    """What StrideClock needs to know: the ground one hop covers, in game pixels."""

    def __init__(self, metres):
        self.metres = metres

    def stride(self):
        return self.metres * SCALE * 32


class Bird(elyra_quadruped.Animal):
    """See elyra_quadruped.Animal. Its skin comes in four pieces: the body, the folded wings, the open ones, and the thin
    legs, which need a finer grid."""

    SCALED = ("eye.L", "eye.R", "fold.L", "fold.R", "wing.L", "wing.R")
    EXTRAS, REGIONS = EXTRAS, REGIONS

    def __init__(self):
        self.J, self.SCALE, self.SHIFT, self.big = J, SCALE, SHIFT, 1.0
        pair = self._pair
        self._bones([
            ("root", None, (-SHIFT, 0, 0), (-SHIFT - 0.05, 0, 0)), ("hips", "root", J["rump"], J["back"]),
            ("neck", "hips", J["back"], J["nape"]), ("head", "neck", J["nape"], J["brow"]),
            ("tail", "hips", J["tail0"], J["tail1"])]
            + pair("hind_leg", "hips", "hip", "knee") + pair("hind_shin", "hind_leg.", "knee", "hock")
            + pair("hind_foot", "hind_shin.", "hock", "hknuckle") + pair("hind_toes", "hind_foot.", "hknuckle", "htoe")
            + pair("fold", "hips", "fold0", "fold1") + pair("wing", "hips", "wing0", "wrist") + pair("hand", "wing.", "wrist", "wingtip")
            + [("eye." + s, "head", (0.058, x, 0.130), (0.070, x, 0.130)) for s, x in (("L", 0.0155), ("R", -0.0155))],
            [("socket.top", "head", (0.047, 0, 0.146)), ("socket.middle", "hips", (0.0, 0, 0.078)),
             ("socket.mouth", "head", (0.087, 0, 0.118))])
        self.GAITS = {"hop": Hop(HOP), "fly": None}               # the wings beat by time, not by the ground covered
        self.POSES = {n: (frames, True, functools.partial(fn, self)) for n, frames, fn in (
            ("hop", 8, hop), ("fly", 8, fly), ("idle", 16, idle), ("sit", 8, sit), ("lie", 8, lie), ("curl", 8, curl),
            ("stretch", 8, stretch), ("sniff", 8, sniff), ("scratch", 4, scratch), ("shake", 8, shake))}

    def sculpt(self):
        """(vertices, quads) of all four pieces, in metres."""
        import elyra_sculpt
        F = elyra_sculpt.Field((-0.14, -0.05, -0.008), (0.10, 0.05, 0.16), VOXEL)
        F.tube(TRUNK[1], 0.0)
        F.ball(HEAD[1], HEAD[2], 0.012)
        F.tube(BEAK[1], 0.003)
        F.tube(TAIL[1], 0.008)
        F.tube(THIGH[1], 0.006)
        thin = elyra_sculpt.Field((-0.03, -0.025, -0.004), (0.03, 0.025, 0.045), VOXEL * 0.45)
        thin.tube(SHANK[1], 0.0)
        thin.tube(TOES[1], 0.002)
        folded = elyra_sculpt.Field((-0.10, -0.05, 0.02), (0.05, 0.05, 0.13), VOXEL)
        folded.tube(FOLDED, 0.0)
        folded.tube(SHOULDER, 0.008)
        wide = elyra_sculpt.Field((-0.05, -0.19, 0.075), (0.05, 0.19, 0.115), VOXEL * 0.8)
        wide.tube(OPEN, 0.0, facing=90)
        pieces = [F.skin(smooth=4), folded.skin(smooth=2), wide.skin(smooth=2), thin.skin(smooth=2)]
        self.vert_piece = np.concatenate([np.full(len(v), k) for k, (v, _) in enumerate(pieces)])
        self.quad_piece = np.concatenate([np.full(len(q), k) for k, (_, q) in enumerate(pieces)])
        first = np.cumsum([0] + [len(v) for v, _ in pieces])
        return np.vstack([v for v, _ in pieces]), np.vstack([q + n for (_, q), n in zip(pieces, first)])

    def weigh(self, sculpt, verts, quads):
        """The body goes by its parts; a folded wing all with its one bone; an open one bends at the wrist."""
        names = [n for n in self.HEAD if n != "root" and not n.startswith("eye")]
        out = np.zeros((len(verts), len(names)))
        body = self.vert_piece == 0
        w, own = sculpt.part_weights(verts[body], PARTS[:-2], {n: (self.HEAD[n], self.TAIL[n]) for n in self.HEAD}, blend=0.003)
        w = sculpt.even_weights(w, own, verts[body][:, 1], quads[self.quad_piece == 0], middle=0.008, rounds=8, soft=True)
        for i, n in enumerate(own):
            out[body, names.index(n)] = w[:, i]
        thin = self.vert_piece == 3
        w, own = sculpt.part_weights(verts[thin], PARTS[-2:], {n: (self.HEAD[n], self.TAIL[n]) for n in self.HEAD}, blend=0.0015)
        for i, n in enumerate(own):
            out[thin, names.index(n)] = w[:, i]
        left, x = verts[:, 1] >= 0, np.abs(verts[:, 1])
        hand = np.clip((x - J["wrist"][1] + 0.022) / 0.044, 0, 1)
        hand = hand * hand * (3 - 2 * hand)
        for s, side in (("L", left), ("R", ~left)):
            out[(self.vert_piece == 1) & side, names.index("fold." + s)] = 1
            m = (self.vert_piece == 2) & side
            out[m, names.index("wing." + s)], out[m, names.index("hand." + s)] = 1 - hand[m], hand[m]
        return out, names

    def regions_of(self, c):
        """A region for each face, from its middle: a bluebird's markings. The other coats colour the same places."""
        f, x, z = c[:, 0], np.abs(c[:, 1]), c[:, 2]
        r = np.full(len(c), "coat", dtype=object)
        under = (z - 0.084) - (f - 0.010) * 0.75                  # below the line down its side, breast to tail
        r[under < -0.004] = "breast"
        r[(under < -0.006) & (f < -0.004)] = "belly"
        r[(f < -0.056)] = "tail"
        r[(z > 0.1115) & (f > 0.018)] = "head"
        r[(f > 0.0695) & (z > 0.108)] = "beak"
        r[(self.quad_piece == 3) | ((z < 0.036) & (f > -0.030))] = "leg"
        r[self.quad_piece == 1] = "wing"
        r[(self.quad_piece == 1) & ((f < -0.050) | (z < 0.0735 + (f + 0.018) * 0.50 - 0.004))] = "flight"
        r[self.quad_piece == 2] = "wing"
        r[(self.quad_piece == 2) & ((f < -0.010 - x * 0.02) | (x > 0.135))] = "flight"
        return r


ANIMAL = Bird()
