"""
What the four-legged animals share (docs/3d-character-rigs-plan.md, Phase 3): a skeleton, how a paw is reached to its
place, how each gait goes, and the poses a fox and a wolf move by. elyra_fox.py, elyra_wolf.py and elyra_cat.py each
make a Quadruped from their own measurements; the cat brings poses of its own.

Everything is in the animal's real measurements, in metres: f forward, x to its left, z up, the ground at 0.
to_blender() turns that into the tools' space (it faces -Y; 1 unit = 32 game pixels).
"""

import functools
import math

import numpy as np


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
    """One pose of an animal. Every bone gets a turn from its rest (self.R, in the animal's own axes); its place follows from
    its parent's."""

    def __init__(self, animal, move=(0, 0, 0)):
        self.a = animal
        self.move = np.array(move, float) * animal.big
        self.R, self.P = {"root": np.eye(3)}, {"root": animal.HEAD["root"]}
        self.scale = {}
        self.short = 0.0

    def set(self, bone, R):
        par = self.a.PARENT[bone]
        self.P[bone] = self.P[par] + self.R[par] @ (self.a.HEAD[bone] - self.a.HEAD[par])
        if bone == "hips":
            self.P[bone] = self.P[bone] + self.move
        self.R[bone] = R
        return self

    def leg(self, end, side, knuckle, heel, toes, blade=0.0, pole=None):
        """Reaches one paw to its place. knuckle: where its ball stands; heel: how far the foot has rolled forward
        over it (degrees); toes: how far they droop; pole: the way its elbow or knee points, if not
        straight back or straight ahead."""
        s = "." + side
        front = end == "front"
        up, low, foot, toe = [end + "_" + n + s for n in ("leg", "shin", "foot", "toes")]
        if front:
            self.set("shoulder" + s, self.R["chest"] @ tip(blade))
        par = self.a.PARENT[up]
        a = self.P[par] + self.R[par] @ (self.a.HEAD[up] - self.a.HEAD[par])
        Rf = tip(heel)
        ankle = np.asarray(knuckle, float) + Rf @ (self.a.HEAD[foot] - self.a.TAIL[foot])
        d1, d2 = self.a.TAIL[up] - self.a.HEAD[up], self.a.TAIL[low] - self.a.HEAD[low]
        mid, short = _bend(a, ankle, np.linalg.norm(d1), np.linalg.norm(d2),
                           np.array([-1.0 if front else 1.0, 0.0, 0.0]) if pole is None else pole)
        self.short = max(self.short, short)
        self.set(up, _swing_to(self.R[par] @ d1, mid - a) @ self.R[par])
        self.set(low, _swing_to(self.R[up] @ d2, ankle - mid) @ self.R[up])
        self.set(foot, Rf)
        self.set(toe, tip(toes))

    def tail(self, raises, sways):
        """raises: how far each bone is lifted from how the tail was modelled; sways: how far it swings to the left.
        A tail modelled hanging swings about the upright; one modelled straight out behind (tail_out) swings before it
        is lifted, so a tail held up leans from side to side instead of twisting where it stands."""
        for i, (r, w) in enumerate(zip(raises, sways)):
            swing = tip(r) @ turn(w) if self.a.tail_out else turn(w) @ tip(r)
            self.set("tail.%d" % (i + 1), self.R["hips"] @ swing)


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
    d = np.subtract(b, a)
    d[1] = 0
    return d


class HindSwing:
    """A hind leg coming forward, steered by its JOINTS (the front leg is steered by its paw). Left to follow a
    paw's path, the thigh swings up level and the hock goes straight; a real one folds at the hock, trails the
    paw, and the thigh never comes near level. folds: (when, thigh, shin, foot), each bone's lean in degrees; the
    ends are worked out from where the paw lifts off and lands."""

    def __init__(self, animal, folds, drop):
        J = animal.J
        self.folds = folds
        self.bones = [_flat(J[a], J[b]) for a, b in (("hip", "knee"), ("knee", "hock"), ("hock", "hknuckle"))]
        self.foot = _lean(self.bones[2])
        self.hip = np.array(J["hip"]) + (0, 0, -drop)     # how low the hips are carried in this gait
        self.hip[1] = 0

    def _leans(self, knuckle, heel):
        thigh, shin, foot = self.bones
        ankle = np.array([knuckle[0], 0, knuckle[1]]) - tip(heel) @ foot
        knee, _ = _bend(self.hip, ankle, np.linalg.norm(thigh), np.linalg.norm(shin), np.array([1.0, 0, 0]))
        return _lean(knee - self.hip), _lean(ankle - knee), self.foot + heel

    def at(self, u, off, land):
        """(paw f, paw z, heel) at u of the swing; off and land: ((f, z), heel) at its two ends."""
        a = _through([(0, *self._leans(*off))] + self.folds + [(1, *self._leans(*land))], u)
        p = self.hip.copy()
        for bone, lean in zip(self.bones, a):
            p = p + tip(lean - _lean(bone)) @ bone
        return p[0], p[2], a[2] - self.foot


class Gait:
    """How one kind of step goes. duty: the share of the stride a paw spends down. reach: how far ahead of (and
    behind) its middle a paw goes, in metres. lift: how high a front paw is carried. starts: when each paw lands.
    fold: how far a front foot folds under. centres: where the middle of a paw's travel is, from where it stands.
    land: how far the foot reaches out as it lands (degrees). hind: HindSwing's settings. off: how far a foot has
    rolled over its toes as it leaves (front, hind). trail: the most a front paw carries on back after it leaves (a
    share of its reach; a run's would fly out)."""

    def __init__(self, animal, duty, reach, lift, starts, fold, centres, land, hind, off=(34.0, 42.0), trail=99.0):
        self.a = animal
        self.duty, self.reach, self.lift, self.starts, self.fold = duty, reach, lift, starts, fold
        self.centres, self.land, self.hind = centres, land, HindSwing(animal, *hind)
        self.off, self.trail = off, trail

    def stride(self):
        """The ground one stride covers, in game pixels: a paw on the ground goes back exactly as fast as the
        animal goes forward, so its travel while down, over the share of the stride it is down."""
        return 2 * self.reach["front"] / self.duty * self.a.SCALE * 32

    def paw(self, end, side, t):
        """(knuckle, heel, toes, how far ahead it is from -1 to 1) at time t of the stride (0 to 1)."""
        p = (t - self.starts[end + side]) % 1.0
        rest = self.a.J["knuckle" if end == "front" else "hknuckle"]
        A, up = self.reach[end], 0.008 * self.a.big        # up: how high a paw has rolled as it leaves
        off, land = self.off[0 if end == "front" else 1], self.land[end]
        if p < self.duty:                                   # down: straight back at the ground's own speed
            s = p / self.duty
            f, z = A * (1 - 2 * s), up * max(0.0, (s - 0.75) / 0.25) ** 2
            heel = _smooth([(0, land), (0.45, 0), (1, off)], s)
            toes = 0.0
        else:                                               # swung through: it folds up, passes under, reaches out
            u = (p - self.duty) / (1 - self.duty)
            toes = _smooth([(0, 0), (0.3, 55), (0.75, 5), (0.9, -10), (1, 0)], u)
            if end == "hind":
                mid = rest[0] + self.centre(end)
                f, z, heel = self.hind.at(u, ((mid - A, rest[2] + up), off), ((mid + A, rest[2]), land))
                f, z = f - mid, z - rest[2]
            else:
                v = -min(2 * A * (1 - self.duty) / self.duty, self.trail * A)
                f = (-A * (2 * u ** 3 - 3 * u ** 2 + 1) + v * (u ** 3 - 2 * u ** 2 + u)
                     + A * (3 * u ** 2 - 2 * u ** 3) + v * (u ** 3 - u ** 2))
                z = up * (1 - u) ** 2 + self.lift * math.sin(math.pi * u ** 0.85) ** 1.3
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


# ------------------------------------------------------------------ the poses

def _sin(turns):
    return math.sin(2 * math.pi * turns)


def trot(a, t):
    """Diagonal pairs land together, with a moment in the air between. The back stays level, the head floats, the
    brush streams out behind and lags the body."""
    beat = 2 * (t - 0.21)                                   # two bounces a stride; lowest as a pair passes under
    b = Body(a, (0, 0, -0.009 - 0.010 * math.cos(2 * math.pi * beat)))
    hy, cy = -3.5 * a.GAITS["trot"].ahead("hind", t), -3.0 * a.GAITS["trot"].ahead("front", t)
    hr = 1.8 * _sin(t + 0.04)
    b.set("hips", turn(hy) @ roll(hr) @ tip(1.2 * _sin(beat)))
    b.set("spine", turn((hy + cy) / 2) @ tip(0.6 * _sin(beat)))
    b.set("chest", turn(cy) @ roll(-hr * 0.7) @ tip(-0.8 * _sin(beat)))
    b.set("ribs", b.R["chest"])
    b.set("neck", turn(cy * 0.4) @ tip(a.neck["trot"] - 3.0 * math.cos(2 * math.pi * beat)))
    b.set("head", tip(a.head["trot"] + 1.2 * _sin(beat - 0.1)))
    for s in "LR":
        b.set("ear." + s, b.R["head"] @ tip(-12 - 4 * _sin(beat - 0.25)))
        b.set("eye." + s, b.R["head"])
    b.tail(a.carry("trot", [4 * _sin(beat - 0.15), 5 * _sin(beat - 0.27), 6 * _sin(beat - 0.40),
                            7 * _sin(beat - 0.52), 8 * _sin(beat - 0.64)]),
           [3 * _sin(t - 0.05), 5 * _sin(t - 0.12), 7 * _sin(t - 0.20), 9 * _sin(t - 0.28), 10 * _sin(t - 0.36)])
    a.GAITS["trot"].legs(b, t)
    return b


def run(a, t):
    """A gallop: the hind paws land one after the other far under the body and drive it out long, the front paws
    catch it and carry it over, and it gathers in the air with its back arched. The back does half the reaching."""
    g = math.cos(2 * math.pi * (t - 0.88))                  # 1 gathered in the air, -1 stretched out
    pitch = -5.0 * math.cos(2 * math.pi * (t - 0.14))       # the fore rises off the hind paws, the rump off the front
    b = Body(a, (0.022 * g, 0, -0.014 - 0.014 * math.cos(2 * math.pi * (t - 0.14))))
    b.set("hips", tip(pitch - 4 - 13 * g) @ roll(1.5 * _sin(t)))
    b.set("spine", tip(pitch - 1 - 1 * g))
    b.set("chest", tip(pitch * 0.8 + 1 + 9 * g))
    b.set("ribs", b.R["chest"])
    b.set("neck", tip(a.neck["run"] + pitch * 0.5 + 3 * g))
    b.set("head", tip(a.head["run"] + pitch * 0.25))
    for s in "LR":
        b.set("ear." + s, b.R["head"] @ tip(-20 - 5 * _sin(t - 0.2)))
        b.set("eye." + s, b.R["head"])
    b.tail(a.carry("run", [5 * _sin(t - 0.02), 6 * _sin(t - 0.12), 7 * _sin(t - 0.22), 8 * _sin(t - 0.32),
                           9 * _sin(t - 0.42)]), [0, 1.5 * _sin(t), 3 * _sin(t - 0.1), 4 * _sin(t - 0.2), 5 * _sin(t - 0.3)])
    a.GAITS["run"].legs(b, t)
    return b


def walk(a, t):
    """Four beats, a hind paw then the front paw on its side. The hips and shoulders sway against each other and
    the head nods as each front paw takes the weight."""
    beat = 2 * (t - 0.22 - 0.30)
    b = Body(a, (0, 0.004 * _sin(t - 0.10), -0.008 + 0.004 * math.cos(2 * math.pi * 2 * (t - 0.32))))
    hy, cy = -4.5 * a.GAITS["walk"].ahead("hind", t), -4.0 * a.GAITS["walk"].ahead("front", t)
    hr = 2.6 * _sin(t - 0.02)
    b.set("hips", turn(hy) @ roll(hr))
    b.set("spine", turn((hy + cy) / 2) @ roll(hr * 0.3))
    b.set("chest", turn(cy) @ roll(2.0 * _sin(t - 0.24)) @ tip(0.8 * math.cos(2 * math.pi * beat)))
    b.set("ribs", b.R["chest"])
    b.set("neck", turn(cy * 0.3) @ tip(a.neck["walk"] - 3.5 * math.cos(2 * math.pi * beat)))
    b.set("head", tip(a.head["walk"] - 1.5 * math.cos(2 * math.pi * (beat - 0.12))))
    for s in "LR":
        b.set("ear." + s, b.R["head"])
        b.set("eye." + s, b.R["head"])
    b.tail(a.carry("walk", [0, 0, 1.5 * _sin(2 * t - 0.3), 2 * _sin(2 * t - 0.45), 3 * _sin(2 * t - 0.6)]),
           [4 * _sin(t - 0.10), 7 * _sin(t - 0.18), 10 * _sin(t - 0.27), 12 * _sin(t - 0.36), 14 * _sin(t - 0.46)])
    a.GAITS["walk"].legs(b, t)
    return b


def idle(a, t):
    """Standing: slow breaths (two a loop), a look to one side and back, a flick of an ear, a blink, the brush
    drifting. The paws stay where they are; the legs give with the weight."""
    i = t * 16
    breath = 0.5 - 0.5 * math.cos(4 * math.pi * t)
    look = _smooth([(0, 0), (2, 0), (4, 1), (8, 1), (10.5, 0), (16, 0)], i)
    b = Body(a, (0, 0.004 * _sin(t), -0.004 + 0.003 * breath))
    b.set("hips", roll(0.8 * _sin(t)))
    b.set("spine", np.eye(3))
    b.set("chest", tip(-0.8 * breath))
    b.set("ribs", b.R["chest"])
    b.set("neck", turn(16 * look) @ tip(a.neck["idle"] - 3 * breath - 3 * look))
    b.set("head", turn(34 * look) @ roll(-5 * look) @ tip(a.head["idle"] - 2 * breath))
    flick = _smooth([(0, 0), (12.4, 0), (13, 1), (13.6, 0.1), (14.1, 0.8), (15, 0), (16, 0)], i)
    b.set("ear.L", b.R["head"] @ tip(-24 * flick) @ roll(-10 * flick))
    b.set("ear.R", b.R["head"] @ tip(-4 * look))
    for s in "LR":
        b.set("eye." + s, b.R["head"])
    b.tail(a.carry("idle", [0, 0, 0, 2 * _sin(t), 3 * _sin(t - 0.1)]),
           [4 * _sin(t), 8 * _sin(t - 0.06), 13 * _sin(t - 0.13), 18 * _sin(t - 0.21), 22 * _sin(t - 0.30)])
    for end, k in (("front", "knuckle"), ("hind", "hknuckle")):
        for s in "LR":
            f, x, z = a.J[k]
            b.leg(end, s, (f, x if s == "L" else -x, z), 0, 0)
    b.scale["ribs"] = (1 + 0.05 * breath, 1, 1 + 0.05 * breath)
    if round(i) == 11:
        b.scale["eye.L"] = b.scale["eye.R"] = (0.01, 0.01, 0.01)
    return b


# ------------------------------------------------------------------ the animal

_M = np.array([[0.0, 1, 0], [-1, 0, 0], [0, 0, 1]])       # the animal's axes to Blender's


class Animal:
    """What the tools need of any animal they build: its bones and sockets in Blender's space, how a pose becomes keys,
    and, from each kind, its skin (sculpt, weigh, EXTRAS, REGIONS, regions_of), its POSES and its GAITS."""

    SCALED = ()

    def _bones(self, skeleton, sockets):
        """skeleton: (name, parent, head, tail) in metres, parents first; sockets: (name, parent, place)."""
        self.HEAD = {n: np.array(h, float) for n, _, h, _ in skeleton}
        self.TAIL = {n: np.array(t, float) for n, _, _, t in skeleton}
        self.PARENT = {n: p for n, p, _, _ in skeleton}
        self.BONES = [(n, p, tuple(self.to_blender(h)), tuple(self.to_blender(t))) for n, p, h, t in skeleton]
        self.SOCKETS = [(n, p, tuple(self.to_blender(h))) for n, p, h in sockets]

    def to_blender(self, p):
        p = np.asarray(p, float)
        return np.stack([p[..., 1], -(p[..., 0] + self.SHIFT), p[..., 2]], -1) * self.SCALE

    def _pair(self, name, parent, a, b):
        """A bone on each side; a parent ending in "." is that side's own."""
        out = []
        for side, sx in (("L", 1), ("R", -1)):
            h, t = [(self.J[k][0], sx * self.J[k][1], self.J[k][2]) for k in (a, b)]
            out.append(("%s.%s" % (name, side), parent + side if parent.endswith(".") else parent, h, t))
        return out

    def weigh(self, sculpt, verts, quads):
        """(weights, bone names) for the skin, or None to take Blender's automatic ones."""
        return None

    def keys(self, body):
        """What to key: {bone: a turn from rest, relative to its parent, in Blender's axes}, and the hips' move."""
        out = {}
        for bone, R in body.R.items():
            par = self.PARENT[bone]
            out[bone] = _M @ ((body.R[par].T if par else np.eye(3)) @ R) @ _M.T
        return out, _M @ body.move * self.SCALE


class Quadruped(Animal):
    """A four-legged one. J: its joints, left side (f, x, z). scale: Blender units a metre. shift: metres
    forward, so it turns about its middle. big: its size beside a fox's, for the small lengths in the poses (a bounce,
    a lifted heel). sculpt(), extras, regions, regions_of: its skin, the pieces set on it, and its markings. ribs: that
    bone's two ends (f, z). eye: where an eye turns. sockets: marks for the game. gaits: Gait's settings for each.
    neck, head: how far each is tipped forward in each pose (degrees). tail: how far each of its five bones is raised
    from how it was modelled, in each pose. tail_out: it was modelled straight out behind, not hanging. poses: its own
    list of (name, frames, function), where it doesn't move as a fox does. parts: which
    bones move which shapes of its skin (elyra_sculpt.part_weights), where its legs fold too close against its body for
    Blender's automatic weights to tell them apart. rests: it also has elyra_rests.py's held poses; what it changes in each.
    soft: parts that fill out where a held pose folds them (a belly, haunches), each a bone of its own that only ever swells:
    (name, the bone it goes with, its two ends as (f, x, z), the middle of what it moves, that one's half sizes). It borrows
    its skin from the bone it goes with, so where nothing swells it moves exactly as it would without."""

    def __init__(self, J, scale, shift, big, sculpt, extras, regions, regions_of, ribs, eye, sockets, gaits, neck, head,
                 tail, tail_out=False, poses=None, parts=None, rests=None, soft=()):
        self.J, self.SCALE, self.SHIFT, self.big = J, scale, shift, big
        self.sculpt, self.EXTRAS, self.REGIONS, self.regions_of = sculpt, extras, regions, regions_of
        self.neck, self.head, self.tail, self.tail_out, self.parts = neck, head, tail, tail_out, parts
        self.SOFT = {name: (goes_with, middle, half) for name, goes_with, _, _, middle, half in soft}
        self.SCALED = ("ribs", "eye.L", "eye.R", *self.SOFT)
        skeleton = self._skeleton(ribs, eye) + [part[:4] for part in soft]
        self._bones(skeleton, sockets)
        self.GAITS = {name: Gait(self, *g) for name, g in gaits.items()}
        self.POSES = {name: (frames, True, functools.partial(fn, self))
                      for name, frames, fn in poses or (("trot", 8, trot), ("walk", 8, walk), ("run", 8, run),
                                                        ("idle", 16, idle))}
        self.rests = rests or {}
        if rests is not None:
            import elyra_rests
            self.POSES.update({name: (frames, True, functools.partial(fn, self)) for name, frames, fn in elyra_rests.LIST})

    def weigh(self, sculpt, verts, quads):
        if not self.parts:
            return None
        weights, names = sculpt.part_weights(verts, self.parts, {n: (self.HEAD[n], self.TAIL[n]) for n in self.HEAD})
        return sculpt.even_weights(weights, names, verts[:, 1], quads, rounds=24, soft=True), names

    def soften(self, verts, weights, names):
        """Each soft part takes over its share of the skin its bone moves: all of it in the middle, none at the edge."""
        for name, (goes_with, middle, half) in self.SOFT.items():
            far = np.linalg.norm((verts - np.array(middle)) / np.array(half), axis=1)
            share = np.clip(1 - far, 0, 1)
            share = weights[:, names.index(goes_with)] * share * share * (3 - 2 * share)
            weights = np.column_stack([weights, share])
            weights[:, names.index(goes_with)] -= share
            names = names + [name]
        return weights, names

    def _skeleton(self, ribs, eye):
        """(name, parent, head, tail) in metres. Spine and tail run in several bones, so both can bend and sway; the
        shoulder blade ("shoulder") swings on the ribs as a real one does, which is where much of the reach comes
        from."""
        J, pair = self.J, self._pair
        (rf0, rz0), (rf1, rz1) = ribs
        return [
            ("root", None, (-self.SHIFT, 0, 0), (-self.SHIFT - 0.1 * self.big, 0, 0)),
            ("hips", "root", J["pelvis"], J["loin"]),
            ("spine", "hips", J["loin"], J["ribs"]),
            ("chest", "spine", J["ribs"], J["withers"]),
            ("ribs", "chest", (rf0, 0, rz0), (rf1, 0, rz1)),
            ("neck", "chest", J["withers"], J["nape"]),
            ("head", "neck", J["nape"], J["brow"]),
            ("tail.1", "hips", J["tail0"], J["tail1"]),
        ] + [("tail.%d" % (i + 1), "tail.%d" % i, J["tail%d" % i], J["tail%d" % (i + 1)]) for i in range(1, 5)] + (
            pair("shoulder", "chest", "blade", "shoulder") + pair("front_leg", "shoulder.", "shoulder", "elbow")
            + pair("front_shin", "front_leg.", "elbow", "wrist") + pair("front_foot", "front_shin.", "wrist", "knuckle")
            + pair("front_toes", "front_foot.", "knuckle", "toe")
            + pair("hind_leg", "hips", "hip", "knee") + pair("hind_shin", "hind_leg.", "knee", "hock")
            + pair("hind_foot", "hind_shin.", "hock", "hknuckle") + pair("hind_toes", "hind_foot.", "hknuckle", "htoe")
            + pair("ear", "head", "ear0", "ear1")
        ) + [("eye." + s, "head", (eye[0], x, eye[2]), (eye[0] + 0.02 * self.big, x, eye[2]))
             for s, x in (("L", eye[1]), ("R", -eye[1]))]

    def carry(self, pose, wave):
        return [a + b for a, b in zip(self.tail[pose], wave)]
