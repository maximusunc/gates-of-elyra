"""
The fox: its body, its skeleton and how it moves (docs/3d-character-rigs-plan.md, Phase 3). elyra_rig3d.py's
Build fox uses it.

Everything is in a real red fox's measurements, in metres: f forward, x to its left, z up, the ground at 0.
to_blender() turns that into the tools' space (it faces -Y; 1 unit = 32 game pixels). About 0.40 m at the
shoulder, 0.7 m nose to rump, a 0.4 m brush. Its skeleton, gaits and poses are elyra_quadruped.py's.
"""

import numpy as np

import elyra_quadruped

SCALE = 0.87          # Blender units a metre: nose to tail tip fills the game's 32 px cell
SHIFT = 0.04          # metres forward, so it turns about the middle of its body
VOXEL = 0.0060        # the skin's fineness, in metres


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


# ------------------------------------------------------------------ how it stands and moves (see Gait and Quadruped)

GAITS = {
    "trot": (0.42, {"front": 0.125, "hind": 0.125}, 0.050,
             {"frontL": 0.0, "hindR": 0.0, "frontR": 0.5, "hindL": 0.5}, 48,
             {"front": 0.012, "hind": -0.004}, {"front": -9, "hind": -24},
             ([(0.25, -14, 74, 30), (0.52, -34, 68, 12), (0.78, -48, 50, -12)], 0.008)),
    "walk": (0.64, {"front": 0.100, "hind": 0.100}, 0.030,
             {"hindL": 0.0, "frontL": 0.22, "hindR": 0.5, "frontR": 0.72}, 36,
             {"front": 0.012, "hind": 0.006}, {"front": -9, "hind": -18},
             ([(0.25, -20, 70, 28), (0.52, -36, 64, 8), (0.78, -46, 44, -14)], 0.008)),
    "run": (0.22, {"front": 0.154, "hind": 0.154}, 0.085,
            {"hindR": 0.0, "hindL": 0.09, "frontR": 0.42, "frontL": 0.53}, 62,
            {"front": -0.004, "hind": 0.015}, {"front": -14, "hind": -26},
            ([(0.16, 18, 66, 52), (0.48, -26, 88, 34), (0.76, -58, 58, -6)], 0.010), (46.0, 54.0), 3.0),
}

ANIMAL = elyra_quadruped.Quadruped(
    J, SCALE, SHIFT, 1.0, sculpt, EXTRAS, REGIONS, regions_of,
    ribs=((0.040, 0.275), (0.150, 0.270)), eye=(0.340, 0.032, 0.459),
    sockets=[("socket.top", "head", (0.280, 0, 0.560)), ("socket.middle", "chest", (0.0, 0, 0.310)),
             ("socket.mouth", "head", (0.415, 0, 0.415))],
    gaits=GAITS,
    neck={"trot": 25, "run": 27, "walk": 9, "idle": 1}, head={"trot": 7, "run": 8, "walk": 5, "idle": 3},
    tail={"trot": (12, 24, 27, 23, 8), "run": (13, 23, 27, 24, 11), "walk": (2, 5, 6, 6, 4), "idle": (1, 2, 2, 0, 0)},
    rests={})
