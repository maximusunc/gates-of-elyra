#!/usr/bin/env python3
"""Bakes Stillglass's glass-painted art (tools/glassart/) into assets/sprites/glass/.   python3 tools/gen_stillglass_glass.py [name ...]"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "glassart"))
import stillglass as sg   # noqa: E402

OUT = os.path.join(HERE, "..", "assets", "sprites", "glass")


def jobs():
    j = {"willow_a": lambda: sg.willow(400), "willow_b": lambda: sg.willow(403, 64, 64)}
    for i, k in enumerate("abc"):
        j["birch_" + k] = lambda i=i: sg.birch(420 + i * 3)
    j["round_a"] = lambda: sg.round_tree(440, sg.JADE, blossom=((.90, .50, .52), (1., .84, .80)))
    j["round_b"] = lambda: sg.round_tree(443, sg.ROSE)
    j["oak_a"] = lambda: sg.oak(460)
    j["oak_b"] = lambda: sg.oak(463)
    for i, k in enumerate("abc"):
        j["ghost_pine_" + k] = lambda i=i: sg.pine(480 + i, 44, (58, 51, 58)[i])
    j["ghost_willow"] = lambda: sg.willow(490, cols=sg.GHOST, bark=sg.GHOST)
    j["understory_bush_a"] = lambda: sg.bush(61, sg.JADE)
    j["understory_bush_b"] = lambda: sg.bush(62, sg.ROSE)
    j["understory_stump"] = sg.stump
    j["prop_sg_post_base"] = sg.post
    j["prop_sg_step_base"] = lambda: sg.stone(70, 24, 10, 10.6, 3.6, flat=True, foot=1)
    j["prop_sg_ledge_base"] = lambda: sg.stone(71, 28, 11, 12.6, 4.0, flat=True, foot=1)
    j["prop_sg_flat_stone_base"] = lambda: sg.stone(72, 22, 10, 9.4, 3.4, flat=True, foot=1)
    j["prop_sg_boulder_base"] = lambda: sg.stone(73, 21, 17, 9., 6.4, moss=True, foot=1.5)
    j["prop_sg_reedclump_base"] = lambda: sg.reeds(74)
    j["boat"] = sg.boat
    j["meadow"] = sg.meadow
    j["sheet"] = sg.sheet
    return j


def bake(name):
    r = jobs()[name]()
    parts = dict(zip(("_trunk", "_canopy"), r)) if isinstance(r, tuple) else {"": r}
    if isinstance(r, tuple):                         # both in one, for the lake: drawn half clear, a trunk would show through its crown
        parts["_whole"] = r[0].image()
        parts["_whole"].alpha_composite(r[1].image())
    for part, s in parts.items():
        im = s.image() if isinstance(s, sg.Pane) else s
        im.save(os.path.join(OUT, name + part + ("" if name in ("sheet", "meadow") else "@3x") + ".png"), optimize=True)
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for n in ex.map(bake, sys.argv[1:] or list(jobs())):
            print("baked", n)
