"""The bird: not a quadruped, so it brings its own model. A round body on two thin legs, a
beak, a fan of a tail, and wings that lie folded along its sides or open to fly.

It never walks: its "move" columns are the wing beat, off the ground, in every facing."""

import math

import numpy as np

import animal_rig as R
from animal_rig import Parts, under, mask, D, B, L, E, K


class Bird:
    """A pose is a dict over these defaults:

    lift     how far off the ground it is (flying)
    drop     how far the body is lowered onto its legs (settled: the legs vanish under it)
    tilt     degrees the body is tipped nose-down
    head     degrees the beak is tipped down;  turn: degrees the head is turned to its left
    tuck     0..1 the head drawn down into the shoulders
    wings    None = folded, else (left, right) degrees each wing is raised from level
    tail     degrees the tail is raised;  fan: 0..1 how far it is spread
    blink    eyes shut
    """

    fly_row = True      # the sheet also carries the old sixth row: the side-on wing beat (Lanternfold's shadow reads it)

    c = {"body_y": 4.3, "len": 3.4, "rump_r": 1.9, "chest_r": 2.5, "head_r": 1.95, "beak": 1.5,
         "leg": 2.1, "stance": 1.0, "tail": 3.2, "wing": 6.2}

    def build(self, pose=None):
        c, q = self.c, dict(pose or {})
        P = Parts()
        lift, drop = q.get("lift", 0.0), q.get("drop", 0.0)
        tilt = math.radians(q.get("tilt", 0.0))
        cy = c["body_y"] + lift - drop
        ct, st = math.cos(tilt), math.sin(tilt)

        def body(x, y, z):
            # the body's own axes (x to the breast, y up its back), tipped about its middle
            return np.array([x * ct + y * st, cy - x * st + y * ct, z])

        coat = under(B, L, -0.2)
        rump, chest = body(-c["len"] / 2, 0, 0), body(c["len"] / 2, 0.2, 0)
        P.tube(rump, chest, c["rump_r"], c["chest_r"], coat)
        P.ball(chest, c["chest_r"] * 1.03, coat)

        # legs: thin, and gone when it flies (tucked up) or has settled down on them
        if lift < 0.5 and drop < 1.2:
            for zs in (-1, 1):
                top = body(0.2, -c["chest_r"] * 0.6, zs * c["stance"])
                foot = np.array([top[0] + 0.1, 0.35, zs * c["stance"]])
                P.tube(top, foot, 0.42, 0.36, K)
                P.tube(foot, foot + np.array([1.0, 0, 0]), 0.36, 0.3, K)

        # head
        tuck = q.get("tuck", 0.0)
        hc = body(c["len"] / 2 + 1.3 - 0.7 * tuck, c["chest_r"] * 0.2 + 2.3 - 1.4 * tuck, 0)
        pit, yaw = math.radians(q.get("head", 0.0)) + tilt, math.radians(q.get("turn", 0.0))

        def at(x, y, z):
            x, y = x * math.cos(pit) + y * math.sin(pit), -x * math.sin(pit) + y * math.cos(pit)
            x, z = x * math.cos(yaw) + z * math.sin(yaw), -x * math.sin(yaw) + z * math.cos(yaw)
            return hc + np.array([x, y, z])

        r = c["head_r"]
        P.ball(hc, r, mask(B, L, 0.45, -0.1))
        P.tube(at(r * 0.75, -r * 0.1, 0), at(r * 0.75 + c["beak"], -r * 0.3, 0), 0.72, 0.15, K)
        if not q.get("blink", False):
            for zs in (-1, 1):
                P.ball(at(r * 0.62, r * 0.25, zs * r * 0.7), 0.62, E)

        # tail: a flat fan of feathers
        up, fan = math.radians(q.get("tail", 8.0)), q.get("fan", 0.25)
        root = body(-c["len"] / 2 - c["rump_r"] * 0.5, 0.3, 0)
        for f in (-1, 0, 1):
            side = f * (0.35 + 0.9 * fan)
            tip = root + np.array([-math.cos(up - tilt) * c["tail"], math.sin(up - tilt) * c["tail"], side * 1.6])
            P.tube(root + np.array([0, 0, side * 0.5]), tip, 0.75, 0.6, D)

        # wings
        wings = q.get("wings")
        for i, zs in enumerate((-1, 1)):
            sh = body(c["len"] * 0.22, c["chest_r"] * 0.5, zs * c["chest_r"] * 0.72)
            if wings is None:
                # folded: a dark blade along the flank, its tip crossing over the rump
                tip = body(-c["len"] / 2 - c["rump_r"] * 0.9, 0.2, zs * c["rump_r"] * 0.5)
                P.tube(sh + np.array([0, -0.3, zs * 0.25]), tip, 1.25, 0.55, D)
                continue
            a = math.radians(wings[i])
            # open: three feathers side by side (leading edge to trailing), bent at the wrist
            for k, back in enumerate((0.0, 1.1, 2.2)):
                inner = c["wing"] * (0.5 - 0.04 * k)
                outer = c["wing"] * (0.5 - 0.09 * k)
                a2 = a * 0.55 - 0.15            # the outer half lags the stroke
                s0 = sh + np.array([-back * ct, back * st, 0])
                wrist = s0 + np.array([-0.3 * k, math.sin(a) * inner, zs * math.cos(a) * inner])
                tip = wrist + np.array([-0.7 - 0.5 * k, math.sin(a2) * outer, zs * math.cos(a2) * outer])
                P.tube(s0, wrist, 0.8, 0.72, B if k == 0 else D)
                P.tube(wrist, tip, 0.72, 0.4, B if k == 0 else D)
        return P

    def columns(self):
        return [("move", fly_frames()), ("idle", idle_frames()), ("sit", sit_frames()),
                ("sniff", peck_frames()), ("stretch", stretch_frames()), ("lie", sleep_frames())]


ANIMAL = Bird()


def fly_frames(n=8):
    """One wing beat: up, down hard, up again; the body rides it."""
    out = []
    for i in range(n):
        s = math.sin(math.tau * i / n)
        out.append({"lift": 4.6 - 0.5 * s, "tilt": 6, "wings": (48 * s + 6, 48 * s + 6), "tail": 2, "fan": 0.9})
    return out


def idle_frames(n=16):
    """Perched on the ground: it looks about in quick turns, bobs, flicks its tail, blinks."""
    out = []
    for i in range(n):
        out.append({"turn": 38 if i in (3, 4, 5) else (-34 if i in (10, 11) else 0), "head": 8 if i == 8 else 0,
                    "tail": 22 if i in (6, 13) else 8, "drop": 0.25 if i in (7, 14) else 0.0, "blink": i == 1})
    return out


def sit_frames():
    """Settled down on its feet, fluffed, looking about."""
    return [{"drop": 1.9, "tuck": 0.35, "tail": 4, "turn": t, "blink": b}
            for t, b in ((0, False), (30, False), (0, False), (0, True))]


def peck_frames():
    return [{"tilt": 34, "head": 30, "tail": 30, "drop": 0.3}, {"tilt": 46, "head": 44, "tail": 36, "drop": 0.5},
            {"tilt": 34, "head": 30, "tail": 30, "drop": 0.3}, {"tilt": 16, "head": 6, "tail": 16}]


def stretch_frames():
    """Played once: the wings come up and out, are held open, and fold away."""
    return [{"wings": (20, 20), "tail": 14, "fan": 0.6}, {"wings": (58, 58), "tail": 20, "fan": 1.0, "head": -10},
            {"wings": (64, 50), "tail": 20, "fan": 1.0, "head": -10}, {"wings": (14, 14), "tail": 12, "fan": 0.5}]


def sleep_frames():
    """Roosting: down on its feet, head drawn in, eyes shut; it breathes."""
    return [{"drop": 2.0 - 0.12 * (i in (1, 2)), "tuck": 0.9, "tail": 0, "blink": True} for i in range(4)]
