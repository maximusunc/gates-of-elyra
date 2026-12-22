#!/usr/bin/env python3
"""Bakes Hollowsong's screen-print art (tools/posterart/) into assets/sprites/poster/.   python3 tools/gen_hollowsong_poster.py [name ...]"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "posterart"))
import hollowsong as hs   # noqa: E402

OUT = os.path.join(HERE, "..", "assets", "sprites", "poster")


def jobs():
    j = {"sheet": hs.sheet, "dots": hs.dots, "shadow": hs.shadow, "litter": hs.litter}
    for i, k in enumerate("abcd"):
        j["juniper_" + k] = lambda i=i: hs.juniper(i)
    for i, k in enumerate("ab"):
        j["sage_" + k] = lambda i=i: hs.sagetree(i)
    for n in ("boulder", "agave", "hoodoo", "harp", "cairn", "board"):
        j["prop_hs_%s_base" % n] = getattr(hs, n)
    return j


def bake(name):
    r = jobs()[name]()
    for part, s in (zip(("_trunk", "_canopy"), r) if isinstance(r, tuple) else [("", r)]):
        im = s.image() if hasattr(s, "rgb") else s
        im.save(os.path.join(OUT, name + part + ("" if name in ("sheet", "dots") else "@3x") + ".png"), optimize=True)
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for n in ex.map(bake, sys.argv[1:] or list(jobs())):
            print("baked", n)
