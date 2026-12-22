#!/usr/bin/env python3
"""Bake Hollowsong's item pictures (tools/pixelart/hollowsong.py) into assets/sprites/items/, each with its .import sidecar.
The rest of the world's art is pastel on sandpaper: gen_hollowsong_grit.py.

Run from anywhere:  python3 gates-of-elyra/tools/gen_hollowsong.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import hollowsong as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

if __name__ == "__main__":
    for key in art.ITEM_KEYS:
        rel = "assets/sprites/items/%s.png" % key
        path = os.path.join(HERE, "..", rel)
        art.item_icon(key).save(path, optimize=True)
        with open(path + ".import", "w") as f:
            f.write(import_text("res://" + rel))
        print("wrote", rel)
