#!/usr/bin/env python3
"""Bakes Hollowsong's pastel art (tools/gritart/) into assets/sprites/grit/.   python3 tools/gen_hollowsong_grit.py [name ...]"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "gritart"))
import hollowsong as hs   # noqa: E402

OUT = os.path.join(HERE, "..", "assets", "sprites", "grit")


def jobs():
    j = {"sheet": hs.sheet, "grit": hs.grit, "shadow": hs.shadow, "litter": hs.litter}
    for i, k in enumerate("abcd"):
        j["juniper_" + k] = lambda i=i: hs.juniper(i)
    for i, k in enumerate("ab"):
        j["sage_" + k] = lambda i=i: hs.sagetree(i)
    for k in "abc":
        j["cotton_" + k] = lambda k=k: hs.cotton(k)
    for i, k in enumerate("ab"):
        j["dryw_" + k] = lambda i=i: hs.dryw(i)
        j["understory_bush_" + k] = lambda i=i: hs.bush(i)
    j.update({"great_cotton": hs.great_cotton, "great_dryw": hs.great_dryw, "understory_stump": hs.stump, "portal": hs.portal,
              "prop_echo_stone_base": hs.echo_stone, "kept_pebble": hs.kept_pebble, "pickup_hs_flat_stone": hs.flat_stone,
              "pickup_hs_wren_feather": hs.wren_feather, "pickup_hs_sage": hs.sage_sprig})
    for n in ("boulder", "agave", "hoodoo", "harp", "cairn", "board", "log", "yucca", "ledge", "ring", "slab"):
        j["prop_hs_%s_base" % n] = getattr(hs, n)
    return j


def bake(name):
    r = jobs()[name]()
    parts = ("_trunk", "_canopy") if name != "portal" else ("_frame", "_swirl", "_ring")
    for part, s in (zip(parts, r) if isinstance(r, tuple) else [("", r)]):
        im = s.image() if hasattr(s, "rgb") else s
        im.save(os.path.join(os.path.dirname(OUT) if name.startswith("pickup") else OUT, name + part + ("" if name in ("sheet", "grit") else "@3x") + ".png"), optimize=True)
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(3) as ex:
        for n in ex.map(bake, sys.argv[1:] or list(jobs())):
            print("baked", n)
