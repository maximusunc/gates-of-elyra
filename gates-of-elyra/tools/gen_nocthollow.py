#!/usr/bin/env python3
"""Bake Nocthollow's pixel art (tools/pixelart/nocthollow.py) into game assets.

Writes, each with a .import sidecar (lossless, nearest-friendly — same as the other bakers):

  assets/sprites/prop_<name>_base.png (+ _tint.png)          small props, the props.py convention
  assets/pals/<species>_<variant>.png                        the planet's creatures, PalView sheets
  assets/sprites/items/nh_<item>.png                         the planet's own item (stardust, in the bag)

The world itself was redrawn on 2026-12-30 (tools/nightlight/), and the old trees, growths, water and star are gone.
The ART lives in tools/pixelart/nocthollow.py (other worlds' art tools borrow from it); this tool only bakes it. The world's per-world art
override (server/priv/world_seeds/nocthollow.json "art") and data/pals.json point at these files.
Requires Pillow, like tools/pixelart; the PNGs are committed so the game never needs Python. After
regenerating, run `godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_nocthollow.py
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import nocthollow as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))
SPRITES = os.path.join(ROOT, "assets", "sprites")
ITEMS = os.path.join(SPRITES, "items")
PALS = os.path.join(ROOT, "assets", "pals")

def _save(img, folder, name):
    path = os.path.join(folder, name)
    img.save(path)
    rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
    # A sidecar Godot has already written (and that is committed) is left alone: rewriting it only churns the diff.
    if not os.path.exists(path + ".import"):
        with open(path + ".import", "w") as f:
            f.write(import_text("res://" + rel))
    print("wrote", rel)


def export_all():
    os.makedirs(SPRITES, exist_ok=True)
    os.makedirs(PALS, exist_ok=True)
    for name in art.PROP_BUILDERS:
        base, tint = art.make_prop(name)
        _save(base, SPRITES, "prop_%s_base.png" % name)
        if tint is not None:
            _save(tint, SPRITES, "prop_%s_tint.png" % name)
    os.makedirs(ITEMS, exist_ok=True)
    for key in art.ITEM_ICONS:
        _save(art.item_icon(key), ITEMS, "%s.png" % key)
    for species, variants in art.CREATURE_VARIANTS.items():
        for v in range(len(variants)):
            _save(art.creature_sheet(species, v), PALS, "%s_%d.png" % (species, v))
            print("   glow", species, v, [round(c, 2) for c in art.creature_glow(species, v)])


if __name__ == "__main__":
    export_all()
