#!/usr/bin/env python3
"""Bake the Vale's pixel art (tools/pixelart/vale.py) into game assets.

Writes, each with a .import sidecar (lossless, nearest-friendly, the same recipe as the other bakers):

  assets/sprites/vale_terrain.png + vale_details.png, data/vale_details.json   the ground and its flat litter
  assets/sprites/vale_<tree>_{trunk,canopy}.png    oaks, beeches, birches, firs, willows, hawthorns
  assets/sprites/vale_<great>_{trunk,canopy}.png   the great trees (landmarks)
  assets/sprites/vale_u_<name>.png                 the understory: ferns, grasses, flowers, bushes, mushrooms,
                                                   rocks, logs, stumps, reeds (all standing sprites)
  assets/sprites/vale_prop_<type>_base.png         the Vale's props (signpost, bench, lantern...), drawn upright
                                                   as scenery where the spec marks them "upright", flat otherwise
  assets/sprites/vale_pond.png                     still woodland water (a seamless tile)

Its own names (prefix vale_) mean it edits no shared art. The Vale's spec "art" block (written by
tools/gen_vale_world.py) points at these. Requires numpy + Pillow (tools-only); the PNGs are committed so the
game never needs Python. After regenerating run `godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_vale.py [--preview <dir>]
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import vale as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))


def export_all():
    _save(art.terrain_atlas(), "assets/sprites/vale_terrain.png")
    atlas, index = art.detail_atlas()
    _save(atlas, "assets/sprites/vale_details.png")
    with open(os.path.join(ROOT, "data", "vale_details.json"), "w") as f:
        f.write("{\n" + ",\n".join('\t"%s": %s' % (k, json.dumps(v)) for k, v in index.items()) + "\n}\n")
    n = 3
    for name, fn in list(art.TREES.items()) + list(art.GREAT.items()):
        trunk, canopy = fn()
        _save(trunk, "assets/sprites/vale_%s_trunk.png" % name)
        _save(canopy, "assets/sprites/vale_%s_canopy.png" % name)
        n += 2
    for name, fn in art.UNDERSTORY.items():
        _save(fn(), "assets/sprites/vale_u_%s.png" % name)
        n += 1
    for name, fn in list(art.PROPS.items()) + list(art.FLAT_PROPS.items()):
        _save(fn(), "assets/sprites/vale_prop_%s_base.png" % name)
        n += 1
    _save(art.pond_tile(), "assets/sprites/vale_pond.png")
    print("wrote %d images" % (n + 1))


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--preview":
        out = sys.argv[2]
        os.makedirs(out, exist_ok=True)
        art.preview_trees(os.path.join(out, "vale_trees.png"))
        art.preview_sheet(os.path.join(out, "vale_understory.png"), list(art.UNDERSTORY.values()))
        art.preview_sheet(os.path.join(out, "vale_props.png"), list(art.PROPS.values()))
        art.preview_ground(os.path.join(out, "vale_ground.png"))
    else:
        export_all()
