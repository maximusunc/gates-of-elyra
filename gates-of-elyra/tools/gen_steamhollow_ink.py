#!/usr/bin/env python3
"""Bakes Steamhollow's ink-wash art (tools/inkart/) into assets/sprites/ink/.   python3 tools/gen_steamhollow_ink.py [name ...]"""
import json, os, sys
from concurrent.futures import ProcessPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "inkart"))
import steamhollow as sh   # noqa: E402

OUT = os.path.join(HERE, "..", "assets", "sprites", "ink")
SEED = os.path.join(HERE, "..", "..", "server", "priv", "world_seeds", "steamhollow.json")
RED, RED2, GOLD = (.86, .30, .18), (.93, .48, .22), (.95, .70, .28)
GREY, GREEN = (.60, .68, .62), (.48, .60, .54)


def jobs():
    j = {}
    for i, k in enumerate("abcd"):
        j["cedar_" + k] = lambda i=i: sh.cedar(400 + i, 48, 72 if i % 2 == 0 else 62)
    j["maple_a"] = lambda: sh.leafy(420, 72, 70, [RED, RED2, RED], .55, 210)
    j["maple_b"] = lambda: sh.leafy(431, 70, 70, [RED2, RED, GOLD], .55, 200)
    j["maple_c"] = lambda: sh.leafy(442, 60, 64, [GOLD, GOLD, RED2], .6, 170)
    j["mist_a"] = lambda: sh.leafy(453, 58, 64, [GREY, GREEN], .55, 150)
    j["mist_b"] = lambda: sh.leafy(464, 58, 64, [GREEN, GREY], .55, 150)
    j["willow_a"] = lambda: sh.willow(470)
    j["willow_b"] = lambda: sh.willow(481)
    for n, f in (("sh_lantern", sh.post_lantern), ("sh_stone_lantern", sh.stone_lantern), ("sh_bench", sh.bench), ("sh_board", sh.board),
                 ("sh_mossrock", sh.mossrock), ("sh_bucket", lambda: sh.tub(304)), ("sh_stool", lambda: sh.tub(305, True))):
        j["prop_%s_base" % n] = f
    for n, f in (("sh_jizo", sh.jizo), ("sh_towel_rack", sh.towel_rack), ("sh_steam_vent", sh.steam_vent), ("sh_bell_frame", sh.bell_frame),
                 ("bronze_bell", sh.bell_post), ("firefly_jar_table", sh.jar_table)):
        j["prop_%s_base" % n] = f
    j["great_maple"] = lambda: sh.great_leafy(600, [RED, RED2, RED, GOLD, RED2, RED, RED2])
    j["great_willow"] = lambda: sh.great_willow(611)
    for n in ("fog_bell", "little_bell", "sandals", "float_lantern", "lost_bell", "steam_shapes"):
        j[n] = getattr(sh, n)
    j["understory_stump"] = sh.stump
    j["portal"] = sh.portal
    j["understory_bush_a"] = lambda: sh.bush(320)
    j["understory_bush_b"] = lambda: sh.bush(321)
    j["boards"] = lambda: sh.boards(0)
    j["boards_v"] = lambda: sh.boards(1)
    j["paper"] = sh.paper_tile
    for i, b in enumerate(json.load(open(SEED))["buildings"]):
        j[b["id"]] = lambda b=b, i=i: sh.bathhouse(b, 500 + i * 7)
    return j


def bake(name):
    r = jobs()[name]()
    if name == "portal":
        parts = dict(zip(("_frame", "_swirl", "_ring"), r))
    else:
        parts = {"_trunk": r[0], "_canopy": r[1]} if isinstance(r, tuple) else {"": r}
    for part, s in parts.items():
        im = s.image() if hasattr(s, "image") else s
        if not hasattr(im, "save"):
            continue
        im.save(os.path.join(OUT, name + part + ("" if name == "paper" else "@3x") + ".png"), optimize=True)
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for n in ex.map(bake, sys.argv[1:] or list(jobs())):
            print("baked", n)
