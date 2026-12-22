#!/usr/bin/env python3
"""Bakes Ebbmere's watercolour art (tools/watercolor/) into assets/sprites/wash/.   python3 tools/gen_ebbmere_wash.py [name ...]"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "watercolor"))
import ebbmere as eb   # noqa: E402
import ebbmere_things as th   # noqa: E402

OUT = os.path.join(HERE, "..", "assets", "sprites", "wash")


def jobs():
    j = {"sheet": eb.sheet, "soft": eb.soft, "lighthouse": eb.lighthouse}
    for i, k in enumerate("abc"):
        j["thorn_" + k] = lambda i=i: eb.thorn(210 + 17 * i, 60 if i == 1 else 54)
    for n in ("shellheap", "wrack", "buoy", "cairn"):
        j["prop_eb_%s_base" % n] = getattr(eb, n)
    j["prop_eb_rock_base"], j["prop_eb_rock_big_base"], j["prop_eb_watch_bench_base"] = eb.rock_small, eb.rock_big, eb.bench
    for i, k in enumerate("ab"):
        j["dune_pine_" + k] = lambda i=i: th.dune_pine(1000 + 13 * i)
        j["tamarisk_" + k] = lambda i=i: th.tamarisk(1300 + 13 * i)
        j["understory_bush_" + k] = lambda i=i: th.bush(1005 + i, pink=bool(i))
    j["understory_stump"] = th.stump
    for n in ("marram", "driftwood", "rowboat", "groyne", "tide_stone", "sand_dollar", "spade", "slipway"):
        j["prop_eb_%s_base" % n] = getattr(th, n)
    for n in ("tide_pole", "pole_bits", "litter", "castles", "patch", "pool_life", "boat", "bottle", "doodles", "digging", "prints", "halo", "portal"):
        j[n] = getattr(th, n)
    j["moat"], j["moat_wet"] = (lambda: th.moat(0)), (lambda: th.moat(1))
    return j


WHOLE = ("sheet", "soft", "halo")      # (not things drawn at three texels a px)


def bake(name):
    r = jobs()[name]()
    parts = ("_frame", "_swirl", "_ring") if name == "portal" else ("_trunk", "_canopy")
    for part, s in (zip(parts, r) if isinstance(r, tuple) else [("", r)]):
        im = s.image() if hasattr(s, "ab") else s
        im.save(os.path.join(OUT, name + part + ("" if name in WHOLE else "@3x") + ".png"), optimize=True)
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for n in ex.map(bake, sys.argv[1:] or list(jobs())):
            print("baked", n)
