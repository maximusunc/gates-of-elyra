"""
The cat: its body, its markings and how it moves (docs/3d-character-rigs-plan.md, Phase 3). elyra_rig3d.py's
Build cat uses it. Its skeleton and gaits are elyra_quadruped.py's, shared with the fox and the wolf; most of its poses
are its own.

Everything is in a real house cat's measurements, in metres: f forward, x to its left, z up, the ground at 0. About
0.25 m at the shoulder, 0.5 m nose to rump, a 0.28 m tail. Not a small fox: a short round head with a flat face, a long
low back that bends, legs that stay folded, and a slim tail that says how it feels.
"""

import math

import numpy as np

import elyra_quadruped
from elyra_quadruped import Body, _sin, _smooth, roll, tip, turn

SCALE = 1.20          # Blender units a metre: a little under the fox beside it, as the drawn cat was
SHIFT = 0.065         # metres forward, so it turns about the middle of its body
VOXEL = 0.0042        # the skin's fineness, in metres


# ------------------------------------------------------------------ the joints (left side; f, x, z)

J = {
    "tail0": (-0.168, 0, 0.230), "tail1": (-0.224, 0, 0.232), "tail2": (-0.280, 0, 0.232),
    "tail3": (-0.336, 0, 0.232), "tail4": (-0.392, 0, 0.232), "tail5": (-0.448, 0, 0.232),
    "pelvis": (-0.145, 0, 0.225), "loin": (-0.070, 0, 0.225), "ribs": (0.030, 0, 0.222),
    "withers": (0.115, 0, 0.222), "nape": (0.172, 0, 0.262), "brow": (0.2581, 0, 0.2869),
    "blade": (0.085, 0.024, 0.240), "shoulder": (0.140, 0.034, 0.172), "elbow": (0.085, 0.036, 0.128),
    "wrist": (0.098, 0.032, 0.046), "knuckle": (0.108, 0.031, 0.014), "toe": (0.130, 0.031, 0.007),
    "hip": (-0.150, 0.028, 0.205), "knee": (-0.090, 0.038, 0.138), "hock": (-0.180, 0.034, 0.070),
    "hknuckle": (-0.166, 0.032, 0.014), "htoe": (-0.142, 0.032, 0.007),
    "ear0": (0.2098, 0.0391, 0.3180), "ear1": (0.2052, 0.0545, 0.3800),
}


# ------------------------------------------------------------------ the body

def sculpt():
    """(vertices, quads) of the skin, in metres."""
    import elyra_sculpt
    F = elyra_sculpt.Field((-0.52, -0.095, -0.015), (0.32, 0.095, 0.40), VOXEL)

    # (f, x, z, half width, half height). The trunk: long and even, hardly tucked at the waist. The rump ends where the
    # thighs do: nothing of the body shows behind the hind legs.
    F.tube([(-0.166, 0, 0.214, 0.028, 0.028), (-0.150, 0, 0.205, 0.041, 0.041), (-0.110, 0, 0.195, 0.050, 0.052),
            (-0.050, 0, 0.187, 0.051, 0.057), (0.030, 0, 0.184, 0.052, 0.060), (0.085, 0, 0.184, 0.051, 0.059),
            (0.120, 0, 0.193, 0.043, 0.050), (0.142, 0, 0.207, 0.031, 0.036)], 0.0)
    # The neck: short, and slimmer than the head.
    F.tube([(0.085, 0, 0.212, 0.038, 0.038), (0.130, 0, 0.231, 0.033, 0.036), (0.166, 0, 0.254, 0.0315, 0.033),
            (0.200, 0, 0.276, 0.034, 0.033)], 0.026)
    # The head: a wide ball, full cheeks, and a short soft muzzle low on a flat face.
    F.ball((0.2190, 0, 0.2881), (0.0529, 0.0621, 0.0483), 0.014)
    F.ball((0.2282, 0.0345, 0.2720), (0.0391, 0.0345, 0.0310), 0.014)
    F.ball((0.2604, 0.0109, 0.2651), (0.0218, 0.0190, 0.0161), 0.008)
    F.ball((0.2581, 0, 0.2743), (0.0253, 0.0149, 0.0149), 0.008)
    # Ears: wider than they are tall, set far apart, their hollow fronts a little outward.
    F.tube([(0.2109, 0.0356, 0.3088, 0.0333, 0.0218), (0.2095, 0.0425, 0.3330, 0.0265, 0.0165),
            (0.2070, 0.0490, 0.3570, 0.0165, 0.0115), (0.2045, 0.0545, 0.3800, 0.0065, 0.0063)], 0.008, facing=36)
    F.tube([(0.2271, 0.0437, 0.3226, 0.0172, 0.0103), (0.2222, 0.0482, 0.3430, 0.0135, 0.0098),
            (0.2160, 0.0515, 0.3610, 0.0050, 0.0069)], -0.006, facing=36)

    # The front leg: the shoulder lies against the chest; a straight furry forearm, a round paw.
    F.tube([(0.080, 0.027, 0.220, 0.0210, 0.0320), (0.114, 0.033, 0.185, 0.0230, 0.0340),
            (0.100, 0.036, 0.152, 0.0215, 0.0310), (0.089, 0.036, 0.128, 0.0170, 0.0230)], 0.022)
    F.tube([(0.089, 0.035, 0.138, 0.0185, 0.0245), (0.094, 0.034, 0.095, 0.0165, 0.0190),
            (0.098, 0.032, 0.052, 0.0150, 0.0155), (0.102, 0.031, 0.030, 0.0148, 0.0148),
            (0.108, 0.031, 0.016, 0.0165, 0.0140)], 0.012)
    F.tube([(0.106, 0.031, 0.0155, 0.0165, 0.0135), (0.120, 0.031, 0.0125, 0.0180, 0.0125),
            (0.131, 0.031, 0.0100, 0.0145, 0.0095)], 0.008)

    # The hind leg: a heavy round thigh, the knee well forward, a long low foot.
    F.tube([(-0.154, 0.026, 0.206, 0.0240, 0.0440), (-0.134, 0.032, 0.176, 0.0265, 0.0480),
            (-0.110, 0.037, 0.150, 0.0235, 0.0370), (-0.102, 0.038, 0.132, 0.0185, 0.0270)], 0.024)
    F.tube([(-0.106, 0.038, 0.142, 0.0200, 0.0310), (-0.137, 0.037, 0.110, 0.0175, 0.0250),
            (-0.165, 0.035, 0.084, 0.0150, 0.0185), (-0.178, 0.034, 0.066, 0.0145, 0.0165),
            (-0.175, 0.033, 0.040, 0.0145, 0.0148), (-0.166, 0.032, 0.016, 0.0160, 0.0140)], 0.012)
    F.tube([(-0.168, 0.032, 0.0155, 0.0165, 0.0135), (-0.153, 0.032, 0.0125, 0.0178, 0.0125),
            (-0.141, 0.032, 0.0100, 0.0142, 0.0095)], 0.008)

    # The tail: slim, the same width nearly all the way, blunt. Modelled straight out behind, since it mostly goes up.
    F.tube([(-0.145, 0, 0.222, 0.026, 0.026), (-0.183, 0, 0.230, 0.0215, 0.0215), (-0.238, 0, 0.232, 0.0195, 0.0195),
            (-0.348, 0, 0.232, 0.0195, 0.0195), (-0.408, 0, 0.232, 0.0185, 0.0185), (-0.444, 0, 0.232, 0.0110, 0.0110)],
           0.012)
    return F.skin(smooth=4)


# Eyes and nose are pieces of their own, each carried whole by one bone: (bone, region, centre, half sizes).
EXTRAS = [
    ("eye.L", "eyes", (0.2580, 0.0310, 0.2900), (0.0150, 0.0110, 0.0130)),
    ("eye.R", "eyes", (0.2580, -0.0310, 0.2900), (0.0150, 0.0110, 0.0130)),
    ("head", "nose", (0.2828, 0, 0.2760), (0.0065, 0.0095, 0.0065)),
]


REGIONS = {"coat": "#a0a0aa", "head": "#a0a0aa", "brush": "#a0a0aa", "saddle": "#73737d", "sock": "#a0a0aa",
           "cream": "#d8d8de", "mask": "#d8d8de", "ear": "#73737d", "nose": "#c08080", "eyes": "#191419"}


def regions_of(c):
    """A region for each face, from its middle (an array of f, x, z): a tabby's markings. Bars down its sides, rings on
    the tail, dark ears, pale lips and chest. The back itself stays plain: from behind, bars there only muddle."""
    f, x, z = c[:, 0], np.abs(c[:, 1]), c[:, 2]
    r = np.full(len(c), "coat", dtype=object)
    for middle in (-0.135, -0.065, 0.005, 0.070):                                           # the bars, slanting back
        r[(np.abs(f - middle - (z - 0.20) * 0.25) < 0.0115) & (z > 0.172) & (x > 0.022)] = "saddle"
    r[(f > -0.12) & (f < 0.10) & (z < 0.150) & (x < 0.030)] = "cream"                       # belly
    r[(f > 0.112) & (f < 0.22) & (z < 0.212 + (f - 0.112) * 0.9) & (z > 0.13)] = "cream"    # chest and throat
    r[(f > 0.05) & (f < 0.15) & (z < 0.110)] = "sock"
    r[(f > -0.20) & (f < -0.11) & (z < 0.075)] = "sock"
    tail = (f < -0.184) & (z > 0.200)
    r[tail] = "brush"
    for middle in (-0.268, -0.340):
        r[tail & (np.abs(f - middle) < 0.015)] = "saddle"                                   # rings
    r[f < -0.403] = "saddle"                                                                # and a dark tip
    head = (f > 0.172) & (z > 0.240 + (0.21 - f) * 0.4)
    r[head] = "head"
    r[(f > 0.240) & (z > 0.225) & (z < 0.2765) & (x < 0.030)] = "mask"                      # lips and chin
    r[(z > 0.330) & (f < 0.218)] = "ear"                                                    # the ears' dark backs
    r[(z > 0.322) & (f >= 0.218) & (x > 0.030)] = "mask"                                    # and pale insides
    return r


# ------------------------------------------------------------------ how it stands and moves (see Gait and Quadruped)

GAITS = {
    "walk": (0.62, {"front": 0.072, "hind": 0.072}, 0.024,
             {"hindL": 0.0, "frontL": 0.23, "hindR": 0.5, "frontR": 0.73}, 40,
             {"front": 0.006, "hind": 0.004}, {"front": -4, "hind": -14},
             ([(0.25, -20, 72, 28), (0.52, -38, 66, 8), (0.78, -48, 46, -12)], 0.008)),
    "trot": (0.42, {"front": 0.082, "hind": 0.082}, 0.032,
             {"frontL": 0.0, "hindR": 0.0, "frontR": 0.5, "hindL": 0.5}, 48,
             {"front": 0.006, "hind": -0.002}, {"front": -7, "hind": -20},
             ([(0.25, -14, 76, 30), (0.52, -36, 70, 12), (0.78, -50, 52, -12)], 0.007)),
    "run": (0.22, {"front": 0.112, "hind": 0.112}, 0.060,
            {"hindR": 0.0, "hindL": 0.05, "frontR": 0.43, "frontL": 0.52}, 62,
            {"front": -0.004, "hind": 0.012}, {"front": -14, "hind": -26},
            ([(0.16, 18, 66, 52), (0.48, -26, 88, 34), (0.76, -58, 58, -6)], 0.008), (46.0, 54.0), 3.0),
}


# ------------------------------------------------------------------ its poses

def _face(b, ears=0.0):
    for s in "LR":
        b.set("ear." + s, b.R["head"] @ tip(ears))
        b.set("eye." + s, b.R["head"])


def walk(a, t):
    """A cat's own gait, low and smooth: a hind paw, then the front paw on its side, each set down softly. The back
    doesn't bounce; the shoulder blades slide under the skin and the hips roll. The head stays level, as if it were
    carried on a string, and the tail is up, its tip hooked over: a cat glad to be walking with you."""
    g = a.GAITS["walk"]
    b = Body(a, (0, 0.004 * _sin(t - 0.10), -0.010 + 0.002 * math.cos(4 * math.pi * (t - 0.32))))
    hy, cy = -6.0 * g.ahead("hind", t), -6.0 * g.ahead("front", t)
    hr = 3.6 * _sin(t - 0.02)
    b.set("hips", turn(hy) @ roll(hr))
    b.set("spine", turn((hy + cy) / 2) @ roll(hr * 0.3))
    b.set("chest", turn(cy) @ roll(2.6 * _sin(t - 0.24)))
    b.set("ribs", b.R["chest"])
    b.set("neck", tip(a.neck["walk"]))
    b.set("head", tip(a.head["walk"]))
    _face(b)
    b.tail(a.carry("walk", [0, 1 * _sin(2 * t), 2 * _sin(2 * t - 0.1), 4 * _sin(2 * t - 0.2), 6 * _sin(2 * t - 0.3)]),
           [4 * _sin(t - 0.05), 9 * _sin(t - 0.12), 15 * _sin(t - 0.20), 22 * _sin(t - 0.29), 30 * _sin(t - 0.38)])
    g.legs(b, t)
    return b


def run(a, t):
    """A bound: both hind paws land nearly together, ahead of where the front paws just left, and the whole back opens
    like a spring. A cat's back bends far more than a dog's, so it does more of the reaching. The tail streams low,
    then lifts as it gathers."""
    g = math.cos(2 * math.pi * (t - 0.88))                  # 1 gathered in the air, -1 stretched out
    pitch = -6.0 * math.cos(2 * math.pi * (t - 0.14))       # the fore rises off the hind paws, the rump off the front
    b = Body(a, (0.026 * g, 0, -0.018 - 0.018 * math.cos(2 * math.pi * (t - 0.14))))
    b.set("hips", tip(pitch - 5 - 18 * g))
    b.set("spine", tip(pitch - 1 - 1 * g))
    b.set("chest", tip(pitch * 0.8 + 2 + 13 * g))
    b.set("ribs", b.R["chest"])
    b.set("neck", tip(a.neck["run"] + pitch * 0.4 + 3 * g))
    b.set("head", tip(a.head["run"] + pitch * 0.2))
    _face(b, -38)
    even = 0.65 * (18 * g - pitch)                          # it rides over most of the rump's rocking
    b.tail(a.carry("run", [even + w for w in (5 * _sin(t - 0.02), 7 * _sin(t - 0.12), 9 * _sin(t - 0.22),
                                              11 * _sin(t - 0.32), 13 * _sin(t - 0.42))]),
           [0, 2 * _sin(t), 4 * _sin(t - 0.1), 6 * _sin(t - 0.2), 7 * _sin(t - 0.3)])
    a.GAITS["run"].legs(b, t)
    return b


def idle(a, t):
    """Standing, and the tail does the talking: low and easy now, only the end curled up, it swings slowly to one side
    and the other, the tip a beat behind, and flicks once. A look aside, one ear turned to something behind it, and a slow blink, which from a cat is a kind
    word."""
    i = t * 16
    breath = 0.5 - 0.5 * math.cos(4 * math.pi * t)
    look = _smooth([(0, 0), (1, 0), (3, 1), (6.5, 1), (8.5, 0), (16, 0)], i)
    b = Body(a, (0, 0.003 * _sin(t), -0.003 + 0.0015 * breath))
    b.set("hips", roll(1.0 * _sin(t)))
    b.set("spine", np.eye(3))
    b.set("chest", tip(-0.8 * breath))
    b.set("ribs", b.R["chest"])
    b.set("neck", turn(14 * look) @ tip(a.neck["idle"] - 2 * breath))
    b.set("head", turn(36 * look) @ roll(-9 * look) @ tip(a.head["idle"] - 1.5 * breath))
    _face(b)
    back = _smooth([(0, 0), (4, 0), (4.8, 1), (6, 1), (7, 0), (16, 0)], i)       # one ear turns to listen behind it
    b.set("ear.R", b.R["head"] @ turn(-55 * back) @ tip(-10 * back))
    flick = _smooth([(0, 0), (12.6, 0), (13.4, 1), (14.4, -0.5), (15.4, 0), (16, 0)], i)
    b.tail(a.carry("idle", [0, 2 * _sin(t), 3 * _sin(t - 0.1), 6 * _sin(t - 0.2) + 10 * flick,
                            9 * _sin(t - 0.3) + 34 * flick]),
           [5 * _sin(t), 12 * _sin(t - 0.06), 20 * _sin(t - 0.13), 28 * _sin(t - 0.21), 34 * _sin(t - 0.30)])
    for end, k in (("front", "knuckle"), ("hind", "hknuckle")):
        for s in "LR":
            f, x, z = a.J[k]
            b.leg(end, s, (f, x if s == "L" else -x, z), 0, 0)
    b.scale["ribs"] = (1 + 0.05 * breath, 1, 1 + 0.05 * breath)
    lids = {9: 0.45, 10: 0.01, 11: 0.01, 12: 0.45}.get(round(i))
    if lids:
        b.scale["eye.L"] = b.scale["eye.R"] = (0.01, 0.01, 0.01) if lids < 0.1 else (1, 1, lids)
    return b


# What it does its own way (elyra_rests.py has the rest). Sitting: tidy and upright, its knees
# folded forward to its elbows, so belly and haunches are one round line down to the ground with no hollow behind its front
# legs, and its tail round its paws. Lying down: a loaf, paws tucked under.
# Asleep: a tight ring, a tail that long goes most of the way round.
RESTS = {
    "sit": dict(move=(0.120, 0, -0.285), hips=(-82, 0, 0), spine=(-66, 0, 0), chest=(-30, 0, 0), neck=(-24, 0, 0), head=(4, 0, 0),
                tail=(-10, -2, 0, 0, 2), sway=(50, 88, 122, 150, 172),
                fL=(-0.085, -0.006, 0, 0, 0, 25, 0), fR=(-0.085, -0.006, 0, 0, 0, 25, 0),
                hL=(0.250, -0.020, 0, -60, 0, 0, 0.35), hR=(0.250, -0.020, 0, -60, 0, 0, 0.35),
                full={"belly": (1.2, 1.3, 2.6), "ribs": (1.05, 1, 1.8), "haunch.L": (1.6, 1.8, 3.9), "haunch.R": (1.6, 1.8, 3.9)}),
    "lie": dict(move=(0.040, 0, -0.226), hips=(-14, 0, 0), spine=(-2, 0, 0), chest=(8, 0, 0), neck=(-22, 0, 0), head=(2, 0, 0),
                tail=(-20, -14, 0, 2, 2), sway=(34, 74, 112, 142, 166),
                fL=(0.085, -0.008, 0, -74, 0, 0, 0), fR=(0.085, -0.008, 0, -74, 0, 0, 0),
                hL=(0.190, 0.022, 0, -74, 0, 0, 0.2), hR=(0.190, 0.022, 0, -74, 0, 0, 0.2),
                full={"belly": (1.1, 1.3, 1.25), "haunch.L": (1.3, 1.2, 2.2), "haunch.R": (1.3, 1.2, 2.2)}),
    "curl": dict(tail=(-10, -7, -3, 0, 0), sway=(92, 122, 154, 186, 214)),
    "scratch": dict(move=(0.140, 0.034, -0.232), hips=(-70, 0, 12), spine=(-48, -8, 14),
                    full={"belly": (1.2, 1.2, 2.6), "ribs": (1.05, 1, 1.3), "haunch.L": (1.4, 1.1, 2.0)}),
}

# Where it fills out when it folds up: its belly (from its back down, so only the underside moves) and its two haunches.
SOFT = [("belly", "spine", (-0.040, 0, 0.215), (0.020, 0, 0.215), (-0.020, 0, 0.130), (0.110, 0.100, 0.095))] + [
    ("haunch." + s, "hind_leg." + s, (-0.140, 0.032 * k, 0.190), (-0.100, 0.037 * k, 0.140), (-0.118, 0.034 * k, 0.160),
     (0.075, 0.060, 0.075)) for s, k in (("L", 1), ("R", -1))]

ANIMAL = elyra_quadruped.Quadruped(
    J, SCALE, SHIFT, 0.62, sculpt, EXTRAS, REGIONS, regions_of,
    ribs=((0.030, 0.170), (0.095, 0.166)), eye=(0.2500, 0.0310, 0.2900),
    sockets=[("socket.top", "head", (0.2121, 0, 0.3617)), ("socket.middle", "chest", (0.0, 0, 0.190)),
             ("socket.mouth", "head", (0.2834, 0, 0.2559))],
    gaits=GAITS,
    neck={"walk": 14, "trot": 12, "run": 14, "idle": -20}, head={"walk": 4, "trot": 4, "run": 8, "idle": 0},
    # From straight out behind: 90 is upright, more hooks forward over the back.
    tail={"walk": (52, 78, 88, 84, 52), "trot": (46, 70, 80, 74, 44), "run": (4, 14, 20, 20, 12),
          "idle": (-20, 0, 32, 64, 84)},
    tail_out=True,
    poses=(("walk", 8, walk), ("trot", 8, elyra_quadruped.trot), ("run", 8, run), ("idle", 16, idle)),
    rests=RESTS, soft=SOFT)
