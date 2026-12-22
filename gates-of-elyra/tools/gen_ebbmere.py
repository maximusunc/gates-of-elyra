#!/usr/bin/env python3
"""Bake Ebbmere's item picture (tools/pixelart/ebbmere.py) into assets/sprites/items/eb_bottle.png, with its .import sidecar.
The rest of the world's art is watercolour: gen_ebbmere_wash.py.

Run from anywhere:  python3 gates-of-elyra/tools/gen_ebbmere.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import ebbmere as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

if __name__ == "__main__":
    rel = "assets/sprites/items/eb_bottle.png"
    path = os.path.join(HERE, "..", rel)
    art.bottle_icon().save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)
