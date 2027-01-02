#!/usr/bin/env python3
"""Bake Loftreach's four item icons (tools/pixelart/loftreach.py) into assets/sprites/items/, each with a .import sidecar. The world itself is an oil painting:
tools/oilpaint/ (its README). Requires Pillow (tools-only); the PNGs are committed so the game never needs Python. After regenerating run
`godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_loftreach.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import loftreach as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))
ICONS = {"lr_lost_kite": art.lost_kite_icon, "lr_cloudwool": art.cloudwool_icon, "lr_kite": art.kite_icon, "lr_paper_bird": art.paper_bird_icon}


if __name__ == "__main__":
    for name, draw in ICONS.items():
        rel = "assets/sprites/items/%s.png" % name
        path = os.path.join(ROOT, rel)
        draw().save(path, optimize=True)
        with open(path + ".import", "w") as f:
            f.write(import_text("res://" + rel))
        print("wrote", rel)
