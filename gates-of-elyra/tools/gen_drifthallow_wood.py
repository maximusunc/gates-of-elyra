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
    j["great_oak"] = lambda: dh.great_oak(752)
    j["great_oak2"] = lambda: dh.great_oak(757)
    j["prop_ice_spikes_base"] = dh.ice_spikes
    j["prop_dh_snow_bank_base"] = dh.snow_bank
    j["prop_hare_hollow_base"] = dh.hare_hollow
    j["prop_hare_den_base"] = dh.hare_den
    j["prop_frost_flower_base"] = dh.frost_flower
    j["track_sign"] = dh.track_sign
    for k in ("hare", "squirrel", "owl", "deer", "stoat"):          # what the night's creatures left
        j["end_" + k] = getattr(dh, "end_" + k)
    j["snowman"] = lambda: dh.strip([dh.snowman(i) for i in range(6)])
    j["snowman_toppers"] = lambda: dh.strip([dh.topper(i) for i in range(6)])
    j["portal"] = dh.portal
    j["sheet"] = dh.sheet
    j["drifts"] = dh.drifts
    j["flake"] = dh.flake
    return j


def bake(name):
    r = jobs()[name]()
    parts = {"": r}
    if isinstance(r, tuple):
        parts = dict(zip(("_frame", "_swirl", "_ring") if name == "portal" else ("_trunk", "_canopy"), r))
    for part, s in parts.items():
        im = s.image() if isinstance(s, dh.Print) else s
        im.save(os.path.join(OUT, name + part + ("" if name in ("sheet", "drifts") else "@3x") + ".png"), optimize=True)
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for n in ex.map(bake, sys.argv[1:] or list(jobs())):
            print("baked", n)
