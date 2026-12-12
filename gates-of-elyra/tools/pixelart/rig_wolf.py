"""The wolf: the biggest companion animal, as an animal_rig puppet.

What makes it a wolf and not a big fox: it is TALL (long legs, a deep chest held high),
its neck is a thick ruff, its muzzle is long and heavy, its ears are small for its head,
and its tail hangs LOW behind it, never streaming level. The size comes from height and
depth of chest; with the tail down it is no longer in the cell than the fox.

A long head out in front and a tail that hangs make it lopsided about the middle of its
back, so the whole puppet is set back by spec["shift"] units to sit in the middle of its
cell (the feet must stay near the middle too, or the far ones leave the cell's bottom in
the views from the front and behind).
"""

import math

import numpy as np

from animal_rig import Quadruped, bib, mask, under, D, B, L


class Wolf(Quadruped):
    def build(self, pose=None):
        q = dict(pose or {})
        # A pose may change the build for itself ("build": {"hind": 2.1}): folded under a
        # sitting or lying animal, a long leg shows only its lower half. (The legs bend one
        # way only, so a full-length leg folded that tight puts its joint under the ground.)
        c = dict(self.c, **q.pop("build", {}))
        P = Quadruped(c).build(q)
        # The ruff: a thick collar of fur round the lower neck, light under the throat.
        sx, sy = q.get("sho", (0, 0))
        sho = np.array([c["length"] / 2 + sx, c["sho_h"] + sy, 0.0])
        na = math.radians(q.get("neck", c["neck"]))
        base = sho + np.array([c["chest_r"] * 0.35, c["chest_r"] * 0.45, 0])
        along = np.array([math.cos(na), math.sin(na), 0])
        P.tube(base + along * c["ruff"][0], base + along * c["ruff"][1], c["ruff"][2], c["ruff"][3], c["neck_mat"])
        dx = c.get("shift", 0.0)
        P.s = [(x + dx, y, z, r, mi, sh) for x, y, z, r, mi, sh in P.s]
        return P

    def columns(self):
        """The shared columns, but the bow's wag keeps the wolf's own raised tail (the
        shared one swings it out level behind, which is the fox's tail, and too long)."""
        import animal_rig as R
        full = R.pose_stretch(self)
        change = full.pop("build", {})
        half = R._mix({"neck": self.c["neck"]}, full, 0.55)
        half["tail"] = full["tail"]      # up at once: half-way up it would stream level, too long for the cell
        full["build"] = change
        wag = dict(full)
        wag["tail"] = [(a, s + w) for (a, s), w in zip(full["tail"], (14, 12, 10))]
        return [("move", R.walk_frames(self)), ("idle", R.idle_frames(self)), ("sit", R.sit_frames(self)),
                ("sniff", R.sniff_frames(self)), ("stretch", [half, full, wag, half]), ("lie", R.lie_frames(self))]


SPEC = {
    "shift": -2.6,
    "length": 9.6, "hip_h": 11.3, "sho_h": 12.2, "rump_r": 3.2, "chest_r": 3.9,
    "stance": 3.3, "hip_drop": 0.8, "sho_drop": 1.6, "fore_x": 0.2, "hind_x": -0.9,
    "fore": 5.0, "hind": 5.2, "leg_r": 1.0, "paw_r": 1.05,
    "neck": 44, "neck_len": 5.0, "head_r": 3.9, "muzzle": 4.2, "muzzle_r": 1.75, "nose_r": 0.8, "eye_r": 0.62,
    "ear": 2.6, "ear_r": 1.2, "ear_splay": 0.8,
    "ruff": (0.2, 3.4, 4.7, 3.4),          # along the neck from, to; radius at each end
    "tail_up": -62, "tail": [3.0, 2.8, 2.4], "tail_r": [1.6, 2.1, 1.9, 1.0], "tail_tip": 1,
    "body_mat": bib(B, L, -0.3, 0.75), "neck_mat": bib(B, L, -0.15, 0.5), "head_mat": mask(B, L, 0.0, 0.55),
    "muzzle_mat": under(B, L, 0.35), "ear_mat": D, "leg_mat": B, "sock_mat": L, "tail_mat": B, "tip_mat": D,
    "gait": {"fl": 0.0, "hr": 0.0, "fr": 0.5, "hl": 0.5, "stride": 4.2, "lift": 1.8, "bob": 0.4},   # a long trot
    "poses": {
        # The tail lies on the ground and curls round to the animal's side.
        "sit": {"build": {"hind": 2.1}, "feet": {"hl": (6.3, 0), "hr": (6.3, 0), "fl": (-1.9, 0), "fr": (-1.9, 0)},
                "tail": [(58, 80), (2, 45), (2, 35)]},
        "sniff": {"tail": [(4, 0), (3, 0), (3, 0)]},
        "stretch": {"hip": (0.0, 0.5), "tail": [(112, 0), (10, 0), (10, 0)]},
        "lie": {"build": {"hind": 2.1, "fore": 2.5}, "feet": {"hl": (6.3, 0), "hr": (6.3, 0), "fl": (4.6, 0), "fr": (4.6, 0)},
                "tail": [(58, 85), (2, 45), (2, 30)]},
    },
}

ANIMAL = Wolf(SPEC)
