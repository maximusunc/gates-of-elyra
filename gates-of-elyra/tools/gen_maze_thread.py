#!/usr/bin/env python3
"""Bakes the Maze's embroidered art (tools/threadart/) into assets/sprites/thread/.   python3 tools/gen_maze_thread.py [name ...]"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "threadart"))
import maze as mz   # noqa: E402

OUT = os.path.join(HERE, "..", "assets", "sprites", "thread")
TILES = ("weave", "linen")


def bake(name, r=None):
    r = r or getattr(mz, name)()
    parts = ("_frame", "_swirl", "_ring") if name == "portal" else ("",)
    for part, s in zip(parts, r if isinstance(r, tuple) else (r,)):
        im = s.image() if hasattr(s, "rgb") else s
        im.save(os.path.join(OUT, name + part + ("" if name in TILES else "@3x") + ".png"), optimize=True)
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:] or [n for n in ("weave", "linen", "hedge_top", "hedge_face", "plants", "topiary", "portal", "prop_mz_board_base",
                                         "prop_mz_reel_base", "prop_mz_bench_base", "prop_mz_mount_base", "prop_hedge_seed_base", "sprigs",
                                         "butterfly", "rope")]
    with ProcessPoolExecutor(3) as ex:
        if "topiary" in names:
            bake("topiary", mz.topiary(ex.map))
            names.remove("topiary")
            print("baked topiary")
        for n in ex.map(bake, names):
            print("baked", n)
