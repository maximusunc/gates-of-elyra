"""The rabbit: a round body low over big hind feet, long upright ears, a puff of a tail.
It doesn't walk, it hops: both hind feet push off together and the front pair lands first."""

import math

import animal_rig as R
from animal_rig import Quadruped, bib, mask, D, B, L


class Rabbit(Quadruped):
    def columns(self):
        return [("move", hop_frames(self)), ("idle", idle_frames(self)), ("sit", R.sit_frames(self)),
                ("sniff", R.sniff_frames(self)), ("stretch", R.stretch_frames(self)), ("lie", R.lie_frames(self))]


ANIMAL = Rabbit({
    "length": 5.6, "hip_h": 5.6, "sho_h": 5.0, "rump_r": 3.3, "chest_r": 2.7,
    "stance": 1.9, "hip_drop": 1.0, "sho_drop": 0.9, "fore_x": 0.5, "hind_x": 0.9,
    "fore": 2.1, "hind": 2.6, "leg_r": 0.8, "paw_r": 0.85,
    "neck": 50, "neck_len": 3.0, "head_r": 3.25, "muzzle": 1.2, "muzzle_r": 1.5, "nose_r": 0.55, "eye_r": 0.72,
    "ear": 6.2, "ear_r": 1.15, "ear_tip": 0.7, "ear_splay": 0.7,
    "tail_up": 30, "tail": [0.9], "tail_r": [1.5, 1.5], "tail_tip": 1,
    "body_mat": bib(B, L, -0.45, 0.8), "neck_mat": bib(B, L, -0.3, 0.6), "head_mat": mask(B, L, 0.55, 0.1),
    "muzzle_mat": L, "ear_mat": B, "leg_mat": B, "sock_mat": B, "tail_mat": L, "tip_mat": L,
    "gait": {},
    "poses": {
        # Sat up on its haunches, the way a rabbit looks about.
        "sit": {"hip": (1.0, -1.5), "sho": (-1.6, 2.6), "feet": {"hl": (1.6, 0), "hr": (1.6, 0), "fl": (-1.3, 1.6), "fr": (-1.3, 1.6)},
                "neck": 78, "head": 2, "tail": [(0, 0)]},
        "sniff": {"sho": (0.3, -0.9), "hip": (0, 0.2), "neck": -8, "head": 26, "tail": [(0, 0)], "ears": 28},
        "stretch": {"sho": (0.4, -1.6), "hip": (-0.4, 0.9), "feet": {"fl": (2.2, 0), "fr": (1.9, 0)},
                    "neck": 14, "head": -6, "tail": [(20, 0)], "ears": 40},
        # A loaf: tucked down flat, ears laid along its back.
        "lie": {"hip": (0.2, -2.1), "sho": (-0.2, -1.9), "feet": {"fl": (1.3, 0), "fr": (1.3, 0), "hl": (1.6, 0), "hr": (1.6, 0)},
                "neck": 26, "head": 4, "tail": [(0, 0)], "ears": 62},
    },
})


def hop_frames(animal, n=8):
    """One hop: crouch, push off the hind feet, stretch out in the air, land on the front."""
    #        height  pitch  hind(x, y)   fore(x, y)   ears
    keys = [(-0.7,   0.0,  (0.9, 0.0),  (-0.3, 0.0), 10),    # gathered
            (0.2,    0.9,  (-0.6, 0.0), (0.6, 0.9),  22),    # pushing off
            (1.8,    0.7,  (-2.2, 0.6), (1.6, 1.4),  40),    # leaving the ground
            (2.6,    0.0,  (-2.4, 1.6), (1.9, 1.0),  48),    # stretched out, at the top
            (2.0,   -0.6,  (-1.4, 2.0), (1.6, 0.3),  40),    # coming down
            (0.6,   -0.9,  (0.2, 1.6),  (0.9, 0.0),  24),    # the front feet land
            (-0.4,  -0.4,  (1.1, 0.5),  (0.1, 0.0),  12),    # the hind feet swing in
            (-0.8,   0.0,  (1.1, 0.0),  (-0.3, 0.0), 6)]     # down
    out = []
    for h, pitch, hind, fore, ears in keys[:n]:
        out.append({"hip": (0, h - pitch), "sho": (0, h + pitch),
                    "feet": {"hl": hind, "hr": hind, "fl": fore, "fr": fore},
                    "neck": animal.c["neck"] - 6, "ears": ears})
    return out


def idle_frames(animal, n=16):
    """Sitting quiet: it breathes, its nose twitches (the head nods a hair), an ear turns, it blinks."""
    out = []
    for i in range(n):
        out.append({"sho": (0, 0.14 * math.sin(math.tau * i / n)), "head": 3 if i in (2, 4, 10) else 0,
                    "ears": 18 if i in (6, 7) else 0, "blink": i == 13})
    return out
