#!/usr/bin/env python3
"""Bake KEEPING THE SANCTUARY's pixel art (tools/pixelart/ruin.py) into game assets (docs/worlds/the-ruin.md).

Writes, each with a .import sidecar (lossless, nearest-friendly, the same recipe as the other bakers):

  assets/sprites/ru_sconce.png                   a wall sconce: cold, burning low, burning
  assets/sprites/ru_lily.png                     a grove-lily: closed, half open, open, picked
  assets/sprites/ru_tally.png, ru_bench.png, ru_seat_stone.png   the Wardens' tally stone, its bench, a fallen stone
  assets/sprites/items/ru_charcoal.png, ru_rubbing.png, ru_grove_lily.png   the Ruin's three items
  assets/sprites/items/ru_flame.png              the Use button's picture for sending the flame

Prefix ru_, so it edits no shared art. The Ruin's director (mechanics/worlds/the-ruin.gd) draws them itself. Requires
Pillow (tools-only); the PNGs are committed. After regenerating run `godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_the_ruin.py [--preview out.png]
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import ruin as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


def export_all():
    _save(art.sconce_atlas(), "assets/sprites/ru_sconce.png")
    _save(art.lily_atlas(), "assets/sprites/ru_lily.png")
    for name, make in art.PROPS.items():
        _save(make(), "assets/sprites/%s.png" % name)
    os.makedirs(os.path.join(ROOT, "assets", "sprites", "items"), exist_ok=True)
    for key, make in list(art.ITEMS.items()) + list(art.ICONS.items()):
        _save(make(), "assets/sprites/items/%s.png" % key)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--preview":
        art.preview(sys.argv[2])
    else:
        export_all()
