#!/usr/bin/env python3
"""Bake Drifthallow's bag icons (tools/pixelart/drifthallow.py) into assets/sprites/items/, each with a .import sidecar.

The world itself is a woodblock print now: tools/gen_drifthallow_wood.py. Requires Pillow (tools-only); the PNGs are
committed. After regenerating run `godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_drifthallow.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import drifthallow as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


def export_all():
    for name in art.ITEM_ICONS:
        _save(art.make_item(name), "assets/sprites/items/%s.png" % name)


if __name__ == "__main__":
    export_all()
