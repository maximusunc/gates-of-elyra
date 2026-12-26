"""
The player: a person's body, the starter clothes and how they move (docs/3d-character-rigs-plan.md, Phase 4).
elyra_rig3d.py's Build player uses it. It borrows the animals' way of posing (elyra_quadruped.py); its skeleton is a
person's, with the mannequin's bone names.

They have the PROPORTIONS OF THE GAME'S OWN PLAYER (the owner's choice, 2026-12-23, over a real person's): a big round
head, a small narrow body, short legs. Every measurement is in the units of the 2D drawing
that came before it ("the 2D rig" below: rig_person.gd's DEFAULTS look, in the git history), so the two can be compared number by number: a head 74 in radius, a torso 112, a leg 96, a shoe 16.
f is forward, x to their left, z up from the ground.

The 2D player is drawn straight on and this one is seen from 20 degrees above, which squashes heights a little and
slides the face down the head. So the body is stretched by STRETCH, and the face and the hairline sit LIFT degrees
higher round the head than they would.

They are made in SKINS, one inside another: the head and hands, the hair, the top, the trousers, the shoes. Each
is its own closed surface on the one skeleton, so another haircut or coat is another skin and no other change. The clothes and hats sold in the Bazaar are in elyra_wear.py. What everyone
has is one object, "body": the head, the hands, the shoes. Every choice of hair, ears, top and bottom is an object of its own,
named for the look that asks for it ("hair_bun" is worn when a look's hair is "bun"): the game shows the ones it needs
(PlayerBody.worn) and the rest cost nothing to draw. So are the arms and legs under short sleeves and shorts, which would only
poke through long ones. Glasses aren't here: they're drawn on the face, with the eyes (PlayerFace).

They're modelled with their arms held out from the sides (an "A-pose"), so the sleeves don't melt into the body; every
pose brings the arms down.
"""

import functools
import math
import sys

import numpy as np

import elyra_quadruped
import elyra_wear
from elyra_quadruped import Body, _bend, _sin, _smooth, _swing_to, roll, tip, turn

U = 1 / 215.0                    # the 2D rig's unit, in the sculptor's metres (which only set how fine it works)
SCALE = 40 / 580.0 / 32.0 / U    # and in Blender units: the 2D rig's 580 are a 40 px cell, 32 px a unit
SHIFT = 0.0
VOXEL = 0.0240                   # the skins' fineness, in metres: about 33,000 triangles (0.011 gives 154,000 and looks the same)
STRETCH = 1.06
LIFT = 9.0

R = 74.0                                         # the head
HEAD = np.array([4.0, 0.0, 284.7 * STRETCH])     # its middle


def _at(f, x, z):
    return (f * U, x * U, z * STRETCH * U)


def _tube(stations):
    return ("tube", [(*_at(f, x, z), w * U, d * U) for f, x, z, w, d in stations])


def _head(f, x, z):
    """A place in the head, in hundredths of its radius from its middle (as the 2D rig's face is drawn)."""
    return tuple((HEAD + np.array([f, x, z]) * R / 100) * U)


def _round(az, el, r=100.0):
    """A place on the head by its bearings: az degrees to their left of the nose, el up (LIFT is added)."""
    a, e = math.radians(az), math.radians(el + LIFT)
    return _head(r * math.cos(e) * math.cos(a), r * math.cos(e) * math.sin(a), r * math.sin(e))


def _ball(f, x, z, hf, hx, hz):
    k = R / 100 * U
    return ("ball", _head(f, x, z), (hf * k, hx * k, hz * k))


def _lock(*stations):
    """A lock of hair lying on the head: (az, el, distance from the middle, half width, half depth)"""
    k = R / 100 * U
    return ("tube", [(*_round(az, el, r), w * k, d * k) for az, el, r, w, d in stations])


# ------------------------------------------------------------------ the joints (left side)

OUT = math.radians(42)                          # how far out the arms are modelled
_ARM = np.array([0.0, math.sin(OUT), -math.cos(OUT)])
_shoulder = np.array(_at(-2, 40, 205))
J = {
    "seat": _at(-1, 0, 116), "waist": _at(-1, 0, 136), "ribs": _at(-1, 0, 172), "nape": _at(-1, 0, 214),
    "skull": _at(0, 0, 226), "crown": tuple((HEAD + (0, 0, R)) * U),
    "shoulder": tuple(_shoulder), "elbow": tuple(_shoulder + _ARM * 46 * U), "wrist": tuple(_shoulder + _ARM * 88 * U),
    "fingers": tuple(_shoulder + _ARM * 112 * U),
    "hip": _at(-1, 23, 110), "knee": _at(1, 23.5, 62), "ankle": _at(-4, 24, 18), "ball": _at(18, 25, 5), "toe": _at(35, 26, 5),
}
HEEL = 20 * U                                    # behind the ankle


def _arm_tube(stations):
    """(how far down the arm, half width, half depth, how far forward)"""
    return ("tube", [(*(_shoulder + _ARM * s * U + np.array([f * U, 0, 0])), w * U, d * U) for s, w, d, f in stations])


def _down_the_arm(points):
    """How far down the arm each point is, and how far from the middle of it (the 2D rig's units; either arm)."""
    s = np.stack([points[:, 0], np.abs(points[:, 1]), points[:, 2]], 1) - _shoulder
    down = s @ _ARM
    return down / U, np.linalg.norm(s - down[:, None] * _ARM, axis=1) / U


# ------------------------------------------------------------------ the skins

NECK = _tube([(-1, 0, 205, 17, 16), (1, 0, 232, 17, 17)])
CRANIUM = _ball(0, 0, 0, 98, 99, 98)
CHIN = _ball(14, 0, -40, 74, 72, 52)
NOSE = ("ball", _round(0, -11, 99), (6 * U, 5 * U, 5 * U))
HAND = _arm_tube([(86, 9, 10, 0), (98, 11.5, 13, 1), (108, 9, 10, 1)])

# ---- hair. Every haircut starts from the same cap over the crown and falls to some length behind; FACE_CUT and SIDE_CUT carve
# the face and the ears out of it (a negative join). What a lock covers is in _lock's bearings.
CAP = _ball(-5, 0, 7, 107, 109, 108)
FACE_CUT = _ball(60, 0, -46, 120, 220, 108)
SIDE_CUT = _ball(32, 105, 2, 58, 60, 60)       # higher at the temples: from above, hair at the side looks lower than it is
CUT = [(FACE_CUT, -0.012), (SIDE_CUT, -0.012)]
BROW_CUT = [(_ball(60, 0, -32, 120, 220, 108), -0.012), (SIDE_CUT, -0.012)]     # higher, for a fringe to hang from


def _locks(rows, wide=20, deep=11):
    """Locks from under the cap down to a point: (where it starts, where it ends, how low). Each starts under the cap, so its
    end doesn't stand up on the crown."""
    return [(_lock((az, 60, 92, wide, deep), ((2 * az + az2) / 3, (52 + low) / 2, 101, wide * 0.8, deep), (az2, low, 101, 5, 6)), 0.006)
            for az, az2, low in rows]


# The bob: a fringe of ragged locks, a thin lock before each ear, and the sides and back falling to the jaw, cut off level,
# higher behind so the nape shows. The long locks fall between and outside the eyes (at 32 either side): over them they read
# as a frown, and from the side they'd touch the eye.
BOB = [(CAP, 0), (("tube", [(*_head(-42, 0, 10), 80 * U, 47 * U), (*_head(-48, 0, -45), 85 * U, 45 * U), (*_head(-50, 0, -86), 86 * U, 42 * U)]), 0.07)] + BROW_CUT + _locks(
    [(-58, -60, 17), (-39, -44, 28), (-12, -19, 15), (10, 3, 13), (28, 22, 27), (45, 45, 19), (60, 65, 14)], 14) + [
    (_lock((78, 54, 94, 20, 12), (82, 34, 102, 15, 9), (84, 10, 102, 8, 6)), 0.008)]
# Short: close all round, a soft wavy front, the ears clear.
SHORT = [(_ball(-5, 0, 7, 105, 106, 107), 0), (("tube", [(*_head(-38, 0, 10), 78 * U, 46 * U), (*_head(-42, 0, -40), 74 * U, 41 * U)]), 0.07)] + BROW_CUT + _locks(
    [(-60, -64, 20), (-32, -36, 30), (-4, -10, 26), (24, 20, 32), (52, 54, 23)], 21)
# Long: parted in the middle, falling down the back past the shoulders.
_PARTED = [(_lock((k * 4, 74, 92, 22, 10), (k * 30, 50, 101, 20, 10), (k * 62, 24, 102, 14, 9), (k * 80, 4, 102, 9, 7)), 0.010) for k in (1, -1)]
_FALL = ("tube", [(*_head(-42, 0, 10), 80 * U, 47 * U), (*_head(-50, 0, -60), 80 * U, 38 * U)])
_ENDS = ("tube", [(*_head(-56, 0, -100), 80 * U, 24 * U), (*_head(-62, 0, -150), 84 * U, 17 * U), (*_head(-64, 0, -200), 86 * U, 15 * U)])
LONG = [(CAP, 0), (_FALL, 0.07)] + CUT + _PARTED + [(_ENDS, 0.05)]
# Up in a bun.
_UP = [(_ball(-5, 0, 7, 105, 107, 107), 0), (("tube", [(*_head(-38, 0, 10), 78 * U, 46 * U), (*_head(-42, 0, -40), 74 * U, 41 * U)]), 0.07)] + CUT + _PARTED
KNOT = [(_ball(-46, 0, 128, 40, 42, 38), 0)]
# Braids: the same, and a braid from behind each ear down over the shoulder blade, tied at the end.
# Every other bead is a "knot", so that a line falls between them.
BEADS = [_ball(f, x, z, 17, 18, 17) for f, x, z in ((-46, 70, -46), (-44, 80, -74), (-42, 87, -102), (-41, 91, -129), (-40, 93, -155))]
TIE = [(_ball(-40, 93, -176, 12, 13, 9), 0)]
# Curly: a big round head of curls, all bumps, open at the face.


def _curls():
    out, n = [], 74
    for i in range(n):
        z = 1 - (2 * i + 1) / n
        a = i * math.pi * (3 - math.sqrt(5))
        f, x = math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a)
        p = (-22 + 98 * f, 106 * x, 14 + 102 * z)
        if x >= 0 and (p[0] < -12 or p[2] > 66) and p[2] > -84:        # x is mirrored
            out.append((_ball(p[0], max(p[1], 0.0 if p[1] < 9 else p[1]), p[2], 34, 34, 34), 0.003))
    return out


CURLY = [(_ball(-22, 0, 14, 108, 115, 112), 0), (_ball(78, 0, -46, 105, 220, 108), -0.012)] + _curls()
# Mohawk: a crest from the brow to the nape.
MOHAWK = [(("tube", [(*_round(0, el, 101), 13 * U, 11 * U) for el in (48, 75, 105, 135, 165, 188)]), 0)] + [
    (("tube", [(*_round(0, el, 94), 14 * U, 21 * U), (*_round(0, el + 3, 124), 10 * U, 15 * U), (*_round(0, el + 9, tall), 3.5 * U, 4 * U)]), 0.012)
    for el, tall in ((50, 146), (74, 156), (98, 160), (122, 156), (146, 146), (168, 132))]

# ---- ears, and the hollow of each
EARS = {
    "round": ([(_ball(-6, 97, 2, 16, 14, 22), 0)], [(_ball(-3, 106, 1, 8, 6, 12), 0)]),
    "pointy": ([(("tube", [(*_head(-2, 88, -14), 8 * U, 19 * U), (*_head(-26, 120, 12), 7 * U, 15 * U), (*_head(-62, 150, 46), 2.5 * U, 3 * U)]), 0)],
               [(("tube", [(*_head(5, 97, -6), 6 * U, 11 * U), (*_head(-15, 120, 15), 5 * U, 8 * U), (*_head(-42, 142, 36), 1.5 * U, 2 * U)]), 0)]),
    "cat": ([(("tube", [(*_head(-20, 60, 66), 27 * U, 21 * U), (*_head(-23, 74, 108), 17 * U, 13 * U), (*_head(-22, 86, 152), 2.5 * U, 2.5 * U)]), 0)],
            [(("tube", [(*_head(-1, 64, 84), 16 * U, 6 * U), (*_head(-8, 74, 110), 10 * U, 5 * U), (*_head(-14, 82, 134), 2.5 * U, 2.5 * U)]), 0)]),
    "bear": ([(_ball(-14, 72, 80, 19, 32, 31), 0)], [(_ball(1, 73, 82, 11, 18, 18), 0)]),
    "floppy": ([(("tube", [(*_head(-10, 62, 76), 9 * U, 15 * U), (*_head(-8, 98, 62), 10 * U, 19 * U), (*_head(-6, 117, 14), 12 * U, 21 * U), (*_head(-4, 118, -38), 12 * U, 19 * U),
                         (*_head(-4, 114, -72), 7 * U, 10 * U)]), 0)], []),
}

# ---- the other kinds' heads, on the same neck: they take the same hair, ears, glasses and clothes
ALIEN = [_ball(0, 0, 10, 102, 104, 100), _ball(12, 0, -42, 72, 66, 54)]                     # wide at the top, a small chin
DINO = [_ball(-2, 0, 8, 92, 96, 98), _ball(6, 0, -38, 84, 102, 54),
        ("tube", [(*_head(30, 0, -22), 80 * U * R / 100, 52 * U * R / 100), (*_head(68, 0, -26), 64 * U * R / 100, 46 * U * R / 100), (*_head(98, 0, -28), 46 * U * R / 100, 34 * U * R / 100)])]
MUZZLE = _ball(80, 0, -27, 42, 50, 32)                                                     # a critter's
BOX = ("box", _head(0, 0, 3), (92 * U * R / 100, 92 * U * R / 100, 93 * U * R / 100), 12 * U * R / 100)      # a robot's


def _spike(p, way, tall, wide=12, deep=14):
    """A pointed plate standing on p (metres), leaning along way."""
    p, way, k = np.array(p), np.array(way, float) / np.linalg.norm(way), R / 100 * U
    return ("tube", [(*(p - way * 10 * k), wide * k, deep * k), (*(p + way * tall * 0.45 * k), wide * 0.62 * k, deep * 0.62 * k), (*(p + way * tall * k), 2 * k, 2.5 * k)])


CREST = [_spike(_head(f, 0, z), (f + 5, 0, z), tall) for f, z, tall in ((34, 92, 26), (2, 104, 32), (-34, 94, 34), (-66, 70, 34), (-86, 36, 32), (-92, -4, 28))]
HORN = ("tube", [(*_head(-14, 50, 76), 17 * U * R / 100, 17 * U * R / 100), (*_head(-30, 72, 112), 12 * U * R / 100, 12 * U * R / 100),
                 (*_head(-58, 90, 140), 7 * U * R / 100, 7 * U * R / 100), (*_head(-76, 96, 154), 2.5 * U * R / 100, 2.5 * U * R / 100)])
STALK = ("tube", [(*_head(0, 28, 88), 4.5 * U * R / 100, 4.5 * U * R / 100), (*_head(6, 38, 130), 4.5 * U * R / 100, 4.5 * U * R / 100), (*_head(24, 58, 158), 4.5 * U * R / 100, 4.5 * U * R / 100)])
KNOB = _ball(28, 62, 166, 14, 14, 14)

# ---- tails, from the seat of the trousers: down to the ground and round to their right, or up beside them. From straight in
# front a tail straight behind would never be seen, and their right is the side we see when they walk across the screen.
_TAIL = [(-8, 0, 124, 25, 23), (-44, -12, 98, 23, 21), (-80, -40, 62, 18, 17), (-102, -74, 33, 12, 12), (-108, -106, 18, 5, 5)]
DINO_TAIL = _tube(_TAIL)
FLUFFY = _tube([(-10, 0, 118, 11, 11), (-46, -24, 110, 16, 16), (-68, -52, 142, 22, 21), (-66, -72, 190, 23, 22), (-54, -80, 232, 17, 17), (-44, -74, 262, 4, 4)])
STUB = ("ball", _at(-37, 0, 116), (15 * U, 16 * U, 15 * U))


def _ridge():
    """The plates along the top of the dino tail: (how far down it, the shape)."""
    import elyra_sculpt
    c, out = elyra_sculpt.curve([[*_at(*r[:3]), r[4] * U] for r in _TAIL], 12), []
    for at, tall in ((14, 30), (23, 28), (32, 24), (40, 18)):
        along = c[at + 1, :3] - c[at - 1, :3]
        up = np.array([0, 0, 1.0]) - along * along[2] / (along @ along)
        up /= np.linalg.norm(up)
        out.append((at / 48, _spike(c[at, :3] + up * c[at, 3] * 0.9, up, tall, 8, 12)))
    return out


# ---- clothes. The 2D rig's own measurements again: the shoulders are at 224, the hips at 112.
SHOULDERS = [(-1, 0, 160, 45, 28), (-1, 0, 196, 41, 26), (-1, 0, 214, 27, 21), (0, 0, 224, 20, 19)]
TORSO = _tube([(-1, 0, 96, 50, 30), (-1, 0, 120, 49, 30)] + SHOULDERS)
COAT = _tube([(-1, 0, 60, 60, 38), (-1, 0, 90, 55, 34), (-1, 0, 120, 51, 31.5), (-1, 0, 160, 46.5, 29.5), (-1, 0, 196, 42.5, 27.5), (-1, 0, 214, 29, 22), (0, 0, 224, 21, 20)])
DRESS = _tube([(-1, 0, 50, 70, 46), (-1, 0, 80, 60, 38), (-1, 0, 112, 48, 30), (-1, 0, 124, 45, 28)] + SHOULDERS)
SLEEVE = _arm_tube([(-6, 12, 13, 0), (20, 11.5, 13, 0), (46, 11, 12.5, 0), (74, 11.5, 12.5, 0), (87, 11.5, 12, 0)])
SHORT_SLEEVE = _arm_tube([(-6, 12, 13, 0), (16, 13, 14, 0), (34, 14, 15, 0), (52, 14.5, 15.5, 0)])
CUFF = 40                           # how far down the arm a short sleeve is cut off
ARM = _arm_tube([(0, 9, 10, 0), (30, 10, 11, 0), (60, 9.5, 10.5, 0), (90, 9, 10, 0)])

SEAT = _tube([(-1, 0, 110, 40, 25), (-1, 0, 130, 39, 24)])
LEG = _tube([(-1, 23, 112, 18.5, 21), (1, 23.5, 84, 17.5, 19), (1, 23.5, 60, 15.5, 17), (-3, 24, 20, 15.5, 16)])
SHORT_LEG = _tube([(-1, 23, 112, 20, 22), (1, 24, 90, 20.5, 22), (1, 24.5, 62, 20.5, 22)])
BARE_LEG = _tube([(-1, 23, 112, 17, 19), (1, 23.5, 84, 16, 17.5), (1, 23.5, 60, 14, 15.5), (-3, 24, 20, 13, 13.5)])

BUTTONS = [("ball", _at(f, 17, z), (4 * U, 6 * U, 6 * U)) for f, z in ((25.5, 192), (27.5, 163), (29.5, 134))]
STUD = ("ball", _at(25, 21, 180), (4 * U, 5.5 * U, 5.5 * U))
WRAP = ("ball", _at(1, 0, 213), (40 * U, 50 * U, 16 * U))         # the head and the shoulders fill the middle of it
SCARF_END = _tube([(27, 21, 210, 11, 6), (33, 23, 186, 11.5, 5.5), (35, 25, 160, 12.5, 5.5), (36, 26, 135, 13, 5.5)])

SHOE = _tube([(-12, 24, 10, 16, 14), (6, 24.5, 11, 18, 14), (24, 26, 8.5, 19, 11)])
COLLAR = _tube([(-7, 24, 12, 16, 16), (-6, 24, 19, 16.5, 17)])

_HEAD_ONLY = lambda shapes: [(("head",), [s for s, _ in shapes[:1]])]


def _hair(shapes, end=None, chest=None):
    """end: where it's cut off: (how far forward, how far down): level from the first on, rising to the second. chest: what
    of it rests on the back, not the head."""
    return dict(shapes=shapes, weights=_HEAD_ONLY(shapes) + ([(("chest",), chest)] if chest else []), blend=0.05, end=end, fine=0.8)


def _HANGING(i):
    """A braid hangs from the head and rests on the back: from bead to bead it follows the one less and the other more."""
    return [(("head",), [BEADS[0]]), (("chest",), [BEADS[-1]])] if i in (1, 2) else [((("head",) if i < 1 else ("chest",)), [BEADS[i]])]


def _top(body, sleeve, hem, skirt=(124, 106), **more):
    return dict(skirt=skirt, region="top", shapes=[(body, 0), (sleeve, 0.030)], smooth=3, blend=0.022, hem=hem, cuff=CUFF if sleeve is SHORT_SLEEVE else None,
                weights=[(("hips", "spine", "chest"), [body]), (("upper_arm", "forearm"), [sleeve])], **more)


def _bottom(leg, region="bottom", **more):
    return dict(region=region, shapes=[(SEAT, 0), (leg, 0.025)], smooth=3, weights=[(("hips",), [SEAT]), (("thigh", "shin"), [leg])], blend=0.022, **more)


def _on_chest(region, shape, **more):
    """A button: it goes with the cloth under it."""
    return dict(region=region, shapes=[(shape, 0)], weights=[(("hips", "spine", "chest"), [shape])], fine=0.5, belly=True, **more)


# Which part of a top is another colour: (f, |x| or x, z in the 2D rig's units) -> the region, or None to leave it. The edges
# run along `lines`, planes the mesh is made to have an edge on, so they come out straight.
def _band(f, x, z):
    return np.where(z < 119, "band", None)


def _coat_front(f, x, z):
    return np.where((f > 0) & (x > 3) & (x < 8.2), "seam", None)


def _sash(f, x, z):
    return np.where((z > 115) & (z < 127), "trim", None)


def _dungarees(f, x, z):
    """Trousers up to the waist, a bib in front, and straps from its corners over the shoulders, meeting behind."""
    x = np.abs(x)
    bib = (z < 137) | ((f > 0) & (x < 26) & (z < 187))
    strap = np.where(f > 0, 22 + (z - 182) * 0.25, np.clip((z - 134) * 0.36, 0, 32))
    return np.where(bib | ((np.abs(x - strap) < 5.2) & (z > 130)), "bib", None)


# What everyone has is the object "body"; the rest are objects of their own (see the top). Each skin: its region, its
# shapes with how far they melt together, how smooth, which bones move which shapes, how sharply those hand over. fine: a
# smaller voxel, for smaller things. hem: how high it's cut off, level. cuff: how far down the arm. skirt: from where to
# where down it lets go of the hips and goes with the thighs, so it lies on the lap of someone sitting. paint: which of it is
# another region, with the edges' planes in lines (axis, where). only: it's on one side (shapes are mirrored). belly: a round
# belly pushes it out.
def _kind(*shapes):
    return dict(region="skin", shapes=[(NECK, 0)] + list(shapes), weights=[(("neck",), [NECK]), (("head",), [CRANIUM])])


def _beard(*shapes):
    return [dict(region="beard", shapes=list(shapes), weights=_HEAD_ONLY([(CRANIUM, 0)]), fine=0.9, beard=True)]


def _patch(body, middle, high, hem, skirt=(124, 106)):
    """A patch of another colour on the belly, lying on the top."""
    return [dict(region="patch", shapes=[(body, 0)], smooth=3, hem=hem, skirt=skirt, blend=0.022, belly=True, patch=(middle, high), weights=[(("hips", "spine", "chest"), [body])])]


_TAILS = ("tail1", "tail2", "tail3")
SKINS = {
    "body": [
        dict(region="hand", shapes=[(HAND, 0)], weights=[(("hand",), [HAND])], fine=0.7),
        dict(region="shoes", shapes=[(SHOE, 0), (COLLAR, 0.02)], weights=[(("foot", "toes"), [SHOE]), (("foot",), [COLLAR])], blend=0.012, fine=0.7),
    ],
    "top_sweater": [_top(TORSO, SLEEVE, 105, paint=_band, lines=[(2, 119)])],
    "top_tee": [_top(TORSO, SHORT_SLEEVE, 105)],
    "top_coat": [_top(COAT, SLEEVE, 69, skirt=(122, 100), paint=_coat_front, lines=[(1, 3), (1, 8.2)])] + [_on_chest("trim", b, only=1) for b in BUTTONS],
    "top_dress": [_top(DRESS, SHORT_SLEEVE, 59, skirt=(120, 98), paint=_sash, lines=[(2, 115), (2, 127)])],
    "top_overalls": [_top(TORSO, SHORT_SLEEVE, 105, paint=_dungarees, lines=[(2, 137), (2, 187), (1, 26), (1, -26)]), _on_chest("gold", STUD)],
    "kind_person": [_kind((CRANIUM, 0.02), (CHIN, 0.06), (NOSE, 0.012))],
    "kind_critter": [_kind((CRANIUM, 0.02), (CHIN, 0.06)), dict(region="mask", shapes=[(MUZZLE, 0)], weights=_HEAD_ONLY([(MUZZLE, 0)]), fine=0.9)],
    "kind_alien": [_kind((ALIEN[0], 0.02), (ALIEN[1], 0.10))],
    "kind_dino": [_kind((DINO[0], 0.02), (DINO[1], 0.06), (DINO[2], 0.05))] + [dict(region="spike", shapes=[(s, 0)], weights=_HEAD_ONLY([(CRANIUM, 0)]), fine=0.5) for s in CREST],
    "kind_robot": [_kind((BOX, 0.004))],
    "horns": [dict(region="horn", shapes=[(HORN, 0)], weights=_HEAD_ONLY([(HORN, 0)]), fine=0.6)],
    "antennae": [dict(region="dark", shapes=[(STALK, 0)], weights=_HEAD_ONLY([(STALK, 0)]), fine=0.45), dict(region="knob", shapes=[(KNOB, 0)], weights=_HEAD_ONLY([(KNOB, 0)]), fine=0.6)],
    "tail_stub": [dict(region="tuft", shapes=[(STUB, 0)], weights=[(("hips",), [STUB])], fine=0.7)],
    "tail_fluffy": [dict(region="skin", shapes=[(FLUFFY, 0)], one_side=True, weights=[(("brush1", "brush2"), [FLUFFY])], fine=1.2, paint=lambda f, x, z: np.where(z > 226, "tuft", None), lines=[(2, 226)])],
    "tail_dino": [dict(region="skin", shapes=[(DINO_TAIL, 0)], one_side=True, weights=[(_TAILS, [DINO_TAIL])], blend=0.03, fine=1.2)] + [
        dict(region="spike", shapes=[(s, 0)], one_side=True, weights=[(_TAILS, [s])], fine=0.5) for _, s in _ridge()],
    "patch_short": _patch(TORSO, 155, 45, 105),
    "patch_coat": _patch(COAT, 136, 58, 69, (122, 100)),
    "patch_dress": _patch(DRESS, 131, 60, 59, (120, 98)),
    "bottom_trousers": [_bottom(LEG)],
    "bottom_shorts": [_bottom(SHORT_LEG, hem=75)],
    "skin_arms": [dict(region="bare", shapes=[(ARM, 0)], weights=[(("upper_arm", "forearm"), [ARM])], blend=0.022)],
    "skin_legs": [_bottom(BARE_LEG, "bare")],
    "scarf": [dict(region="scarf", shapes=[(WRAP, 0)], weights=[(("chest",), [WRAP])], fine=0.8),
              dict(region="scarf", shapes=[(SCARF_END, 0)], weights=[(("chest", "spine"), [SCARF_END])], fine=0.7, hem=142, only=-1, belly=True)],
    "beard_person": _beard((CRANIUM, 0), (CHIN, 0.06)),       # and a critter's: its muzzle comes through
    "beard_alien": _beard((ALIEN[0], 0), (ALIEN[1], 0.10)),
    "beard_dino": _beard((DINO[0], 0), (DINO[1], 0.06), (DINO[2], 0.05)),
    "beard_robot": _beard((BOX, 0)),
    "hair_short": [_hair(SHORT, ((-30, -48), (-85, -24)))],
    "hair_bob": [_hair(BOB, ((-30, -73), (-85, -28)))],
    "hair_long": [_hair(LONG, chest=[_ENDS])],
    "hair_bun": [_hair(_UP, ((-30, -48), (-85, -24))), dict(region="knot", shapes=KNOT, weights=_HEAD_ONLY(KNOT), fine=0.8)],
    "hair_curly": [_hair(CURLY)],
    "hair_braids": [_hair(_UP, ((-30, -48), (-85, -24))),
                    *[dict(region=("knot", "hair")[i % 2], shapes=[(b, 0)], weights=_HANGING(i), blend=0.05, fine=0.8) for i, b in enumerate(BEADS)],
                    dict(region="trim", shapes=TIE, weights=[(("chest",), [TIE[0][0]])], fine=0.6)],
    "hair_mohawk": [_hair(MOHAWK)],
}
for _name, (_outer, _inner) in EARS.items():
    SKINS["ear_" + _name] = [dict(region=r, shapes=e, weights=_HEAD_ONLY(e), fine=0.7) for r, e in (("ear", _outer), ("ear_in", _inner)) if e]

SKINS.update(elyra_wear.skins(sys.modules[__name__]))

# ------------------------------------------------------------------ the belly (a shape key)

# How far a full belly pushes the body out, by height: (z, to each side, forward). The 2D rig's numbers (its front view
# and its side view), except that it stays round at the bottom instead of running straight into the hem.
BELLY = ((88, 0, 0), (105, 18, 7), (122, 24, 23), (142, 25, 31), (165, 17, 22), (188, 5, 6), (208, 0, 0))


def _through(rows, z):
    """The other columns of rows at each z, on a smooth curve through them, level at both ends."""
    import elyra_sculpt
    c = elyra_sculpt.curve(rows, 12)
    return [np.maximum(np.interp(z, c[:, 0], c[:, k]), 0) for k in range(1, c.shape[1])]


def belly(points):
    """How far each point (metres) moves for a full belly. It is one rule for a place in space, whatever is there, and it
    never folds: of two layers, the outer one always stays outside. So any clothes made for the plain body fit a round one."""
    f, x, z = points[:, 0] / U, points[:, 1] / U, points[:, 2] / U / STRETCH
    side, front = _through(BELLY, z)
    wide, deep = np.interp(z, [96, 120, 160, 196], [50, 49, 45, 41]), np.interp(z, [96, 120, 160, 196], [30, 30, 28, 26])
    ahead = np.clip((f + 1) / deep, 0, 1)
    # the arms are modelled held out: they are left alone
    arm = 40 + (205 - z) * STRETCH * math.tan(OUT) - 13 / math.cos(OUT)
    off = np.clip((np.abs(x) - (arm - 6)) / 16, 0, 1)
    keep = 1 - off * off * (3 - 2 * off)
    return np.stack([front * ahead * ahead * (2 - ahead) * keep, side * np.clip(x / wide, -1, 1) * keep, 0 * z], 1) * U


# ------------------------------------------------------------------ the beard

# Its upper edge: (degrees round from the nose, how low there, in hundredths of the head's radius as the 2D rig's face is
# drawn): over the mouth, down round the cheeks, up to the ears. BEARD_LIFT: as high as the drawn mouth sits (PlayerStudio).
BEARD_EDGE = ((0, 33), (10, 33), (24, 42), (36, 50), (46, 50), (60, 43), (75, 32), (90, 18), (102, 4))
BEARD_LIFT = 14.0


def beard(points):
    """The head's own surface, pushed out where the beard grows and in where it doesn't. Returns (the points, which of them
    show)."""
    p = points / U - HEAD
    far = np.linalg.norm(p, axis=1)
    d = p / far[:, None]
    az = np.degrees(np.arctan2(np.abs(d[:, 1]), d[:, 0]))
    low = 100 * np.sin(np.radians(BEARD_LIFT) - np.arcsin(np.clip(d[:, 2], -1, 1)))
    edge = np.interp(az, *np.array(BEARD_EDGE).T)
    inside = np.minimum(low - edge, d[:, 0] * 100 + 22 - 0.5 * np.maximum(low - 16, 0))      # its back edge runs from the ear down to the jaw
    grown = np.clip(inside / 9 + 0.5, 0, 1)
    thick = 4.5 + 7.0 * np.clip((low - 55) / 40, 0, 1) * np.clip(d[:, 0] + 0.5, 0, 1)
    out = far + R / 100 * (thick * grown * (2 - grown) - 5 * (1 - grown))
    return (HEAD + d * out[:, None]) * U, inside > -6


def patch(points, middle, high):
    """The top's own surface, pushed out a little inside an oval on the belly and in outside it. As beard()."""
    f, x, z = points[:, 0] / U + 1, points[:, 1] / U, points[:, 2] / U / STRETCH
    inside = 27 * (1 - np.hypot(x / 27.6, (z - middle) / high))
    way = np.stack([f, x, 0 * z], 1) / np.maximum(np.hypot(f, x), 1e-6)[:, None]
    return points + way * (np.clip(inside / 3, -1.5, 1) * 2.5 * U)[:, None], (inside > -8) & (f > 0)


# The face is pieces of its own, half sunk in the head.
EYE = (32, 1)       # az, el
BEARD_MOUTH = ("head", "mouth", _round(0, -31, 102), (6 * U, 10 * U, 4 * U))      # a beard hides the head's own mark for it


def _beard_mouth(f, z):
    return ("head", "mouth", _head(f, 0, z), (4 * U, 10 * U, 4 * U))


MARKS = [("eye." + s, "eye_" + s.lower(), _round(k * EYE[0], EYE[1], 97), (6.5 * U, 8 * U, 14 * U)) for s, k in (("L", 1), ("R", -1))] + [
    ("head", "mouth", _round(0, -31, 95), (6 * U, 10 * U, 4 * U)), ("head", "nose", _round(0, -13, 96), (5 * U, 5 * U, 4 * U))] + [
    ("head", "blush_" + s, _round(k * 52, -20, 94), (9 * U, 12 * U, 8 * U)) for s, k in (("l", 1), ("r", -1))]


def _piece(region, f, x, z, hf, hx, hz, shape="sphere"):
    k = R / 100 * U
    return ("head", region, _head(f, x, z), (hf * k, hx * k, hz * k), shape)


def _marks(verts, mouth, deep=1.0, nose=False):
    """The marks of a head of another shape: where a person's are, on its own surface. mouth: (f, z)."""
    out, middle = [], HEAD * U
    for bone, region, at, half in MARKS:
        if region == "mouth":
            at = _head(mouth[0], 0, mouth[1])
        elif region == "nose" and not nose:
            continue
        else:
            way = (np.array(at) - middle) / np.linalg.norm(np.array(at) - middle)
            d = verts - middle
            far = np.linalg.norm(d, axis=1)
            at = middle + way * (far[np.argmax(d @ way / far)] - deep * R / 100 * U)
        out.append((bone, region, tuple(at), half))
    return out


def _spots(verts):
    """Round spots on a dino's head: balls sunk in it, so only their tops show."""
    out, middle = [], HEAD * U
    for az, el, r in ((40, 42, 15), (-46, 36, 13), (-24, 62, 10), (104, 28, 16), (130, -8, 12), (-98, 30, 15), (-126, 0, 13), (-148, 36, 11), (150, 28, 12)):
        d = verts - middle
        far = np.linalg.norm(d, axis=1)
        way = (np.array(_round(az, el - LIFT)) - middle) / (R * U)
        on = far[np.argmax(d @ way / far)] / (R / 100 * U)
        big = (r * r + 6.25) / 5.0                    # a ball whose top, 2.5 high, is r across
        out.append(("head", "mask", tuple(middle + way * (on + 2.5 - big) * R / 100 * U), (big * R / 100 * U,) * 3))
    return out


# A robot's screen goes round the front corners, so its face is seen from the side too: the cheeks' marks are its side eyes
# there and the nose's its side mouth (PlayerFace.stamps).
ROBOT = [("eye." + s, "eye_" + s.lower(), _head(91, k * 38, -4), (3 * U, 8 * U, 13 * U), "box") for s, k in (("L", 1), ("R", -1))] + [
    ("eye." + s, "blush_" + s.lower(), _head(62, k * 91, -4), (9 * U, 3 * U, 13 * U), "box") for s, k in (("L", 1), ("R", -1))] + [
    ("head", "mouth", _head(91, 0, -42), (3 * U, 9 * U, 4 * U), "box"), ("head", "nose", _head(60, -91, -42), (8 * U, 3 * U, 4 * U), "box"),
    _piece("mask", 90, 0, 1, 4, 78, 65, "box"), _piece("mask", 57, 90, 1, 27, 4, 65, "box"), _piece("mask", 57, -90, 1, 27, 4, 65, "box"),
    *[_piece("ear_in", -38, k * 90, z, 28, 3.5, 6, "box") for z in (28, -4) for k in (1, -1)],
    *[_piece("ear_in", -90, 0, z, 3.5, 52, 6, "box") for z in (36, 4, -28)],
    _piece("dark", 0, 0, 116, 4, 4, 26, "box"), _piece("gold", 0, 0, 148, 13, 13, 13)]


REGIONS = {"skin": "#eec3a1", "hand": "#eec3a1", "ear": "#eec3a1", "ear_in": "#c99f83", "hair": "#7a4a2e", "knot": "#7a4a2e", "top": "#c9603d", "sleeve": "#c9603d", "bottom": "#4f6a8a",
           "bare": "#eec3a1", "band": "#b4573e", "seam": "#894641", "trim": "#f4e6cc", "bib": "#4f6a8a", "gold": "#f2c65a", "scarf": "#5f8a5a", "beard": "#7a4a2e",
           "mask": "#f2dcc4", "dark": "#33251f", "spike": "#b08a70", "horn": "#f4e6cc", "knob": "#6f9a4e", "patch": "#f4e6cc", "tuft": "#f6e2d0",
           "hat": "#d9b46a", "hat_fold": "#c29b55", "leaf": "#6f9a4e",
           "shoes": "#6b4630", "eye_l": "#2a2030", "eye_r": "#2a2030", "nose": "#c08a68", "mouth": "#a0583c", "blush_l": "#e8a184", "blush_r": "#e8a184"}


# ------------------------------------------------------------------ posing

class Pose(Body):
    """One pose: the trunk's turns, then the arms by their angles and the legs by where the feet are."""

    def trunk(self, hips, spine, chest, neck, head):
        for bone, R in (("hips", hips), ("spine", spine), ("chest", chest), ("neck", neck), ("head", head)):
            self.set(bone, R)
        for s in "LR":
            self.set("eye." + s, self.R["head"])
        return self.tails()

    def tails(self, sway=lambda late: 0.0, lift=(0, 0, 0)):
        """Whatever tail they have. sway: degrees to their left, by how far behind the hips this bone is in the swing; lift:
        how far each bone is raised. It hangs from the hips but doesn't turn with every step."""
        for i, bone in enumerate(_TAILS):
            self.set(bone, turn(sway(i * 0.09) * (1 + 0.5 * i)) @ tip(lift[i]))
        for i, bone in enumerate(("brush1", "brush2")):
            self.set(bone, turn(sway(i * 0.12) * 0.8) @ roll(-sway(i * 0.12) * 0.5 * i) @ tip(lift[0] * 0.4))
        return self.cape()

    def cape(self, out=1.0, sway=0.0):
        """A cape, if they wear one: out: degrees it flies out behind, from the way the chest faces."""
        self.set("cape", self.R["chest"] @ turn(sway) @ tip(out))
        return self

    def tail_to(self, frame, ways, brush):
        """Lays a tail along these directions, given in the axes of `frame`."""
        for bones, to in ((_TAILS, ways), (("brush1", "brush2"), brush)):
            for bone, way in zip(bones, to):
                self.set(bone, _swing_to(self.a.TAIL[bone] - self.a.HEAD[bone], frame @ np.array(way, float)))

    def arm(self, side, swing, out, bend, inward=0.0, wrist=0.0):
        """swing: the upper arm forward of hanging (degrees); out: away from the side; bend: the elbow; inward: how far
        the forearm crosses in front; wrist: the hand's own bend."""
        s, k = "." + side, 1 if side == "L" else -1
        R = self.R["chest"]

        rest = _ARM * (1, k, 1)
        self.set("upper_arm" + s, R @ _swing_to(rest, _way(swing, k * out)))
        fore = R @ _swing_to(rest, _way(swing + bend, k * (out - inward)))
        self.set("forearm" + s, fore)
        self.set("hand" + s, R @ _swing_to(rest, _way(swing + bend + wrist, k * (out - inward))))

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

    def leg(self, side, thigh, thigh_out, shin, shin_out, pitch, toes, splay=4.0):
        """Swings a leg by its joints. thigh, shin: how far each leans, + with its lower end in front; *_out: to the side."""
        s, k = "." + side, 1 if side == "L" else -1
        d1, d2 = [self.a.TAIL[b + s] - self.a.HEAD[b + s] for b in ("thigh", "shin")]
        self.set("thigh" + s, _swing_to(self.R["hips"] @ d1, _way(thigh, k * thigh_out)) @ self.R["hips"])
        self.set("shin" + s, _swing_to(self.R["thigh" + s] @ d2, _way(shin, k * shin_out)) @ self.R["thigh" + s])
        self.set("foot" + s, turn(k * splay) @ tip(pitch))
        self.set("toes" + s, turn(k * splay) @ tip(toes))

    def leaning(self, side):
        """(thigh, thigh_out, shin, shin_out), as leg() takes them, of a leg that's been set."""
        out, k = [], 1 if side == "L" else -1
        for b in ("thigh." + side, "shin." + side):
            v = self.R[b] @ (self.a.TAIL[b] - self.a.HEAD[b])
            out += [math.degrees(math.atan2(v[0], -v[2])), k * math.degrees(math.asin(v[1] / np.linalg.norm(v)))]
        return out


def _glide(keys, u, first, last):
    """The smoothest curve through (when, value, value, ...) keys (a cubic spline: its speed never jumps), setting off and
    arriving at the speeds given."""
    k = np.asarray(keys, float)
    x, y, n = k[:, 0], k[:, 1:], len(k)
    h = np.diff(x)
    A, B = np.zeros((n, n)), np.zeros((n, y.shape[1]))
    A[0, 0] = A[-1, -1] = 1
    B[0], B[-1] = first, last
    for i in range(1, n - 1):
        A[i, i - 1:i + 2] = h[i], 2 * (h[i - 1] + h[i]), h[i - 1]
        B[i] = 3 * (h[i] * (y[i] - y[i - 1]) / h[i - 1] + h[i - 1] * (y[i + 1] - y[i]) / h[i])
    v = np.linalg.solve(A, B)
    i = int(np.clip(np.searchsorted(x, u, side="right") - 1, 0, n - 2))
    t = (u - x[i]) / h[i]
    return ((2 * t ** 3 - 3 * t ** 2 + 1) * y[i] + (t ** 3 - 2 * t ** 2 + t) * h[i] * v[i]
            + (3 * t ** 2 - 2 * t ** 3) * y[i + 1] + (t ** 3 - t ** 2) * h[i] * v[i + 1])


def _way(a, o):
    """The direction a degrees forward of straight down and o degrees to the left."""
    a, o = math.radians(a), math.radians(o)
    return np.array([math.sin(a) * math.cos(o), math.sin(o), -math.cos(a) * math.cos(o)])


class Step:
    """How the feet go. duty: the share of the stride a foot is down. ahead, behind: where its ankle would be, standing
    flat, as it lands and as it leaves (metres from under the hip). land: how far the toes are up as the heel lands;
    off: how far the heel is up as it leaves.
    covers: the game pixels to play one stride over, where that's more than the feet cover (they then slide the rest)."""

    def __init__(self, duty, ahead, behind, land, off, flat, covers=None):
        self.duty, self.ahead, self.behind, self.land, self.off, self.flat = duty, ahead, behind, land, off, flat
        self.covers = covers

    def stride(self):
        """The ground to play one stride over, in game pixels (as elyra_quadruped.Gait.stride)."""
        return self.covers or self.planted()

    def planted(self):
        """The ground one stride covers with no sliding, in game pixels."""
        return (self.ahead - self.behind) / self.duty * SCALE * 32

    def _down(self, s):
        """(f, z, pitch, toes) of the ankle, s through its time on the ground: it goes back exactly as fast as they go
        forward, rolling from the heel, over the flat foot, off the ball."""
        f = self.ahead + (self.behind - self.ahead) * s
        roll_on, roll_off = min(1.0, s / self.flat[0]), max(0.0, (s - self.flat[1]) / (1 - self.flat[1]))
        pitch = self.land * (1 - roll_on ** 2 * (3 - 2 * roll_on)) + self.off * roll_off ** 2      # already turning as it leaves
        ankle, ball = np.array(J["ankle"]), np.array(J["ball"])
        about = ball if pitch > 0 else np.array([ankle[0] - HEEL, ankle[1], 0.0])
        p = about + tip(pitch) @ (ankle - about) - ankle
        return f + p[0], ankle[2] + p[2], pitch, 0.0 if pitch > 0 else pitch

    def at(self, t):
        """The ankle t after landing, while the foot is down."""
        return self._down(t / self.duty)


STEPS = {
    "walk": Step(0.56, 0.195, -0.240, -20, 40, (0.36, 0.52)),
    # The game's speed is a sprint for someone this small, so the run is a bound: a short push, then a long time in the air,
    # which covers enough ground that the legs needn't scurry. It lands on the heel, toes up.
    "run": Step(0.13, 0.140, -0.240, -30, 30, (0.50, 0.50), covers=54.0),        # owner, 2026-12-23: calmer legs, 2.2 strides a second, over feet that never slide (43)
}


# the leg through the air: (how far through, thigh, knee bend, heel up), between leaving the ground and landing
WALK_SWING = [(0.42, 16, 56, 32), (0.76, 38, 34, -8)]


def _walk_body(a, t):
    """An easy walk, without its legs. The left heel lands at 0. The hips turn with the leading leg and dip to the side
    that's in the air, the shoulders turn the other way, the arms swing against the legs, and the head stays level through
    all of it. The hips ride low enough that no leg is ever pulled quite straight, which would jerk its knee."""
    fwd = math.cos(2 * math.pi * (t - 0.02))                # 1 with the left leg leading
    b = Pose(a, (0.0, 0.016 * _sin(t - 0.04), -0.018 - 0.005 * math.cos(4 * math.pi * (t - 0.02))))
    b.trunk(turn(-7 * fwd) @ roll(3.2 * _sin(t - 0.04)) @ tip(2), turn(-1 * fwd) @ roll(0.6 * _sin(t)) @ tip(2),
            turn(6 * fwd) @ roll(-1.4 * _sin(t - 0.04)) @ tip(3), turn(3 * fwd) @ tip(3), tip(1.2 * math.cos(4 * math.pi * (t - 0.12))))
    for s, k in (("L", 1), ("R", -1)):
        back = k * math.cos(2 * math.pi * (t - 0.05))
        b.arm(s, 2 - 24 * back, 9, 14 - 9 * back, 4)
    return b.tails(lambda late: 7 * _sin(t - 0.1 - late), (3, 5, 8)).cape(8 + 4 * math.cos(4 * math.pi * (t - 0.12)), 4 * _sin(t - 0.2))


# when in the stride the left leg is furthest forward: well before it lands, at 0. The arms and shoulders keep time with it
RUN_REACH = 0.84
# as WALK_SWING
RUN_SWING = [(0.36, 8, 96, 78), (0.70, 50, 50, -14)]


def _run_body(a, t):
    """The run without its legs. The elbows are bent square as a hand comes forward and nearly straight as it goes back
    (owner, 2026-12-23)."""
    fwd = math.cos(2 * math.pi * (t - RUN_REACH))           # 1 with the left leg furthest forward
    air = -math.cos(4 * math.pi * (t - 0.10))              # -1 in the middle of each push, 1 at the top of each bound
    b = Pose(a, (0.0, 0.008 * _sin(t), 0.012 + 0.036 * air))
    b.trunk(turn(-10 * fwd) @ roll(3 * _sin(t)) @ tip(8), turn(-1 * fwd) @ tip(9), turn(11 * fwd) @ roll(-1.5 * _sin(t)) @ tip(10),
            turn(4 * fwd) @ tip(8), tip(3 - 3 * air))
    for s, k in (("L", 1), ("R", -1)):
        back = k * fwd                                      # each arm goes with the opposite leg
        b.arm(s, -8 - 40 * back, 13 + 4 * air, 50 - 38 * back, 8 - 8 * back)
    return b.tails(lambda late: 9 * _sin(t - 0.1 - late), (14 - 4 * air, 24 - 5 * air, 34 - 6 * air)).cape(30 - 8 * air, 5 * _sin(t - 0.2))


def _leg_down(a, gait, s, t):
    """A leg on the ground, t since it landed: its foot is held to the ground."""
    body, narrow, _ = GAIT[gait]
    b, step, k = body(a, t + (0.0 if s == "L" else 0.5)), STEPS[gait], 1 if s == "L" else -1
    f, z, pitch, toes = step.at(t)
    b.foot(s, (f + J["ankle"][0], k * J["ankle"][1] * narrow, z), pitch, toes)
    return np.array([*b.leaning(s), pitch]), toes, b.short


@functools.lru_cache(None)
def _leg_swing(a, gait, s):
    """The curve a leg follows from leaving the ground to landing, joining both without a jerk."""
    duty, e = STEPS[gait].duty, 1e-3
    off, on = _leg_down(a, gait, s, duty - e)[0], _leg_down(a, gait, s, 0.0)[0]
    v = [(off - _leg_down(a, gait, s, duty - 2 * e)[0]) / e * (1 - duty), (_leg_down(a, gait, s, e)[0] - on) / e * (1 - duty)]
    side = (off[1] + on[1]) / 2, (off[3] + on[3]) / 2
    keys = [(u, thigh, side[0], thigh - knee, side[1], pitch) for u, thigh, knee, pitch in GAIT[gait][2]]
    return [(0, *off)] + keys + [(1, *on)], v


def _go(a, gait, t):
    """A foot is held to the ground while it's down; in the air the hip and knee swing on smooth curves."""
    b, duty = GAIT[gait][0](a, t), STEPS[gait].duty
    for s, start in (("L", 0.0), ("R", 0.5)):
        at = (t - start) % 1.0
        if at < duty:
            leg, toes, short = _leg_down(a, gait, s, at)
            b.short = max(b.short, short)
        else:
            u = (at - duty) / (1 - duty)
            keys, (off, on) = _leg_swing(a, gait, s)
            leg = _glide(keys, u, off, on)
            toes = leg[4] - STEPS[gait].off * max(0.0, 1 - u / 0.25) ** 2
        b.leg(s, *leg, toes)
    return b


# a gait: its body, how near a line the feet fall in (1: as wide as they stand), its legs in the air
GAIT = {"walk": (_walk_body, 0.75, WALK_SWING), "run": (_run_body, 0.6, RUN_SWING)}


def walk(a, t):
    return _go(a, "walk", t)


def run(a, t):
    return _go(a, "run", t)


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
    b = Pose(a, (0, 0.010 * _sin(t), -0.004 + 0.001 * breath))
    b.trunk(roll(1.2 * _sin(t)), tip(0.5), tip(1 - 1.8 * breath) @ roll(-0.8 * _sin(t)), turn(9 * look) @ tip(2 - breath),
            turn(26 * look) @ roll(-3 * look) @ tip(-breath))
    for s in "LR":
        b.arm(s, 1 + 2 * breath, 9 + 1.5 * breath, 12, 5)
    b.tails(lambda late: 5 * (_sin(t - late) + _sin(late)))
    _stand(b)
    if round(i) == 13:
        b.scale["eye.L"] = b.scale["eye.R"] = (1, 1, 0.12)
    return b


def sit(a, t):
    """On a seat, upright, feet flat on the floor, hands in the lap."""
    b = Pose(a, (-0.075, 0, -40 * U * STRETCH))
    b.trunk(tip(-3), tip(-1), tip(1), tip(2), tip(1))
    for s, k in (("L", 1), ("R", -1)):
        b.arm(s, 5, 8, 36, 14)
        b.foot(s, (0.150, k * 25 * U, J["ankle"][2]), splay=8, knee_out=0.10)
    b.cape(14)                                             # out over the back of the seat
    b.tail_to(np.eye(3), [(-0.68, -0.30, -0.67), (-0.70, -0.62, -0.35), (-0.55, -0.80, 0.23)], [(-0.60, -0.70, 0.10), (-0.10, -0.45, 0.90)])
    return b


def lie(a, t, back=90):
    """On their back, asleep: arms by their sides, toes to the sky."""
    b = Pose(a, (0.0, 0, 32 * U - J["seat"][2]) if back == 90 else (0, 0, 0))
    down = tip(-back)
    b.trunk(down, down, down, down @ tip(4), down @ tip(9 if back == 90 else 0))
    for s, k in (("L", 1), ("R", -1)):
        b.arm(s, 6, 13, 8, 4)
        for bone in ("thigh.", "shin.", "foot.", "toes."):
            b.set(bone + s, down @ roll(k * 3) @ (turn(k * 14) @ tip(22 if back == 90 else 0) if bone in ("foot.", "toes.") else np.eye(3)))
    b.scale["eye.L"] = b.scale["eye.R"] = (1, 1, 0.12)
    b.tail_to(down, [(0.05, -0.80, -0.60), (0.10, -0.55, -0.83), (0.06, -0.20, -0.97)], [(0.05, -0.90, -0.40), (0.10, -0.35, -0.93)])      # beside them on the ground
    return b


def lie_up(a, t):
    """The same, along a lounger that runs up the screen, where the game draws them as seen from straight above: so they're
    tilted to lie square to the camera, which looks down by 20 degrees."""
    return lie(a, t, back=20)


def hold(a, t):
    """Both hands up on a grip in front of the chest: a rod, while the line is out."""
    b = Pose(a, (0, 0, -0.004))
    b.trunk(turn(-6), tip(1), turn(-10) @ tip(2), tip(2), tip(3))
    b.arm("R", 24, 12, 66, 44)
    b.arm("L", 36, 10, 52, 40)
    _stand(b, 1.15, 0.03)
    return b


# ------------------------------------------------------------------ the person

class Player(elyra_quadruped.Animal):
    """See elyra_quadruped.Animal."""

    SCALED = ("eye.L", "eye.R")
    REGIONS = REGIONS

    def __init__(self):
        self.J, self.SCALE, self.SHIFT, self.big = J, SCALE, SHIFT, 1.0
        pair = self._pair
        eye = _round(EYE[0], EYE[1], 60)
        self._bones([
            ("root", None, (0, 0, 0), (-0.25, 0, 0)), ("hips", "root", J["seat"], J["waist"]), ("spine", "hips", J["waist"], J["ribs"]),
            ("chest", "spine", J["ribs"], J["nape"]), ("neck", "chest", J["nape"], J["skull"]), ("head", "neck", J["skull"], J["crown"])]
            + pair("upper_arm", "chest", "shoulder", "elbow") + pair("forearm", "upper_arm.", "elbow", "wrist")
            + pair("hand", "forearm.", "wrist", "fingers")
            + pair("thigh", "hips", "hip", "knee") + pair("shin", "thigh.", "knee", "ankle")
            + pair("foot", "shin.", "ankle", "ball") + pair("toes", "foot.", "ball", "toe")
            + [("tail1", "hips", _at(-14, 0, 118), _at(-58, -20, 86)), ("tail2", "tail1", _at(-58, -20, 86), _at(-90, -56, 48)), ("tail3", "tail2", _at(-90, -56, 48), _at(-108, -106, 18)),
               ("brush1", "hips", _at(-14, 0, 116), _at(-64, -42, 126)), ("brush2", "brush1", _at(-64, -42, 126), _at(-54, -80, 232)),
               ("cape", "chest", _at(-28, 0, 206), _at(-40, 0, 70))]
            + [("eye." + s, "head", (eye[0], k * eye[1], eye[2]), (eye[0] + 0.03, k * eye[1], eye[2])) for s, k in (("L", 1), ("R", -1))],
            [("socket.hand", "hand.R", tuple((_shoulder + _ARM * 98 * U) * (1, -1, 1))),
             ("socket.shoulder", "chest", tuple(np.array(J["shoulder"]) * (1, -1, 1) + (-0.06, 0.02, 0.05))),
             ("socket.top", "head", _head(0, 0, 122)), ("socket.middle", "spine", _at(0, 0, 150))])
        self.GAITS = STEPS
        self.POSES = {n: (frames, loops, functools.partial(fn, self)) for n, frames, loops, fn in (
            ("walk", 8, True, walk), ("run", 16, True, run), ("idle", 16, True, idle), ("sit", 1, False, sit),
            ("lie", 1, False, lie), ("lie_up", 1, False, lie_up), ("hold", 1, False, hold))}

    OBJECTS = list(SKINS)
    PUT_AWAY = [n for n in SKINS if n.startswith(("scarf", "beard", "skin", "horns", "antennae", "tail", "patch"))]      # not shown in Blender to begin with

    def extras(self, what):
        """The small whole pieces the object just sculpted carries: (bone, region, middle, half sizes, and its shape if it
        isn't a ball)."""
        if what == "kind_critter":
            return _marks(self.skin_at, (115, -36)) + [_piece("dark", 118, 0, -10, 9, 15, 11)]
        if what == "kind_dino":
            return _marks(self.skin_at, (129, -34)) + _spots(self.skin_at)
        return {"kind_person": MARKS, "kind_robot": ROBOT, "beard_person": [BEARD_MOUTH],
                "beard_alien": [_beard_mouth(95, -30)], "beard_dino": [_beard_mouth(136, -34)],
                "beard_robot": [_beard_mouth(97, -42), ("head", "nose", _head(60, -97, -42), (8 * U, 3 * U, 4 * U))]}.get(what) or (_marks(self.skin_at, (88, -30), nose=True) if what == "kind_alien" else [])

    def sculpt(self, what="body"):
        """(vertices, quads) of all of one object's skins, in metres. The other questions below are about the last one."""
        import elyra_sculpt
        self.what, self.skins, pieces = what, SKINS[what], []
        for skin in self.skins:
            if skin.get("mesh"):                 # made, not sculpted (elyra_wear.py)
                pieces.append(skin["mesh"]())
                continue
            shapes, region = skin["shapes"], skin.get("region", "hair")
            points = np.vstack([np.array(s[1])[:, :3] if s[0] == "tube" else np.array([s[1]]) for s, join in shapes if join >= 0])
            fat = max(max(r[3:]) if s[0] == "tube" else max(s[2]) for s, join in shapes if join >= 0 for r in (s[1] if s[0] == "tube" else [()]))
            lo, hi = points.min(0) - fat - 0.03, points.max(0) + fat + 0.03
            hi[1] = max(hi[1], -lo[1])
            F = elyra_sculpt.Field((lo[0], -hi[1], lo[2]), hi, VOXEL * skin.get("fine", 1.0))
            for s, join in shapes:
                F.tube(s[1], join, mirror=not skin.get("one_side")) if s[0] == "tube" else F.box(s[1], s[2], s[3], join) if s[0] == "box" else F.ball(s[1], s[2], join)
            v, q = F.skin(smooth=skin.get("smooth", 2))
            if skin.get("hem"):
                level = _at(0, 0, skin["hem"])[2]
                v[:, 2] = np.where(_down_the_arm(v)[1] > 24, np.maximum(v[:, 2], level), v[:, 2])      # the sleeves hang lower
            if skin.get("cuff"):
                down, beside = _down_the_arm(v)
                back = np.where(beside < 24, np.maximum(down - skin["cuff"], 0), 0)[:, None] * U
                v -= back * _ARM * np.stack([np.ones(len(v)), np.sign(v[:, 1]), np.ones(len(v))], 1)
            for axis, at in skin.get("lines", ()):
                at *= U * (STRETCH if axis == 2 else 1)
                near = np.abs(v[:, axis] - at) < 0.51 * VOXEL * skin.get("fine", 1.0)
                v[near, axis] = at
            if skin.get("only"):
                q = q[(v[q][:, :, 1] * skin["only"] > 0).all(axis=1)]
                kept, q = np.unique(q, return_inverse=True)
                v, q = v[kept], q.reshape(-1, 4)
            if skin.get("beard") or skin.get("patch"):
                v, shows = beard(v) if skin.get("beard") else patch(v, *skin["patch"])
                q = q[shows[q].any(axis=1)]
                kept, q = np.unique(q, return_inverse=True)
                v, q = v[kept], q.reshape(-1, 4)
            if skin.get("end"):
                (f0, z0), (f1, z1) = [_head(f, 0, z)[::2] for f, z in skin["end"]]
                v[:, 2] = np.maximum(v[:, 2], np.interp(v[:, 0], [f1, f0], [z1, z0]))
            if region == "shoes":
                v[:, 2] = np.maximum(v[:, 2], 0.0)          # flat soles
            if what.startswith(("hair", "ear")):            # what lies inside the head is never seen
                inside = np.linalg.norm((v - CRANIUM[1]) / np.array(CRANIUM[2]), axis=1) < 0.93
                q = q[~inside[q].all(axis=1)]
                kept, q = np.unique(q, return_inverse=True)
                v, q = v[kept], q.reshape(-1, 4)
            pieces.append((v, q))
        self.vert_piece = np.concatenate([np.full(len(v), k) for k, (v, _) in enumerate(pieces)])
        self.quad_piece = np.concatenate([np.full(len(q), k) for k, (_, q) in enumerate(pieces)])
        first = np.cumsum([0] + [len(v) for v, _ in pieces])
        self.skin_at = pieces[0][0]
        return np.vstack([v for v, _ in pieces]), np.vstack([q + n for (_, q), n in zip(pieces, first)])

    def shapes(self, verts):
        """The shape keys: name -> where every vertex is with it fully on. The game sets how much."""
        keys = {}
        dressed = np.isin(self.vert_piece, [i for i, s in enumerate(self.skins) if s.get("belly") or s.get("region") in ("top", "bottom")])
        if dressed.any():
            out = verts.copy()
            out[dressed] += belly(verts[dressed])
            keys["belly"] = out
        if self.what.startswith(("hair", "kind")):      # in under a hat (elyra_wear.press)
            for name, how in elyra_wear.PRESSES.items():
                p = (verts / U - HEAD) / R * 100
                moved = elyra_wear.press(p, how)
                if np.abs(moved - p).max() > 0.5:
                    keys[name] = verts + (moved - p) * R / 100 * U
        return keys

    def weigh(self, sculpt, verts, quads):
        names = [n for n in self.HEAD if n != "root" and not n.startswith("eye")]
        out = np.zeros((len(verts), len(names)))
        bones = {n: (self.HEAD[n], self.TAIL[n]) for n in self.HEAD}
        for k, skin in enumerate(self.skins):
            mine = self.vert_piece == k
            if skin.get("bind"):                 # it says for itself
                for n, share in skin["bind"](verts[mine]).items():
                    out[mine, names.index(n)] += share
                continue
            w, own = sculpt.part_weights(verts[mine], skin["weights"], bones, blend=skin.get("blend", 0.010))
            q = quads[self.quad_piece == k] - np.nonzero(mine)[0][0]
            w = sculpt.even_weights(w, own, verts[mine][:, 1], q, middle=0.03, rounds=10, soft=True)
            if skin.get("skirt"):
                # cloth round both legs: each side goes with its own thigh, and the middle halfway between them
                z0, z1 = (z * STRETCH * U for z in skin["skirt"])
                go = np.clip((z0 - verts[mine][:, 2]) / (z0 - z1), 0, 1) * (_down_the_arm(verts[mine])[1] > 24)
                go = go * go * (3 - 2 * go)
                if skin["hem"] > 100:                           # a short one only in front: behind it stays with the seat
                    go *= np.clip(0.4 + verts[mine][:, 0] / (20 * U), 0, 1)
                left = np.clip(0.5 + verts[mine][:, 1] / (24 * U), 0, 1)
                w *= (1 - go)[:, None]
                out[mine, names.index("thigh.L")], out[mine, names.index("thigh.R")] = go * left, go * (1 - left)
                if skin["hem"] < 45:      # down past the knees: below them it goes half with the shin, so a bent leg stays inside
                    k_ = np.clip((66 * STRETCH * U - verts[mine][:, 2]) / (24 * STRETCH * U), 0, 1) * 0.5
                    for side in ".L", ".R":
                        out[mine, names.index("shin" + side)] += out[mine, names.index("thigh" + side)] * k_
                        out[mine, names.index("thigh" + side)] *= 1 - k_
            for i, n in enumerate(own):
                out[mine, names.index(n)] += w[:, i]
        if out.shape[1] > 4:                                    # the most the game keeps
            out = np.where(out < np.sort(out, axis=1)[:, [-4]], 0, out)
        return out / out.sum(axis=1, keepdims=True), names

    def regions_of(self, c):
        """A region for each face: its skin's, except that a sleeve is its own, so an arm in front of the body gets a line, and
        what a skin's paint says."""
        names = np.array([s.get("region", "hair") for s in self.skins], dtype=object)
        r = names[self.quad_piece]
        for k, skin in enumerate(self.skins):
            if skin.get("paint"):
                mine = self.quad_piece == k
                other = skin["paint"](c[mine, 0] / U, c[mine, 1] / U, c[mine, 2] / U / STRETCH)
                r[mine] = np.where(other == None, r[mine], other)      # noqa: E711 (an array)
        s = np.stack([c[:, 0], np.abs(c[:, 1]), c[:, 2]], 1) - _shoulder
        cloth = np.isin(r, ("top", "band", "trim", "bib")) & np.array([s.get("region") == "top" and not s.get("drape") for s in self.skins])[self.quad_piece]
        arm = (s @ _ARM > 14 * U) & (s[:, 1] > 0.0) & (_down_the_arm(c)[1] < 24)
        r[cloth & arm] = "sleeve"
        r[arm & np.array([bool(s.get("shirt")) for s in self.skins])[self.quad_piece]] = "sleeve"
        return r


ANIMAL = Player()
