"""The cat: a house cat, not a small fox.

What makes it a cat here: a big ROUND head on a short neck with almost no muzzle, small
upright ears set wide, a compact body on shortish legs, and a long THIN tail of one
width carried in an up-curve. One coat (the lighter shade only under the belly and on
the muzzle), no socks, no tail tip. It WALKS (each foot a quarter cycle after the last,
hind then fore on the same side); the fox trots.

Its sit is upright with the tail wrapped round its feet, its stretch the deep bow with
the rump high, and it lies with its tail curled along its side.

THE TAIL'S CURVE. A Quadruped's tail is straight unless the pose bends it, and the shared
walk and idle only swing it sideways. So the cat is a Quadruped whose build() first adds
its own resting curve (the spec's "tail_curl": degrees up per segment) to whatever the
pose asks. Two more pose keys, both the cat's own:
    uncurl      0..1, how much of that resting curve to take out (a number, so it mixes)
    tail_more   [(up, side), ...] added per segment, for the segments past the three the
                shared sit animates
"""

import numpy as np

from animal_rig import Quadruped, D, B, L

_TAIL = [2.1, 2.1, 2.0, 1.9, 1.8]          # five short segments, so it can curl


class Cat(Quadruped):
    def build(self, pose=None):
        q = dict(pose or {})
        keep = 1.0 - float(q.pop("uncurl", 0.0) or 0.0)
        more = q.pop("tail_more", None) or []
        tail = list(q.get("tail", []))
        out = []
        for i, curl in enumerate(self.c["tail_curl"]):
            u, s = tail[i] if i < len(tail) else (0, 0)
            mu, ms = more[i] if i < len(more) else (0, 0)
            out.append((u + mu + curl * keep, s + ms))
        q["tail"] = out
        return Quadruped.build(self, q)


def _coat(n, p):
    """One coat, with the underside in its own shadow (the dark shade), as the old sprite had."""
    return np.where(n[:, 1] < -0.45, D, B).astype(np.uint8)


def _face(n, p):
    """The head: the coat, a little lighter just round the nose and chin."""
    return np.where((n[:, 0] > 0.62) & (n[:, 1] < 0.22), L, B).astype(np.uint8)


def _tail(n, p):
    """The tail: the coat on top, its own shadow below, so a thin tail still shows where it
    lies against the body."""
    return np.where(n[:, 1] < 0.3, D, B).astype(np.uint8)


_HIP_H, _SHO_H, _RUMP, _CHEST = 7.3, 7.3, 2.75, 2.75

ANIMAL = Cat({
    "length": 7.2, "hip_h": _HIP_H, "sho_h": _SHO_H, "rump_r": _RUMP, "chest_r": _CHEST,
    "stance": 2.0, "hip_drop": 0.5, "sho_drop": 0.7, "fore_x": 0.2, "hind_x": -0.4,
    "fore": 3.15, "hind": 3.25, "leg_r": 0.82, "paw_r": 0.88,
    "neck": 50, "neck_len": 3.4, "head_r": 3.6, "muzzle": 0.9, "muzzle_r": 1.4, "nose_r": 0.5, "eye_r": 0.74,
    "ear": 2.8, "ear_r": 1.35, "ear_splay": 1.0,
    "tail_up": -6, "tail": _TAIL, "tail_r": [0.74, 0.7, 0.68, 0.66, 0.64, 0.62], "tail_tip": 0,
    "tail_curl": [0, 10, 18, 24, 24],
    "body_mat": _coat, "neck_mat": B, "head_mat": _face, "muzzle_mat": L,
    "ear_mat": B, "leg_mat": B, "sock_mat": B, "tail_mat": _tail, "tip_mat": B,
    # a lateral-sequence walk: left hind, left fore, right hind, right fore
    "gait": {"hl": 0.0, "fl": 0.25, "hr": 0.5, "fr": 0.75, "stride": 2.7, "lift": 1.15, "bob": 0.18},
    "poses": {
        "sit": {"hip": (1.3, -(_HIP_H - _RUMP * 1.05)), "sho": (-3.4, 1.3),
                "feet": {"hl": (3.6, 0), "hr": (3.6, 0), "fl": (-1.9, 0), "fr": (-1.9, 0)},
                "neck": 70, "head": 6, "uncurl": 1.0,
                "tail": [(-74, 90), (50, 5), (4, 35)], "tail_more": [(0, 0), (0, 0), (26, 20), (0, 25), (0, 20)]},
        "stretch": {"sho": (-0.4, -(_SHO_H - _CHEST * 1.2)), "hip": (-1.0, 1.2),
                    "feet": {"fl": (3.4, 0), "fr": (3.0, 0)}, "neck": 12, "head": -12,
                    "tail": [(48, 0), (22, 0), (12, 0)], "ears": 25, "uncurl": 0.6},
        "lie": {"uncurl": 1.0, "tail": [(-14, 35), (8, 40), (0, 35), (0, 30), (0, 25)]},
    },
})
