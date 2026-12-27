#!/usr/bin/env python3
"""Bake the pixel-art wood (tools/pixelart/vale.py) that grows in and round the Ruin.

The Vale itself was drawn like this until 2026-12; it is a painting now (tools/vale_wood/). What's left here is what the Ruin still
uses: the trees and undergrowth in tools/ruin_wood.json. Writes, each with a .import sidecar:

  assets/sprites/vale_<tree>_{trunk,canopy}.png    oaks, beeches, birches, firs, hawthorns, the great oak
  assets/sprites/vale_u_<name>.png                 ferns, grasses, flowers, bushes, mushrooms, a rock

Requires numpy + Pillow (tools-only). After regenerating run `godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_vale.py [--preview <dir>]
"""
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
    wood = open(os.path.join(ROOT, "..", "tools", "ruin_wood.json")).read()
    n = 0
    for name, fn in list(art.TREES.items()) + list(art.GREAT.items()):
        if "vale_%s_trunk" % name in wood:
            trunk, canopy = fn()
            _save(trunk, "assets/sprites/vale_%s_trunk.png" % name)
            _save(canopy, "assets/sprites/vale_%s_canopy.png" % name)
            n += 2
    for name, fn in art.UNDERSTORY.items():
        if "vale_u_%s" % name in wood:
            _save(fn(), "assets/sprites/vale_u_%s.png" % name)
            n += 1
    print("wrote %d images" % n)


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
