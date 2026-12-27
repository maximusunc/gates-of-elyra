"""
What a four-legged animal does when it isn't going anywhere (docs/3d-character-rigs-plan.md, Phase 9): sit, lie down, curl
up to sleep, stretch, sniff the ground, scratch its ear, shake itself. elyra_quadruped.py's gaits move by formula; these
are HELD poses, each one a list of numbers (how far each part is turned, where each paw stands), so getting down into one is
only a blend from standing, and another animal's version is the same list with a few numbers changed.

A pose, all of it optional (what isn't there stays as it stands), in a fox's metres (an animal's "big" scales them) and degrees:
  move            how far the hips go: forward, to its left, up
  hips .. head    (nose down, toward its left, left side up), each as it ends up in the world, not relative to its parent
  ears            (tipped forward, spread outward)
  shut            its eyes: 0 open, 1 shut
  tail, sway      each of the five tail bones, in the world too: how far its end points above level, how far it's swung to its
                  right
  full            its soft parts, if it has any (elyra_quadruped.py's "soft"): {name: how many times as (wide, long, deep)}
  fL fR hL hR     a paw: (forward, outward, up) from where it stands, how far its foot leans over it, its toes, a front
                  leg's shoulder blade, and how far out its elbow or knee points (1: as far out as forward)
"""

import math

import numpy as np

import elyra_quadruped as q

PARTS = ("hips", "spine", "chest", "neck", "head")
LEGS = {"fL": ("front", "L"), "fR": ("front", "R"), "hL": ("hind", "L"), "hR": ("hind", "R")}


def _modelled(a):
    """How far above level each tail bone points in the model."""
    d = [a.TAIL["tail.%d" % i] - a.HEAD["tail.%d" % i] for i in range(1, 6)]
    return [math.degrees(math.atan2(v[2], -v[0])) for v in d]


def standing(a):
    """The pose every other one starts from: as it stands in frame 0 of its idle."""
    p = {part: (0.0, 0.0, 0.0) for part in PARTS}
    p["neck"], p["head"] = (a.neck["idle"], 0.0, 0.0), (a.head["idle"], 0.0, 0.0)
    p.update(move=(0, 0, 0), ears=(0, 0), shut=0.0, tail=tuple(np.add(a.tail["idle"], _modelled(a))), sway=(0,) * 5)
    p.update({leg: (0,) * 7 for leg in LEGS})
    p["full"] = {}
    return p


def mix(a, b, k):
    """Part of the way from pose a to pose b."""
    return {n: tuple(np.asarray(a[n], float) * (1 - k) + np.asarray(b[n], float) * k) if np.ndim(a[n]) else a[n] * (1 - k) + b[n] * k
            for n in a if n != "full"} | {"full": b["full"]}


def add(p, **more):
    """Pose p with these amounts on top."""
    return {**p, **{n: tuple(np.add(p[n], v)) if np.ndim(p[n]) else p[n] + v for n, v in more.items()}}


def _facing(v):
    return q.turn(v[1]) @ q.roll(v[2]) @ q.tip(v[0])


def body(a, p, scale=None):
    """The Body for pose p."""
    b = q.Body(a, p["move"])
    for part in PARTS:
        b.set(part, _facing(p[part]))
        if part == "chest":
            b.set("ribs", b.R["chest"])
    for s, out in (("L", 1), ("R", -1)):
        b.set("ear." + s, b.R["head"] @ q.tip(p["ears"][0]) @ q.roll(-out * p["ears"][1]))
        b.set("eye." + s, b.R["head"])
        if p["shut"] > 0.5:
            b.scale["eye." + s] = (1.25, 0.9, 0.3)
    for i, (r, w, own) in enumerate(zip(p["tail"], p["sway"], _modelled(a))):
        b.set("tail.%d" % (i + 1), q.turn(w) @ q.tip(r - own))       # (not Body.tail: a sitting one's hips point at the ground)
    for leg, (end, s) in LEGS.items():
        f, x, z, heel, toes, blade, out = p[leg]
        side = 1 if s == "L" else -1
        paw = np.array(a.J["knuckle" if end == "front" else "hknuckle"], float) + np.array([f, x, z]) * a.big
        toward = b.R["chest" if end == "front" else "hips"] @ np.array([-1.0 if end == "front" else 1.0, side * out, 0])
        b.leg(end, s, paw * (1, side, 1), heel, toes, blade, pole=toward)
    b.scale.update(p["full"])
    for name, k in (scale or {}).items():
        b.scale[name] = tuple(np.multiply(b.scale.get(name, (1, 1, 1)), k))
    return b


# ------------------------------------------------------------------ the poses themselves (a fox's; an animal's own "rests" go on top)

SIT = dict(move=(0.070, 0, -0.232), hips=(-60, 0, 0), spine=(-46, 0, 0), chest=(-24, 0, 0), neck=(-4, 0, 0), head=(3, 0, 0),
           tail=(-14, -6, 1, 2, 2), sway=(22, 52, 88, 122, 146),
           fL=(0.024, -0.006, 0, 0, 0, 0, 0), fR=(0.024, -0.006, 0, 0, 0, 0, 0),
           hL=(0.205, 0.030, 0, -72, 0, 0, 0.3), hR=(0.205, 0.030, 0, -72, 0, 0, 0.3))

LIE = dict(move=(-0.010, 0, -0.200), hips=(-2, 0, 0), spine=(-2, 0, 0), chest=(-3, 0, 0), neck=(-2, 0, 0), head=(4, 0, 0),
           tail=(-26, -27, -3, 2, 2), sway=(6, 18, 36, 56, 74),
           fL=(0.150, 0, 0, -74, 0, 8, 0), fR=(0.150, 0, 0, -74, 0, 8, 0),
           hL=(0.110, 0.030, 0, -74, 0, 0, 0.2), hR=(0.110, 0.030, 0, -74, 0, 0, 0.2))

# Round to its right, over on its left hip, the paws tucked into the middle and the brush brought round over its nose.
CURL = dict(move=(0.110, 0.130, -0.232), hips=(0, 62, -40), spine=(4, 12, -44), chest=(6, -42, -40), neck=(30, -104, -12),
            head=(14, -150, 0), ears=(-10, 8), shut=1.0,
            tail=(-12, -9, -3, -2, -2), sway=(78, 106, 140, 172, 200),
            fL=(-0.096, 0.057, 0.015, -40, 0, 0, 0), fR=(-0.106, -0.093, 0.030, -40, 0, 0, 0),
            hL=(0.244, 0.056, 0.015, -60, 0, 0, 0), hR=(0.274, -0.114, 0.035, -60, 0, 0, 0))

# The front half down and reached out, the rump left up in the air.
STRETCH = dict(move=(-0.045, 0, -0.012), hips=(20, 0, 0), spine=(30, 0, 0), chest=(22, 0, 0), neck=(-24, 0, 0), head=(-14, 0, 0),
               ears=(-14, 4), tail=(20, 31, 43, 50, 58), sway=(0,) * 5,
               fL=(0.120, 0.004, 0, -66, 0, -18, 0), fR=(0.120, 0.004, 0, -66, 0, -18, 0),
               hL=(-0.030, 0.010, 0, 6, 0, 0, 0), hR=(-0.030, 0.010, 0, 6, 0, 0, 0))

SNIFF = dict(move=(0.004, 0, -0.022), hips=(5, 0, 0), spine=(8, 0, 0), chest=(15, 0, 0), neck=(88, 0, 0), head=(62, 0, 0),
             ears=(10, 0), tail=(-22, -29, -27, -20, -10), sway=(0,) * 5,
             fL=(0.040, 0.004, 0, -8, 0, 0, 0), fR=(-0.030, 0.004, 0, 8, 0, 0, 0))

# Sitting, its head cocked over to its right and that hind paw up behind the ear.
SCRATCH = {**SIT, **dict(move=(0.140, 0.034, -0.226), hips=(-76, 0, 12), spine=(-56, -8, 14), chest=(-6, -12, 12),
                         neck=(20, -14, 26), head=(22, 2, 46), ears=(-8, 10), shut=1.0,
                         tail=(-14, -6, 1, 2, 2), sway=(-22, -52, -88, -122, -146),
                         hL=(0.262, 0.040, 0, -72, 0, 0, 0.5), hR=(0.400, 0.140, 0.300, -112, -20, 0, 1.6))}

POSES = {"sit": SIT, "lie": LIE, "curl": CURL, "stretch": STRETCH, "sniff": SNIFF, "scratch": SCRATCH}


def pose(a, name):
    return {**standing(a), **POSES[name], **getattr(a, "rests", {}).get(name, {})}


# ------------------------------------------------------------------ and how each one lives (t: 0..1 through its frames)

def _s(turns):
    return math.sin(2 * math.pi * turns)


def _breath(t):
    k = 0.5 - 0.5 * math.cos(2 * math.pi * t)
    return {"ribs": (1 + 0.05 * k, 1, 1 + 0.05 * k)}


def sit(a, t):
    """Upright, the tail's end lifting and settling, a look to one side, a blink."""
    i = t * 8
    look = q._smooth([(0, 0), (2, 0), (3, 1), (5, 1), (6, 0), (8, 0)], i)
    p = add(pose(a, "sit"), neck=(0, 12 * look, 0), head=(0, 26 * look, -4 * look), sway=(0, 0, 0, 5 * _s(t), 9 * _s(t - 0.1)))
    b = body(a, p, _breath(t))
    if round(i) == 6:
        b.scale["eye.L"] = b.scale["eye.R"] = (0.01, 0.01, 0.01)
    return b


def lie(a, t):
    return body(a, add(pose(a, "lie"), neck=(-1.5 * _s(t), 0, 0), sway=(0, 0, 0, 4 * _s(t), 8 * _s(t - 0.1))), _breath(t))


def curl(a, t):
    k = 0.5 - 0.5 * math.cos(2 * math.pi * t)
    return body(a, pose(a, "curl"), {"ribs": (1 + 0.09 * k, 1, 1 + 0.09 * k)})


def stretch(a, t):
    """Once, not a loop: down into it, a long hold that quivers, and up."""
    i = t * 8
    k = q._smooth([(0, 0.25), (1, 0.7), (2.5, 1), (5, 1), (7, 0.3), (8, 0)], i)
    p = mix(standing(a), pose(a, "stretch"), k)
    p["shut"] = 1.0 if 2 <= i <= 5 else 0.0
    return body(a, add(p, tail=(0, 0, 3 * _s(i / 2), 5 * _s(i / 2), 6 * _s(i / 2))))


def sniff(a, t):
    """Nose to the ground, working from side to side with quick little dips."""
    dip = _s(3 * t)
    return body(a, add(pose(a, "sniff"), neck=(1.5 * dip, 9 * _s(t), 0), head=(4 * dip, 14 * _s(t), 0),
                       sway=(4 * _s(t), 8 * _s(t - 0.06), 12 * _s(t - 0.13), 15 * _s(t - 0.2), 18 * _s(t - 0.3))))


def scratch(a, t):
    w = _s(t)
    return body(a, add(pose(a, "scratch"), hR=(0.026 * w, 0, 0.034 * _s(t - 0.25), 14 * w, 12 * w, 0, 0), head=(2 * w, 0, -3 * w), ears=(8 * w, 0)))


def shake(a, t):
    """The roll starts at its head and runs down to its tail, twice a loop."""
    w = lambda lag: _s(2 * t - lag)
    p = add(standing(a), move=(0, 0, -0.016), hips=(0, 0, 11 * w(0.42)), spine=(0, 0, 13 * w(0.30)), chest=(0, 0, 15 * w(0.18)),
            neck=(14, 0, 24 * w(0.08)), head=(10, 0, 34 * w(0)), tail=(14, 14, 10, 6, 0),
            sway=(10 * w(0.5), 16 * w(0.6), 20 * w(0.7), 24 * w(0.8), 26 * w(0.9)), ears=(0, 22 * abs(w(0.1))), shut=1.0)
    for leg in LEGS:
        p[leg] = (0.01 if leg[0] == "f" else -0.01, 0.014, 0, 0, 0, 0, 0)
    return body(a, p)


LIST = (("sit", 8, sit), ("lie", 8, lie), ("curl", 8, curl), ("stretch", 8, stretch), ("sniff", 8, sniff), ("scratch", 4, scratch),
        ("shake", 8, shake))
