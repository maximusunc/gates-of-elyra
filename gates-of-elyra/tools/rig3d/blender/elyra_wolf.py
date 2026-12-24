"""
The wolf: its body, its markings and how it carries itself (docs/3d-character-rigs-plan.md, Phase 3).
elyra_rig3d.py's Build wolf uses it. Its skeleton, gaits and poses are elyra_quadruped.py's, shared with the fox.

Everything is in a real grey wolf's measurements, in metres: f forward, x to its left, z up, the ground at 0. About
0.78 m at the shoulder and 1.2 m nose to rump, a tail that hangs to the hock. Not a big fox: long legs set close
together under a deep narrow chest, a level back, a big head on a neck thick with fur, short ears.
"""

import numpy as np

import elyra_quadruped

SCALE = 0.625         # Blender units a metre: 20 game pixels, so it stands about 1.4 times as tall as the fox
SHIFT = -0.04         # metres forward (so, a little back): it turns about the middle of its body
VOXEL = 0.0095        # the skin's fineness, in metres


# ------------------------------------------------------------------ the joints (left side; f, x, z)

J = {
    "tail0": (-0.405, 0, 0.690), "tail1": (-0.480, 0, 0.620), "tail2": (-0.528, 0, 0.535),
    "tail3": (-0.560, 0, 0.450), "tail4": (-0.582, 0, 0.370), "tail5": (-0.600, 0, 0.275),
    "pelvis": (-0.330, 0, 0.690), "loin": (-0.150, 0, 0.690), "ribs": (0.070, 0, 0.680),
    "withers": (0.280, 0, 0.690), "nape": (0.470, 0, 0.800), "brow": (0.660, 0, 0.830),
    "blade": (0.210, 0.062, 0.735), "shoulder": (0.350, 0.085, 0.540), "elbow": (0.225, 0.086, 0.420),
    "wrist": (0.252, 0.078, 0.165), "knuckle": (0.278, 0.075, 0.042), "toe": (0.345, 0.075, 0.020),
    "hip": (-0.310, 0.070, 0.620), "knee": (-0.185, 0.090, 0.430), "hock": (-0.405, 0.080, 0.225),
    "hknuckle": (-0.370, 0.076, 0.042), "htoe": (-0.305, 0.076, 0.020),
    "ear0": (0.520, 0.072, 0.885), "ear1": (0.505, 0.096, 0.970),
}


# ------------------------------------------------------------------ the body

def sculpt():
    """(vertices, quads) of the skin, in metres."""
    import elyra_sculpt
    F = elyra_sculpt.Field((-0.70, -0.22, -0.02), (0.86, 0.22, 1.04), VOXEL)

    # (f, x, z, half width, half height). The trunk: a chest as deep as the elbows, a tucked waist, a level back.
    F.tube([(-0.418, 0, 0.655, 0.058, 0.070), (-0.360, 0, 0.642, 0.096, 0.108), (-0.250, 0, 0.632, 0.108, 0.126),
            (-0.100, 0, 0.630, 0.108, 0.138), (0.050, 0, 0.612, 0.119, 0.166), (0.180, 0, 0.590, 0.124, 0.176),
            (0.290, 0, 0.600, 0.116, 0.168), (0.375, 0, 0.632, 0.084, 0.120)], 0.0)
    # The withers, a little over the back; the neck, a great ruff of fur, fullest behind the cheeks and at the throat.
    F.tube([(0.080, 0, 0.690, 0.070, 0.078), (0.200, 0, 0.712, 0.078, 0.084), (0.300, 0, 0.740, 0.080, 0.086)], 0.05)
    F.tube([(0.205, 0, 0.660, 0.126, 0.140), (0.310, 0, 0.700, 0.142, 0.164), (0.400, 0, 0.752, 0.144, 0.152),
            (0.470, 0, 0.798, 0.122, 0.116)], 0.05)
    F.ball((0.375, 0, 0.625), (0.082, 0.100, 0.135), 0.05)
    # The head: a broad skull, cheeks swept back into the ruff, a deep blunt muzzle.
    F.ball((0.548, 0, 0.842), (0.104, 0.104, 0.082), 0.03)
    F.tube([(0.590, 0.058, 0.806, 0.046, 0.054), (0.530, 0.098, 0.788, 0.050, 0.074),
            (0.462, 0.124, 0.752, 0.028, 0.052)], 0.028)
    F.tube([(0.585, 0, 0.824, 0.086, 0.070), (0.635, 0, 0.806, 0.064, 0.060), (0.695, 0, 0.793, 0.052, 0.052),
            (0.752, 0, 0.788, 0.044, 0.045)], 0.022)
    F.ball((0.620, 0.050, 0.868), (0.036, 0.026, 0.017), 0.018)     # the brow over each eye
    # Ears: short and rounded beside a fox's, wide at the root, their hollow fronts turned outward.
    F.tube([(0.522, 0.070, 0.888, 0.060, 0.044), (0.518, 0.080, 0.920, 0.054, 0.037),
            (0.511, 0.088, 0.948, 0.040, 0.028), (0.505, 0.095, 0.970, 0.018, 0.016)], 0.018, facing=30)
    F.tube([(0.559, 0.093, 0.908, 0.028, 0.019), (0.552, 0.098, 0.930, 0.026, 0.020),
            (0.540, 0.101, 0.950, 0.013, 0.014)], -0.012, facing=30)

    # The front leg: long and straight below the elbow, with a big foot.
    F.tube([(0.220, 0.066, 0.690, 0.0437, 0.0780), (0.305, 0.080, 0.570, 0.0478, 0.0832),
            (0.268, 0.086, 0.480, 0.0426, 0.0707), (0.235, 0.089, 0.420, 0.0354, 0.0520)], 0.046)
    F.tube([(0.232, 0.086, 0.435, 0.0444, 0.0636), (0.242, 0.083, 0.320, 0.0384, 0.0480),
            (0.252, 0.078, 0.180, 0.0336, 0.0360), (0.264, 0.076, 0.100, 0.0336, 0.0336),
            (0.278, 0.075, 0.046, 0.0384, 0.0360)], 0.026)
    F.tube([(0.274, 0.075, 0.040, 0.0381, 0.0336), (0.314, 0.075, 0.030, 0.0426, 0.0314),
            (0.352, 0.075, 0.021, 0.0314, 0.0213)], 0.018)

    # The hind leg: a broad thigh, the knee forward, the hock high and well back.
    F.tube([(-0.325, 0.058, 0.630, 0.0541, 0.1082), (-0.278, 0.072, 0.545, 0.0562, 0.1102),
            (-0.222, 0.083, 0.465, 0.0478, 0.0790), (-0.208, 0.087, 0.418, 0.0395, 0.0562)], 0.046)
    F.tube([(-0.214, 0.087, 0.440, 0.0480, 0.0744), (-0.292, 0.085, 0.340, 0.0408, 0.0600),
            (-0.366, 0.081, 0.262, 0.0336, 0.0432), (-0.404, 0.080, 0.218, 0.0324, 0.0384),
            (-0.392, 0.078, 0.125, 0.0324, 0.0348), (-0.370, 0.076, 0.046, 0.0372, 0.0348)], 0.026)
    F.tube([(-0.374, 0.076, 0.040, 0.0381, 0.0336), (-0.336, 0.076, 0.030, 0.0414, 0.0314),
            (-0.299, 0.076, 0.021, 0.0314, 0.0213)], 0.018)

    # The tail: hanging straight, a thick brush, blunt at the tip.
    F.tube([(-0.385, 0, 0.695, 0.052, 0.052), (-0.470, 0, 0.632, 0.062, 0.062), (-0.524, 0, 0.545, 0.076, 0.078),
            (-0.558, 0, 0.455, 0.084, 0.086), (-0.580, 0, 0.375, 0.074, 0.076), (-0.594, 0, 0.315, 0.048, 0.050),
            (-0.602, 0, 0.268, 0.014, 0.014)], 0.026)
    return F.skin(smooth=4)


# Eyes and nose are pieces of their own, each carried whole by one bone: (bone, region, centre, half sizes).
EXTRAS = [
    ("eye.L", "eyes", (0.6420, 0.0580, 0.8420), (0.0200, 0.0170, 0.0220)),
    ("eye.R", "eyes", (0.6420, -0.0580, 0.8420), (0.0200, 0.0170, 0.0220)),
    ("head", "nose", (0.7880, 0, 0.8080), (0.0210, 0.0280, 0.0210)),
]


REGIONS = {"coat": "#8a8a94", "head": "#8a8a94", "brush": "#8a8a94", "saddle": "#55555f", "sock": "#b9b2aa",
           "cream": "#dcd7d0", "mask": "#dcd7d0", "ear": "#55555f", "nose": "#191419", "eyes": "#191419"}


def regions_of(c):
    """A region for each face, from its middle (an array of f, x, z): a grey wolf's markings. A dark cape over the
    shoulders and back, pale legs and underside, and the mask: a grey forehead over pale cheeks and muzzle. The mask is
    the chest's colour and the ears are the cape's, but regions of their own, so the baker draws a line round them."""
    f, x, z = c[:, 0], np.abs(c[:, 1]), c[:, 2]
    r = np.full(len(c), "coat", dtype=object)
    ridge = np.interp(f, [-0.42, -0.30, 0.05, 0.20, 0.32, 0.46], [0.690, 0.705, 0.690, 0.668, 0.720, 0.855])
    r[(f > -0.42) & (f < 0.46) & (z > ridge)] = "saddle"                                    # the cape
    r[(f > -0.26) & (f < 0.20) & (z < 0.505) & (x < 0.080)] = "cream"                       # belly
    r[(f > 0.310) & (f < 0.50) & (z < 0.560 + (f - 0.310) * 1.05) & (z > 0.40)] = "cream"   # chest and throat
    r[(f > 0.14) & (f < 0.40) & (z < 0.390)] = "sock"
    r[(f > -0.47) & (f < -0.16) & (z < 0.310)] = "sock"
    tail = f < -0.445
    r[tail] = "brush"
    r[tail & (z < 0.355)] = "saddle"                                                        # its dark tip
    head = (f > 0.445) & (z > 0.735 + (0.52 - f) * 0.4)
    r[head] = "head"
    r[(f > 0.445) & (z > 0.66) & (z < np.interp(f, [0.45, 0.56, 0.63, 0.78], [0.790, 0.822, 0.818, 0.796]))
      & ((x > 0.020) | (z < 0.790))] = "mask"                                               # cheeks and muzzle
    r[(z > 0.905) & (f < 0.525)] = "ear"                                                    # the ears' dark backs
    r[(z > 0.892) & (f >= 0.525) & (x > 0.055)] = "mask"                                    # and pale insides
    return r


# ------------------------------------------------------------------ how it stands and moves (see Gait and Quadruped)

GAITS = {
    "trot": (0.42, {"front": 0.240, "hind": 0.240}, 0.090,
             {"frontL": 0.0, "hindR": 0.0, "frontR": 0.5, "hindL": 0.5}, 48,
             {"front": 0.020, "hind": 0.000}, {"front": -9, "hind": -24},
             ([(0.25, -14, 74, 30), (0.52, -34, 68, 12), (0.78, -48, 50, -12)], 0.016)),
    "walk": (0.64, {"front": 0.200, "hind": 0.200}, 0.055,
             {"hindL": 0.0, "frontL": 0.22, "hindR": 0.5, "frontR": 0.72}, 36,
             {"front": 0.020, "hind": 0.012}, {"front": -9, "hind": -18},
             ([(0.25, -20, 70, 28), (0.52, -36, 64, 8), (0.78, -46, 44, -14)], 0.016)),
    "run": (0.22, {"front": 0.290, "hind": 0.290}, 0.160,
            {"hindR": 0.0, "hindL": 0.09, "frontR": 0.42, "frontL": 0.53}, 62,
            {"front": -0.024, "hind": 0.028}, {"front": -14, "hind": -26},
            ([(0.16, 18, 66, 52), (0.48, -26, 88, 34), (0.76, -58, 58, -6)], 0.020), (46.0, 54.0), 3.0),
}

ANIMAL = elyra_quadruped.Quadruped(
    J, SCALE, SHIFT, 1.9, sculpt, EXTRAS, REGIONS, regions_of,
    ribs=((0.070, 0.540), (0.270, 0.530)), eye=(0.624, 0.058, 0.842),
    sockets=[("socket.top", "head", (0.520, 0, 0.985)), ("socket.middle", "chest", (0.0, 0, 0.610)),
             ("socket.mouth", "head", (0.760, 0, 0.750))],
    gaits=GAITS,
    # The head is carried low, level with the back, once it's moving; the tail hangs, and streams only in a run.
    neck={"trot": 15, "run": 19, "walk": 9, "idle": -7}, head={"trot": 7, "run": 8, "walk": 8, "idle": 4},
    tail={"trot": (12, 22, 26, 26, 22), "run": (22, 38, 46, 48, 44), "walk": (4, 7, 8, 8, 6), "idle": (1, 2, 2, 0, 0)},
    rests={"sit": dict(hL=(0.205, 0.008, 0, -72, 0, 0, 0.12), hR=(0.205, 0.008, 0, -72, 0, 0, 0.12))})
