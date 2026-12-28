#!/usr/bin/env python3
"""Bake Lanternfold's item icons and cut-outs (tools/pixelart/lanternfold.py) into game assets.

Writes:
  assets/sprites/items/lf_<key>.png   the world's items (offcuts, the playbill, the cut-outs), each with a .import sidecar
  data/lf_cutouts.json                the cut-outs' outlines (their giant shadows)

The world itself is baked by tools/gen_lanternfold_paper.py. Requires Pillow (tools-only). After regenerating run
`godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_lanternfold.py
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import lanternfold as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


def export_all():
    for key in art.ITEM_KEYS:
        _save(art.item_icon(key), "assets/sprites/items/%s.png" % key)
    with open(os.path.join(ROOT, "data", "lf_cutouts.json"), "w") as f:
        f.write(json.dumps({k: [[[round(x, 3), round(y, 3)] for x, y in poly] for poly in v] for k, v in art.CUTOUTS.items()}) + "\n")
    print("wrote data/lf_cutouts.json")


if __name__ == "__main__":
    export_all()
