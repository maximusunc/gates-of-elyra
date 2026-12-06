#!/usr/bin/env python3
"""Bake THE BAZAAR's pedlar art (tools/pixelart/bazaar.py) into game assets (docs/worlds/bazaar.md, "The keepers and the
pedlar").

Writes, each with a .import sidecar (lossless, nearest-friendly, the same recipe as the other bakers):

  assets/sprites/bz_pedlar_barrow.png     Nim's barrow, which stands in the square on the days she comes
  assets/sprites/items/bz_<curio>.png     the nine curios on her barrow (the world's own items, 1440-1448)

Prefix bz_, so it edits no shared art. The Bazaar's layout lives in tools/gen_bazaar.py (the repo's top-level tools);
this is only its pixel art. Requires Pillow (tools-only); the PNGs are committed. After regenerating run
`godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_bazaar_art.py [--preview out.png]
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import bazaar as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


def export_all():
    _save(art.barrow(), "assets/sprites/bz_pedlar_barrow.png")
    for key, make in art.ITEMS.items():
        _save(make(), "assets/sprites/items/%s.png" % key)


def preview(path, scale=6):
    from PIL import Image
    parts = [art.barrow()] + [m() for m in art.ITEMS.values()]
    w = sum(p.width for p in parts) + 4 * len(parts)
    h = max(p.height for p in parts)
    sheet = Image.new("RGBA", (w, h), (60, 44, 34, 255))
    x = 0
    for p in parts:
        sheet.alpha_composite(p, (x, h - p.height))
        x += p.width + 4
    sheet.resize((w * scale, h * scale), Image.NEAREST).save(path)
    print("preview", path)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--preview":
        preview(sys.argv[2])
    else:
        export_all()
