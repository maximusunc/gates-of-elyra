#!/usr/bin/env python3
"""Bake Underroot's art into game assets. The world is drawn in SCRATCHBOARD (tools/scratchart: a black board with
light scratched out of it); the pictures of its items, which live in the HUD, stay pixel art (tools/pixelart).

Writes, each with a .import sidecar (lossless, no mipmaps, the same recipe as the other bakers). "@3x" files hold 3
texels a game px (sharp on a 1080p screen) and the client draws them at a third of their size:

  assets/sprites/ur_<name>_{trunk,canopy}@3x.png      root pillars, mossy mounds, a rootlet
  assets/sprites/ur_<name>@3x.png                     pale fungus (one piece)
  assets/sprites/ur_great_<name>_{trunk,canopy}@3x.png  the great columns (landmarks)
  assets/sprites/ur_understory_<name>@3x.png          ferns, tufts and a stump
  assets/sprites/ur_wall_{h,v,knots}@3x.png           the tunnel walls: braided roots (ScratchWalls)
  assets/sprites/ur_cuts.png                          the floor's scratches, one seamless tile (ScratchGround)
  assets/sprites/prop_<name>_{base,tint,gloss}@3x.png props
  assets/sprites/ur_portal_{frame,swirl,rays}@3x.png  the way home
  assets/sprites/ur_{window_lit,seed_cake,tiny_lantern,cairns}@3x.png, pickup_ur_pebble@3x.png
  assets/sprites/items/ur_*.png                       the bag's pictures (pixel art)

The world's art block (tools/gen_underroot_world.py) points at these. Requires Pillow, numpy and scipy (tools-only);
the PNGs are committed so the game never needs Python. After regenerating run
`godot --headless --path gates-of-elyra --import`.

Run from anywhere:  python3 gates-of-elyra/tools/gen_underroot.py
"""
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "pixelart"))
sys.path.insert(0, HERE)

from gen_pals import import_text  # noqa: E402


def _load(name, path):
    """Both art folders have an underroot.py: load each under its own name."""
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


items = _load("underroot_items", os.path.join(HERE, "pixelart", "underroot.py"))
sys.path.insert(0, os.path.join(HERE, "scratchart"))
art = _load("underroot_scratch", os.path.join(HERE, "scratchart", "underroot.py"))

ROOT = os.path.normpath(os.path.join(HERE, ".."))


def _save(img, rel):
    path = os.path.join(ROOT, rel)
    img.save(path, optimize=True)
    with open(path + ".import", "w") as f:
        f.write(import_text("res://" + rel))
    print("wrote", rel, img.size)


def export_all():
    out = "assets/sprites/"
    for name, make in art.TREES.items():
        trunk, canopy, _foot = make()
        if canopy is None:
            _save(trunk, out + "ur_%s@3x.png" % name)
            continue
        _save(trunk, out + "ur_%s_trunk@3x.png" % name)
        _save(canopy, out + "ur_%s_canopy@3x.png" % name)
    for name in art.UNDERSTORY:
        _save(art.understory(name), out + "ur_understory_%s@3x.png" % name)
    _save(art.wall_h(), out + "ur_wall_h@3x.png")
    _save(art.wall_v(), out + "ur_wall_v@3x.png")
    _save(art.knots(), out + "ur_wall_knots@3x.png")
    _save(art.ground_tile(), out + "ur_cuts.png")
    for name in art.PROPS:
        base, tint, gloss, _foot = art.make_prop(name)
        for part, img in (("base", base), ("tint", tint), ("gloss", gloss)):
            if img is not None:
                _save(img, out + "prop_%s_%s@3x.png" % (name, part))
    for img, part in zip(art.portal(), ("frame", "swirl", "rays")):
        _save(img, out + "ur_portal_%s@3x.png" % part)
    for name, make in art.SPRITES.items():
        _save(make(), out + "%s@3x.png" % name)
    _save(art.cairns(), out + "ur_cairns@3x.png")
    _save(art.pebble(), out + "pickup_ur_pebble@3x.png")
    os.makedirs(os.path.join(ROOT, "assets", "sprites", "items"), exist_ok=True)
    for key in items.ITEMS:
        _save(items.make_item(key), out + "items/%s.png" % key)


if __name__ == "__main__":
    export_all()
