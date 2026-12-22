#!/usr/bin/env python3
"""Bake Stillglass's item pictures (tools/pixelart/stillglass.py) into assets/sprites/items/sg_<item>.png, each with a
.import sidecar. The rest of the world's art is a glass painting: gen_stillglass_glass.py.

Run from anywhere:  python3 gates-of-elyra/tools/gen_stillglass.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import stillglass as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))

if __name__ == "__main__":
    for key in art.ITEM_KEYS:
        rel = "assets/sprites/items/%s.png" % key
        path = os.path.join(ROOT, rel)
        art.item_icon(key).save(path, optimize=True)
        with open(path + ".import", "w") as f:
            f.write(import_text("res://" + rel))
        print("wrote", rel)
