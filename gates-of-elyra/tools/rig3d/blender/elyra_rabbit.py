"""
The rabbit: its body, its markings and how it moves (docs/3d-character-rigs-plan.md, Phase 3). elyra_rig3d.py's
Build rabbit uses it. Its skeleton is elyra_quadruped.py's, shared with the fox, the wolf and the cat; its gaits and
poses are all its own, because a rabbit neither walks nor trots: it hops.

Everything is in a real wild rabbit's measurements, in metres: f forward, x to its left, z up, the ground at 0. About
0.35 m nose to tail, 0.17 m at the top of its back. A round, arched body, heavy haunches folded up beside it, long hind
feet that lie flat on the ground, small straight front legs, and tall ears.
"""

import math

import numpy as np

import elyra_quadruped
from elyra_quadruped import Body, _sin, _smooth, roll, tip, turn

SCALE = 1.30          # Blender units a metre: bigger than life, but clearly smaller than the cat beside it (owner, 2026-12-23)
SHIFT = -0.012        # metres forward, so it turns about the middle of its body
VOXEL = 0.0031        # the skin's fineness, in metres


# ------------------------------------------------------------------ the joints (left side; f, x, z)

J = {
    "tail0": (-0.132, 0, 0.106), "tail1": (-0.140, 0, 0.110), "tail2": (-0.148, 0, 0.114),
    "tail3": (-0.156, 0, 0.118), "tail4": (-0.163, 0, 0.122), "tail5": (-0.170, 0, 0.126),
    "pelvis": (-0.110, 0, 0.115), "loin": (-0.045, 0, 0.133), "ribs": (0.018, 0, 0.128),
    "withers": (0.078, 0, 0.120), "nape": (0.106, 0, 0.152), "brow": (0.1821, 0.0000, 0.1741),
    "blade": (0.062, 0.020, 0.122), "shoulder": (0.092, 0.027, 0.092), "elbow": (0.056, 0.030, 0.064),
    "wrist": (0.070, 0.026, 0.024), "knuckle": (0.084, 0.025, 0.010), "toe": (0.098, 0.025, 0.006),
    "hip": (-0.100, 0.028, 0.110), "knee": (-0.040, 0.045, 0.072), "hock": (-0.138, 0.041, 0.022),
    "hknuckle": (-0.066, 0.040, 0.012), "htoe": (-0.046, 0.040, 0.007),
    "ear0": (0.1233, 0.0192, 0.2080), "ear1": (0.1013, 0.0332, 0.2940),
}


# ------------------------------------------------------------------ the body

# The skin's shapes. A tube is (f, x, z, half width, half height) along a part; a ball is a centre and half sizes.
# The trunk: an egg, heavy end behind, its back arched.
TRUNK = ("tube", [
        (-0.140, 0, 0.086, 0.031, 0.034), (-0.122, 0, 0.096, 0.049, 0.056),
        (-0.085, 0, 0.109, 0.060, 0.069), (-0.038, 0, 0.115, 0.061, 0.068),
        (0.015, 0, 0.109, 0.055, 0.060), (0.058, 0, 0.102, 0.047, 0.050),
        (0.090, 0, 0.104, 0.037, 0.041), (0.107, 0, 0.111, 0.027, 0.031)])
# The neck: hardly there.
NECK = ("tube", [
        (0.062, 0, 0.122, 0.036, 0.038), (0.090, 0, 0.142, 0.033, 0.035),
        (0.114, 0, 0.160, 0.032, 0.033)])
# The head: an egg on its side, round cheeks and a blunt soft nose.
SKULL = ("ball", (0.1357, 0.0000, 0.1741), (0.0508, 0.0415, 0.0407))
CHEEKS = ("ball", (0.1504, 0.0195, 0.1605), (0.0350, 0.0240, 0.0271))
MUZZLE = ("ball", (0.1809, 0.0000, 0.1594), (0.0282, 0.0226, 0.0237))
# Ears: tall spoons, their hollow fronts turned a little outward.
EAR = ("tube", [
        (0.1253, 0.0182, 0.2020, 0.0118, 0.0108), (0.1193, 0.0222, 0.2260, 0.0168, 0.0113),
        (0.1113, 0.0272, 0.2560, 0.0185, 0.0108), (0.1043, 0.0312, 0.2810, 0.0140, 0.0092),
        (0.1003, 0.0342, 0.2960, 0.0067, 0.0065)])
EAR_HOLLOW = ("tube", [
        (0.1353, 0.0292, 0.2280, 0.0090, 0.0081), (0.1263, 0.0362, 0.2560, 0.0106, 0.0086),
        (0.1153, 0.0392, 0.2780, 0.0067, 0.0065)])
# The front leg: small and straight, close under the chest.
ARM = ("tube", [
        (0.066, 0.022, 0.112, 0.0190, 0.0280), (0.086, 0.027, 0.090, 0.0190, 0.0270),
        (0.064, 0.030, 0.066, 0.0155, 0.0200)])
FOREARM = ("tube", [
        (0.061, 0.029, 0.070, 0.0140, 0.0170), (0.066, 0.027, 0.044, 0.0120, 0.0135),
        (0.071, 0.026, 0.025, 0.0115, 0.0115), (0.082, 0.025, 0.0115, 0.0125, 0.0105)])
PAW = ("tube", [
        (0.081, 0.025, 0.0115, 0.0125, 0.0105), (0.092, 0.025, 0.0100, 0.0128, 0.0095),
        (0.100, 0.025, 0.0085, 0.0100, 0.0078)])
# The hind leg: a big round haunch against the flank, a shin folded under it, and the long flat foot.
HAUNCH = ("tube", [
        (-0.112, 0.031, 0.102, 0.0290, 0.0440), (-0.080, 0.043, 0.091, 0.0310, 0.0490),
        (-0.050, 0.048, 0.074, 0.0240, 0.0330)])
SHIN = ("tube", [
        (-0.047, 0.045, 0.070, 0.0190, 0.0240), (-0.090, 0.044, 0.046, 0.0165, 0.0210),
        (-0.130, 0.042, 0.027, 0.0135, 0.0150)])
FOOT = ("tube", [
        (-0.139, 0.041, 0.0165, 0.0125, 0.0135), (-0.105, 0.040, 0.0135, 0.0140, 0.0125),
        (-0.070, 0.040, 0.0120, 0.0150, 0.0115), (-0.048, 0.040, 0.0100, 0.0125, 0.0092)])
# The tail: a puff.
TAIL = ("ball", (-0.162, 0, 0.121), (0.0215, 0.0215, 0.0250))

# Which bones move which shapes. A crouching rabbit's shins lie right under its belly and its tail against its rump, so
# "the nearest bone" is often the wrong one (elyra_sculpt.part_weights).
PARTS = [
    (("hips", "spine", "chest", "ribs"), [TRUNK]), (("chest", "neck"), [NECK]), (("head",), [SKULL, CHEEKS, MUZZLE]),
    (("ear",), [EAR]), (("shoulder", "front_leg"), [ARM]), (("front_shin",), [FOREARM]),
    (("front_foot", "front_toes"), [PAW]), (("hips", "hind_leg"), [HAUNCH]), (("hind_shin",), [SHIN]),
    (("hind_foot", "hind_toes"), [FOOT]), (("tail",), [TAIL]),
]


def sculpt():
    """(vertices, quads) of the skin, in metres. The last number is how far each shape melts into the rest."""
    import elyra_sculpt
    F = elyra_sculpt.Field((-0.21, -0.090, -0.012), (0.24, 0.090, 0.32), VOXEL)
    F.tube(TRUNK[1], 0.0)
    F.tube(NECK[1], 0.022)
    F.ball(SKULL[1], SKULL[2], 0.012)
    F.ball(CHEEKS[1], CHEEKS[2], 0.010)
    F.ball(MUZZLE[1], MUZZLE[2], 0.010)
    F.tube(EAR[1], 0.006, facing=40)
    F.tube(EAR_HOLLOW[1], -0.005, facing=40)
    F.tube(ARM[1], 0.018)
    F.tube(FOREARM[1], 0.010)
    F.tube(PAW[1], 0.006)
    F.tube(HAUNCH[1], 0.016)
    F.tube(SHIN[1], 0.010)
    F.tube(FOOT[1], 0.008)
    F.ball(TAIL[1], TAIL[2], 0.003)
    return F.skin(smooth=4)


# Eyes and nose are pieces of their own, each carried whole by one bone: (bone, region, centre, half sizes). A rabbit's
# eyes are on the sides of its head, to watch behind it.
EXTRAS = [
    ("eye.L", "eyes", (0.1538, 0.0348, 0.1831), (0.0119, 0.0090, 0.0119)),
    ("eye.R", "eyes", (0.1538, -0.0348, 0.1831), (0.0119, 0.0090, 0.0119)),
    ("head", "nose", (0.2069, 0.0000, 0.1662), (0.0051, 0.0085, 0.0056)),
]


REGIONS = {"coat": "#a07850", "head": "#a07850", "brush": "#e8dcc8", "saddle": "#7c5a3a", "sock": "#a07850",
           "cream": "#d8c4a4", "mask": "#d8c4a4", "ear": "#7c5a3a", "nose": "#c08080", "eyes": "#191419"}


def regions_of(c):
    """A region for each face, from its middle (an array of f, x, z): a wild rabbit's markings. A white tail, a pale
    belly, chin and ear linings, and dark backs to the ears."""
    f, x, z = c[:, 0], np.abs(c[:, 1]), c[:, 2]
    r = np.full(len(c), "coat", dtype=object)
    r[(f > -0.10) & (f < 0.07) & (z < 0.062) & (x < 0.034)] = "cream"                       # belly
    r[(f > 0.045) & (f < 0.11) & (z < 0.060)] = "sock"                                      # front leg
    r[(f < -0.030) & (z < 0.034)] = "sock"                                                  # the long hind foot
    r[(f < -0.1455) & (z > 0.094)] = "brush"                                                 # the tail
    head = (z > 0.150 - (f - 0.110) * 0.35) & (f > 0.098)
    r[head] = "head"
    r[(f > 0.100) & (z < 0.148) & (z > 0.118) & (x < 0.024)] = "mask"                       # throat and chin
    r[(f > 0.176) & (z < 0.156)] = "mask"
    ear = z > 0.216
    r[ear] = "ear"
    # the hollow front of an ear: ahead of the line down its middle, and outward
    r[ear & ((f - (0.1233 - (z - 0.2080) * 0.256)) * 0.77 + (x - (0.0192 + (z - 0.2080) * 0.163)) * 0.64 > 0.0015)] = "mask"
    return r


# ------------------------------------------------------------------ how it moves (see Gait and Quadruped)

# Both hind feet land and push together; the front paws catch it, one just after the other.
GAITS = {
    "hop": (0.36, {"front": 0.052, "hind": 0.052}, 0.022,
            {"hindL": 0.0, "hindR": 0.0, "frontL": 0.54, "frontR": 0.60}, 40,
            {"front": 0.000, "hind": -0.022}, {"front": -10, "hind": 2},
            ([(0.25, -14, 112, 62), (0.52, -35, 104, 41), (0.78, -56, 93, -30), (0.90, -63, 80, -45)], -0.010), (34.0, 88.0), 3.0),
    "run": (0.24, {"front": 0.086, "hind": 0.086}, 0.036,
            {"hindL": 0.0, "hindR": 0.03, "frontL": 0.50, "frontR": 0.59}, 60,
            {"front": -0.014, "hind": -0.012}, {"front": -16, "hind": 3},
            ([(0.09, -25, 96, 51), (0.20, 3, 78, 96), (0.50, -30, 106, 61), (0.78, -60, 92, -24),
              (0.91, -66, 80, -56)], -0.012), (46.0, 104.0), 3.0),
}


# ------------------------------------------------------------------ its poses

def _face(b, ears=0.0, spread=0.0):
    for s, k in (("L", 1), ("R", -1)):
        b.set("ear." + s, b.R["head"] @ tip(ears) @ roll(k * spread))
        b.set("eye." + s, b.R["head"])


def _leap(a, t, gait, bend, rock, rise, low, neck, head, ears, flap):
    """One leap: it lands on its hind feet with its back rounded, opens like a spring as they push, sails, comes down on
    its front paws, and its rump swings up and over as the hind feet are brought through for the next one."""
    g = math.cos(2 * math.pi * (t - 0.98))                  # 1 gathered, as the hind feet land; -1 stretched out
    pitch = -rock * math.cos(2 * math.pi * (t - 0.25))      # the fore rises off the hind feet, the rump off the front
    b = Body(a, (0.012 * g, 0, low + rise * math.cos(2 * math.pi * (t - 0.42))))
    b.set("hips", tip(pitch - bend * g))
    b.set("spine", tip(pitch))
    b.set("chest", tip(pitch * 0.8 + 0.7 * bend * g))
    b.set("ribs", b.R["chest"])
    b.set("neck", tip(neck + pitch * 0.4))
    b.set("head", tip(head + pitch * 0.15))
    _face(b, ears + flap * math.cos(2 * math.pi * (t - 0.62)))      # the ears lag: flung back as it rises, forward as it lands
    lag = 8 * _sin(t - 0.2)
    b.tail(a.carry(gait, [lag * k / 5 for k in range(1, 6)]), [0] * 5)
    a.GAITS[gait].legs(b, t)
    return b


def hop(a, t):
    """Pottering along: small round hops, the ears up and nodding."""
    return _leap(a, t, "hop", 11, 11, 0.022, 0.012, 0, 0, -12, 10)


def run(a, t):
    """Flat out: long low bounds, the ears laid back along its neck."""
    return _leap(a, t, "run", 20, 10, 0.012, 0.008, 16, 2, -52, 9)


def idle(a, t):
    """Sitting on its long feet, and never quite still: quick breaths, a nose that won't stop, one ear turning to listen
    and then the other, a look aside, a blink."""
    i = t * 16
    breath = 0.5 - 0.5 * math.cos(8 * math.pi * t)
    look = _smooth([(0, 0), (2, 0), (3.5, 1), (7, 1), (8.5, 0), (16, 0)], i)
    b = Body(a, (0, 0.001 * _sin(t), 0))
    b.set("hips", np.eye(3))
    b.set("spine", np.eye(3))
    b.set("chest", tip(-0.8 * breath))
    b.set("ribs", b.R["chest"])
    b.set("neck", turn(10 * look) @ tip(a.neck["idle"] - breath))
    b.set("head", turn(30 * look) @ tip(a.head["idle"] + 3 * _smooth([(0, 0), (9, 0), (10, 1), (11, 0), (12, 1), (13, 0),
                                                                      (16, 0)], i)))
    _face(b)
    left = _smooth([(0, 0), (3, 0), (4, 1), (6.4, 1), (7.4, 0), (16, 0)], i)
    right = _smooth([(0, 0), (10.6, 0), (11.6, 1), (13.4, 1), (14.4, 0), (16, 0)], i)
    b.set("ear.L", b.R["head"] @ turn(40 * left) @ tip(-26 * left))
    b.set("ear.R", b.R["head"] @ turn(-50 * right) @ tip(-15 - 25 * right))      # one always a little back: two to see
    b.tail(a.carry("idle", [0] * 5), [0] * 5)
    for end, k in (("front", "knuckle"), ("hind", "hknuckle")):
        for s in "LR":
            f, x, z = a.J[k]
            b.leg(end, s, (f, x if s == "L" else -x, z), 0, 0)
    b.scale["ribs"] = (1 + 0.06 * breath, 1, 1 + 0.06 * breath)
    if round(i) == 14:
        b.scale["eye.L"] = b.scale["eye.R"] = (0.01, 0.01, 0.01)
    return b


# It already sits when it stands still, so what it does at rest is all its own (elyra_rests.py says what the numbers are):
# up on its haunches with its paws held in front of it; down on its belly; asleep where it lies, ears flat along its back.
_LOW = dict(tail=(24,) * 5, sway=(0,) * 5)
RESTS = {
    "sit": dict(move=(0.020, 0, -0.050), hips=(-50, 0, 0), spine=(-52, 0, 0), chest=(-46, 0, 0), neck=(-24, 0, 0), head=(-2, 0, 0),
                fL=(-0.030, -0.012, 0.300, 30, 50, 0, 0), fR=(-0.030, -0.012, 0.300, 30, 50, 0, 0),
                hL=(0.030, 0.014, 0, 0, 0, 0, 0.3), hR=(0.030, 0.014, 0, 0, 0, 0, 0.3), **_LOW),
    "lie": dict(move=(0, 0, -0.070), hips=(-6, 0, 0), spine=(4, 0, 0), chest=(6, 0, 0), neck=(-4, 0, 0), head=(0, 0, 0), ears=(-34, 6),
                fL=(0.100, 0, 0, -70, 0, 0, 0), fR=(0.100, 0, 0, -70, 0, 0, 0),
                hL=(0.040, 0.050, 0, 0, 0, 0, 0.5), hR=(0.040, 0.050, 0, 0, 0, 0, 0.5), **_LOW),
    "curl": dict(move=(0, 0, -0.074), hips=(-8, 0, 0), spine=(6, 0, 0), chest=(16, 0, 0), neck=(34, 0, 0), head=(6, 0, 0), ears=(-72, 8),
                 shut=1.0, fL=(0.040, -0.010, 0, -70, 0, 0, 0), fR=(0.040, -0.010, 0, -70, 0, 0, 0),
                 hL=(0.040, 0.030, 0, 0, 0, 0, 0.4), hR=(0.040, 0.030, 0, 0, 0, 0, 0.4), **_LOW),
    "stretch": dict(move=(-0.030, 0, 0.050), hips=(24, 0, 0), spine=(26, 0, 0), chest=(16, 0, 0), neck=(-20, 0, 0), head=(-10, 0, 0),
                    ears=(-30, 4), fL=(0.130, 0, 0, -70, 0, 0, 0), fR=(0.130, 0, 0, -70, 0, 0, 0),
                    hL=(-0.060, 0, 0.010, 30, 0, 0, 0), hR=(-0.060, 0, 0.010, 30, 0, 0, 0), tail=(50,) * 5),
    "sniff": dict(move=(0.010, 0, -0.006), hips=(4, 0, 0), spine=(10, 0, 0), chest=(16, 0, 0), neck=(62, 0, 0), head=(34, 0, 0), ears=(-6, 4),
                  fL=(0.030, 0, 0, -10, 0, 0, 0), fR=(0, 0, 0, 0, 0, 0, 0), **_LOW),
    "scratch": dict(move=(0.040, 0.030, -0.052), hips=(-26, 0, 12), spine=(-12, -8, 12), chest=(4, -14, 12), neck=(16, -16, 26),
                    head=(12, -6, 40), ears=(-14, 12), hL=(0.050, 0.030, 0, 0, 0, 0, 0.4),
                    fL=(0.030, 0, 0, 0, 0, 0, 0), fR=(0.030, 0, 0, 0, 0, 0, 0),
                    hR=(0.330, 0.090, 0.230, -40, 0, 0, 1.4), **_LOW),
}

ANIMAL = elyra_quadruped.Quadruped(
    J, SCALE, SHIFT, 0.5, sculpt, EXTRAS, REGIONS, regions_of,
    ribs=((0.018, 0.104), (0.066, 0.100)), eye=(0.1482, 0.0348, 0.1831),
    sockets=[("socket.top", "head", (0.1323, 0.0000, 0.2148)), ("socket.middle", "chest", (0.0, 0, 0.110)),
             ("socket.mouth", "head", (0.2081, 0.0000, 0.1515))],
    gaits=GAITS,
    neck={"idle": 0}, head={"idle": 0},
    tail={"hop": (0,) * 5, "run": (6,) * 5, "idle": (0,) * 5},
    tail_out=True, parts=PARTS,
    poses=(("hop", 8, hop), ("run", 8, run), ("idle", 16, idle)),
    rests=RESTS)
