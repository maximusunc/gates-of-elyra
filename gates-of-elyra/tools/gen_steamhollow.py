#!/usr/bin/env python3
"""Bake Steamhollow's one piece of pixel art: its item icon (assets/sprites/items/sh_glass_bell.png).

The world itself is drawn in ink wash: tools/gen_steamhollow_ink.py over tools/inkart/. (tools/pixelart/steamhollow.py is
also where the steam's shapes begin; the ink tool softens them.)

Run from anywhere:  python3 gates-of-elyra/tools/gen_steamhollow.py"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import steamhollow as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


def export_all():
    os.makedirs(os.path.join(ROOT, "assets", "sprites", "items"), exist_ok=True)
    for key in art.ITEMS:
        _save(art.make_item(key), "assets/sprites/items/%s.png" % key)


if __name__ == "__main__":
    export_all()
