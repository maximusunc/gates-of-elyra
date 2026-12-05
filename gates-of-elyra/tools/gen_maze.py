#!/usr/bin/env python3
"""Bake LIVING IN THE MAZE's pixel art (tools/pixelart/maze.py) into game assets (docs/worlds/maze.md).

Writes, each with a .import sidecar (lossless, nearest-friendly, the same recipe as the other bakers):

  assets/sprites/mz_topiary.png                  the dead ends' topiary: 6 shapes x 3 stages of growth
  assets/sprites/mz_sprigs.png                   what grows out of the hedge tops through the week
  assets/sprites/prop_mz_<name>_base.png         the gardeners' board, the reel of twine, the Mount, a bench
  assets/sprites/items/mz_clippings.png          the clippings (an item)
  assets/sprites/items/mz_twine.png, mz_paw.png  the Use button's pictures for the twine and for fetching

Prefix mz_, so it edits no shared art. The maze's spec `art` block names the props. Requires Pillow (tools-only); the
PNGs are committed. After regenerating run `godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_maze.py [--preview out.png]
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

import maze as art  # noqa: E402
from gen_pals import import_text  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, ".."))


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel)


def export_all():
    _save(art.topiary_atlas(), "assets/sprites/mz_topiary.png")
    _save(art.sprig_atlas(), "assets/sprites/mz_sprigs.png")
    for name in art.PROP_BUILDERS:
        base, _tint = art.make_prop(name)
        _save(base, "assets/sprites/prop_%s_base.png" % name)
    os.makedirs(os.path.join(ROOT, "assets", "sprites", "items"), exist_ok=True)
    for key, make in list(art.ITEMS.items()) + list(art.ICONS.items()):
        _save(make(), "assets/sprites/items/%s.png" % key)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--preview":
        art.preview(sys.argv[2])
    else:
        export_all()
