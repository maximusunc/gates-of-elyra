#!/usr/bin/env python3
"""Bakes Drifthallow's woodblock art (tools/woodart/) into assets/sprites/wood/.   python3 tools/gen_drifthallow_wood.py [name ...]"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "woodart"))
import drifthallow as dh   # noqa: E402

OUT = os.path.join(HERE, "..", "assets", "sprites", "wood")


def jobs():
    j = {}
    for i, k in enumerate("abcd"):
        j["pine_" + k] = lambda i=i: dh.pine(700 + i, (54, 50, 56, 46)[i], (80, 70, 74, 64)[i])
    for i, k in enumerate("abc"):
        j["birch_" + k] = lambda i=i: dh.birch(720 + i * 3)
    for i, k in enumerate("ab"):
        j["oak_" + k] = lambda i=i: dh.oak(740 + i * 3)
    j["prop_snow_rock_base"] = lambda: dh.rock(30)
    j["prop_snow_drift_base"] = lambda: dh.drift(33)
    j["prop_frozen_stump_base"] = dh.stump
    j["prop_snow_cairn_base"] = dh.cairn
    j["prop_dh_ice_hole_base"] = dh.ice_hole
    j["prop_dh_ice_stool_base"] = dh.stool
    j["prop_dh_rink_broom_base"] = dh.broom
    j["understory_bush_a"] = lambda: dh.bush(61)
    j["understory_bush_b"] = lambda: dh.bush(62)
    j["understory_stump"] = lambda: dh.stump(63, foot=5)
    j["sheet"] = dh.sheet
    j["drifts"] = dh.drifts
    j["flake"] = dh.flake
    return j


def bake(name):
    r = jobs()[name]()
    parts = {"_trunk": r[0], "_canopy": r[1]} if isinstance(r, tuple) else {"": r}
    for part, s in parts.items():
        im = s.image() if isinstance(s, dh.Print) else s
        im.save(os.path.join(OUT, name + part + ("" if name in ("sheet", "drifts") else "@3x") + ".png"), optimize=True)
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for n in ex.map(bake, sys.argv[1:] or list(jobs())):
            print("baked", n)
